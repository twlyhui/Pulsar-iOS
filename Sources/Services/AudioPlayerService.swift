
import Foundation
import Combine
import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class AudioPlayerService: NSObject, ObservableObject, AVAudioPlayerDelegate {

    // MARK: - Published Properties

    @Published private(set) var currentTrack: TrackRecord?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var queue: [TrackRecord] = []
    @Published private(set) var currentIndex: Int = -1
    @Published var playbackError: String?

    // MARK: - Private Properties

    private var audioPlayer: AVAudioPlayer?
    private weak var library: MusicLibrary?

    private var progressTimer: Timer?
    private var remoteCommandsConfigured = false
    private var wasPlayingBeforeInterruption = false

    // MARK: - Initialization

    override init() {
        super.init()

        configureAudioSession()
        configureRemoteCommands()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAudioInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
    }

    // MARK: - Play Track

    func play(
        _ track: TrackRecord,
        from tracks: [TrackRecord],
        using library: MusicLibrary
    ) {
        guard !tracks.isEmpty else {
            playbackError = "音乐列表为空。"
            return
        }

        guard let index = tracks.firstIndex(
            where: { $0.id == track.id }
        ) else {
            playbackError = "找不到要播放的歌曲。"
            return
        }

        self.library = library
        queue = tracks
        currentIndex = index

        startCurrent(using: library)
    }

    // MARK: - Play Queue

    func playQueue(
        _ tracks: [TrackRecord],
        startAt index: Int = 0,
        using library: MusicLibrary
    ) {
        guard !tracks.isEmpty else {
            playbackError = "播放队列为空。"
            return
        }

        self.library = library
        queue = tracks

        currentIndex = min(
            max(0, index),
            tracks.count - 1
        )

        startCurrent(using: library)
    }

    // MARK: - Append Queue

    func appendToQueue(_ track: TrackRecord) {
        queue.append(track)
    }

    // MARK: - Next Track

    func playNext(using library: MusicLibrary) {
        guard !queue.isEmpty else { return }

        self.library = library

        let nextIndex = currentIndex + 1

        if nextIndex < queue.count {
            currentIndex = nextIndex
        } else {
            currentIndex = 0
        }

        startCurrent(using: library)
    }

    // MARK: - Previous Track

    func playPrevious(using library: MusicLibrary) {
        guard !queue.isEmpty else { return }

        self.library = library

        if currentTime > 3 {
            seek(to: 0)
            return
        }

        if currentIndex > 0 {
            currentIndex -= 1
        } else {
            currentIndex = queue.count - 1
        }

        startCurrent(using: library)
    }

    // MARK: - Toggle Playback

    func toggle() {
        guard let audioPlayer else { return }

        if audioPlayer.isPlaying {
            audioPlayer.pause()
            isPlaying = false
        } else {
            do {
                try AVAudioSession.sharedInstance().setActive(true)

                if audioPlayer.play() {
                    isPlaying = true
                } else {
                    isPlaying = false
                    playbackError = "无法继续播放当前歌曲。"
                }

            } catch {
                isPlaying = false
                playbackError = error.localizedDescription
            }
        }

        refreshNowPlayingInfo()
    }

    // MARK: - Seek

    func seek(to value: Double) {
        guard let audioPlayer else { return }
        guard value.isFinite else { return }

        let targetTime = min(
            max(0, value),
            audioPlayer.duration
        )

        audioPlayer.currentTime = targetTime
        currentTime = targetTime

        refreshNowPlayingInfo()
    }

    // MARK: - Stop

    func stop() {
        progressTimer?.invalidate()
        progressTimer = nil

        audioPlayer?.stop()
        audioPlayer = nil

        isPlaying = false
        currentTime = 0
        duration = 0
        currentTrack = nil
        currentIndex = -1

        wasPlayingBeforeInterruption = false

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil

        do {
            try AVAudioSession.sharedInstance().setActive(
                false,
                options: .notifyOthersOnDeactivation
            )
        } catch {
            playbackError = error.localizedDescription
        }
    }

    // MARK: - Start Current Track

    private func startCurrent(using library: MusicLibrary) {
        guard queue.indices.contains(currentIndex) else {
            playbackError = "播放队列中的歌曲不存在。"
            return
        }

        let track = queue[currentIndex]

        // 清理之前的播放器和定时器
        progressTimer?.invalidate()
        progressTimer = nil

        audioPlayer?.stop()
        audioPlayer = nil

        isPlaying = false
        currentTime = 0
        duration = 0

        do {
            try AVAudioSession.sharedInstance().setActive(true)

            let fileURL = library.fileURL(for: track)

            let newPlayer = try AVAudioPlayer(
                contentsOf: fileURL
            )

            newPlayer.delegate = self
            newPlayer.prepareToPlay()

            guard newPlayer.play() else {
                throw PlayerError.cannotStart
            }

            audioPlayer = newPlayer
            currentTrack = track

            duration = newPlayer.duration
            currentTime = 0
            isPlaying = true

            playbackError = nil

            startProgressTimer()
            refreshNowPlayingInfo()

        } catch {
            audioPlayer = nil
            isPlaying = false
            currentTime = 0
            duration = 0
            currentTrack = nil

            progressTimer?.invalidate()
            progressTimer = nil

            playbackError = "播放失败：\(error.localizedDescription)"

            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }
    }

    // MARK: - Audio Session

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()

            try session.setCategory(
                .playback,
                mode: .default,
                options: [
                    .allowAirPlay,
                    .allowBluetoothA2DP
                ]
            )

            try session.setActive(true)

        } catch {
            playbackError = "音频会话初始化失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Remote Commands

    private func configureRemoteCommands() {
        guard !remoteCommandsConfigured else { return }

        remoteCommandsConfigured = true

        let center = MPRemoteCommandCenter.shared()

        // 锁屏播放
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.resumeIfPaused()
            }

            return .success
        }

        // 锁屏暂停
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.pauseIfPlaying()
            }

            return .success
        }

        // 锁屏播放/暂停
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.toggle()
            }

            return .success
        }

        // 锁屏下一首
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self,
                      let library = self.library else {
                    return
                }

                self.playNext(using: library)
            }

            return .success
        }

        // 锁屏上一首
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self,
                      let library = self.library else {
                    return
                }

                self.playPrevious(using: library)
            }

            return .success
        }

        // 锁屏进度控制
        center.changePlaybackPositionCommand.addTarget {
            [weak self] event in

            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }

            Task { @MainActor in
                self?.seek(to: event.positionTime)
            }

            return .success
        }
    }

    // MARK: - Remote Playback Helpers

    private func resumeIfPaused() {
        guard audioPlayer?.isPlaying == false else { return }
        toggle()
    }

    private func pauseIfPlaying() {
        guard audioPlayer?.isPlaying == true else { return }
        toggle()
    }

    // MARK: - Progress Timer

    private func startProgressTimer() {
        progressTimer?.invalidate()

        progressTimer = Timer.scheduledTimer(
            withTimeInterval: 0.5,
            repeats: true
        ) { [weak self] _ in

            Task { @MainActor in
                guard let self,
                      let audioPlayer = self.audioPlayer else {
                    return
                }

                self.currentTime = audioPlayer.currentTime
                self.isPlaying = audioPlayer.isPlaying

                self.refreshNowPlayingInfo()
            }
        }
    }

    // MARK: - Now Playing Information

    private func refreshNowPlayingInfo() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        let info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Audio Interruption

    @objc private func handleAudioInterruption(
        _ notification: Notification
    ) {
        guard let info = notification.userInfo,
              let rawType = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(
                rawValue: rawType
              ) else {
            return
        }

        switch type {

        case .began:
            wasPlayingBeforeInterruption = audioPlayer?.isPlaying ?? false

            audioPlayer?.pause()
            isPlaying = false

            refreshNowPlayingInfo()

        case .ended:
            let rawOptions = info[
                AVAudioSessionInterruptionOptionKey
            ] as? UInt ?? 0

            let options = AVAudioSession.InterruptionOptions(
                rawValue: rawOptions
            )

            let shouldResume = options.contains(.shouldResume)

            if shouldResume && wasPlayingBeforeInterruption {
                do {
                    try AVAudioSession.sharedInstance().setActive(true)

                    if audioPlayer?.play() == true {
                        isPlaying = true
                    } else {
                        isPlaying = false
                    }

                } catch {
                    isPlaying = false
                    playbackError = error.localizedDescription
                }
            }

            wasPlayingBeforeInterruption = false
            refreshNowPlayingInfo()

        @unknown default:
            wasPlayingBeforeInterruption = false
        }
    }

    // MARK: - AVAudioPlayerDelegate

    func audioPlayerDidFinishPlaying(
        _ player: AVAudioPlayer,
        successfully flag: Bool
    ) {
        guard player === audioPlayer else { return }

        guard flag else {
            isPlaying = false
            playbackError = "歌曲播放未能正常完成。"
            refreshNowPlayingInfo()
            return
        }

        if currentIndex + 1 < queue.count,
           let library {

            currentIndex += 1
            startCurrent(using: library)

        } else {
            isPlaying = false
            currentTime = duration

            progressTimer?.invalidate()
            progressTimer = nil

            refreshNowPlayingInfo()
        }
    }

    // MARK: - Player Errors

    private enum PlayerError: LocalizedError {
        case cannotStart

        var errorDescription: String? {
            switch self {
            case .cannotStart:
                return "音频播放器无法开始播放。"
            }
        }
    }
}

// MARK: - Notification Name

extension Notification.Name {
    static let pulsarTrackDidFinish = Notification.Name(
        "PulsarTrackDidFinish"
    )
}
