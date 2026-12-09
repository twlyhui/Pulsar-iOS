import Foundation
import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class AudioPlayerService: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var currentTrack: TrackRecord?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var queue: [TrackRecord] = []
    @Published private(set) var currentIndex: Int = -1
    @Published var playbackError: String?

    private var audioPlayer: AVAudioPlayer?
    private weak var library: MusicLibrary?
    private var progressTimer: Timer?
    private var remoteCommandsConfigured = false

    override init() {
        super.init()
        configureAudioSession()
        configureRemoteCommands()
        NotificationCenter.default.addObserver(self, selector: #selector(handleAudioInterruption(_:)), name: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance())
    }

    func play(_ track: TrackRecord, from tracks: [TrackRecord], using library: MusicLibrary) {
        self.library = library
        queue = tracks
        currentIndex = tracks.firstIndex(where: { $0.id == track.id }) ?? 0
        startCurrent(using: library)
    }

    func playQueue(_ tracks: [TrackRecord], startAt index: Int = 0, using library: MusicLibrary) {
        guard !tracks.isEmpty else { return }
        self.library = library
        queue = tracks
        currentIndex = min(max(0, index), tracks.count - 1)
        startCurrent(using: library)
    }

    func appendToQueue(_ track: TrackRecord) {
        queue.append(track)
    }

    func playNext(using library: MusicLibrary) {
        guard !queue.isEmpty else { return }
        currentIndex = (currentIndex + 1) % queue.count
        startCurrent(using: library)
    }

    func playPrevious(using library: MusicLibrary) {
        guard !queue.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
        } else {
            currentIndex = (currentIndex - 1 + queue.count) % queue.count
            startCurrent(using: library)
        }
    }

    func toggle() {
        guard let audioPlayer else { return }
        if audioPlayer.isPlaying {
            audioPlayer.pause()
            isPlaying = false
        } else {
            do {
                try AVAudioSession.sharedInstance().setActive(true)
                audioPlayer.play()
                isPlaying = true
            } catch { playbackError = error.localizedDescription }
        }
        refreshNowPlayingInfo()
    }

    func seek(to value: Double) {
        guard let audioPlayer else { return }
        audioPlayer.currentTime = min(max(0, value), audioPlayer.duration)
        currentTime = audioPlayer.currentTime
        refreshNowPlayingInfo()
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        currentTime = 0
        progressTimer?.invalidate()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func startCurrent(using library: MusicLibrary) {
        guard queue.indices.contains(currentIndex) else { return }
        let track = queue[currentIndex]
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            let newPlayer = try AVAudioPlayer(contentsOf: library.fileURL(for: track))
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            guard newPlayer.play() else { throw PlayerError.cannotStart }
            audioPlayer = newPlayer
            currentTrack = track
            duration = newPlayer.duration
            currentTime = 0
            isPlaying = true
            playbackError = nil
            startProgressTimer()
            refreshNowPlayingInfo()
        } catch {
            isPlaying = false
            playbackError = "播放失败：\(error.localizedDescription)"
        }
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { playbackError = error.localizedDescription }
    }

    private func configureRemoteCommands() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggleIfPaused() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pauseIfPlaying() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, let library = self.library else { return }
                self.playNext(using: library)
            }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, let library = self.library else { return }
                self.playPrevious(using: library)
            }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: event.positionTime) }
            return .success
        }
    }

    private func toggleIfPaused() { if audioPlayer?.isPlaying == false { toggle() } }
    private func pauseIfPlaying() { if audioPlayer?.isPlaying == true { toggle() } }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let audioPlayer = self.audioPlayer else { return }
                self.currentTime = audioPlayer.currentTime
                self.isPlaying = audioPlayer.isPlaying
                self.refreshNowPlayingInfo()
            }
        }
    }

    private func refreshNowPlayingInfo() {
        guard let track = currentTrack else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
    }

    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let info = notification.userInfo,
              let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
        if type == .began { isPlaying = false; refreshNowPlayingInfo() }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if currentIndex + 1 < queue.count, let library {
            currentIndex += 1
            startCurrent(using: library)
        } else {
            isPlaying = false
            currentTime = duration
            refreshNowPlayingInfo()
        }
    }

    private enum PlayerError: LocalizedError {
        case cannotStart
        var errorDescription: String? { "音频引擎无法开始播放。" }
    }
}

extension Notification.Name {
    static let pulsarTrackDidFinish = Notification.Name("PulsarTrackDidFinish")
}
