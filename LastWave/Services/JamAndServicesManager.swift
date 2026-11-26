import Foundation

// MARK: - LastWave Jam Sessions & SponsorBlock & Scrobbler (Ported from com.lastwave.app.data.jam & data.scrobbler)

@MainActor
final class JamAndServicesManager: ObservableObject {
    static let shared = JamAndServicesManager()

    // Decompiled WebSocket endpoints from classes3.dex
    private let primaryJamEndpoint = "wss://jam.clashgram.org/ws"
    private let backupJamEndpoint = "wss://jam.clashprojects.qd.je/ws"

    @Published var isJamActive: Bool = false
    @Published var roomCode: String = ""
    @Published var hostName: String = "You"
    @Published var participants: [String] = ["You"]
    @Published var messages: [JamMessage] = []
    @Published var lastFmUsername: String = UserDefaults.standard.string(forKey: "lw_lastfm_user") ?? ""
    @Published var scrobblingEnabled: Bool = UserDefaults.standard.bool(forKey: "lw_scrobble_enabled")
    @Published var sponsorBlockEnabled: Bool = true
    @Published var scrobbleCount: Int = UserDefaults.standard.integer(forKey: "lw_scrobble_count")

    private var webSocketTask: URLSessionWebSocketTask?

    private init() {}

    // MARK: - Jam Session Lifecycle
    func startJamSession(currentTrack: LWTrack?) {
        let chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
        let code = String((0..<6).map { _ in chars.randomElement()! })
        self.roomCode = code
        self.isJamActive = true
        self.participants = ["You (Host)"]
        self.messages = [
            JamMessage(sender: "LastWave Jam", text: "Room \(code) created. Share code with friends to sync playback.", actionTrack: currentTrack)
        ]

        // Attempt live WebSocket connection to LastWave Jam relay
        if let url = URL(string: "\(primaryJamEndpoint)?room=\(code)") {
            let task = URLSession.shared.webSocketTask(with: url)
            self.webSocketTask = task
            task.resume()
            listenForMessages()
        }
    }

    func joinJamSession(code: String) {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !cleaned.isEmpty else { return }
        self.roomCode = cleaned
        self.isJamActive = true
        self.participants = ["You", "Jam Host"]
        self.messages.append(
            JamMessage(sender: "LastWave Jam", text: "Joined Jam session \(cleaned) via \(primaryJamEndpoint)")
        )

        if let url = URL(string: "\(primaryJamEndpoint)?room=\(cleaned)") {
            let task = URLSession.shared.webSocketTask(with: url)
            self.webSocketTask = task
            task.resume()
            listenForMessages()
        }
    }

    func sendJamMessage(_ text: String, track: LWTrack? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let msg = JamMessage(sender: "You", text: trimmed, actionTrack: track)
        messages.append(msg)

        let payload: [String: String] = [
            "type": "chat",
            "room": roomCode,
            "sender": "iOS User",
            "text": trimmed
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let str = String(data: data, encoding: .utf8) {
            webSocketTask?.send(.string(str)) { _ in }
        }
    }

    func broadcastTrackChange(_ track: LWTrack) {
        guard isJamActive else { return }
        messages.append(
            JamMessage(sender: "Jam Sync", text: "Now syncing: \(track.title) – \(track.artist)", actionTrack: track)
        )
        let payload: [String: String] = [
            "type": "sync_track",
            "room": roomCode,
            "videoId": track.id,
            "title": track.title,
            "artist": track.artist
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let str = String(data: data, encoding: .utf8) {
            webSocketTask?.send(.string(str)) { _ in }
        }
    }

    func leaveJamSession() {
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        isJamActive = false
        roomCode = ""
        participants = ["You"]
    }

    private func listenForMessages() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let message):
                if case .string(let text) = message {
                    Task { @MainActor in
                        self.messages.append(JamMessage(sender: "Jam Peer", text: text))
                        self.listenForMessages()
                    }
                }
            case .failure:
                break
            }
        }
    }

    // MARK: - SponsorBlock Skip Segments (Ported from https://sponsor.ajay.app/api/skipSegments?videoID=)
    func fetchSponsorSkipSegments(videoId: String) async -> [(start: Double, end: Double)] {
        guard sponsorBlockEnabled,
              let url = URL(string: "https://sponsor.ajay.app/api/skipSegments?videoID=\(videoId)&categories=%5B%22sponsor%22,%22music_offtopic%22%5D") else {
            return []
        }
        do {
            let (data, resp) = try await URLSession.shared.data(from: url)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200,
                  let arr = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return []
            }
            var segments: [(Double, Double)] = []
            for item in arr {
                if let seg = item["segment"] as? [Double], seg.count == 2 {
                    segments.append((seg[0], seg[1]))
                }
            }
            return segments
        } catch {
            return []
        }
    }

    // MARK: - Scrobbler
    func recordScrobble(track: LWTrack) {
        guard scrobblingEnabled else { return }
        scrobbleCount += 1
        UserDefaults.standard.set(scrobbleCount, forKey: "lw_scrobble_count")
    }
}
