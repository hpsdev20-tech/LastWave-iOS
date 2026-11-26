import SwiftUI

// MARK: - Full Player Sheet with Word-Synced Lyrics, Camelot AutoMix & Queue
// Ported from com.lastwave.app.ui.player.PlayerHostKt, ui.player.automix, and ui.player.lyricsshare

struct FullPlayerSheetView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @EnvironmentObject var jamManager: JamAndServicesManager
    @Environment(\.dismiss) var dismiss

    enum PlayerModeTab: String, CaseIterable {
        case artwork = "Player"
        case lyrics = "Lyrics"
        case queue = "Queue & Mix"
    }

    @State private var activeTab: PlayerModeTab = .artwork
    @State private var isDraggingSlider: Bool = false
    @State private var dragSeconds: Double = 0
    @State private var showSleepTimerDialog: Bool = false

    var body: some View {
        ZStack {
            LWAmbientBackground(
                accent: libraryStore.themePreset.primaryAccent,
                secondary: libraryStore.themePreset.secondaryAccent
            )

            VStack(spacing: 16) {
                topGrabberAndModeBar

                if let track = playerManager.currentTrack {
                    switch activeTab {
                    case .artwork:
                        artworkStage(track: track)
                    case .lyrics:
                        syncedLyricsStage(track: track)
                    case .queue:
                        queueAndAutoMixStage(track: track)
                    }

                    trackMetadataAndBadges(track: track)

                    timelineScrubber

                    transportButtonsRow(track: track)

                    bottomUtilityDeck
                } else {
                    Spacer()
                    Text("No track loaded")
                        .foregroundColor(.white.opacity(0.6))
                    Spacer()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 22)
        }
        .confirmationDialog("Sleep Timer", isPresented: $showSleepTimerDialog) {
            Button("15 Minutes") { playerManager.setSleepTimer(minutes: 15) }
            Button("30 Minutes") { playerManager.setSleepTimer(minutes: 30) }
            Button("60 Minutes") { playerManager.setSleepTimer(minutes: 60) }
            if playerManager.sleepTimerRemainingSeconds != nil {
                Button("Turn Off Sleep Timer", role: .destructive) {
                    playerManager.setSleepTimer(minutes: nil)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Top Bar
    private var topGrabberAndModeBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .liquidGlass(cornerRadius: 19)
            }

            Spacer()

            HStack(spacing: 4) {
                ForEach(PlayerModeTab.allCases, id: \.self) { tab in
                    let selected = (activeTab == tab)
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            activeTab = tab
                        }
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(selected ? .white : .white.opacity(0.55))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(selected ? libraryStore.themePreset.primaryAccent.opacity(0.45) : Color.clear)
                            )
                    }
                }
            }
            .padding(4)
            .liquidGlass(cornerRadius: 20)

            Spacer()

            Button {
                showSleepTimerDialog = true
            } label: {
                Image(systemName: playerManager.sleepTimerRemainingSeconds != nil ? "moon.zzz.fill" : "moon.stars")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(playerManager.sleepTimerRemainingSeconds != nil ? libraryStore.themePreset.secondaryAccent : .white)
                    .frame(width: 38, height: 38)
                    .liquidGlass(cornerRadius: 19)
            }
        }
    }

    // MARK: - Artwork Stage
    private func artworkStage(track: LWTrack) -> some View {
        VStack(spacing: 12) {
            Spacer(minLength: 4)
            LWArtworkView(
                urlString: track.highResThumbnailURL?.absoluteString ?? track.thumbnailURL,
                cornerRadius: 26,
                size: min(UIScreen.main.bounds.width - 56, 320)
            )
            .shadow(color: libraryStore.themePreset.primaryAccent.opacity(0.35), radius: 24, y: 12)
            .scaleEffect(playerManager.isPlaying ? 1.0 : 0.94)
            .animation(.spring(response: 0.4, dampingFraction: 0.72), value: playerManager.isPlaying)

            if let match = playerManager.nextHarmonicMatch, playerManager.isAutoMixEnabled {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.badge.plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("AutoMix Next: \(match.rawValue)")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(libraryStore.themePreset.secondaryAccent)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .liquidGlass(cornerRadius: 12)
            }
            Spacer(minLength: 4)
        }
    }

    // MARK: - Word-Synced & Line-Synced Lyrics Stage (Ported from com.lastwave.app.data.lyrics)
    private func syncedLyricsStage(track: LWTrack) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(playerManager.currentLyrics?.syncType.rawValue ?? "Loading Lyrics...")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(libraryStore.themePreset.secondaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .liquidGlass(cornerRadius: 10)

                Spacer()

                if let src = playerManager.currentLyrics?.sourceName {
                    Text(src)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        if let lines = playerManager.currentLyrics?.lines {
                            ForEach(Array(lines.enumerated()), id: \.element.id) { idx, line in
                                let isActive = (idx == playerManager.activeLyricIndex)
                                Button {
                                    playerManager.seek(to: line.startTimeMs / 1000.0)
                                } label: {
                                    Text(line.text)
                                        .font(.system(size: isActive ? 21 : 16, weight: isActive ? .heavy : .semibold, design: .rounded))
                                        .foregroundColor(isActive ? .white : .white.opacity(0.38))
                                        .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 4)
                                }
                                .buttonStyle(.plain)
                                .id(idx)
                            }
                        } else {
                            ProgressView("Fetching LRCLIB Synced Lyrics...")
                                .tint(.white)
                                .padding(.vertical, 60)
                        }
                    }
                    .padding(.vertical, 20)
                }
                .onChange(of: playerManager.activeLyricIndex) { newIdx in
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(newIdx, anchor: .center)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxHeight: 330)
        .liquidGlass(cornerRadius: 22)
    }

    // MARK: - Queue & Harmonic AutoMix Stage
    private func queueAndAutoMixStage(track: LWTrack) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Up Next (\(playerManager.queue.count) tracks)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                if let key = track.camelotKey {
                    Text("Anchor Key: \(key.rawValue) (\(key.musicalName))")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(libraryStore.themePreset.secondaryAccent)
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    ForEach(Array(playerManager.queue.enumerated()), id: \.element.id) { idx, item in
                        let isCurrent = (item.id == track.id)
                        Button {
                            playerManager.play(track: item)
                        } label: {
                            HStack(spacing: 10) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.45))
                                    .frame(width: 20)

                                LWArtworkView(urlString: item.thumbnailURL, cornerRadius: 8, size: 38)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(isCurrent ? libraryStore.themePreset.secondaryAccent : .white)
                                        .lineLimit(1)
                                    Text(item.artist)
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.6))
                                        .lineLimit(1)
                                }
                                Spacer()
                                if let key = item.camelotKey {
                                    Text(key.rawValue)
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.white.opacity(0.1))
                                        .foregroundColor(.white)
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(8)
                            .liquidGlass(
                                cornerRadius: 12,
                                tint: isCurrent ? libraryStore.themePreset.primaryAccent.opacity(0.28) : .white.opacity(0.02)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxHeight: 330)
        .liquidGlass(cornerRadius: 22)
    }

    // MARK: - Track Title, Artist, Camelot Key & Stream Badge
    private func trackMetadataAndBadges(track: LWTrack) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(track.title)
                    .font(.system(size: 21, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(track.artist)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.72))
                        .lineLimit(1)

                    Text(playerManager.streamClientBadge)
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.12))
                        .foregroundColor(libraryStore.themePreset.secondaryAccent)
                        .clipShape(Capsule())

                    if let key = track.camelotKey {
                        Text("\(key.rawValue) · \(Int(track.bpm ?? 120)) BPM")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(libraryStore.themePreset.primaryAccent.opacity(0.28))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                }
            }

            Spacer()

            Button {
                libraryStore.toggleLike(track)
            } label: {
                Image(systemName: libraryStore.isLiked(track) ? "heart.fill" : "heart")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(libraryStore.isLiked(track) ? .pink : .white.opacity(0.75))
                    .frame(width: 42, height: 42)
                    .liquidGlass(cornerRadius: 21)
            }
        }
    }

    // MARK: - Timeline Scrubber
    private var timelineScrubber: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { isDraggingSlider ? dragSeconds : playerManager.currentTime },
                    set: { newVal in
                        isDraggingSlider = true
                        dragSeconds = newVal
                    }
                ),
                in: 0...max(1, playerManager.duration),
                onEditingChanged: { editing in
                    isDraggingSlider = editing
                    if !editing {
                        playerManager.seek(to: dragSeconds)
                    }
                }
            )
            .accentColor(libraryStore.themePreset.secondaryAccent)

            HStack {
                Text(formatTime(isDraggingSlider ? dragSeconds : playerManager.currentTime))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
                if let rem = playerManager.sleepTimerRemainingSeconds {
                    Text("Sleep \(rem / 60)m \(rem % 60)s")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(libraryStore.themePreset.secondaryAccent)
                }
                Spacer()
                Text(formatTime(playerManager.duration))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
            }
        }
    }

    // MARK: - Main Transport Buttons
    private func transportButtonsRow(track: LWTrack) -> some View {
        HStack(spacing: 24) {
            Button {
                playerManager.isShuffleEnabled.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(playerManager.isShuffleEnabled ? libraryStore.themePreset.secondaryAccent : .white.opacity(0.55))
            }

            Button {
                playerManager.playPrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
            }

            Button {
                playerManager.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [libraryStore.themePreset.primaryAccent, libraryStore.themePreset.secondaryAccent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .shadow(color: libraryStore.themePreset.primaryAccent.opacity(0.5), radius: 14, y: 5)

                    if playerManager.isBuffering {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .heavy))
                            .foregroundColor(.white)
                    }
                }
            }

            Button {
                playerManager.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
            }

            Button {
                let all = LWPlayerManager.RepeatMode.allCases
                if let idx = all.firstIndex(of: playerManager.repeatMode) {
                    playerManager.repeatMode = all[(idx + 1) % all.count]
                }
            } label: {
                Image(systemName: playerManager.repeatMode.icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(playerManager.repeatMode != .off ? libraryStore.themePreset.secondaryAccent : .white.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Bottom Utility Deck
    private var bottomUtilityDeck: some View {
        HStack(spacing: 14) {
            Button {
                withAnimation {
                    activeTab = (activeTab == .lyrics) ? .artwork : .lyrics
                }
            } label: {
                Label("Lyrics", systemImage: "quote.bubble.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(activeTab == .lyrics ? libraryStore.themePreset.secondaryAccent : .white.opacity(0.8))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .liquidGlass(cornerRadius: 14)
            }

            Button {
                playerManager.isAutoMixEnabled.toggle()
            } label: {
                Label("AutoMix", systemImage: "waveform.path.ecg")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(playerManager.isAutoMixEnabled ? libraryStore.themePreset.secondaryAccent : .white.opacity(0.6))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .liquidGlass(cornerRadius: 14)
            }

            Button {
                withAnimation {
                    activeTab = (activeTab == .queue) ? .artwork : .queue
                }
            } label: {
                Label("Queue", systemImage: "list.bullet")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(activeTab == .queue ? libraryStore.themePreset.secondaryAccent : .white.opacity(0.8))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .liquidGlass(cornerRadius: 14)
            }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let total = Int(max(0, seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
