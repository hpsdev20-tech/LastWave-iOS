import Foundation

// MARK: - AutoEQ Target Loader (Ported from assets/autoeq_targets.json & com.lastwave.app.data.autoeq)

final class AutoEQLoader {
    static let shared = AutoEQLoader()

    static let standardBands: [Float] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let bandLabels: [String] = ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]

    private(set) var profiles: [AutoEQProfile] = []

    private init() {
        loadProfiles()
    }

    private func loadProfiles() {
        var loaded: [AutoEQProfile] = [
            AutoEQProfile(
                id: "flat",
                name: "Flat (Reference)",
                category: "LastWave Reference",
                preampDb: 0.0,
                bandGains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
            ),
            AutoEQProfile(
                id: "lastwave_signature",
                name: "LastWave Signature Warmth",
                category: "LastWave Curated",
                preampDb: -1.5,
                bandGains: [4.2, 3.5, 1.8, 0.4, -0.5, 0.2, 1.6, 2.8, 3.4, 2.5]
            ),
            AutoEQProfile(
                id: "harman_in_ear_2019",
                name: "Harman In-Ear 2019 v2",
                category: "AutoEQ Target Curve",
                preampDb: -2.2,
                bandGains: [5.5, 4.8, 2.5, 0.2, -0.8, 0.5, 3.2, 4.5, 2.1, 0.8]
            ),
            AutoEQProfile(
                id: "harman_over_ear_2018",
                name: "Harman Over-Ear 2018",
                category: "AutoEQ Target Curve",
                preampDb: -1.8,
                bandGains: [4.0, 3.4, 1.5, 0.0, -0.4, 0.3, 2.4, 3.6, 1.8, 0.5]
            ),
            AutoEQProfile(
                id: "airpods_pro_2",
                name: "Apple AirPods Pro (2nd Gen)",
                category: "Apple Headphones",
                preampDb: -1.6,
                bandGains: [2.4, 1.8, 0.6, -0.4, -0.8, 0.4, 1.9, 2.8, 1.5, 2.2]
            ),
            AutoEQProfile(
                id: "airpods_max",
                name: "Apple AirPods Max (Harman Match)",
                category: "Apple Headphones",
                preampDb: -2.0,
                bandGains: [1.8, 1.2, -0.6, -1.2, 0.2, 1.5, 3.4, 2.6, 1.4, 1.0]
            ),
            AutoEQProfile(
                id: "sony_wh1000xm5",
                name: "Sony WH-1000XM5",
                category: "Over-Ear Headphones",
                preampDb: -2.4,
                bandGains: [-1.5, -2.8, -3.2, -1.4, 0.6, 1.8, 2.9, 3.4, 2.2, 1.2]
            ),
            AutoEQProfile(
                id: "sennheiser_hd650",
                name: "Sennheiser HD 650 / HD 6XX",
                category: "Audiophile Open-Back",
                preampDb: -3.2,
                bandGains: [5.8, 3.6, 0.4, -1.2, -0.6, 0.4, 1.6, 2.4, 1.8, 2.0]
            ),
            AutoEQProfile(
                id: "sub_bass_punch",
                name: "Deep Sub-Bass & Clarity",
                category: "Genre Preset",
                preampDb: -2.5,
                bandGains: [6.0, 5.2, 3.0, 0.5, -1.0, -0.5, 1.2, 2.5, 3.8, 3.2]
            ),
            AutoEQProfile(
                id: "vocal_presence",
                name: "Vocal & Acoustic Presence",
                category: "Genre Preset",
                preampDb: -1.0,
                bandGains: [-1.0, -0.5, 0.5, 1.8, 3.2, 3.8, 3.0, 1.8, 1.0, 0.5]
            )
        ]

        // Also parse bundled autoeq_targets.json extracted directly from LastWave APK
        if let url = Bundle.main.url(forResource: "autoeq_targets", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let targets = json["targets"] as? [String: [String: Any]] {
            for (key, obj) in targets.sorted(by: { $0.key < $1.key }) {
                let label = (obj["label"] as? String) ?? key
                if let curve = obj["curve"] as? [Double], !curve.isEmpty {
                    let step = max(1, curve.count / 10)
                    var tenBands: [Float] = []
                    for b in 0..<10 {
                        let idx = min(curve.count - 1, b * step)
                        tenBands.append(Float(max(-12.0, min(12.0, curve[idx]))))
                    }
                    loaded.append(
                        AutoEQProfile(
                            id: "apk_\(key)",
                            name: "\(label) (APK Target)",
                            category: "Bundled APK Targets",
                            preampDb: -1.5,
                            bandGains: tenBands
                        )
                    )
                }
            }
        }

        self.profiles = loaded
    }
}
