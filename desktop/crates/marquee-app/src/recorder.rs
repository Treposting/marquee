//! The screen recorder: Windows Graphics Capture for the picture, WASAPI (through cpal) for the
//! desktop sound and the microphone, and Windows' own H.264/AAC encoder for the MP4.
//!
//! Capture runs on its own thread and hands each frame, cropped to the area, to the encoder
//! with a timestamp from the recording clock, which leaves pauses out. A second thread keeps the
//! audio track exactly as long as the clock says, mixing whatever the sources delivered and
//! padding with silence, so picture and sound stay together.

use std::path::PathBuf;

use xcap::image::RgbaImage;

/// What to record.
#[derive(Debug, Clone)]
pub struct Options {
    /// A point on the display to record, in desktop pixels.
    pub point: (i32, i32),
    /// The area on that display, in its pixels; even width and height.
    pub rect: (u32, u32, u32, u32),
    pub fps: u32,
    pub cursor: bool,
    pub desktop_audio: bool,
    pub microphone: bool,
    /// Where the MP4 is written.
    pub path: PathBuf,
}

/// A finished recording.
pub struct Finished {
    pub path: PathBuf,
    pub first_frame: RgbaImage,
    /// Seconds.
    pub duration: f64,
}

pub use imp::Recorder;

#[cfg(windows)]
mod imp {
    use std::sync::atomic::{AtomicBool, Ordering};
    use std::sync::{Arc, Mutex};
    use std::thread::{self, JoinHandle};
    use std::time::{Duration, Instant};

    use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
    use cpal::{FromSample, SampleFormat, SizedSample};
    use marquee_core::record::{self, Clock, Queue, Resampler};
    use windows_capture::capture::{CaptureControl, Context, GraphicsCaptureApiHandler};
    use windows_capture::encoder::{
        AudioSettingsBuilder, ContainerSettingsBuilder, VideoEncoder, VideoSettingsBuilder,
        VideoSettingsSubType,
    };
    use windows_capture::frame::Frame;
    use windows_capture::graphics_capture_api::{GraphicsCaptureApi, InternalCaptureControl};
    use windows_capture::monitor::Monitor;
    use windows_capture::settings::{
        ColorFormat, CursorCaptureSettings, DirtyRegionSettings, DrawBorderSettings,
        MinimumUpdateIntervalSettings, SecondaryWindowSettings, Settings,
    };
    use windows_sys::Win32::Foundation::POINT;
    use windows_sys::Win32::Graphics::Gdi::{MonitorFromPoint, MONITOR_DEFAULTTOPRIMARY};
    use xcap::image::RgbaImage;

    use super::{Finished, Options};

    /// State shared by the capture thread, the audio thread and the controls.
    struct Shared {
        encoder: Mutex<Option<VideoEncoder>>,
        clock: Mutex<Clock>,
        rect: (u32, u32, u32, u32),
        /// The shortest time between two frames, in media time units.
        spacing: i64,
        /// The last frame sent, bottom row first, and when.
        last: Mutex<(Vec<u8>, Option<i64>)>,
        first_frame: Mutex<Option<RgbaImage>>,
    }

    struct Handler {
        shared: Arc<Shared>,
        scratch: Vec<u8>,
        flipped: Vec<u8>,
    }

    impl GraphicsCaptureApiHandler for Handler {
        type Flags = Arc<Shared>;
        type Error = String;

        fn new(ctx: Context<Self::Flags>) -> Result<Self, Self::Error> {
            Ok(Handler { shared: ctx.flags, scratch: Vec::new(), flipped: Vec::new() })
        }

