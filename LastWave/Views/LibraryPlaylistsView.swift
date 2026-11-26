import SwiftUI

// MARK: - Library & Playlists Screen (Ported from com.lastwave.app.ui.playlist.PlaylistScreenKt & ui.download)

struct LibraryPlaylistsView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore

    enum LibrarySubTab: String, CaseIterable {
        case playlists = "Playlists"
        case liked = "Liked Songs"
        case downloads = "Offline"
    }

    @State private var subTab: LibrarySubTab = .playlists
    @State private var showNewPlaylistAlert: Bool = false
    @State private var newPlaylistTitle: String = ""
    @State private var selectedPlaylist: LWPlaylist?
    @State private var showBackupExportSheet: Bool = false

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    headerRow

                    subTabPicker

                    switch subTab {
                    case .playlists:
                        playlistsSection
                    case .liked:
                        likedSongsSection
                    case .downloads:
                        offlineDownloadsSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Color.clear)
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .sheet(item: $selectedPlaylist) { playlist in
            PlaylistDetailSheetView(playlist: playlist)
                .environmentObject(playerManager)
                .environmentObject(libraryStore)
        }
        .sheet(isPresented: $showBackupExportSheet) {
            BackupExportSheetView()
                .environmentObject(libraryStore)
        }
    }

    private var headerRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your Library")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("\(libraryStore.playlists.count) Playlists · \(libraryStore.likedTracks.count) Liked · \(libraryStore.downloadedTracks.count) Offline")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
            }
            Spacer()

            Button {
                showBackupExportSheet = true
            } label: {
                Image(systemName: "externaldrive.badge.icloud")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .liquidGlass(cornerRadius: 19)
            }

            Button {
                withAnimation {
                    showNewPlaylistAlert.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                    Text("New")
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(libraryStore.themePreset.primaryAccent)
                .clipShape(Capsule())
            }
        }
    }

    private var subTabPicker: some View {
        HStack(spacing: 8) {
            ForEach(LibrarySubTab.allCases, id: \.self) { tab in
                let active = (subTab == tab)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        subTab = tab
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(active ? .white : .white.opacity(0.6))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(active ? libraryStore.themePreset.primaryAccent.opacity(0.38) : Color.white.opacity(0.05))
                        )
                }
            }
            Spacer()
        }
    }

    private var playlistsSection: some View {
        VStack(spacing: 12) {
            if showNewPlaylistAlert {
                HStack {
                    TextField("Enter Playlist Title...", text: $newPlaylistTitle)
                        .foregroundColor(.white)
                        .padding(10)
                        .liquidGlass(cornerRadius: 10)
                    Button("Save") {
                        libraryStore.createPlaylist(title: newPlaylistTitle)
                        newPlaylistTitle = ""
                        showNewPlaylistAlert = false
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(libraryStore.themePreset.primaryAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }

            ForEach(libraryStore.playlists) { pl in
                Button {
                    selectedPlaylist = pl
                } label: {
                    HStack(spacing: 14) {
                        LWArtworkView(urlString: pl.thumbnailURL ?? pl.tracks.first?.thumbnailURL, cornerRadius: 12, size: 62)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(pl.title)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                            Text(pl.subtitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.6))
                            Text("\(pl.tracks.count) tracks")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(libraryStore.themePreset.secondaryAccent)
                        }

                        Spacer()

                        Button {
                            if let first = pl.tracks.first {
                                playerManager.play(track: first, in: pl.tracks)
                            }
                        } label: {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 32))
                                .foregroundColor(libraryStore.themePreset.primaryAccent)
                        }
                    }
                    .padding(12)
                    .liquidGlass(cornerRadius: 16)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var likedSongsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if libraryStore.likedTracks.isEmpty {
                emptyPlaceholder(
                    icon: "heart.circle",
                    title: "No Liked Songs Yet",
                    subtitle: "Tap the heart icon on any song or in the player to build your Liked Songs collection."
                )
            } else {
                ForEach(libraryStore.likedTracks) { track in
                    LWTrackRowView(
                        track: track,
                        isPlayingThis: playerManager.currentTrack?.id == track.id,
                        onTap: {
                            playerManager.play(track: track, in: libraryStore.likedTracks)
                        },
                        onAddToPlaylist: {}
                    )
                }
            }
        }
    }

    private var offlineDownloadsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if libraryStore.downloadedTracks.isEmpty {
                emptyPlaceholder(
                    icon: "arrow.down.circle",
                    title: "No Offline Tracks",
                    subtitle: "Open any track's menu (•••) and tap 'Download Offline' to cache m4a audio locally on your iPhone."
                )
            } else {
                ForEach(libraryStore.downloadedTracks) { track in
                    LWTrackRowView(
                        track: track,
                        isPlayingThis: playerManager.currentTrack?.id == track.id,
                        onTap: {
                            playerManager.play(track: track, in: libraryStore.downloadedTracks)
                        },
                        onAddToPlaylist: {}
                    )
                }
            }
        }
    }

    private func emptyPlaceholder(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(.white.opacity(0.35))
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .liquidGlass(cornerRadius: 18)
    }
}

