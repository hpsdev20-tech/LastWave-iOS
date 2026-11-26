import SwiftUI

// MARK: - LastWave LiquidGlass & Expressive Theme (Ported from com.lastwave.app.ui.theme)

enum LWThemePreset: String, CaseIterable, Codable {
    case signatureWave = "LastWave Signature"
    case obsidianNeon = "Obsidian Neon"
    case crimsonPulse = "Crimson Pulse"
    case emeraldAurora = "Emerald Aurora"
    case solarGold = "Solar Gold"

    var primaryAccent: Color {
        switch self {
        case .signatureWave: return Color(hex: 0x7C4DFF)
        case .obsidianNeon: return Color(hex: 0x00E5FF)
        case .crimsonPulse: return Color(hex: 0xFF3366)
        case .emeraldAurora: return Color(hex: 0x00E676)
        case .solarGold: return Color(hex: 0xFFB300)
        }
    }

    var secondaryAccent: Color {
        switch self {
        case .signatureWave: return Color(hex: 0x00E5FF)
        case .obsidianNeon: return Color(hex: 0x7C4DFF)
        case .crimsonPulse: return Color(hex: 0xFF9100)
        case .emeraldAurora: return Color(hex: 0x1DE9B6)
        case .solarGold: return Color(hex: 0xFF5252)
        }
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    static let lwBackground = Color(hex: 0x08080F)
    static let lwSurface = Color(hex: 0x131422)
    static let lwSurfaceElevated = Color(hex: 0x1C1E33)
    static let lwGlassBorder = Color.white.opacity(0.12)
}

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 20
    var tintColor: Color = .white.opacity(0.05)

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(tintColor)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.22),
                                Color.white.opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

extension View {
    func liquidGlass(cornerRadius: CGFloat = 20, tint: Color = .white.opacity(0.04)) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tintColor: tint))
    }
}

// MARK: - Animated Background Mesh / Ambient Glow

struct LWAmbientBackground: View {
    var accent: Color
    var secondary: Color

    var body: some View {
        ZStack {
            Color.lwBackground.ignoresSafeArea()
            Circle()
                .fill(accent.opacity(0.24))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: -110, y: -220)
            Circle()
                .fill(secondary.opacity(0.18))
                .frame(width: 300, height: 300)
                .blur(radius: 100)
                .offset(x: 130, y: 180)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Cached Async Artwork View

struct LWArtworkView: View {
    let urlString: String?
    var cornerRadius: CGFloat = 12
    var size: CGFloat = 56

    var body: some View {
        Group {
            if let urlString = urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure(_):
                        placeholder
                    case .empty:
                        placeholder
                            .overlay(
                                ProgressView()
                                    .tint(.white.opacity(0.6))
                                    .scaleEffect(0.7)
                            )
                    @unknown default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 0.6)
        )
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x261B4A), Color(hex: 0x11152C)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "waveform")
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundColor(.white.opacity(0.45))
        }
    }
}
