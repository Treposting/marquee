//! Record Screen and Record Area: a 3-2-1 countdown, then the recorder (recorder.rs) with a
//! small toolbar (timer, pause, stop, discard) and, for an area, an outline around it. Both
//! windows are kept out of the recording. The finished MP4 goes into the Library and shows in
//! Quick Access like a screenshot.

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::thread;
use std::time::Duration;

use serde::Serialize;
use tauri::{AppHandle, Emitter, Manager, PhysicalPosition, PhysicalSize, WebviewUrl, WebviewWindowBuilder};

use crate::recorder::{Options, Recorder};
use crate::{capture, library, quick_access, tray, window, AppState};

const TOOLBAR: &str = "record-bar";
const OUTLINE: &str = "record-outline";
/// The toolbar's size in logical pixels.
const BAR: (f64, f64) = (252.0, 48.0);

/// The recording in progress.
#[derive(Default)]
pub struct Recording(Mutex<Option<Recorder>>);

/// Set from the shortcut until a recording is under way or given up, so a second press
/// during the countdown doesn't start another.
static STARTING: AtomicBool = AtomicBool::new(false);

pub fn is_recording(app: &AppHandle) -> bool {
    STARTING.load(Ordering::SeqCst)
        || app.try_state::<Recording>().is_some_and(|r| r.0.lock().unwrap().is_some())
}

/// Records `rect` (in the display's pixels) of the display whose top-left corner is `origin`
/// on the desktop, after the countdown.
pub fn begin(app: &AppHandle, origin: (i32, i32), display: (u32, u32), rect: (u32, u32, u32, u32)) {
    if STARTING.swap(true, Ordering::SeqCst) {
        return;
    }
    let app = app.clone();
    thread::spawn(move || {
        let result = start(&app, origin, display, rect);
        STARTING.store(false, Ordering::SeqCst);
        if let Err(message) = result {
            capture::notify(&app, "Couldn't start recording", &message);
        }
        tray::refresh(&app);
    });
}

fn start(
    app: &AppHandle,
    origin: (i32, i32),
    display: (u32, u32),
    rect: (u32, u32, u32, u32),
) -> Result<(), String> {
    let prefs = app.state::<AppState>().prefs.lock().unwrap().clone();
    let center = (origin.0 + display.0 as i32 / 2, origin.1 + display.1 as i32 / 2);
    if prefs.record_countdown_seconds > 0 {
        capture::countdown(app, Some(center), prefs.record_countdown_seconds.min(10), "Recording");
    }
    let dir = app.path().app_cache_dir().map_err(|e| e.to_string())?.join("Recordings");
    std::fs::create_dir_all(&dir).map_err(|e| format!("Couldn't prepare the recording: {e}"))?;
    let path = dir.join(format!("{}.mp4", uuid::Uuid::new_v4()));
    let recorder = Recorder::start(Options {
        point: (origin.0 + 1, origin.1 + 1),
        rect,
        fps: prefs.record_fps,
        cursor: prefs.record_show_cursor,
        desktop_audio: prefs.record_desktop_audio,
        microphone: prefs.record_microphone,
        path,
    })?;
    *app.state::<Recording>().0.lock().unwrap() = Some(recorder);
    crate::holiday::pause_for_recording(app, true);
    let full = rect == (0, 0, display.0, display.1);
    let area = (origin.0 + rect.0 as i32, origin.1 + rect.1 as i32, rect.2, rect.3);
    let handle = app.clone();
    let _ = app.run_on_main_thread(move || {
        show_toolbar(&handle, origin, display, area);
        if !full {
            show_outline(&handle, area);
        }
    });
    tick(app);
    Ok(())
}

