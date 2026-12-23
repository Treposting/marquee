//! The optional holiday sound, looped quietly in the background with Windows' own media player
//! (Windows.Media.Playback): the built-in music box, an audio file, or a web stream.

use marquee_core::holiday::{link_problem, HolidaySource};
use marquee_core::prefs::Preferences;
use tauri::{AppHandle, Manager};

/// "Silent Night" (public domain) as a music box, made by scripts/make-holiday-sound.py.
const BUILT_IN: &[u8] = include_bytes!("../assets/HolidaySound.m4a");

/// What to play: a `file:///` or web address, and how loud.
fn source(app: &AppHandle, prefs: &Preferences) -> Option<String> {
    if !prefs.holiday_sound {
        return None;
    }
    match prefs.holiday_sound_source {
        HolidaySource::BuiltIn => {
            let path = app.path().app_data_dir().ok()?.join("HolidaySound.m4a");
            let current = std::fs::metadata(&path).map(|m| m.len() == BUILT_IN.len() as u64).unwrap_or(false);
            if !current {
                std::fs::create_dir_all(path.parent()?).ok()?;
                std::fs::write(&path, BUILT_IN).ok()?;
            }
            Some(file_uri(&path))
        }
        HolidaySource::File => prefs.holiday_sound_file.as_deref().filter(|p| p.exists()).map(file_uri),
        HolidaySource::Link => {
            let link = prefs.holiday_sound_link.trim();
            link_problem(link).is_none().then(|| link.to_string())
        }
    }
}

fn file_uri(path: &std::path::Path) -> String {
    format!("file:///{}", path.to_string_lossy().replace('\\', "/"))
}

/// Starts, changes or stops the sound to match the settings. Cheap to call after every save:
/// it only restarts when the source changed.
pub fn apply(app: &AppHandle, prefs: &Preferences) {
    let wanted = source(app, prefs);
    let volume = prefs.holiday_sound_volume.clamp(0.0, 1.0) as f64;
    std::thread::spawn(move || imp::play(wanted, volume));
}

/// Pauses the sound while a recording runs, so it isn't recorded, and resumes it after.
pub fn pause_for_recording(app: &AppHandle, recording: bool) {
    let prefs = app.state::<crate::AppState>().prefs.lock().unwrap().clone();
    if prefs.holiday_sound {
        std::thread::spawn(move || imp::set_paused(recording));
    }
}

#[cfg(windows)]
mod imp {
    use std::sync::Mutex;

    use windows::core::HSTRING;
    use windows::Foundation::Uri;
    use windows::Media::Core::MediaSource;
    use windows::Media::Playback::MediaPlayer;
    use windows::Win32::System::WinRT::{RoInitialize, RO_INIT_MULTITHREADED};

    struct Playing {
        player: MediaPlayer,
        address: String,
    }

    // SAFETY: MediaPlayer is an agile WinRT object, usable from any thread.
    unsafe impl Send for Playing {}

    static PLAYING: Mutex<Option<Playing>> = Mutex::new(None);

    pub fn play(address: Option<String>, volume: f64) {
        // A worker thread; WinRT needs it in the multithreaded apartment.
        let _ = unsafe { RoInitialize(RO_INIT_MULTITHREADED) };
        let mut playing = PLAYING.lock().unwrap();
        if let (Some(current), Some(address)) = (playing.as_ref(), address.as_ref()) {
            if &current.address == address {
                let _ = current.player.SetVolume(volume);
                return;
            }
        }
        if let Some(old) = playing.take() {
            let _ = old.player.Pause();
            let _ = old.player.Close();
        }
        let Some(address) = address else { return };
        match start(&address, volume) {
            Ok(player) => *playing = Some(Playing { player, address }),
            Err(e) => eprintln!("Marquee: holiday sound: {e}"),
        }
    }

    pub fn set_paused(paused: bool) {
        let _ = unsafe { RoInitialize(RO_INIT_MULTITHREADED) };
        if let Some(playing) = PLAYING.lock().unwrap().as_ref() {
            let _ = if paused { playing.player.Pause() } else { playing.player.Play() };
        }
    }

    fn start(address: &str, volume: f64) -> windows::core::Result<MediaPlayer> {
        let uri = Uri::CreateUri(&HSTRING::from(address))?;
        let source = MediaSource::CreateFromUri(&uri)?;
        let player = MediaPlayer::new()?;
        player.SetSource(&source)?;
        player.SetIsLoopingEnabled(true)?;
        player.SetVolume(volume)?;
        player.Play()?;
        Ok(player)
    }
}

#[cfg(not(windows))]
mod imp {
    pub fn play(_address: Option<String>, _volume: f64) {}
    pub fn set_paused(_paused: bool) {}
}
