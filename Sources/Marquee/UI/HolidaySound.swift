import AVFoundation
import Foundation

/// Optional background sound for the holidays, off by default (Settings → Capture → Holiday
/// sound, or the menu bar menu). It loops the built-in music box ("Silent Night", public
/// domain), an audio file the user picks, or a direct audio link or internet radio stream.
/// It pauses while a recording runs, so it doesn't end up in recordings with computer audio.
@MainActor
final class HolidaySound {
    static let shared = HolidaySound()

    enum Source: String, CaseIterable, Identifiable {
        case builtIn, file, link

        var id: String { rawValue }
        var title: String {
            switch self {
            case .builtIn: return "Music box (Silent Night)"
            case .file: return "Audio file on this Mac"
            case .link: return "Audio link or radio stream"
            }
        }
    }

    static let didChange = Notification.Name("MarqueeHolidaySoundDidChange")

    /// Why a link can't be played, or nil if it looks playable. YouTube and other video pages
    /// aren't audio files: their terms don't allow playing them as background audio.
    nonisolated static func linkProblem(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Paste a link to an audio file or an internet radio stream." }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http", let host = url.host?.lowercased(), !host.isEmpty else {
            return "That isn't a web link. It should start with https://."
        }
        let videoSites = ["youtube.com", "youtu.be", "music.youtube.com", "spotify.com", "music.apple.com",
                          "soundcloud.com", "vimeo.com"]
        if videoSites.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            return "Links to YouTube and other music or video sites can't play here. Use a direct audio link (ending in .mp3, .m4a or .aac) or an internet radio stream."
        }
        return nil
    }

    private var filePlayer: AVAudioPlayer?
    private var streamPlayer: AVPlayer?
    private var loopObserver: NSObjectProtocol?
    private var pausedForRecording = false

    var isPlaying: Bool {
        (filePlayer?.isPlaying ?? false) || (streamPlayer.map { $0.rate > 0 } ?? false)
    }

    /// Starts or stops the sound to match Settings. Call after a setting changes.
    func update() {
        stop()
        guard Preferences.holidaySound, !pausedForRecording else { return }
        let volume = Float(min(1, max(0, Preferences.holidaySoundVolume)))
        switch Preferences.holidaySoundSource {
        case .builtIn:
            guard let url = Bundle.main.url(forResource: "HolidaySound", withExtension: "m4a") else { return }
            playFile(url, volume: volume)
        case .file:
            let path = Preferences.holidaySoundFile
            guard !path.isEmpty else { return }
            playFile(URL(fileURLWithPath: path), volume: volume)
        case .link:
            let link = Preferences.holidaySoundLink.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.linkProblem(link) == nil, let url = URL(string: link) else { return }
            playStream(url, volume: volume)
        }
    }

    /// Changes the volume of what's playing without starting over.
    func setVolume(_ volume: Double) {
        let volume = Float(min(1, max(0, volume)))
        filePlayer?.volume = volume
        streamPlayer?.volume = volume
    }

    /// Turns the sound on or off, e.g. from the menu bar menu.
    func toggle() {
        Preferences.holidaySound.toggle()
        update()
        NotificationCenter.default.post(name: Self.didChange, object: nil)
    }

    /// Pauses during a recording and picks up again afterwards.
    func recordingChanged(_ recording: Bool) {
        pausedForRecording = recording
        if recording {
            filePlayer?.pause()
            streamPlayer?.pause()
        } else if filePlayer != nil || streamPlayer != nil {
            filePlayer?.play()
            streamPlayer?.play()
        } else {
            update()
        }
    }

    private func playFile(_ url: URL, volume: Float) {
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = volume
        player.play()
        filePlayer = player
    }

    /// Streams play through AVPlayer. A file that ends starts again; a radio stream never ends.
    private func playStream(_ url: URL, volume: Float) {
        let player = AVPlayer(url: url)
        player.volume = volume
        loopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main
        ) { [weak player] _ in
            Task { @MainActor in
                player?.seek(to: .zero)
                player?.play()
            }
        }
        player.play()
        streamPlayer = player
    }

    private func stop() {
        filePlayer?.stop()
        filePlayer = nil
        streamPlayer?.pause()
        streamPlayer = nil
        if let loopObserver { NotificationCenter.default.removeObserver(loopObserver) }
        loopObserver = nil
    }
}
