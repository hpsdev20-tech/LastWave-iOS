import SwiftUI

// MARK: - Listening Stats, AutoEQ, Jam & Settings Screen
// Ported from com.lastwave.app.ui.stats.ListeningStatsScreenKt, ui.settings.autoeq.AutoEqScreenKt, and ui.jam.LastWaveJamSheetKt

struct StatsAndSettingsView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @EnvironmentObject var jamManager: JamAndServicesManager

    var onOpenAutoEQ: () -> Void
    var onOpenJam: () -> Void

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Stats, Audio & Settings")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)

                    listeningStatsCard

                    heatmapSection

                    audioEngineQuickCards

                    themeSelectorSection

                    integrationsAndScrobblerSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(Color.clear)
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
    }

    private var listeningStatsCard: some View {
        let totalMins = Int(libraryStore.listeningHistory.reduce(0) { $0 + $1.minutesListened })
        let totalTracks = libraryStore.listeningHistory.reduce(0) { $0 + $1.tracksPlayed }

        return HStack(spacing: 12) {
            statBox(title: "Minutes Played", value: "\(totalMins)m", icon: "clock.fill", color: libraryStore.themePreset.primaryAccent)
            statBox(title: "Tracks Streamed", value: "\(totalTracks)", icon: "waveform.path", color: libraryStore.themePreset.secondaryAccent)
            statBox(title: "Scrobbles", value: "\(jamManager.scrobbleCount)", icon: "dot.radiowaves.left.and.right", color: .pink)
        }
    }

    private func statBox(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(color)
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .liquidGlass(cornerRadius: 16)
    }

    // Ported from com.lastwave.app.ui.stats.HeatmapDay
    private var heatmapSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("14-Day Listening Activity")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(libraryStore.listeningHistory.suffix(14)) { day in
                    let height = max(14, min(90, CGFloat(day.minutesListened)))
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(
                                LinearGradient(
                                    colors: [libraryStore.themePreset.secondaryAccent, libraryStore.themePreset.primaryAccent],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: height)
                        Text(String(day.id.suffix(2)))
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 115, alignment: .bottom)
            .padding(14)
            .liquidGlass(cornerRadius: 16)
        }
    }

    private var audioEngineQuickCards: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Audio Engine & AutoMix")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Button(action: onOpenAutoEQ) {
                HStack(spacing: 14) {
                    Image(systemName: "slider.vertical.3")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(libraryStore.themePreset.secondaryAccent)
                        .frame(width: 44, height: 44)
                        .background(libraryStore.themePreset.primaryAccent.opacity(0.25))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("10-Band Parametric AutoEQ")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                        Text("Active Target: \(playerManager.selectedAutoEQProfile.name)")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundColor(.white.opacity(0.4))
                }
                .padding(14)
                .liquidGlass(cornerRadius: 16)
            }

            VStack(spacing: 12) {
                Toggle(isOn: $playerManager.isAutoMixEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Camelot Harmonic AutoMix")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        Text("Automatically orders queue by harmonic key & applies DJ crossfade")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
                .tint(libraryStore.themePreset.primaryAccent)

                if playerManager.isAutoMixEnabled {
                    HStack {
                        Text("Transition Style")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                        Spacer()
                        Picker("Style", selection: $playerManager.transitionStyle) {
                            ForEach(TransitionStyle.allCases, id: \.self) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .pickerStyle(.menu)
                        .accentColor(libraryStore.themePreset.secondaryAccent)
                    }

                    HStack {
                        Text("Crossfade: \(Int(playerManager.crossfadeSeconds))s")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                        Slider(value: $playerManager.crossfadeSeconds, in: 0...12, step: 1)
                            .accentColor(libraryStore.themePreset.primaryAccent)
                    }
                }
            }
            .padding(14)
            .liquidGlass(cornerRadius: 16)
        }
    }

    private var themeSelectorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LastWave LiquidGlass Theme")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(LWThemePreset.allCases, id: \.self) { preset in
                        let selected = (libraryStore.themePreset == preset)
                        Button {
                            withAnimation {
                                libraryStore.themePreset = preset
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [preset.primaryAccent, preset.secondaryAccent],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 18, height: 18)
                                Text(preset.rawValue)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .liquidGlass(
                                cornerRadius: 14,
                                tint: selected ? preset.primaryAccent.opacity(0.32) : .white.opacity(0.04)
                            )
                        }
                    }
                }
            }
        }
    }

    private var integrationsAndScrobblerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Integrations & Jam")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            VStack(spacing: 12) {
                Button(action: onOpenJam) {
                    HStack {
                        Label("LastWave Jam (Listen Together)", systemImage: "person.2.wave.2.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Text(jamManager.isJamActive ? "Room \(jamManager.roomCode)" : "Start / Join")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(libraryStore.themePreset.secondaryAccent)
                    }
                }

                Divider().background(Color.white.opacity(0.15))

                Toggle("SponsorBlock Non-Music Skip", isOn: $jamManager.sponsorBlockEnabled)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .tint(libraryStore.themePreset.primaryAccent)

                Divider().background(Color.white.opacity(0.15))

                Toggle("Last.fm / ListenBrainz Scrobbler", isOn: $jamManager.scrobblingEnabled)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .tint(libraryStore.themePreset.primaryAccent)
            }
            .padding(14)
            .liquidGlass(cornerRadius: 16)
        }
    }
}