        fn on_frame_arrived(
            &mut self,
            frame: &mut Frame,
            _: InternalCaptureControl,
        ) -> Result<(), Self::Error> {
            let shared = &self.shared;
            let ticks = {
                let clock = shared.clock.lock().unwrap();
                if clock.is_paused() {
                    return Ok(());
                }
                clock.ticks(Instant::now())
            };
            let previous = shared.last.lock().unwrap().1;
            if previous.is_some_and(|at| ticks - at < shared.spacing) {
                return Ok(());
            }
            let (x, y, w, h) = shared.rect;
            if x + w > frame.width() || y + h > frame.height() {
                return Ok(()); // the display changed size; wait for it to come back
            }
            let buffer = frame.buffer_crop(x, y, x + w, y + h).map_err(|e| e.to_string())?;
            let pixels = buffer.as_nopadding_buffer(&mut self.scratch);
            record::flip_rows(pixels, w, h, &mut self.flipped);
            let mut encoder = shared.encoder.lock().unwrap();
            let Some(encoder) = encoder.as_mut() else { return Ok(()) };
            let mut first = shared.first_frame.lock().unwrap();
            if first.is_none() {
                let mut rgba = pixels.to_vec();
                for px in rgba.as_chunks_mut::<4>().0 {
                    px.swap(0, 2);
                }
                *first = RgbaImage::from_raw(w, h, rgba);
                // The encoder counts from its first frame; send it at 0 too, so the picture
                // starts with the sound.
                encoder.send_frame_buffer(&self.flipped, 0).map_err(|e| e.to_string())?;
            }
            drop(first);
            encoder.send_frame_buffer(&self.flipped, ticks.max(1)).map_err(|e| e.to_string())?;
            let mut last = shared.last.lock().unwrap();
            std::mem::swap(&mut last.0, &mut self.flipped);
            last.1 = Some(ticks.max(1));
            Ok(())
        }

        fn on_closed(&mut self) -> Result<(), Self::Error> {
            Ok(())
        }
    }

    pub struct Recorder {
        shared: Arc<Shared>,
        capture: Option<CaptureControl<Handler, String>>,
        audio: Option<(JoinHandle<()>, Arc<AtomicBool>)>,
        path: std::path::PathBuf,
    }

    impl Recorder {
        pub fn start(options: Options) -> Result<Recorder, String> {
            let (_, _, w, h) = options.rect;
            let fps = options.fps.clamp(10, 60);
            let point = POINT { x: options.point.0, y: options.point.1 };
            let monitor =
                Monitor::from_raw_hmonitor(unsafe { MonitorFromPoint(point, MONITOR_DEFAULTTOPRIMARY) });
            let bitrate = ((w as f64 * h as f64 * fps as f64 * 0.12) as u32).clamp(2_000_000, 50_000_000);
            let audio = options.desktop_audio || options.microphone;
            let encoder = VideoEncoder::new(
                VideoSettingsBuilder::new(w, h)
                    .sub_type(VideoSettingsSubType::H264)
                    .bitrate(bitrate)
                    .frame_rate(fps),
                AudioSettingsBuilder::new()
                    .sample_rate(record::SAMPLE_RATE)
                    .channel_count(2)
                    .bit_per_sample(16)
                    .bitrate(160_000)
                    .disabled(!audio),
                ContainerSettingsBuilder::new(),
                &options.path,
            )
            .map_err(|e| format!("Couldn't start the video encoder: {e}"))?;

            let shared = Arc::new(Shared {
                encoder: Mutex::new(Some(encoder)),
                clock: Mutex::new(Clock::start(Instant::now())),
                rect: options.rect,
                spacing: record::TICKS / fps as i64 * 9 / 10,
                last: Mutex::new((Vec::new(), None)),
                first_frame: Mutex::new(None),
            });

            let supported = |check: Result<bool, _>| check.unwrap_or(false);
            let cursor = match (supported(GraphicsCaptureApi::is_cursor_settings_supported()), options.cursor)
            {
                (false, _) => CursorCaptureSettings::Default,
                (true, true) => CursorCaptureSettings::WithCursor,
                (true, false) => CursorCaptureSettings::WithoutCursor,
            };
            let border = if supported(GraphicsCaptureApi::is_border_settings_supported()) {
                DrawBorderSettings::WithoutBorder
            } else {
                DrawBorderSettings::Default
            };
            let settings = Settings::new(
                monitor,
                cursor,
                border,
                SecondaryWindowSettings::Default,
                MinimumUpdateIntervalSettings::Default,
                DirtyRegionSettings::Default,
                ColorFormat::Bgra8,
                shared.clone(),
            );
            let capture = match Handler::start_free_threaded(settings) {
                Ok(capture) => capture,
                Err(e) => {
                    if let Some(encoder) = shared.encoder.lock().unwrap().take() {
                        let _ = encoder.finish();
                    }
                    let _ = std::fs::remove_file(&options.path);
                    return Err(format!("Couldn't start recording the screen: {e}"));
                }
            };

            let audio = audio.then(|| {
                let stop = Arc::new(AtomicBool::new(false));
                let thread = thread::spawn({
                    let (shared, stop) = (shared.clone(), stop.clone());
                    let (desktop, mic) = (options.desktop_audio, options.microphone);
                    move || audio_loop(&shared, &stop, desktop, mic)
                });
                (thread, stop)
            });
            Ok(Recorder { shared, capture: Some(capture), audio, path: options.path })
        }

