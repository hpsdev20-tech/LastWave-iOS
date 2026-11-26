import SwiftUI

@main
struct LastWaveApp: App {
    @StateObject private var playerManager = LWPlayerManager.shared
    @StateObject private var libraryStore = LWLibraryStore.shared
    @StateObject private var jamManager = JamAndServicesManager.shared

    var body: some Scene {
        WindowGroup {
            MainShellView()
                .environmentObject(playerManager)
                .environmentObject(libraryStore)
                .environmentObject(jamManager)
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - MainTab Enum (Ported from com.lastwave.app.ui.shell.MainTab)
enum LWMainTab: String, CaseIterable, Identifiable {
    case feed = "Feed"
    case discover = "Search"
    case playlists = "Playlists"
    case stats = "Stats & EQ"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .feed: return "waveform.circle.fill"
        case .discover: return "magnifyingglass"
        case .playlists: return "music.note.list"
        case .stats: return "slider.horizontal.3"
        }
    }
}

// MARK: - MainShellView (Ported from com.lastwave.app.ui.shell.MainShellKt & LiquidNavigationBarKt)
struct MainShellView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @EnvironmentObject var jamManager: JamAndServicesManager

    @State private var selectedTab: LWMainTab = .feed
    @State private var showJamSheet: Bool = false
    @State private var showAutoEQSheet: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            LWAmbientBackground(
                accent: libraryStore.themePreset.primaryAccent,
                secondary: libraryStore.themePreset.secondaryAccent
            )

            // Active Tab Content
            Group {
                switch selectedTab {
                case .feed:
                    FeedScreenView(
                        onOpenSearch: { selectedTab = .discover },
                        onOpenJam: { showJamSheet = true },
                        onOpenAutoEQ: { showAutoEQSheet = true }
                    )
                case .discover:
                    SearchDiscoverView()
                case .playlists:
                    LibraryPlaylistsView()
                case .stats:
                    StatsAndSettingsView(
                        onOpenAutoEQ: { showAutoEQSheet = true },
                        onOpenJam: { showJamSheet = true }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, playerManager.currentTrack != nil ? 138 : 76)

            // Floating MiniPlayer + Liquid Navigation Bar Dock
            VStack(spacing: 10) {
                if let current = playerManager.currentTrack {
                    MiniPlayerBarView(track: current)
                        .padding(.horizontal, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                LiquidNavigationBarView(
                    selectedTab: $selectedTab,
                    accent: libraryStore.themePreset.primaryAccent
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }
        }
        .fullScreenCover(isPresented: $playerManager.isFullPlayerPresented) {
            FullPlayerSheetView()
                .environmentObject(playerManager)
                .environmentObject(libraryStore)
                .environmentObject(jamManager)
        }
        .sheet(isPresented: $showJamSheet) {
            LastWaveJamSheetView()
                .environmentObject(playerManager)
                .environmentObject(jamManager)
                .environmentObject(libraryStore)
        }
        .sheet(isPresented: $showAutoEQSheet) {
            AutoEQScreenView()
                .environmentObject(playerManager)
                .environmentObject(libraryStore)
        }
    }
}

// MARK: - Floating MiniPlayer Bar
struct MiniPlayerBarView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    let track: LWTrack

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                LWArtworkView(urlString: track.thumbnailURL, cornerRadius: 10, size: 46)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        if let key = track.camelotKey {
                            Text(key.rawValue)
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(libraryStore.themePreset.primaryAccent.opacity(0.3))
                                .foregroundColor(libraryStore.themePreset.secondaryAccent)
                                .clipShape(Capsule())
                        }
                    }

                    Text(track.artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    libraryStore.toggleLike(track)
                } label: {
                    Image(systemName: libraryStore.isLiked(track) ? "heart.fill" : "heart")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(libraryStore.isLiked(track) ? .pink : .white.opacity(0.75))
                        .frame(width: 34, height: 34)
                }

                Button {
                    playerManager.togglePlayPause()
                } label: {
                    ZStack {
                        Circle()
                            .fill(libraryStore.themePreset.primaryAccent)
                            .frame(width: 36, height: 36)
                        if playerManager.isBuffering {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }

                Button {
                    playerManager.playNext()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 30, height: 34)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            // Progress Line
            GeometryReader { geo in
                let ratio = playerManager.duration > 0 ? min(1, max(0, playerManager.currentTime / playerManager.duration)) : 0
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.1))
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [libraryStore.themePreset.primaryAccent, libraryStore.themePreset.secondaryAccent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * ratio)
                }
            }
            .frame(height: 2.5)
        }
        .liquidGlass(cornerRadius: 18, tint: Color(hex: 0x161426).opacity(0.75))
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
        .onTapGesture {
            playerManager.isFullPlayerPresented = true
        }
    }
}

// MARK: - LiquidNavigationBar (Ported from com.lastwave.app.ui.shell.LiquidNavigationBarKt)
struct LiquidNavigationBarView: View {
    @Binding var selectedTab: LWMainTab
    var accent: Color

    var body: some View {
        HStack(spacing: 6) {
            ForEach(LWMainTab.allCases) { tab in
                let isSelected = (selectedTab == tab)
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16, weight: .semibold))
                        if isSelected {
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: .bold))
                                .lineLimit(1)
                        }
                    }
                    .foregroundColor(isSelected ? .white : .white.opacity(0.55))
                    .padding(.horizontal, isSelected ? 16 : 14)
                    .padding(.vertical, 11)
                    .background(
                        Group {
                            if isSelected {
                                Capsule()
                                    .fill(accent.opacity(0.32))
                                    .overlay(
                                        Capsule()
                                            .stroke(accent.opacity(0.75), lineWidth: 1)
                                    )
                            }
                        }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .liquidGlass(cornerRadius: 30, tint: Color.black.opacity(0.45))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
    }
}