// MARK: - 10-Band AutoEQ Screen (Ported from com.lastwave.app.ui.settings.autoeq.AutoEqScreenKt)
struct AutoEQScreenView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ZStack {
                Color.lwBackground.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Toggle("Enable 10-Band Parametric AutoEQ", isOn: $playerManager.isEqEnabled)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .tint(libraryStore.themePreset.primaryAccent)
                            .padding(14)
                            .liquidGlass(cornerRadius: 14)
                            .onChange(of: playerManager.isEqEnabled) { _ in
                                playerManager.applyEffectiveVolume()
                            }

                        // Preamp & Bass Boost Sliders
                        VStack(spacing: 10) {
                            HStack {
                                Text("Preamp Gain")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                Spacer()
                                Text(String(format: "%+.1f dB", playerManager.preampDb))
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(libraryStore.themePreset.secondaryAccent)
                            }
                            Slider(value: $playerManager.preampDb, in: -8...8, step: 0.5)
                                .accentColor(libraryStore.themePreset.primaryAccent)
                                .onChange(of: playerManager.preampDb) { _ in
                                    playerManager.applyEffectiveVolume()
                                }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 14)

                        // 10-Band Vertical Sliders
                        VStack(alignment: .leading, spacing: 10) {
                            Text("10-Band Frequency Curve (-12 dB to +12 dB)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white.opacity(0.8))

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 16) {
                                    ForEach(0..<10, id: \.self) { idx in
                                        VStack(spacing: 6) {
                                            Text(String(format: "%+.1f", playerManager.customBandGains[idx]))
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundColor(libraryStore.themePreset.secondaryAccent)

                                            Slider(
                                                value: Binding(
                                                    get: { playerManager.customBandGains[idx] },
                                                    set: { playerManager.updateBandGain(index: idx, value: $0) }
                                                ),
                                                in: -12...12,
                                                step: 0.5
                                            )
                                            .frame(width: 110)
                                            .rotationEffect(.degrees(-90))
                                            .frame(width: 28, height: 115)
                                            .accentColor(libraryStore.themePreset.primaryAccent)

                                            Text(AutoEQLoader.bandLabels[idx])
                                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                .foregroundColor(.white.opacity(0.65))
                                        }
                                    }
                                }
                                .padding(.vertical, 8)
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16)

