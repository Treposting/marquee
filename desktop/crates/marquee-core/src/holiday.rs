//! The optional holiday sound: where it comes from, and which links can be played.

use serde::{Deserialize, Serialize};

/// Where the holiday sound comes from.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum HolidaySource {
    /// The music box ("Silent Night", public domain) that ships with Marquee.
    #[default]
    BuiltIn,
    /// An audio file the user picked.
    File,
    /// A direct audio link or an internet radio stream.
    Link,
}

/// Why a link can't be played, or `None` if it looks playable. Pages on YouTube and music
/// services aren't audio files, and their terms don't allow playing them as background audio.
pub fn link_problem(text: &str) -> Option<&'static str> {
    let link = text.trim();
    if link.is_empty() {
        return Some("Paste a link to an audio file or an internet radio stream.");
    }
    let lower = link.to_ascii_lowercase();
    let rest = match lower.strip_prefix("https://").or_else(|| lower.strip_prefix("http://")) {
        Some(rest) => rest,
        None => return Some("That isn't a web link. It should start with https://."),
    };
    let authority = rest.split(['/', '?', '#']).next().unwrap_or("");
    let host = authority.rsplit('@').next().unwrap_or("").split(':').next().unwrap_or("");
    if host.is_empty() {
        return Some("That isn't a web link. It should start with https://.");
    }
    const SITES: &[&str] =
        &["youtube.com", "youtu.be", "spotify.com", "music.apple.com", "soundcloud.com", "vimeo.com"];
    if SITES.iter().any(|site| host == *site || host.ends_with(&format!(".{site}"))) {
        return Some(
            "Links to YouTube and other music or video sites can't play here. Use a direct audio link \
             (ending in .mp3, .m4a or .aac) or an internet radio stream.",
        );
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn direct_audio_and_radio_links_are_accepted() {
        assert_eq!(link_problem("https://example.com/carols.mp3"), None);
        assert_eq!(link_problem("  http://radio.example.org:8000/stream  "), None);
    }

    #[test]
    fn empty_and_non_web_links_are_refused() {
        assert!(link_problem("").is_some());
        assert!(link_problem("carols.mp3").is_some());
        assert!(link_problem("file:///C:/Music/carols.mp3").is_some());
    }

    #[test]
    fn music_and_video_sites_are_refused() {
        assert!(link_problem("https://www.youtube.com/watch?v=abc").is_some());
        assert!(link_problem("https://youtu.be/abc").is_some());
        assert!(link_problem("https://music.youtube.com/watch?v=abc").is_some());
        assert!(link_problem("https://open.spotify.com/track/abc").is_some());
    }
}
