//! Screen recording helpers that don't depend on Windows: the recorded area, frame layout,
//! the recording clock and the audio mixer that turns the desktop sound and the microphone
//! into one steady 48 kHz stereo track.

use std::collections::VecDeque;
use std::time::{Duration, Instant};

/// The track's sample rate.
pub const SAMPLE_RATE: u32 = 48_000;
/// Media time units (100 ns) per second.
pub const TICKS: i64 = 10_000_000;

/// An area clamped to a `width` × `height` display, with an even width and height (video
/// encoders need them). None when less than 16 × 16 pixels is left.
pub fn video_rect(x: i64, y: i64, w: i64, h: i64, width: u32, height: u32) -> Option<(u32, u32, u32, u32)> {
    let (left, top) = (x.max(0), y.max(0));
    let right = (x + w).min(width as i64);
    let bottom = (y + h).min(height as i64);
    let (w, h) = ((right - left) & !1, (bottom - top) & !1);
    (w >= 16 && h >= 16).then_some((left as u32, top as u32, w as u32, h as u32))
}

/// Reverses the row order of a tightly packed 4-byte-per-pixel image, into `out`.
pub fn flip_rows(pixels: &[u8], width: u32, height: u32, out: &mut Vec<u8>) {
    let row = width as usize * 4;
    out.clear();
    out.reserve(row * height as usize);
    for y in (0..height as usize).rev() {
        out.extend_from_slice(&pixels[y * row..(y + 1) * row]);
    }
}

/// Time spent recording, not counting pauses.
#[derive(Debug, Clone)]
pub struct Clock {
    started: Instant,
    paused_at: Option<Instant>,
    paused: Duration,
}

impl Clock {
    pub fn start(at: Instant) -> Clock {
        Clock { started: at, paused_at: None, paused: Duration::ZERO }
    }

    pub fn is_paused(&self) -> bool {
        self.paused_at.is_some()
    }

    pub fn pause(&mut self, at: Instant) {
        self.paused_at.get_or_insert(at);
    }

    pub fn resume(&mut self, at: Instant) {
        if let Some(since) = self.paused_at.take() {
            self.paused += at.saturating_duration_since(since);
        }
    }

    /// Recorded time at `at`; while paused it stays where the pause began.
    pub fn elapsed(&self, at: Instant) -> Duration {
        let end = self.paused_at.unwrap_or(at);
        end.saturating_duration_since(self.started).saturating_sub(self.paused)
    }

    /// `elapsed` in media time units.
    pub fn ticks(&self, at: Instant) -> i64 {
        (self.elapsed(at).as_nanos() / 100) as i64
    }
}

/// Converts one audio device's samples (any rate, any number of channels) to 48 kHz stereo,
/// by linear interpolation.
#[derive(Debug, Clone)]
pub struct Resampler {
    channels: usize,
    step: f64,
    /// Position of the next output frame, in input frames, relative to `last`.
    pos: f64,
    last: [f32; 2],
}

impl Resampler {
    pub fn new(rate: u32, channels: u16) -> Resampler {
        Resampler {
            channels: channels.max(1) as usize,
            step: rate.max(1) as f64 / SAMPLE_RATE as f64,
            pos: 1.0,
            last: [0.0; 2],
        }
    }

    /// Appends the converted frames, interleaved left/right, to `out`.
    pub fn push(&mut self, samples: &[f32], out: &mut Vec<f32>) {
        let frames = samples.len() / self.channels;
        let stereo = |i: usize| -> [f32; 2] {
            let frame = &samples[i * self.channels..(i + 1) * self.channels];
            if self.channels == 1 {
                [frame[0], frame[0]]
            } else {
                [frame[0], frame[1]]
            }
        };
        // `pos` counts from `last` (input frame -1) to the frames of this buffer (0..frames).
        while self.pos <= frames as f64 {
            let i = self.pos.floor() as usize;
            let t = (self.pos - i as f64) as f32;
            let a = if i == 0 { self.last } else { stereo(i - 1) };
            let b = if i < frames { stereo(i) } else { a };
            out.push(a[0] + (b[0] - a[0]) * t);
            out.push(a[1] + (b[1] - a[1]) * t);
            self.pos += self.step;
        }
        if frames > 0 {
            self.last = stereo(frames - 1);
            self.pos -= frames as f64;
        }
    }
}

/// One source's converted audio, waiting to be mixed.
#[derive(Debug, Default)]
pub struct Queue {
    samples: VecDeque<f32>,
}

impl Queue {
    pub fn push(&mut self, interleaved: &[f32]) {
        self.samples.extend(interleaved);
    }

    pub fn clear(&mut self) {
        self.samples.clear();
    }

    /// Frames waiting.
    pub fn len(&self) -> usize {
        self.samples.len() / 2
    }

    pub fn is_empty(&self) -> bool {
        self.samples.is_empty()
    }

    /// Adds up to `frames` frames into `mix`, then drops anything past `keep` frames so a source
    /// that runs ahead never lags behind the picture.
    fn mix_into(&mut self, mix: &mut [f32], keep: usize) {
        let take = mix.len().min(self.samples.len()) & !1;
        for (out, sample) in mix.iter_mut().zip(self.samples.drain(..take)) {
            *out += sample;
        }
        let excess = self.samples.len().saturating_sub(keep * 2);
        self.samples.drain(..excess);
    }
}

