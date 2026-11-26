import Foundation
import SwiftUI

// MARK: - Persistent Library, Playlists, Downloads, and Listening Stats Store
// Ported from com.lastwave.app.data.repository, data.playlist, data.download, and ui.stats

@MainActor
final class LWLibraryStore: ObservableObject {
    static let shared = LWLibraryStore()

    @Published var themePreset: LWThemePreset = .signatureWave {
        didSet { UserDefaults.standard.set(themePreset.rawValue, forKey: "lw_theme") }
    }

    @Published var likedTracks: [LWTrack] = []
    @Published var downloadedTracks: [LWTrack] = []
    @Published var recentTracks: [LWTrack] = []
    @Published var playlists: [LWPlaylist] = []
    @Published var feedSections: [LWFeedSection] = []
    @Published var moodGenres: [LWMoodGenre] = []
    @Published var listeningHistory: [ListeningDayStat] = []
    @Published var activeDownloadIds: Set<String> = []

    private let likedKey = "lw_liked_tracks_v1"
    private let playlistsKey = "lw_playlists_v1"
    private let recentKey = "lw_recent_tracks_v1"
    private let downloadsKey = "lw_downloaded_tracks_v1"
    private let statsKey = "lw_listening_stats_v1"

    private init() {
        if let savedTheme = UserDefaults.standard.string(forKey: "lw_theme"),
           let preset = LWThemePreset(rawValue: savedTheme) {
            self.themePreset = preset
        }
        loadPersistedState()
        seedCuratedCatalogIfNeeded()
    }

