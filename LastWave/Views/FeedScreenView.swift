import SwiftUI

// MARK: - FeedScreenView (Ported from com.lastwave.app.ui.feed.FeedScreenKt & ui.home.HomeScreenKt)

struct FeedScreenView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @EnvironmentObject var jamManager: JamAndServicesManager

    var onOpenSearch: () -> Void
    var onOpenJam: () -> Void
    var onOpenAutoEQ: () -> Void

    @State private var selectedPlaylistSheet: LWTrack?

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    headerBar

                    featurePillsRow

                    if !libraryStore.recentTracks.isEmpty {
                        recentContinueSection
                    }

                    ForEach(libraryStore.feedSections) { section in
                        feedSectionBlock(section)
                    }

                    moodGridSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(Color.clear)
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .sheet(item: $selectedPlaylistSheet) { track in
            AddToPlaylistSheet(track: track)
                .environmentObject(libraryStore)
        }
    }

    // MARK: - Top Header Bar
    private var headerBar: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [libraryStore.themePreset.primaryAccent, libraryStore.themePreset.secondaryAccent],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 40, height: 40)
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("LastWave")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text("v5.3 iOS")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(libraryStore.themePreset.primaryAccent.opacity(0.28))
                        .foregroundColor(libraryStore.themePreset.secondaryAccent)
                        .clipShape(Capsule())
                }
                Text("InnerTube · AutoMix · 10-Band AutoEQ")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
            }

            Spacer()

            Button(action: onOpenJam) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(jamManager.isJamActive ? Color.green : Color.white.opacity(0.4))
                        .frame(width: 7, height: 7)
                    Text(jamManager.isJamActive ? jamManager.roomCode : "Jam")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .liquidGlass(cornerRadius: 16)
            }

            Button(action: onOpenSearch) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .liquidGlass(cornerRadius: 18)
            }
        }
    }

    // MARK: - Feature Quick Pills (AutoMix, AutoEQ, Radio)
    private var featurePillsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                Button {
                    playerManager.isAutoMixEnabled.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles.tv.fill")
                        Text("AutoMix: \(playerManager.isAutoMixEnabled ? "ON" : "OFF")")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .liquidGlass(
                        cornerRadius: 16,
                        tint: playerManager.isAutoMixEnabled ? libraryStore.themePreset.primaryAccent.opacity(0.32) : .white.opacity(0.05)
                    )
                }

                Button(action: onOpenAutoEQ) {
                    HStack(spacing: 6) {
                        Image(systemName: "slider.vertical.3")
                        Text("AutoEQ: \(playerManager.selectedAutoEQProfile.name)")
                            .lineLimit(1)
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .liquidGlass(cornerRadius: 16, tint: libraryStore.themePreset.secondaryAccent.opacity(0.2))
                }

                Button {
                    if let section = libraryStore.feedSections.first, let first = section.tracks.first {
                        playerManager.isShuffleEnabled = true
                        playerManager.play(track: first, in: section.tracks)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "shuffle")
                        Text("Harmonic Shuffle")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .liquidGlass(cornerRadius: 16)
                }
            }
        }
    }

    // MARK: - Recent History Strip
    private var recentContinueSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Continue Listening")
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(libraryStore.recentTracks.prefix(8)) { track in
                        Button {
                            playerManager.play(track: track, in: libraryStore.recentTracks)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                LWArtworkView(urlString: track.thumbnailURL, cornerRadius: 14, size: 112)
                                Text(track.title)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.system(size: 11))
                                    .foregroundColor(.white.opacity(0.6))
                                    .lineLimit(1)
                            }
                            .frame(width: 112)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Feed Section Block
    private func feedSectionBlock(_ section: LWFeedSection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    if let sub = section.subtitle {
                        Text(sub)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                    }
                }
                Spacer()
                Button {
                    if let first = section.tracks.first {
                        playerManager.play(track: first, in: section.tracks)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                        Text("Play All")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(libraryStore.themePreset.secondaryAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(libraryStore.themePreset.primaryAccent.opacity(0.2))
                    .clipShape(Capsule())
                }
            }

            VStack(spacing: 8) {
                ForEach(section.tracks) { track in
                    LWTrackRowView(
                        track: track,
                        isPlayingThis: playerManager.currentTrack?.id == track.id,
                        onTap: {
                            playerManager.play(track: track, in: section.tracks)
                        },
                        onAddToPlaylist: {
                            selectedPlaylistSheet = track
                        }
                    )
                }
            }
        }
    }

    // MARK: - Moods & Genres Grid
    private var moodGridSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Moods & Genres")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(libraryStore.moodGenres) { mood in
                    Button {
                        Task {
                            let results = await InnerTubeService.shared.searchTracks(query: mood.query)
                            if let first = results.first {
                                playerManager.play(track: first, in: results)
                            }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: mood.icon)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Color(hex: mood.colorHex))
                            Text(mood.title)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(12)
                        .liquidGlass(cornerRadius: 14, tint: Color(hex: mood.colorHex).opacity(0.16))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Reusable Track Row Component
