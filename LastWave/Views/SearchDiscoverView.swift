import SwiftUI

// MARK: - Search & Discover Screen (Ported from com.lastwave.app.ui.search.SearchScreenKt & ui.discover.DiscoverScreenKt)

struct SearchDiscoverView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore

    @State private var query: String = ""
    @State private var suggestions: [String] = []
    @State private var searchResults: [LWTrack] = []
    @State private var isSearching: Bool = false
    @State private var selectedTrackForPlaylist: LWTrack?

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                searchHeaderBar

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        if !suggestions.isEmpty && isSearching == false {
                            suggestionsBlock
                        }

                        if isSearching {
                            HStack {
                                Spacer()
                                VStack(spacing: 10) {
                                    ProgressView()
                                        .tint(libraryStore.themePreset.secondaryAccent)
                                    Text("Searching InnerTube WEB_REMIX...")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.white.opacity(0.6))
                                }
                                .padding(.vertical, 36)
                                Spacer()
                            }
                        } else if !searchResults.isEmpty {
                            resultsListBlock
                        } else {
                            discoverCategoriesBlock
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .background(Color.clear)
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .sheet(item: $selectedTrackForPlaylist) { track in
            AddToPlaylistSheet(track: track)
                .environmentObject(libraryStore)
        }
    }

    private var searchHeaderBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.white.opacity(0.6))
                TextField("Search songs, artists, albums on YT Music...", text: $query)
                    .foregroundColor(.white)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .submitLabel(.search)
                    .onSubmit {
                        performSearch(for: query)
                    }
                    .onChange(of: query) { newValue in
                        Task {
                            let s = await InnerTubeService.shared.fetchSearchSuggestions(query: newValue)
                            self.suggestions = s
                        }
                    }

                if !query.isEmpty {
                    Button {
                        query = ""
                        suggestions = []
                        searchResults = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.white.opacity(0.5))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .liquidGlass(cornerRadius: 16)

            if !query.isEmpty {
                Button("Search") {
                    performSearch(for: query)
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(libraryStore.themePreset.primaryAccent)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private var suggestionsBlock: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        query = suggestion
                        performSearch(for: suggestion)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "sparkle.magnifyingglass")
                                .font(.system(size: 11))
                            Text(suggestion)
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.white.opacity(0.85))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .liquidGlass(cornerRadius: 14)
                    }
                }
            }
        }
    }

    private var resultsListBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("YouTube Music Results (\(searchResults.count))")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button {
                    if let first = searchResults.first {
                        playerManager.play(track: first, in: searchResults)
                    }
                } label: {
                    Text("Play Queue")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(libraryStore.themePreset.secondaryAccent)
                }
            }

            ForEach(searchResults) { track in
                LWTrackRowView(
                    track: track,
                    isPlayingThis: playerManager.currentTrack?.id == track.id,
                    onTap: {
                        playerManager.play(track: track, in: searchResults)
                    },
                    onAddToPlaylist: {
                        selectedTrackForPlaylist = track
                    }
                )
            }
        }
    }

    private var discoverCategoriesBlock: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Explore Vibes & Charts")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(libraryStore.moodGenres) { mood in
                    Button {
                        query = mood.query
                        performSearch(for: mood.query)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Image(systemName: mood.icon)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(Color(hex: mood.colorHex))
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white.opacity(0.4))
                            }
                            Text(mood.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(2)
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16, tint: Color(hex: mood.colorHex).opacity(0.18))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func performSearch(for text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        suggestions = []
        Task {
            let results = await InnerTubeService.shared.searchTracks(query: trimmed)
            self.searchResults = results
            self.isSearching = false
        }
    }
}