    // MARK: - Curated Catalog & Moods (Ported from LastWave Feed & Genres)
    private func seedCuratedCatalogIfNeeded() {
        let quickPicks: [LWTrack] = [
            LWTrack(id: "4NRXx6U8ABQ", title: "Blinding Lights", artist: "The Weeknd", album: "After Hours", durationSeconds: 200, thumbnailURL: "https://i.ytimg.com/vi/4NRXx6U8ABQ/hqdefault.jpg", bpm: 171, camelotKey: .k4A),
            LWTrack(id: "kTJczUoc26U", title: "STAY", artist: "The Kid LAROI & Justin Bieber", album: "F*CK LOVE 3", durationSeconds: 141, thumbnailURL: "https://i.ytimg.com/vi/kTJczUoc26U/hqdefault.jpg", bpm: 170, camelotKey: .k5A),
            LWTrack(id: "H5v3kku4y6Q", title: "As It Was", artist: "Harry Styles", album: "Harry's House", durationSeconds: 167, thumbnailURL: "https://i.ytimg.com/vi/H5v3kku4y6Q/hqdefault.jpg", bpm: 174, camelotKey: .k11B),
            LWTrack(id: "mRD0-GxqHVo", title: "Heat Waves", artist: "Glass Animals", album: "Dreamland", durationSeconds: 238, thumbnailURL: "https://i.ytimg.com/vi/mRD0-GxqHVo/hqdefault.jpg", bpm: 81, camelotKey: .k1B),
            LWTrack(id: "34Na4j8AVgA", title: "Starboy", artist: "The Weeknd ft. Daft Punk", album: "Starboy", durationSeconds: 230, thumbnailURL: "https://i.ytimg.com/vi/34Na4j8AVgA/hqdefault.jpg", bpm: 186, camelotKey: .k7A),
            LWTrack(id: "TUVcZfQe-Kw", title: "Levitating", artist: "Dua Lipa", album: "Future Nostalgia", durationSeconds: 203, thumbnailURL: "https://i.ytimg.com/vi/TUVcZfQe-Kw/hqdefault.jpg", bpm: 103, camelotKey: .k10A)
        ]

        let nightDrive: [LWTrack] = [
            LWTrack(id: "-5FKNViujeM", title: "Nightcall", artist: "Kavinsky", album: "OutRun", durationSeconds: 258, thumbnailURL: "https://i.ytimg.com/vi/-5FKNViujeM/hqdefault.jpg", bpm: 91, camelotKey: .k8A),
            LWTrack(id: "y6120QOlsfU", title: "Sandstorm", artist: "Darude", album: "Before the Storm", durationSeconds: 225, thumbnailURL: "https://i.ytimg.com/vi/y6120QOlsfU/hqdefault.jpg", bpm: 136, camelotKey: .k9A),
            LWTrack(id: "FGBhQbmPwH8", title: "One More Time", artist: "Daft Punk", album: "Discovery", durationSeconds: 320, thumbnailURL: "https://i.ytimg.com/vi/FGBhQbmPwH8/hqdefault.jpg", bpm: 123, camelotKey: .k10B),
            LWTrack(id: "5NV6Rdv1a3I", title: "Get Lucky", artist: "Daft Punk ft. Pharrell Williams", album: "Random Access Memories", durationSeconds: 248, thumbnailURL: "https://i.ytimg.com/vi/5NV6Rdv1a3I/hqdefault.jpg", bpm: 116, camelotKey: .k11A)
        ]

        let losslessShowcase: [LWTrack] = [
            LWTrack(id: "fJ9rUzIMcZQ", title: "Bohemian Rhapsody", artist: "Queen", album: "A Night at the Opera", durationSeconds: 354, thumbnailURL: "https://i.ytimg.com/vi/fJ9rUzIMcZQ/hqdefault.jpg", bpm: 72, camelotKey: .k6B),
            LWTrack(id: "hTWKbfoikeg", title: "Smells Like Teen Spirit", artist: "Nirvana", album: "Nevermind", durationSeconds: 301, thumbnailURL: "https://i.ytimg.com/vi/hTWKbfoikeg/hqdefault.jpg", bpm: 117, camelotKey: .k4A),
            LWTrack(id: "Zi_XLOBDo_Y", title: "Billie Jean", artist: "Michael Jackson", album: "Thriller", durationSeconds: 294, thumbnailURL: "https://i.ytimg.com/vi/Zi_XLOBDo_Y/hqdefault.jpg", bpm: 117, camelotKey: .k11A)
        ]

        self.feedSections = [
            LWFeedSection(id: "quick_picks", title: "Quick Picks", subtitle: "LastWave InnerTube Radio", tracks: quickPicks),
            LWFeedSection(id: "harmonic_mix", title: "AutoMix Harmonic Flow", subtitle: "Camelot Key-Matched Transitions", tracks: nightDrive),
            LWFeedSection(id: "audiophile_autoeq", title: "AutoEQ Reference Classics", subtitle: "Tuned for 10-Band Parametric Engine", tracks: losslessShowcase)
        ]

        self.moodGenres = [
            LWMoodGenre(id: "synthwave", title: "Synthwave & Cyberpunk", colorHex: 0x7C4DFF, query: "Synthwave Retrowave Mix", icon: "sparkles"),
            LWMoodGenre(id: "chill_lofi", title: "Late Night Lo-Fi", colorHex: 0x00B8D4, query: "Lofi Hip Hop Beats", icon: "moon.stars.fill"),
            LWMoodGenre(id: "workout", title: "High Energy Phonk", colorHex: 0xFF3366, query: "Drift Phonk Bass Boosted", icon: "bolt.fill"),
            LWMoodGenre(id: "pop_hits", title: "Global Chart Toppers", colorHex: 0xFF9100, query: "Top Pop Hits 2026", icon: "flame.fill"),
            LWMoodGenre(id: "hiphop", title: "Hip-Hop & R&B", colorHex: 0x00E676, query: "Hip Hop R&B Essentials", icon: "headphones"),
            LWMoodGenre(id: "indie", title: "Indie & Alternative", colorHex: 0xAA00FF, query: "Indie Alternative Classics", icon: "guitars.fill"),
            LWMoodGenre(id: "electronic", title: "Club & Festival EDM", colorHex: 0x2979FF, query: "Melodic Techno House Mix", icon: "waveform.path.ecg"),
            LWMoodGenre(id: "focus", title: "Deep Focus Ambient", colorHex: 0x1DE9B6, query: "Ambient Study Focus Music", icon: "brain.head.profile")
        ]

        if playlists.isEmpty {
            playlists = [
                LWPlaylist(
                    id: "lw_harmonic_set",
                    title: "LastWave Signature Mix",
                    subtitle: "Camelot 4A → 11B Harmonic Set",
                    thumbnailURL: quickPicks.first?.thumbnailURL,
                    tracks: quickPicks,
                    isSystem: true
                ),
                LWPlaylist(
                    id: "lw_night_drive",
                    title: "Midnight OutRun Session",
                    subtitle: "AutoEQ Sub-Bass Ready",
                    thumbnailURL: nightDrive.first?.thumbnailURL,
                    tracks: nightDrive,
                    isSystem: false
                )
            ]
            savePlaylists()
        }

        if listeningHistory.isEmpty {
            let cal = Calendar.current
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd"
            var stats: [ListeningDayStat] = []
            for offset in (0..<14).reversed() {
                if let date = cal.date(byAdding: .day, value: -offset, to: Date()) {
                    let key = fmt.string(from: date)
                    let mins = Double([24, 42, 18, 65, 51, 38, 90, 47, 62, 33, 75, 54, 82, 48][offset % 14])
                    stats.append(
                        ListeningDayStat(
                            id: key,
                            date: date,
                            minutesListened: mins,
                            tracksPlayed: Int(mins / 3.2)
                        )
                    )
                }
            }
            self.listeningHistory = stats
            saveStats()
        }
    }

