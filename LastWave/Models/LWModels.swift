import SwiftUI

// MARK: - Core Track & Media Models (Ported from com.lastwave.app.data.model & data.music)

struct LWTrack: Identifiable, Codable, Equatable, Hashable {
    var id: String // YouTube videoId
    var title: String
    var artist: String
    var artistId: String?
    var album: String?
    var albumId: String?
    var durationSeconds: Double
    var thumbnailURL: String
    var isExplicit: Bool = false
    var isLiked: Bool = false
    var isDownloaded: Bool = false
    var localFilePath: String?
    var bpm: Double?
    var camelotKey: CamelotKey?
    var playCount: Int = 0
    var lastPlayedAt: Date?

    var formattedDuration: String {
        let total = Int(max(0, durationSeconds))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }

    var highResThumbnailURL: URL? {
        if thumbnailURL.contains("i.ytimg.com") {
            let upgraded = thumbnailURL
                .replacingOccurrences(of: "hqdefault.jpg", with: "maxresdefault.jpg")
                .replacingOccurrences(of: "mqdefault.jpg", with: "hqdefault.jpg")
            return URL(string: upgraded)
        }
        if thumbnailURL.contains("=w") {
            let base = thumbnailURL.components(separatedBy: "=w").first ?? thumbnailURL
            return URL(string: "\(base)=w800-h800-l90-rj")
        }
        return URL(string: thumbnailURL)
    }
}

struct LWAlbum: Identifiable, Codable, Hashable {
    var id: String
    var browseId: String
    var title: String
    var artist: String
    var year: String?
    var thumbnailURL: String
    var tracks: [LWTrack] = []
}

struct LWArtist: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var subscribers: String?
    var thumbnailURL: String
    var description: String?
    var topTracks: [LWTrack] = []
    var albums: [LWAlbum] = []
}

struct LWPlaylist: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var subtitle: String
    var thumbnailURL: String?
    var tracks: [LWTrack]
    var isSystem: Bool = false
    var createdAt: Date = Date()
}

struct LWFeedSection: Identifiable, Codable {
    var id: String
    var title: String
    var subtitle: String?
    var tracks: [LWTrack]
}

struct LWMoodGenre: Identifiable, Hashable {
    var id: String
    var title: String
    var colorHex: UInt
    var query: String
    var icon: String
}

// MARK: - Lyrics Models (Ported from com.lastwave.app.data.lyrics)

enum LyricsSyncType: String, Codable {
    case checking = "Checking..."
    case wordSync = "LastWave (Word-Sync)"
    case lineSync = "LastWave (Line-Sync)"
    case plain = "LastWave (Plain)"
    case noLyrics = "No Lyrics"
}

enum VocalRole: String, Codable {
    case leadLeft
    case duetRight
    case unisonCenter
    case backgroundSubline
}

struct LyricSyllable: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var text: String
    var startTimeMs: Double
    var durationMs: Double
}

struct LyricLine: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var startTimeMs: Double
    var endTimeMs: Double
    var text: String
    var translation: String?
    var syllables: [LyricSyllable] = []
    var vocalRole: VocalRole = .leadLeft
}

struct LyricsResult: Codable, Equatable {
    var trackId: String
    var syncType: LyricsSyncType
    var sourceName: String
    var lines: [LyricLine]
    var plainText: String?
}

// MARK: - AutoMix & Camelot Harmonic Mixing (Ported from com.lastwave.app.playback.automix)

enum CamelotKey: String, CaseIterable, Codable, Hashable {
    case k1A = "1A", k1B = "1B"
    case k2A = "2A", k2B = "2B"
    case k3A = "3A", k3B = "3B"
    case k4A = "4A", k4B = "4B"
    case k5A = "5A", k5B = "5B"
    case k6A = "6A", k6B = "6B"
    case k7A = "7A", k7B = "7B"
    case k8A = "8A", k8B = "8B"
    case k9A = "9A", k9B = "9B"
    case k10A = "10A", k10B = "10B"
    case k11A = "11A", k11B = "11B"
    case k12A = "12A", k12B = "12B"

    var number: Int {
        Int(rawValue.dropLast()) ?? 1
    }

    var letter: Character {
        rawValue.last ?? "A"
    }

    var musicalName: String {
        switch self {
        case .k1A: return "A♭ Minor"
        case .k1B: return "B Major"
        case .k2A: return "E♭ Minor"
        case .k2B: return "F♯ Major"
        case .k3A: return "B♭ Minor"
        case .k3B: return "D♭ Major"
        case .k4A: return "F Minor"
        case .k4B: return "A♭ Major"
        case .k5A: return "C Minor"
        case .k5B: return "E♭ Major"
        case .k6A: return "G Minor"
        case .k6B: return "B♭ Major"
        case .k7A: return "D Minor"
        case .k7B: return "F Major"
        case .k8A: return "A Minor"
        case .k8B: return "C Major"
        case .k9A: return "E Minor"
        case .k9B: return "G Major"
        case .k10A: return "B Minor"
        case .k10B: return "D Major"
        case .k11A: return "F♯ Minor"
        case .k11B: return "A Major"
        case .k12A: return "D♭ Minor"
        case .k12B: return "E Major"
        }
    }

    func compatibility(with other: CamelotKey) -> HarmonicCompatibilityTier {
        if self == other { return .exact }
        let diff = abs(self.number - other.number)
        let wheelDiff = min(diff, 12 - diff)
        if wheelDiff == 0 && self.letter != other.letter {
            return .relativeMajorMinor
        }
        if wheelDiff == 1 && self.letter == other.letter {
            return .adjacentFifth
        }
        if wheelDiff <= 2 {
            return .energyBoost
        }
        return .crossfadeOnly
    }

    static func deterministicFor(trackId: String) -> CamelotKey {
        let all = CamelotKey.allCases
        let hash = trackId.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return all[abs(hash) % all.count]
    }
}

enum HarmonicCompatibilityTier: String, Codable {
    case exact = "Perfect Key Match"
    case relativeMajorMinor = "Relative Harmonic Match"
    case adjacentFifth = "Camelot Fifth Step"
    case energyBoost = "Energy Shift (+2)"
    case crossfadeOnly = "Perceptual Crossfade"
}

enum TransitionStyle: String, CaseIterable, Codable {
    case harmonicBeatmix = "Harmonic Beatmix"
    case perceptualFade = "Perceptual Fade"
    case spectralSweep = "Spectral Sweep"
}

// MARK: - AutoEQ Models (Ported from assets/autoeq_targets.json & com.lastwave.app.data.autoeq)

struct AutoEQProfile: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var category: String
    var preampDb: Float
    var bandGains: [Float] // 10-band standard ISO frequencies: 31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k
}

// MARK: - Listening Stats & Scrobble Models (Ported from com.lastwave.app.ui.stats & data.scrobbler)

struct ListeningDayStat: Identifiable, Codable {
    var id: String // yyyy-MM-dd
    var date: Date
    var minutesListened: Double
    var tracksPlayed: Int
}

struct JamMessage: Identifiable, Codable {
    var id: UUID = UUID()
    var sender: String
    var text: String
    var timestamp: Date = Date()
    var actionTrack: LWTrack?
}