// MARK: - Playlist Detail Sheet
struct PlaylistDetailSheetView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @Environment(\.dismiss) var dismiss
    let playlist: LWPlaylist

    var body: some View {
        NavigationView {
            ZStack {
                Color.lwBackground.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 16) {
                        LWArtworkView(urlString: playlist.thumbnailURL ?? playlist.tracks.first?.thumbnailURL, cornerRadius: 20, size: 170)
                            .padding(.top, 12)

                        Text(playlist.title)
                            .font(.system(size: 22, weight: .heavy))
                            .foregroundColor(.white)

                        Text(playlist.subtitle)
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.6))

                        HStack(spacing: 14) {
                            Button {
                                if let first = playlist.tracks.first {
                                    playerManager.play(track: first, in: playlist.tracks)
                                    dismiss()
                                }
                            } label: {
                                Label("Play All", systemImage: "play.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 11)
                                    .background(libraryStore.themePreset.primaryAccent)
                                    .clipShape(Capsule())
                            }

                            Button {
                                if let first = playlist.tracks.randomElement() {
                                    playerManager.isShuffleEnabled = true
                                    playerManager.play(track: first, in: playlist.tracks)
                                    dismiss()
                                }
                            } label: {
                                Label("Harmonic Shuffle", systemImage: "shuffle")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 11)
                                    .liquidGlass(cornerRadius: 22)
                            }
                        }

                        VStack(spacing: 8) {
                            ForEach(playlist.tracks) { track in
                                LWTrackRowView(
                                    track: track,
                                    isPlayingThis: playerManager.currentTrack?.id == track.id,
                                    onTap: {
                                        playerManager.play(track: track, in: playlist.tracks)
                                    },
                                    onAddToPlaylist: {}
                                )
                            }
                        }
                        .padding(.top, 8)
                    }
                    .padding()
                }
            }
            .navigationTitle("Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - LastWave Backup Export Sheet
struct BackupExportSheetView: View {
    @EnvironmentObject var libraryStore: LWLibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var copied: Bool = false

    var body: some View {
        NavigationView {
            ZStack {
                Color.lwBackground.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 14) {
                    Text("LastWave Library Backup JSON")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)

                    Text("Compatible with LastWave backup/restore format for playlists & liked tracks.")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.65))

                    let json = libraryStore.exportBackupJSON()
                    ScrollView {
                        Text(json)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.green)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 240)
                    .liquidGlass(cornerRadius: 12)

                    Button {
                        UIPasteboard.general.string = json
                        copied = true
                    } label: {
                        HStack {
                            Spacer()
                            Image(systemName: copied ? "checkmark.circle.fill" : "doc.on.doc")
                            Text(copied ? "Copied to Clipboard!" : "Copy Backup JSON")
                                .font(.system(size: 14, weight: .bold))
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .padding(.vertical, 12)
                        .background(libraryStore.themePreset.primaryAccent)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Backup & Restore")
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