    // MARK: - Likes & Playlists
    func isLiked(_ track: LWTrack) -> Bool {
        likedTracks.contains(where: { $0.id == track.id })
    }

    func toggleLike(_ track: LWTrack) {
        if let idx = likedTracks.firstIndex(where: { $0.id == track.id }) {
            likedTracks.remove(at: idx)
        } else {
            var copy = track
            copy.isLiked = true
            likedTracks.insert(copy, at: 0)
        }
        saveLiked()
    }

    func createPlaylist(title: String, subtitle: String = "Custom LastWave Playlist") {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let pl = LWPlaylist(
            id: UUID().uuidString,
            title: trimmed,
            subtitle: subtitle,
            thumbnailURL: nil,
            tracks: []
        )
        playlists.insert(pl, at: 0)
        savePlaylists()
    }

    func addTrack(_ track: LWTrack, toPlaylistId playlistId: String) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        if !playlists[idx].tracks.contains(where: { $0.id == track.id }) {
            playlists[idx].tracks.append(track)
            if playlists[idx].thumbnailURL == nil {
                playlists[idx].thumbnailURL = track.thumbnailURL
            }
            savePlaylists()
        }
    }

    func deletePlaylist(id: String) {
        playlists.removeAll { $0.id == id }
        savePlaylists()
    }

    // MARK: - Export / Import LastWave Backup JSON (Ported from com.lastwave.app.data.backup)
    func exportBackupJSON() -> String {
        struct BackupPayload: Codable {
            let app: String
            let version: String
            let likedTracks: [LWTrack]
            let playlists: [LWPlaylist]
        }
        let payload = BackupPayload(
            app: "LastWave-iOS",
            version: "5.3.0",
            likedTracks: likedTracks,
            playlists: playlists
        )
        if let data = try? JSONEncoder().encode(payload),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return "{}"
    }

    // MARK: - Offline Track Downloads
    func downloadsDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("LastWaveDownloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func localFileURL(for trackId: String) -> URL? {
        let file = downloadsDirectory().appendingPathComponent("\(trackId).m4a")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    func isDownloaded(_ trackId: String) -> Bool {
        downloadedTracks.contains(where: { $0.id == trackId })
    }

    func downloadTrack(_ track: LWTrack) async {
        guard !activeDownloadIds.contains(track.id) else { return }
        activeDownloadIds.insert(track.id)
        defer { activeDownloadIds.remove(track.id) }

        var stream = await InnerTubeService.shared.resolveStreamURL(videoId: track.id)
        if stream == nil {
            stream = await InnerTubeService.shared.resolveITunesFallback(
                videoId: track.id,
                titleHint: "\(track.title) \(track.artist)"
            )
        }
        guard let resolved = stream else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: resolved.url)
            let dest = downloadsDirectory().appendingPathComponent("\(track.id).m4a")
            try data.write(to: dest, options: .atomic)
            var saved = track
            saved.isDownloaded = true
            saved.localFilePath = dest.lastPathComponent
            if !downloadedTracks.contains(where: { $0.id == track.id }) {
                downloadedTracks.insert(saved, at: 0)
                saveDownloads()
            }
        } catch {}
    }

    func removeDownload(_ trackId: String) {
        let dest = downloadsDirectory().appendingPathComponent("\(trackId).m4a")
        try? FileManager.default.removeItem(at: dest)
        downloadedTracks.removeAll { $0.id == trackId }
        saveDownloads()
    }

    // MARK: - Play History & Stats Recording
    func recordPlay(track: LWTrack) {
        var updated = track
        updated.lastPlayedAt = Date()
        if let idx = recentTracks.firstIndex(where: { $0.id == track.id }) {
            updated.playCount = recentTracks[idx].playCount + 1
            recentTracks.remove(at: idx)
        } else {
            updated.playCount = 1
        }
        recentTracks.insert(updated, at: 0)
        if recentTracks.count > 50 {
            recentTracks = Array(recentTracks.prefix(50))
        }
        saveRecent()

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let todayKey = fmt.string(from: Date())
        if let idx = listeningHistory.firstIndex(where: { $0.id == todayKey }) {
            listeningHistory[idx].tracksPlayed += 1
            listeningHistory[idx].minutesListened += max(1.0, track.durationSeconds / 60.0)
        } else {
            listeningHistory.append(
                ListeningDayStat(
                    id: todayKey,
                    date: Date(),
                    minutesListened: max(1.0, track.durationSeconds / 60.0),
                    tracksPlayed: 1
                )
            )
        }
        saveStats()
    }

    // MARK: - Persistence Helpers
    private func loadPersistedState() {
        let dec = JSONDecoder()
        if let d = UserDefaults.standard.data(forKey: likedKey),
           let arr = try? dec.decode([LWTrack].self, from: d) {
            likedTracks = arr
        }
        if let d = UserDefaults.standard.data(forKey: playlistsKey),
           let arr = try? dec.decode([LWPlaylist].self, from: d) {
            playlists = arr
        }
        if let d = UserDefaults.standard.data(forKey: recentKey),
           let arr = try? dec.decode([LWTrack].self, from: d) {
            recentTracks = arr
        }
        if let d = UserDefaults.standard.data(forKey: downloadsKey),
           let arr = try? dec.decode([LWTrack].self, from: d) {
            downloadedTracks = arr
        }
        if let d = UserDefaults.standard.data(forKey: statsKey),
           let arr = try? dec.decode([ListeningDayStat].self, from: d) {
            listeningHistory = arr
        }
    }

    private func saveLiked() {
        if let d = try? JSONEncoder().encode(likedTracks) {
            UserDefaults.standard.set(d, forKey: likedKey)
        }
    }

    private func savePlaylists() {
        if let d = try? JSONEncoder().encode(playlists) {
            UserDefaults.standard.set(d, forKey: playlistsKey)
        }
    }

    private func saveRecent() {
        if let d = try? JSONEncoder().encode(recentTracks) {
            UserDefaults.standard.set(d, forKey: recentKey)
        }
    }

    private func saveDownloads() {
        if let d = try? JSONEncoder().encode(downloadedTracks) {
            UserDefaults.standard.set(d, forKey: downloadsKey)
        }
    }

    private func saveStats() {
        if let d = try? JSONEncoder().encode(listeningHistory) {
            UserDefaults.standard.set(d, forKey: statsKey)
        }
    }
}