        pub fn pause(&self) {
            self.shared.clock.lock().unwrap().pause(Instant::now());
        }

        pub fn resume(&self) {
            self.shared.clock.lock().unwrap().resume(Instant::now());
        }

        pub fn is_paused(&self) -> bool {
            self.shared.clock.lock().unwrap().is_paused()
        }

        pub fn elapsed(&self) -> Duration {
            self.shared.clock.lock().unwrap().elapsed(Instant::now())
        }

        /// Whether capture ended on its own (the display went away, an error).
        pub fn has_failed(&self) -> bool {
            self.capture.as_ref().is_some_and(|c| c.is_finished())
        }

        /// Stops and writes the MP4.
        pub fn stop(mut self) -> Result<Finished, String> {
            let failure = self.halt();
            let ticks = self.shared.clock.lock().unwrap().ticks(Instant::now());
            let encoder = self.shared.encoder.lock().unwrap().take();
            let Some(mut encoder) = encoder else { return Err("The recording was already stopped.".into()) };
            // Hold the last picture until the end, so a still screen doesn't cut the video short.
            {
                let last = self.shared.last.lock().unwrap();
                if let (false, Some(at)) = (last.0.is_empty(), last.1) {
                    if ticks > at {
                        let _ = encoder.send_frame_buffer(&last.0, ticks);
                    }
                }
            }
            let finished = encoder.finish().map_err(|e| format!("Couldn't finish the video: {e}"));
            let first_frame = self.shared.first_frame.lock().unwrap().take();
            let Some(first_frame) = first_frame else {
                let _ = std::fs::remove_file(&self.path);
                return Err(failure.unwrap_or_else(|| "Nothing was recorded.".into()));
            };
            finished?;
            Ok(Finished {
                path: self.path.clone(),
                first_frame,
                duration: ticks as f64 / record::TICKS as f64,
            })
        }

        /// Stops and throws the recording away.
        pub fn cancel(mut self) {
            self.halt();
            if let Some(encoder) = self.shared.encoder.lock().unwrap().take() {
                let _ = encoder.finish();
            }
            let _ = std::fs::remove_file(&self.path);
        }

        /// Freezes the clock and stops capture and audio. Returns why capture failed, if it did.
        fn halt(&mut self) -> Option<String> {
            self.shared.clock.lock().unwrap().pause(Instant::now());
            let failure = self.capture.take().and_then(|c| c.stop().err()).map(|e| e.to_string());
            if let Some((thread, stop)) = self.audio.take() {
                stop.store(true, Ordering::SeqCst);
                let _ = thread.join();
            }
            failure
        }
    }

    impl Drop for Recorder {
        fn drop(&mut self) {
            if self.capture.is_some() {
                self.halt();
                if let Some(encoder) = self.shared.encoder.lock().unwrap().take() {
                    let _ = encoder.finish();
                }
            }
        }
    }