                        // Target Profiles List (includes APK bundled targets)
                        Text("AutoEQ Headphone & Target Profiles")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)

                        ForEach(AutoEQLoader.shared.profiles) { profile in
                            let isSelected = (playerManager.selectedAutoEQProfile.id == profile.id)
                            Button {
                                playerManager.applyAutoEQProfile(profile)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(profile.name)
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(.white)
                                        Text("\(profile.category) · Preamp \(String(format: "%+.1f dB", profile.preampDb))")
                                            .font(.system(size: 11))
                                            .foregroundColor(.white.opacity(0.55))
                                    }
                                    Spacer()
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(libraryStore.themePreset.secondaryAccent)
                                    }
                                }
                                .padding(12)
                                .liquidGlass(
                                    cornerRadius: 12,
                                    tint: isSelected ? libraryStore.themePreset.primaryAccent.opacity(0.28) : .white.opacity(0.03)
                                )
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("LastWave AutoEQ")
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

// MARK: - LastWave Jam Session Sheet (Ported from com.lastwave.app.ui.jam.LastWaveJamSheetKt)
struct LastWaveJamSheetView: View {
    @EnvironmentObject var playerManager: LWPlayerManager
    @EnvironmentObject var jamManager: JamAndServicesManager
    @EnvironmentObject var libraryStore: LWLibraryStore
    @Environment(\.dismiss) var dismiss

    @State private var joinCodeInput: String = ""
    @State private var chatInput: String = ""

    var body: some View {
        NavigationView {
            ZStack {
                Color.lwBackground.ignoresSafeArea()
                VStack(spacing: 16) {
                    if !jamManager.isJamActive {
                        VStack(spacing: 14) {
                            Image(systemName: "person.2.wave.2.fill")
                                .font(.system(size: 42))
                                .foregroundColor(libraryStore.themePreset.secondaryAccent)

                            Text("LastWave Jam Sessions")
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundColor(.white)

                            Text("Listen together in real time via LastWave WebSocket relay (wss://jam.clashgram.org/ws).")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.65))
                                .multilineTextAlignment(.center)

                            Button {
                                jamManager.startJamSession(currentTrack: playerManager.currentTrack)
                            } label: {
                                Label("Create New Jam Room", systemImage: "antenna.radiowaves.left.and.right")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(libraryStore.themePreset.primaryAccent)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }

                            HStack {
                                TextField("Enter 6-digit Room Code...", text: $joinCodeInput)
                                    .foregroundColor(.white)
                                    .autocapitalization(.allCharacters)
                                    .padding(11)
                                    .liquidGlass(cornerRadius: 12)

                                Button("Join") {
                                    jamManager.joinJamSession(code: joinCodeInput)
                                }
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)
                                .background(libraryStore.themePreset.secondaryAccent.opacity(0.5))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                        .padding(18)
                        .liquidGlass(cornerRadius: 20)
                    } else {
                        // Active Jam Room View
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Room Code: \(jamManager.roomCode)")
                                    .font(.system(size: 18, weight: .heavy, design: .monospaced))
                                    .foregroundColor(libraryStore.themePreset.secondaryAccent)
                                Text("\(jamManager.participants.count) Participant(s) Connected")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                            Spacer()
                            Button {
                                UIPasteboard.general.string = "Join my LastWave Jam session! Room code: \(jamManager.roomCode)"
                            } label: {
                                Label("Copy Invite", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .liquidGlass(cornerRadius: 12)
                            }
                            Button(role: .destructive) {
                                jamManager.leaveJamSession()
                            } label: {
                                Text("Leave")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.red)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .liquidGlass(cornerRadius: 12)
                            }
                        }
                        .padding(14)
                        .liquidGlass(cornerRadius: 16)

                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(jamManager.messages) { msg in
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(msg.sender)
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(libraryStore.themePreset.secondaryAccent)
                                        Text(msg.text)
                                            .font(.system(size: 13))
                                            .foregroundColor(.white)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(10)
                                    .liquidGlass(cornerRadius: 12)
                                }
                            }
                        }

                        HStack {
                            TextField("Send message to Jam room...", text: $chatInput)
                                .foregroundColor(.white)
                                .padding(10)
                                .liquidGlass(cornerRadius: 12)
                            Button("Send") {
                                jamManager.sendJamMessage(chatInput, track: playerManager.currentTrack)
                                chatInput = ""
                            }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(libraryStore.themePreset.primaryAccent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("LastWave Jam")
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
