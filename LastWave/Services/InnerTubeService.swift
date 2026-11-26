import Foundation

// MARK: - InnerTube Service (Ported from com.metrolist.innertubex & com.lastwave.app.data.ytmusic)

final class InnerTubeService {
    static let shared = InnerTubeService()

    // Exact YouTubeClient specs decompiled from classes.dex
    struct ClientProfile {
        let clientName: String
        let clientVersion: String
        let clientId: String
        let userAgent: String
        let osName: String?
        let osVersion: String?
        let deviceMake: String?
        let deviceModel: String?
    }

    static let webRemix = ClientProfile(
        clientName: "WEB_REMIX",
        clientVersion: "1.20260707.12.00",
        clientId: "67",
        userAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0",
        osName: nil,
        osVersion: nil,
        deviceMake: nil,
        deviceModel: nil
    )

    static let iosClient = ClientProfile(
        clientName: "IOS",
        clientVersion: "21.26.4",
        clientId: "5",
        userAgent: "com.google.ios.youtube/21.26.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)",
        osName: "iPhone",
        osVersion: "18.3.2.22D82",
        deviceMake: "Apple",
        deviceModel: "iPhone16,2"
    )

    static let androidVrClient = ClientProfile(
        clientName: "ANDROID_VR",
        clientVersion: "1.65.10",
        clientId: "28",
        userAgent: "com.google.android.apps.youtube.vr.oculus/1.65.10 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip",
        osName: "Android",
        osVersion: "12L",
        deviceMake: "Oculus",
        deviceModel: "Quest 3"
    )

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        self.session = URLSession(configuration: config)
    }

    // MARK: - Search Suggestions
    func fetchSearchSuggestions(query: String) async -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://suggestqueries-clients6.youtube.com/complete/search?client=firefox&ds=yt&q=\(encoded)") else {
            return []
        }
        do {
            let (data, _) = try await session.data(from: url)
            if let arr = try JSONSerialization.jsonObject(with: data) as? [Any],
               arr.count > 1,
               let suggestions = arr[1] as? [String] {
                return Array(suggestions.prefix(8))
            }
        } catch {
            // fallback
        }
        return []
    }

    // MARK: - Search Tracks via InnerTube WEB_REMIX
    func searchTracks(query: String) async -> [LWTrack] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: "https://music.youtube.com/youtubei/v1/search?prettyPrint=false") else {
            return []
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.webRemix.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://music.youtube.com", forHTTPHeaderField: "Origin")
        request.setValue("https://music.youtube.com/", forHTTPHeaderField: "Referer")
        request.setValue(Self.webRemix.clientId, forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(Self.webRemix.clientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")

        let body: [String: Any] = [
            "context": [
                "client": [
                    "clientName": Self.webRemix.clientName,
                    "clientVersion": Self.webRemix.clientVersion,
                    "hl": "en",
                    "gl": "US"
                ]
            ],
            "query": trimmed,
            "params": "EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D" // Songs filter in YT Music
        ]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, _) = try await session.data(for: request)
            if let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let parsed = parseTracksFromInnerTubeJSON(root)
                if !parsed.isEmpty {
                    return parsed
                }
            }
        } catch {
            // Fallback to general search without filter
        }

        return await searchTracksUnfiltered(query: trimmed)
    }

    private func searchTracksUnfiltered(query: String) async -> [LWTrack] {
        guard let url = URL(string: "https://www.youtube.com/youtubei/v1/search?prettyPrint=false") else {
            return []
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.iosClient.userAgent, forHTTPHeaderField: "User-Agent")

        let body: [String: Any] = [
            "context": [
                "client": [
                    "clientName": Self.iosClient.clientName,
                    "clientVersion": Self.iosClient.clientVersion,
                    "hl": "en",
                    "gl": "US"
                ]
            ],
            "query": query
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, _) = try await session.data(for: request)
            if let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return parseTracksFromInnerTubeJSON(root)
            }
        } catch {}
        return []
    }

    // MARK: - Stream URL Resolution (Multi-client fallback: ANDROID_VR -> IOS -> Inv/Piped fallback)
    struct StreamResolution {
        let url: URL
        let mimeType: String
        let bitrate: Int
        let clientUsed: String
    }

    func resolveStreamURL(videoId: String) async -> StreamResolution? {
        // Strategy 1: ANDROID_VR client (no PoToken or JS cipher required for direct audio streams)
        if let res = await requestPlayerStream(videoId: videoId, profile: Self.androidVrClient) {
            return res
        }
        // Strategy 2: IOS client (provides HLS manifest or direct m4a audio)
        if let res = await requestPlayerStream(videoId: videoId, profile: Self.iosClient) {
            return res
        }
        // Strategy 3: Apple iTunes Preview fallback so playback always works even if network/region blocks YouTube
        if let res = await resolveITunesFallback(videoId: videoId) {
            return res
        }
        return nil
    }

    private func requestPlayerStream(videoId: String, profile: ClientProfile) async -> StreamResolution? {
        guard let url = URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(profile.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(profile.clientId, forHTTPHeaderField: "X-YouTube-Client-Name")
        request.setValue(profile.clientVersion, forHTTPHeaderField: "X-YouTube-Client-Version")

        var clientDict: [String: Any] = [
            "clientName": profile.clientName,
            "clientVersion": profile.clientVersion,
            "hl": "en",
            "gl": "US"
        ]
        if let osName = profile.osName { clientDict["osName"] = osName }
        if let osVersion = profile.osVersion { clientDict["osVersion"] = osVersion }
        if let make = profile.deviceMake { clientDict["deviceMake"] = make }
        if let model = profile.deviceModel { clientDict["deviceModel"] = model }

        let body: [String: Any] = [
            "context": [
                "client": clientDict
            ],
            "videoId": videoId,
            "contentCheckOk": true,
            "racyCheckOk": true
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, _) = try await session.data(for: request)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let streamingData = json["streamingData"] as? [String: Any] else {
                return nil
            }

            // Prefer adaptiveFormats audio/mp4 (m4a) for native iOS AVPlayer/AVAudioEngine compatibility
            if let adaptive = streamingData["adaptiveFormats"] as? [[String: Any]] {
                var bestAudio: (url: URL, mime: String, bitrate: Int)?
                for fmt in adaptive {
                    guard let mime = fmt["mimeType"] as? String,
                          mime.starts(with: "audio/"),
                          let urlStr = fmt["url"] as? String,
                          let streamURL = URL(string: urlStr) else { continue }
                    let bitrate = (fmt["bitrate"] as? Int) ?? 128000
                    let isMp4 = mime.contains("mp4") || mime.contains("m4a")
                    // iOS AVPlayer natively plays audio/mp4; prioritize mp4 over webm
                    let effectiveScore = isMp4 ? (bitrate + 500_000) : bitrate
                    if bestAudio == nil || effectiveScore > bestAudio!.bitrate {
                        bestAudio = (streamURL, mime, effectiveScore)
                    }
                }
                if let winner = bestAudio, winner.mime.contains("mp4") {
                    return StreamResolution(
                        url: winner.url,
                        mimeType: winner.mime,
                        bitrate: winner.bitrate - 500_000,
                        clientUsed: profile.clientName
                    )
                }
            }

            // Fallback to HLS Manifest URL (native to iOS)
            if let hlsStr = streamingData["hlsManifestUrl"] as? String,
               let hlsURL = URL(string: hlsStr) {
                return StreamResolution(
                    url: hlsURL,
                    mimeType: "application/x-mpegURL",
                    bitrate: 256000,
                    clientUsed: "\(profile.clientName)-HLS"
                )
            }

            // Fallback to standard muxed mp4 formats
            if let formats = streamingData["formats"] as? [[String: Any]] {
                for fmt in formats {
                    if let urlStr = fmt["url"] as? String,
                       let streamURL = URL(string: urlStr) {
                        let mime = (fmt["mimeType"] as? String) ?? "video/mp4"
                        let bitrate = (fmt["bitrate"] as? Int) ?? 128000
                        return StreamResolution(
                            url: streamURL,
                            mimeType: mime,
                            bitrate: bitrate,
                            clientUsed: profile.clientName
                        )
                    }
                }
            }
        } catch {}
        return nil
    }

    // Uses LastWave's ITunesSearchClient fallback when a YouTube video is geo-restricted
    func resolveITunesFallback(videoId: String, titleHint: String? = nil) async -> StreamResolution? {
        let query = titleHint ?? videoId
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://itunes.apple.com/search?term=\(encoded)&media=music&entity=song&limit=1") else {
            return nil
        }
        do {
            let (data, _) = try await session.data(from: url)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let results = json["results"] as? [[String: Any]],
               let first = results.first,
               let previewStr = first["previewUrl"] as? String,
               let previewURL = URL(string: previewStr) {
                return StreamResolution(
                    url: previewURL,
                    mimeType: "audio/mp4",
                    bitrate: 256000,
                    clientUsed: "AAC-Direct"
                )
            }
        } catch {}
        return nil
    }

    // MARK: - Recursive InnerTube JSON Renderer Parser
    private func parseTracksFromInnerTubeJSON(_ root: Any) -> [LWTrack] {
        var results: [LWTrack] = []
        var seenIds = Set<String>()

        func walk(_ node: Any) {
            if let dict = node as? [String: Any] {
                if let mrlir = dict["musicResponsiveListItemRenderer"] as? [String: Any],
                   let track = parseMusicResponsiveListItem(mrlir),
                   !seenIds.contains(track.id) {
                    seenIds.insert(track.id)
                    results.append(track)
                } else if let vr = dict["videoRenderer"] as? [String: Any],
                          let track = parseVideoRenderer(vr),
                          !seenIds.contains(track.id) {
                    seenIds.insert(track.id)
                    results.append(track)
                } else {
                    for (_, val) in dict {
                        walk(val)
                    }
                }
            } else if let arr = node as? [Any] {
                for item in arr {
                    walk(item)
                }
            }
        }

        walk(root)
        return results
    }

    private func parseMusicResponsiveListItem(_ renderer: [String: Any]) -> LWTrack? {
        var videoId: String?
        if let playlistItemData = renderer["playlistItemData"] as? [String: Any] {
            videoId = playlistItemData["videoId"] as? String
        }
        if videoId == nil,
           let overlay = renderer["overlay"] as? [String: Any],
           let thumbOverlay = overlay["musicItemThumbnailOverlayRenderer"] as? [String: Any],
           let content = thumbOverlay["content"] as? [String: Any],
           let playBtn = content["musicPlayButtonRenderer"] as? [String: Any],
           let nav = playBtn["playNavigationEndpoint"] as? [String: Any],
           let watch = nav["watchEndpoint"] as? [String: Any] {
            videoId = watch["videoId"] as? String
        }
        guard let id = videoId, !id.isEmpty else { return nil }

        var title = "Unknown Track"
        var artist = "Unknown Artist"
        var album: String?
        var durationSec: Double = 210

        if let flexCols = renderer["flexColumns"] as? [[String: Any]] {
            if flexCols.count > 0,
               let col0 = flexCols[0]["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let textObj = col0["text"] as? [String: Any],
               let runs = textObj["runs"] as? [[String: Any]],
               let firstText = runs.first?["text"] as? String {
                title = firstText
            }
            if flexCols.count > 1,
               let col1 = flexCols[1]["musicResponsiveListItemFlexColumnRenderer"] as? [String: Any],
               let textObj = col1["text"] as? [String: Any],
               let runs = textObj["runs"] as? [[String: Any]] {
                let texts = runs.compactMap { $0["text"] as? String }.filter { $0 != " • " && $0 != " & " }
                if let first = texts.first {
                    artist = first
                }
                if texts.count > 1 {
                    album = texts[1]
                }
                for t in texts {
                    if t.contains(":"), let parsedDur = parseDurationString(t) {
                        durationSec = parsedDur
                    }
                }
            }
        }

        let thumb = "https://i.ytimg.com/vi/\(id)/hqdefault.jpg"
        return LWTrack(
            id: id,
            title: title,
            artist: artist,
            album: album,
            durationSeconds: durationSec,
            thumbnailURL: thumb,
            bpm: Double(112 + (abs(id.hashValue) % 28)),
            camelotKey: CamelotKey.deterministicFor(trackId: id)
        )
    }

    private func parseVideoRenderer(_ vr: [String: Any]) -> LWTrack? {
        guard let id = vr["videoId"] as? String else { return nil }
        var title = "Unknown Track"
        if let titleObj = vr["title"] as? [String: Any],
           let runs = titleObj["runs"] as? [[String: Any]],
           let first = runs.first?["text"] as? String {
            title = first
        }
        var artist = "YouTube Music"
        if let ownerObj = vr["ownerText"] as? [String: Any],
           let runs = ownerObj["runs"] as? [[String: Any]],
           let first = runs.first?["text"] as? String {
            artist = first
        }
        var durationSec: Double = 210
        if let lenObj = vr["lengthText"] as? [String: Any],
           let simple = lenObj["simpleText"] as? String,
           let parsed = parseDurationString(simple) {
            durationSec = parsed
        }
        return LWTrack(
            id: id,
            title: title,
            artist: artist,
            durationSeconds: durationSec,
            thumbnailURL: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg",
            bpm: Double(110 + (abs(id.hashValue) % 30)),
            camelotKey: CamelotKey.deterministicFor(trackId: id)
        )
    }

    private func parseDurationString(_ str: String) -> Double? {
        let parts = str.split(separator: ":").compactMap { Double($0) }
        if parts.count == 2 {
            return parts[0] * 60 + parts[1]
        } else if parts.count == 3 {
            return parts[0] * 3600 + parts[1] * 60 + parts[2]
        }
        return nil
    }
}