/// Mixes the sources' queues into `frames` frames of 16-bit little-endian stereo. Sources that
/// fell silent (WASAPI sends nothing when nothing plays) are filled with silence, so the track
/// always keeps time with the clock.
pub fn mix(queues: &mut [&mut Queue], frames: usize) -> Vec<u8> {
    let mut mixed = vec![0f32; frames * 2];
    let keep = SAMPLE_RATE as usize / 5; // 200 ms
    for queue in queues.iter_mut() {
        queue.mix_into(&mut mixed, keep);
    }
    let mut bytes = Vec::with_capacity(frames * 4);
    for sample in mixed {
        bytes.extend_from_slice(&((sample.clamp(-1.0, 1.0) * i16::MAX as f32) as i16).to_le_bytes());
    }
    bytes
}

/// The frames the track should have by `ticks` of recorded time.
pub fn frames_at(ticks: i64) -> u64 {
    (ticks.max(0) as i128 * SAMPLE_RATE as i128 / TICKS as i128) as u64
}

/// A recording's length as the toolbar shows it: 0:07, 12:34, 1:02:03.
pub fn timer(elapsed: Duration) -> String {
    let s = elapsed.as_secs();
    if s >= 3600 {
        format!("{}:{:02}:{:02}", s / 3600, s / 60 % 60, s % 60)
    } else {
        format!("{}:{:02}", s / 60, s % 60)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn video_rect_is_even_and_clamped() {
        assert_eq!(video_rect(10, 20, 101, 51, 1920, 1080), Some((10, 20, 100, 50)));
        assert_eq!(video_rect(-5, -5, 1000, 1000, 641, 481), Some((0, 0, 640, 480)));
        assert_eq!(video_rect(100, 100, 10, 300, 1920, 1080), None);
    }

    #[test]
    fn flip_rows_reverses_rows() {
        let pixels: Vec<u8> = (0..16).collect(); // 2 × 2
        let mut out = Vec::new();
        flip_rows(&pixels, 2, 2, &mut out);
        assert_eq!(out, [8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7]);
    }

    #[test]
    fn clock_leaves_out_pauses() {
        let t0 = Instant::now();
        let mut clock = Clock::start(t0);
        clock.pause(t0 + Duration::from_secs(2));
        assert_eq!(clock.elapsed(t0 + Duration::from_secs(5)), Duration::from_secs(2));
        clock.resume(t0 + Duration::from_secs(5));
        assert_eq!(clock.elapsed(t0 + Duration::from_secs(6)), Duration::from_secs(3));
        assert_eq!(clock.ticks(t0 + Duration::from_secs(6)), 3 * TICKS);
    }

    #[test]
    fn resampler_keeps_the_rate() {
        for (rate, channels) in [(44_100, 2), (48_000, 1), (16_000, 1), (96_000, 2)] {
            let mut resampler = Resampler::new(rate, channels);
            let mut out = Vec::new();
            // Ten seconds in 10 ms buffers. Upsampling holds back the few frames that need the
            // next buffer; that's latency, not drift.
            let buffer = vec![0.25f32; (rate / 100) as usize * channels as usize];
            for _ in 0..1000 {
                resampler.push(&buffer, &mut out);
            }
            let frames = out.len() / 2;
            let held = (SAMPLE_RATE / rate) as i64 + 1;
            assert!((frames as i64 - 10 * SAMPLE_RATE as i64).abs() <= held, "{rate} Hz: {frames} frames");
            assert!(out[100..].iter().all(|s| (s - 0.25).abs() < 1e-6));
        }
    }

    #[test]
    fn mix_adds_sources_and_pads_silence() {
        let mut desktop = Queue::default();
        let mut mic = Queue::default();
        desktop.push(&[0.5, 0.5, 0.5, 0.5]);
        mic.push(&[0.25, 0.25]);
        let bytes = mix(&mut [&mut desktop, &mut mic], 3);
        let samples: Vec<i16> = bytes.chunks(2).map(|b| i16::from_le_bytes([b[0], b[1]])).collect();
        let full = (0.75 * i16::MAX as f32) as i16;
        let half = (0.5 * i16::MAX as f32) as i16;
        assert_eq!(samples, [full, full, half, half, 0, 0]);
        assert!(desktop.is_empty() && mic.is_empty());
    }

    #[test]
    fn mix_drops_a_backlog() {
        let mut queue = Queue::default();
        queue.push(&vec![0.1; SAMPLE_RATE as usize * 2]); // one second
        mix(&mut [&mut queue], 480);
        assert_eq!(queue.len(), SAMPLE_RATE as usize / 5);
    }

    #[test]
    fn frames_and_timer() {
        assert_eq!(frames_at(TICKS), 48_000);
        assert_eq!(frames_at(TICKS / 100), 480);
        assert_eq!(timer(Duration::from_secs(7)), "0:07");
        assert_eq!(timer(Duration::from_secs(754)), "12:34");
        assert_eq!(timer(Duration::from_secs(3723)), "1:02:03");
    }
}