    /// Keeps the audio track as long as the recording, every 10 ms.
    fn audio_loop(shared: &Shared, stop: &AtomicBool, desktop: bool, mic: bool) {
        let desktop_queue = Arc::new(Mutex::new(Queue::default()));
        let mic_queue = Arc::new(Mutex::new(Queue::default()));
        let host = cpal::default_host();
        let mut streams = Vec::new();
        if desktop {
            match host
                .default_output_device()
                .ok_or("no speakers")
                .and_then(|d| open(d, true, &desktop_queue))
            {
                Ok(stream) => streams.push(stream),
                Err(e) => eprintln!("Marquee: desktop audio: {e}"),
            }
        }
        if mic {
            match host.default_input_device().ok_or("no microphone").and_then(|d| open(d, false, &mic_queue))
            {
                Ok(stream) => streams.push(stream),
                Err(e) => eprintln!("Marquee: microphone: {e}"),
            }
        }
        for stream in &streams {
            let _ = stream.play();
        }
        let mut sent = 0u64;
        loop {
            let stopping = stop.load(Ordering::SeqCst);
            let (ticks, paused) = {
                let clock = shared.clock.lock().unwrap();
                (clock.ticks(Instant::now()), clock.is_paused())
            };
            if paused && !stopping {
                desktop_queue.lock().unwrap().clear();
                mic_queue.lock().unwrap().clear();
            } else {
                let target = record::frames_at(ticks);
                if target > sent {
                    let bytes = {
                        let mut d = desktop_queue.lock().unwrap();
                        let mut m = mic_queue.lock().unwrap();
                        record::mix(&mut [&mut d, &mut m], (target - sent) as usize)
                    };
                    if let Some(encoder) = shared.encoder.lock().unwrap().as_mut() {
                        let _ = encoder.send_audio_buffer(&bytes, 0);
                    }
                    sent = target;
                }
            }
            if stopping {
                break;
            }
            thread::sleep(Duration::from_millis(10));
        }
    }

    /// Opens a device for recording: a microphone, or speakers in loopback (what they play).
    fn open(
        device: cpal::Device,
        speakers: bool,
        queue: &Arc<Mutex<Queue>>,
    ) -> Result<cpal::Stream, &'static str> {
        let config = if speakers { device.default_output_config() } else { device.default_input_config() }
            .map_err(|e| {
                eprintln!("Marquee: audio device: {e}");
                "couldn't read the device's format"
            })?;
        let format = config.sample_format();
        let config = config.config();
        let resampler = Resampler::new(config.sample_rate, config.channels);
        let queue = queue.clone();
        match format {
            SampleFormat::F32 => build::<f32>(&device, config, resampler, queue),
            SampleFormat::I16 => build::<i16>(&device, config, resampler, queue),
            SampleFormat::I32 => build::<i32>(&device, config, resampler, queue),
            SampleFormat::U16 => build::<u16>(&device, config, resampler, queue),
            _ => Err("its sample format isn't supported"),
        }
    }

    fn build<T>(
        device: &cpal::Device,
        config: cpal::StreamConfig,
        mut resampler: Resampler,
        queue: Arc<Mutex<Queue>>,
    ) -> Result<cpal::Stream, &'static str>
    where
        T: SizedSample,
        f32: FromSample<T>,
    {
        let (mut floats, mut out) = (Vec::new(), Vec::new());
        device
            .build_input_stream(
                config,
                move |data: &[T], _: &cpal::InputCallbackInfo| {
                    floats.clear();
                    floats.extend(data.iter().map(|s| s.to_sample::<f32>()));
                    out.clear();
                    resampler.push(&floats, &mut out);
                    queue.lock().unwrap().push(&out);
                },
                |e| eprintln!("Marquee: audio: {e}"),
                None,
            )
            .map_err(|e| {
                eprintln!("Marquee: audio stream: {e}");
                "couldn't open it"
            })
    }
}

#[cfg(not(windows))]
mod imp {
    use super::{Finished, Options};
    use std::time::Duration;

    /// Recording isn't available on this platform yet.
    pub struct Recorder;

    impl Recorder {
        pub fn start(_: Options) -> Result<Recorder, String> {
            Err("Recording isn't available on this system yet.".into())
        }
        pub fn pause(&self) {}
        pub fn resume(&self) {}
        pub fn is_paused(&self) -> bool {
            false
        }
        pub fn elapsed(&self) -> Duration {
            Duration::ZERO
        }
        pub fn has_failed(&self) -> bool {
            false
        }
        pub fn stop(self) -> Result<Finished, String> {
            Err("Recording isn't available on this system yet.".into())
        }
        pub fn cancel(self) {}
    }
}