/// Tells the toolbar the time every quarter second, and ends a recording whose capture failed.
fn tick(app: &AppHandle) {
    let app = app.clone();
    thread::spawn(move || loop {
        thread::sleep(Duration::from_millis(250));
        let status = {
            let recording = app.state::<Recording>();
            let guard = recording.0.lock().unwrap();
            let Some(recorder) = guard.as_ref() else { return };
            if recorder.has_failed() {
                None
            } else {
                Some(Status {
                    time: marquee_core::record::timer(recorder.elapsed()),
                    paused: recorder.is_paused(),
                })
            }
        };
        match status {
            Some(status) => {
                let _ = app.emit_to(TOOLBAR, "record-status", status);
            }
            None => {
                stop(&app);
                return;
            }
        }
    });
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Status {
    time: String,
    paused: bool,
}

/// Stops the recording and keeps it.
pub fn stop(app: &AppHandle) {
    let Some(recorder) = take(app) else { return };
    let app = app.clone();
    thread::spawn(move || match recorder.stop() {
        Ok(finished) => {
            if let Err(message) = deliver(&app, finished) {
                capture::notify(&app, "Couldn't keep the recording", &message);
            }
        }
        Err(message) => capture::notify(&app, "Couldn't finish the recording", &message),
    });
}

/// Stops the recording and throws it away.
pub fn discard(app: &AppHandle) {
    if let Some(recorder) = take(app) {
        thread::spawn(move || recorder.cancel());
    }
}

pub fn toggle_pause(app: &AppHandle) {
    if let Some(recorder) = app.state::<Recording>().0.lock().unwrap().as_ref() {
        if recorder.is_paused() {
            recorder.resume();
        } else {
            recorder.pause();
        }
    }
}

/// Ends the session: closes the toolbar and outline and gives back the recorder to finish.
fn take(app: &AppHandle) -> Option<Recorder> {
    let recorder = app.state::<Recording>().0.lock().unwrap().take()?;
    for label in [TOOLBAR, OUTLINE] {
        if let Some(w) = app.get_webview_window(label) {
            let _ = w.destroy();
        }
    }
    crate::holiday::pause_for_recording(app, false);
    tray::refresh(app);
    Some(recorder)
}

fn deliver(app: &AppHandle, finished: crate::recorder::Finished) -> Result<(), String> {
    let prefs = app.state::<AppState>().prefs.lock().unwrap().clone();
    let item = library::store_recording(app, &finished.path, &finished.first_frame, finished.duration)?;
    let saved = if prefs.save_after_capture {
        Some(library::save_copy(app, std::path::Path::new(&item.path))?)
    } else {
        None
    };
    if prefs.show_overlay {
        quick_access::show(app, item, None);
        return Ok(());
    }
    match saved {
        Some(path) => capture::notify(app, "Recording saved", &capture::file_label(&path)),
        None => capture::notify(app, "Recording kept", "Find it on the Library page in Marquee."),
    }
    Ok(())
}

/// The toolbar goes just below the area, or above it, or at the bottom of the display when the
/// area fills it (it's left out of the recording either way).
fn show_toolbar(app: &AppHandle, origin: (i32, i32), display: (u32, u32), area: (i32, i32, u32, u32)) {
    let Ok(bar) = WebviewWindowBuilder::new(app, TOOLBAR, WebviewUrl::App("record-bar.html".into()))
        .title("Marquee recording")
        .inner_size(BAR.0, BAR.1)
        .decorations(false)
        .resizable(false)
        .always_on_top(true)
        .skip_taskbar(true)
        .focused(false)
        .visible(false)
        .background_color(tauri::window::Color(29, 29, 31, 255))
        .build()
    else {
        return;
    };
    window::exclude_from_capture(&bar);
    window::round_corners(&bar);
    let scale = bar.scale_factor().unwrap_or(1.0);
    let (w, h) = ((BAR.0 * scale) as i32, (BAR.1 * scale) as i32);
    let gap = (12.0 * scale) as i32;
    let bottom = origin.1 + display.1 as i32;
    let x = (area.0 + area.2 as i32 / 2 - w / 2).clamp(origin.0 + gap, origin.0 + display.0 as i32 - w - gap);
    let below = area.1 + area.3 as i32 + gap;
    let above = area.1 - gap - h;
    let y = if below + h <= bottom - gap {
        below
    } else if above >= origin.1 + gap {
        above
    } else {
        bottom - h - 4 * gap
    };
    let _ = bar.set_position(PhysicalPosition::new(x, y));
    let _ = bar.show();
}

/// A dashed frame just outside the recorded area. It ignores the mouse.
fn show_outline(app: &AppHandle, area: (i32, i32, u32, u32)) {
    let Ok(outline) = WebviewWindowBuilder::new(app, OUTLINE, WebviewUrl::App("record-outline.html".into()))
        .title("Marquee recording area")
        .decorations(false)
        .resizable(false)
        .transparent(true)
        .always_on_top(true)
        .skip_taskbar(true)
        .shadow(false)
        .focused(false)
        .visible(false)
        .build()
    else {
        return;
    };
    window::exclude_from_capture(&outline);
    let _ = outline.set_ignore_cursor_events(true);
    let border = 3;
    let _ = outline.set_position(PhysicalPosition::new(area.0 - border, area.1 - border));
    let _ = outline.set_size(PhysicalSize::new(area.2 + 2 * border as u32, area.3 + 2 * border as u32));
    let _ = outline.show();
}

/// The toolbar's buttons.
#[tauri::command]
pub fn record_control(app: AppHandle, action: String) {
    match action.as_str() {
        "stop" => stop(&app),
        "discard" => discard(&app),
        "pause" => toggle_pause(&app),
        _ => {}
    }
}
