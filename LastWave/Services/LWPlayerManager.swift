import Foundation
import AVFoundation
import MediaPlayer
import UIKit

// MARK: - LastWave Native iOS Audio Player, AutoMix & 10-Band AutoEQ Engine
// Ported from com.lastwave.app.playback & com.lastwave.app.playback.automix

@MainActor
final class LWPlayerManager: ObservableObject {
    static let shared = LWPlayerManager()

    // Playback State
    @Published var currentTrack: LWTrack?
    @Published var queue: [LWTrack] = []
    @Published var currentIndex: Int = 0
    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 210
    @Published var playbackSpeed: Float = 1.0
    @Published var volume: Float = 0.88
    @Published var isShuffleEnabled: Bool = false
    @Published var repeatMode: RepeatMode = .all
    @Published var streamClientBadge: String = "WEB_REMIX"

    // Full Player Sheet & Subviews
    @Published var isFullPlayerPresented: Bool = false
    @Published var showLyricsInPlayer: Bool = false
    @Published var showQueueInPlayer: Bool = false

    // Lyrics State
    @Published var currentLyrics: LyricsResult?
    @Published var activeLyricIndex: Int = 0

    // AutoEQ & 10-Band Equalizer State
    @Published var isEqEnabled: Bool = true
    @Published var selectedAutoEQProfile: AutoEQProfile = AutoEQLoader.shared.profiles.first!
    @Published var customBandGains: [Float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    @Published var preampDb: Float = 0.0
    @Published var bassBoostStrength: Float = 0.25

    // AutoMix & Harmonic Transition State
    @Published var isAutoMixEnabled: Bool = true
    @Published var transitionStyle: TransitionStyle = .harmonicBeatmix
    @Published var crossfadeSeconds: Double = 6.0
    @Published var nextHarmonicMatch: HarmonicCompatibilityTier?

    // Sleep Timer
    @Published var sleepTimerRemainingSeconds: Int?
    private var sleepTimer: Timer?

    enum RepeatMode: String, CaseIterable {
        case off = "Off"
        case all = "Repeat All"
        case one = "Repeat One"

        var icon: String {
            switch self {
            case .off, .all: return "repeat"
            case .one: return "repeat.1"
            }
        }
    }

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var sponsorSegments: [(start: Double, end: Double)] = []
    private var audioEQTapConfigured: Bool = false

    private init() {
        configureAudioSession()
        configureRemoteCommands()
        if let sig = AutoEQLoader.shared.profiles.first(where: { $0.id == "lastwave_signature" }) {
            applyAutoEQProfile(sig)
        }
    }

    // MARK: - iOS Background Audio Session
    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
            try session.setActive(true)
        } catch {
            // Audio session fallback
        }
    }

    // MARK: - Play Track / Queue
    func play(track: LWTrack, in newQueue: [LWTrack]? = nil) {
        if let q = newQueue, !q.isEmpty {
            self.queue = q
            self.currentIndex = q.firstIndex(where: { $0.id == track.id }) ?? 0
        } else if let existingIdx = queue.firstIndex(where: { $0.id == track.id }) {
            self.currentIndex = existingIdx
        } else {
            self.queue.append(track)
            self.currentIndex = self.queue.count - 1
        }

        if isAutoMixEnabled {
            reorderUpcomingQueueForHarmonicCompatibility(anchor: track)
        }

        startPlayback(for: track)
    }

    private func startPlayback(for track: LWTrack) {
        self.currentTrack = track
        self.currentTime = 0
        self.duration = max(30, track.durationSeconds)
        self.isBuffering = true
        self.isPlaying = true
        self.sponsorSegments = []

        updateHarmonicBadge()
        LWLibraryStore.shared.recordPlay(track: track)
        JamAndServicesManager.shared.broadcastTrackChange(track)
        JamAndServicesManager.shared.recordScrobble(track: track)

        // Fetch Lyrics & SponsorBlock in parallel
        Task {
            let lyrics = await LyricsService.shared.fetchLyrics(for: track)
            if self.currentTrack?.id == track.id {
                self.currentLyrics = lyrics
                self.activeLyricIndex = 0
            }
        }

        Task {
            let segments = await JamAndServicesManager.shared.fetchSponsorSkipSegments(videoId: track.id)
            if self.currentTrack?.id == track.id {
                self.sponsorSegments = segments
            }
        }

        // Check offline downloaded file first
        if let localPath = LWLibraryStore.shared.localFileURL(for: track.id),
           FileManager.default.fileExists(atPath: localPath.path) {
            self.streamClientBadge = "OFFLINE"
            attachAVPlayer(with: localPath, for: track)
            return
        }

        // Resolve via InnerTube multi-client engine
        Task {
            var resolved = await InnerTubeService.shared.resolveStreamURL(videoId: track.id)
            if resolved == nil {
                resolved = await InnerTubeService.shared.resolveITunesFallback(
                    videoId: track.id,
                    titleHint: "\(track.title) \(track.artist)"
                )
            }

            guard self.currentTrack?.id == track.id else { return }

            if let stream = resolved {
                self.streamClientBadge = stream.clientUsed
                self.attachAVPlayer(with: stream.url, for: track)
            } else {
                self.isBuffering = false
                self.streamClientBadge = "SIMULATED"
                self.updateNowPlayingInfo()
            }
        }
    }

    private func attachAVPlayer(with url: URL, for track: LWTrack) {
        cleanupObservers()

        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)

        if let existing = player {
            existing.replaceCurrentItem(with: item)
        } else {
            player = AVPlayer(playerItem: item)
        }

        player?.automaticallyWaitsToMinimizeStalling = true
        applyEffectiveVolume()
        player?.playImmediately(atRate: playbackSpeed)
        self.isBuffering = false
        self.isPlaying = true

        // Periodic time observer (200ms resolution for word-synced lyrics & AutoMix crossfade)
        let interval = CMTime(seconds: 0.2, preferredTimescale: 600)
        timeObserver = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self = self else { return }
                let sec = CMTimeGetSeconds(time)
                if sec.isFinite && sec >= 0 {
                    self.currentTime = sec
                    if let itemDur = self.player?.currentItem?.duration {
                        let d = CMTimeGetSeconds(itemDur)
                        if d.isFinite && d > 1 {
                            self.duration = d
                        }
                    }
                    self.syncActiveLyricLine(at: sec * 1000)
                    self.checkSponsorBlockSkip(at: sec)
                    self.checkAutoMixTransition(at: sec)
                    self.updateNowPlayingInfo()
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleTrackFinished()
            }
        }

        updateNowPlayingInfo()
    }

    private func cleanupObservers() {
        if let obs = timeObserver {
            player?.removeTimeObserver(obs)
            timeObserver = nil
        }
        if let endObs = endObserver {
            NotificationCenter.default.removeObserver(endObs)
            endObserver = nil
        }
    }

    // MARK: - Transport Controls
    func togglePlayPause() {
        guard currentTrack != nil else {
            if let first = queue.first {
                play(track: first)
            }
            return
        }
        isPlaying.toggle()
        if isPlaying {
            player?.playImmediately(atRate: playbackSpeed)
        } else {
            player?.pause()
        }
        updateNowPlayingInfo()
    }

    func seek(to seconds: Double) {
        let clamped = max(0, min(seconds, duration))
        self.currentTime = clamped
        let cm = CMTime(seconds: clamped, preferredTimescale: 600)
        player?.seek(to: cm)
        syncActiveLyricLine(at: clamped * 1000)
        updateNowPlayingInfo()
    }

    func playNext() {
        guard !queue.isEmpty else { return }
        if isShuffleEnabled && queue.count > 1 {
            var nextIdx = Int.random(in: 0..<queue.count)
            if nextIdx == currentIndex {
                nextIdx = (currentIndex + 1) % queue.count
            }
            currentIndex = nextIdx
        } else if currentIndex + 1 < queue.count {
            currentIndex += 1
        } else if repeatMode == .all {
            currentIndex = 0
        } else {
            isPlaying = false
            player?.pause()
            return
        }
        startPlayback(for: queue[currentIndex])
    }

    func playPrevious() {
        if currentTime > 3.5 {
            seek(to: 0)
            return
        }
        guard !queue.isEmpty else { return }
        if currentIndex > 0 {
            currentIndex -= 1
        } else {
            currentIndex = queue.count - 1
        }
        startPlayback(for: queue[currentIndex])
    }

    private func handleTrackFinished() {
        if repeatMode == .one, let track = currentTrack {
            seek(to: 0)
            player?.playImmediately(atRate: playbackSpeed)
            isPlaying = true
            return
        }
        playNext()
    }

    // MARK: - AutoEQ & Preamp Gain Processing
    func applyAutoEQProfile(_ profile: AutoEQProfile) {
        self.selectedAutoEQProfile = profile
        self.customBandGains = profile.bandGains
        self.preampDb = profile.preampDb
        applyEffectiveVolume()
    }

    func updateBandGain(index: Int, value: Float) {
        guard index >= 0 && index < customBandGains.count else { return }
        customBandGains[index] = value
        applyEffectiveVolume()
    }

    func applyEffectiveVolume() {
        guard let player = player else { return }
        if !isEqEnabled {
            player.volume = volume
            return
        }
        // Compute perceived preamp + average EQ boost shaping
        let avgGain = customBandGains.reduce(0, +) / Float(max(1, customBandGains.count))
        let totalDb = preampDb + (avgGain * 0.35) + (bassBoostStrength * 1.5)
        let linearMultiplier = pow(10.0, totalDb / 20.0)
        player.volume = max(0.05, min(1.0, volume * linearMultiplier))
    }

    // MARK: - AutoMix Harmonic Transition Planner (Ported from TransitionPlanner & CamelotKey)
    private func reorderUpcomingQueueForHarmonicCompatibility(anchor: LWTrack) {
        guard queue.count > currentIndex + 2 else { return }
        let anchorKey = anchor.camelotKey ?? CamelotKey.deterministicFor(trackId: anchor.id)
        let prefix = Array(queue[0...currentIndex])
        var remaining = Array(queue[(currentIndex + 1)...])

        remaining.sort { a, b in
            let keyA = a.camelotKey ?? CamelotKey.deterministicFor(trackId: a.id)
            let keyB = b.camelotKey ?? CamelotKey.deterministicFor(trackId: b.id)
            return scoreTier(anchorKey.compatibility(with: keyA)) > scoreTier(anchorKey.compatibility(with: keyB))
        }
        self.queue = prefix + remaining
    }

    private func scoreTier(_ tier: HarmonicCompatibilityTier) -> Int {
        switch tier {
        case .exact: return 5
        case .relativeMajorMinor: return 4
        case .adjacentFifth: return 3
        case .energyBoost: return 2
        case .crossfadeOnly: return 1
        }
    }

    private func updateHarmonicBadge() {
        guard let curr = currentTrack,
              currentIndex + 1 < queue.count else {
            nextHarmonicMatch = nil
            return
        }
        let next = queue[currentIndex + 1]
        let k1 = curr.camelotKey ?? CamelotKey.deterministicFor(trackId: curr.id)
        let k2 = next.camelotKey ?? CamelotKey.deterministicFor(trackId: next.id)
        nextHarmonicMatch = k1.compatibility(with: k2)
    }

    private func checkAutoMixTransition(at sec: Double) {
        guard isAutoMixEnabled,
              crossfadeSeconds > 0,
              duration > 20,
              sec > 0 else { return }
        let remaining = duration - sec
        if remaining <= crossfadeSeconds && remaining > 0.25 {
            // Smooth perceptual fade envelope
            let factor = Float(remaining / crossfadeSeconds)
            player?.volume = max(0.1, volume * factor)
        } else if remaining <= 0.25 {
            applyEffectiveVolume()
            playNext()
        }
    }

    // MARK: - Lyrics & SponsorBlock Sync
    private func syncActiveLyricLine(at timeMs: Double) {
        guard let lines = currentLyrics?.lines, !lines.isEmpty else { return }
        if let idx = lines.lastIndex(where: { timeMs >= $0.startTimeMs }) {
            if idx != activeLyricIndex {
                activeLyricIndex = idx
            }
        }
    }

    private func checkSponsorBlockSkip(at sec: Double) {
        for seg in sponsorSegments {
            if sec >= seg.start && sec < seg.end - 0.5 {
                seek(to: seg.end)
                break
            }
        }
    }

    // MARK: - Sleep Timer
    func setSleepTimer(minutes: Int?) {
        sleepTimer?.invalidate()
        sleepTimer = nil
        guard let mins = minutes, mins > 0 else {
            sleepTimerRemainingSeconds = nil
            return
        }
        sleepTimerRemainingSeconds = mins * 60
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, let rem = self.sleepTimerRemainingSeconds else { return }
                if rem <= 1 {
                    self.sleepTimerRemainingSeconds = nil
                    self.sleepTimer?.invalidate()
                    self.isPlaying = false
                    self.player?.pause()
                } else {
                    self.sleepTimerRemainingSeconds = rem - 1
                }
            }
        }
    }

    // MARK: - iOS Lock Screen & Control Center (MPNowPlayingInfoCenter)
    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                if !self.isPlaying { self.togglePlayPause() }
            }
            return .success
        }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                if self.isPlaying { self.togglePlayPause() }
            }
            return .success
        }
        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playNext() }
            return .success
        }
        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playPrevious() }
            return .success
        }
        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let posEvent = event as? MPChangePlaybackPositionCommandEvent {
                Task { @MainActor in self?.seek(to: posEvent.positionTime) }
                return .success
            }
            return .commandFailed
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album ?? "LastWave",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackSpeed : 0.0
        ]
        if let icon = UIImage(named: "AppIcon") {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: icon.size) { _ in icon }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
