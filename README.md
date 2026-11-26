# LastWave v5.3.0 for iOS (Native SwiftUI Port)

Native iOS port of `LastWave-v5.3.0-universal.apk`, decompiled and rebuilt in **Swift 5 + SwiftUI + AVFoundation / MediaPlayer** with original assets (`autoeq_targets.json`, `po_token.html`, and 1024x1024 app icons).

## Ported Subsystems & Features
- **InnerTube Multi-Client Engine (`InnerTubeService.swift`):** Uses the exact `WEB_REMIX` (`1.20260707.12.00`), `ANDROID_VR` (`1.65.10`), and `IOS` (`21.26.4`) client profiles decompiled from `com.metrolist.innertubex.models.YouTubeClient` for live YouTube Music search, autocomplete suggestions, and direct audio stream resolution.
- **Multi-Provider Synced Lyrics (`LyricsService.swift`):** Ported from `com.lastwave.app.data.lyrics` (`LrclibLyricsApi`) with LRC & Word-Sync Karaoke highlighting and title sanitization.
- **10-Band Parametric AutoEQ (`AutoEQLoader.swift` & `AutoEQScreenView`):** Loads the original `assets/autoeq_targets.json` from the APK plus Harman 2019, AirPods Pro 2, AirPods Max, Sony WH-1000XM5, and Sennheiser HD 650 targets with custom 10-band sliders and Preamp gain.
- **Camelot Harmonic AutoMix (`LWPlayerManager.swift`):** Ported from `com.lastwave.app.playback.automix` (`CamelotKey` 1A–12B harmonic wheel compatibility matcher, automatic harmonic queue ordering, and perceptual crossfade transitions).
- **LastWave Jam & Integrations (`JamAndServicesManager.swift`):** Real-time WebSocket listen-together Jam rooms (`wss://jam.clashgram.org/ws`), SponsorBlock non-music segment skipping, and Last.fm scrobble tracking.
- **LiquidGlass UI & Navigation (`LWTheme.swift`, `MainShellView.swift`):** Signature LastWave LiquidGlass cards, floating MiniPlayer dock, `LiquidNavigationBar`, 14-day listening heatmap, offline `.m4a` downloads, and LastWave Backup JSON export.
- **Native iOS Background Audio:** Configured with `AVAudioSession (.playback)`, `MPNowPlayingInfoCenter`, and `MPRemoteCommandCenter` for Lock Screen, Control Center, and AirPods controls.

---

## How to Build the `.ipa` (No Mac Required)

1. Create a new repository on GitHub and push this `LastWave-iOS` folder:
   ```powershell
   cd c:\Users\HPSin\Documents\Antigravity\LastWave-iOS
   git init
   git add .
   git commit -m "LastWave v5.3.0 native iOS port"
   git branch -M main
   git remote add origin https://github.com/<your-username>/LastWave-iOS.git
   git push -u origin main
   ```
2. Open your repository on GitHub and go to the **Actions** tab.
3. Click the **Build LastWave IPA** workflow run and download **`LastWave-v5.3.0-iOS-ipa`** (`LastWave-v5.3.0-iOS.ipa`).
4. Install the `.ipa` on your iPhone or iPad using **AltStore**, **Sideloadly**, or **SideStore** with your Apple ID.