struct LWTrackRowView: View {
    @EnvironmentObject var libraryStore: LWLibraryStore
    let track: LWTrack
    var isPlayingThis: Bool
    var onTap: () -> Void
    var onAddToPlaylist: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    ZStack {
                        LWArtworkView(urlString: track.thumbnailURL, cornerRadius: 10, size: 52)
                        if isPlayingThis {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.black.opacity(0.45))
                                .frame(width: 52, height: 52)
                            Image(systemName: "waveform")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(libraryStore.themePreset.secondaryAccent)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(isPlayingThis ? libraryStore.themePreset.secondaryAccent : .white)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text(track.artist)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.65))
                                .lineLimit(1)

                            if let key = track.camelotKey {
                                Text(key.rawValue)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Color.white.opacity(0.1))
                                    .foregroundColor(.white.opacity(0.8))
                                    .clipShape(Capsule())
                            }

                            if libraryStore.isDownloaded(track.id) {
                                Image(systemName: "arrow.down.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(.green)
                            }
                        }
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)

            Text(track.formattedDuration)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.45))

            Menu {
                Button {
                    libraryStore.toggleLike(track)
                } label: {
                    Label(libraryStore.isLiked(track) ? "Remove from Liked" : "Like Song", systemImage: libraryStore.isLiked(track) ? "heart.slash" : "heart")
                }

                Button(action: onAddToPlaylist) {
                    Label("Add to Playlist", systemImage: "text.badge.plus")
                }

                if libraryStore.isDownloaded(track.id) {
                    Button(role: .destructive) {
                        libraryStore.removeDownload(track.id)
                    } label: {
                        Label("Remove Offline Copy", systemImage: "trash")
                    }
                } else {
                    Button {
                        Task { await libraryStore.downloadTrack(track) }
                    } label: {
                        Label("Download Offline", systemImage: "arrow.down.to.line")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 30, height: 36)
            }
        }
        .padding(8)
        .liquidGlass(
            cornerRadius: 14,
            tint: isPlayingThis ? libraryStore.themePreset.primaryAccent.opacity(0.22) : .white.opacity(0.03)
        )
    }
}

// MARK: - Add To Playlist Modal Sheet
struct AddToPlaylistSheet: View {
    @EnvironmentObject var libraryStore: LWLibraryStore
    @Environment(\.dismiss) var dismiss
    let track: LWTrack
    @State private var newPlaylistName: String = ""

    var body: some View {
        NavigationView {
            ZStack {
                Color.lwBackground.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        LWArtworkView(urlString: track.thumbnailURL, cornerRadius: 10, size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                            Text(track.artist)
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.65))
                        }
                    }
                    .padding()
                    .liquidGlass(cornerRadius: 14)

                    HStack {
                        TextField("New Playlist Name...", text: $newPlaylistName)
                            .textFieldStyle(.plain)
                            .foregroundColor(.white)
                            .padding(10)
                            .liquidGlass(cornerRadius: 10)

                        Button("Create") {
                            guard !newPlaylistName.isEmpty else { return }
                            libraryStore.createPlaylist(title: newPlaylistName)
                            if let created = libraryStore.playlists.first {
                                libraryStore.addTrack(track, toPlaylistId: created.id)
                            }
                            newPlaylistName = ""
                            dismiss()
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(libraryStore.themePreset.primaryAccent)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(libraryStore.playlists) { pl in
                                Button {
                                    libraryStore.addTrack(track, toPlaylistId: pl.id)
                                    dismiss()
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(pl.title)
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundColor(.white)
                                            Text("\(pl.tracks.count) tracks")
                                                .font(.system(size: 12))
                                                .foregroundColor(.white.opacity(0.6))
                                        }
                                        Spacer()
                                        Image(systemName: "plus.circle.fill")
                                            .foregroundColor(libraryStore.themePreset.secondaryAccent)
                                    }
                                    .padding(12)
                                    .liquidGlass(cornerRadius: 12)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Add to Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
