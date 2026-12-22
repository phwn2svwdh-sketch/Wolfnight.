import SwiftUI

enum WolfTheme {
    static let backgroundTop = Color(red: 0.05, green: 0.06, blue: 0.13)
    static let backgroundBottom = Color(red: 0.09, green: 0.10, blue: 0.20)
    static let surface = Color(red: 0.13, green: 0.15, blue: 0.26).opacity(0.92)
    static let surfaceElevated = Color(red: 0.18, green: 0.20, blue: 0.34)
    static let stroke = Color.white.opacity(0.10)

    static let moon = Color(red: 0.88, green: 0.91, blue: 1.00)
    static let accent = Color(red: 0.56, green: 0.52, blue: 0.98)
    static let crimson = Color(red: 0.91, green: 0.30, blue: 0.34)
    static let emerald = Color(red: 0.24, green: 0.78, blue: 0.56)
    static let amber = Color(red: 0.96, green: 0.69, blue: 0.25)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.70)
    static let textTertiary = Color.white.opacity(0.45)

    static func roleColor(_ role: Role?) -> Color {
        switch role {
        case .werewolf: return crimson
        case .seer: return Color(red: 0.52, green: 0.72, blue: 1.0)
        case .doctor: return emerald
        case .villager: return amber
        case .none: return textSecondary
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = WolfTheme.accent

    init() {
        self.tint = WolfTheme.accent
    }

    init(tint: Color) {
        self.tint = tint
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.78 : 1.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundColor(WolfTheme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(WolfTheme.surfaceElevated.opacity(configuration.isPressed ? 0.75 : 1.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(WolfTheme.stroke, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct ScreenModifier: ViewModifier {
    func body(content: Content) -> some View {
        ZStack {
            LinearGradient(
                colors: [WolfTheme.backgroundTop, WolfTheme.backgroundBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(WolfTheme.accent.opacity(0.14))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: 130, y: -280)
                .allowsHitTesting(false)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundColor(WolfTheme.textPrimary)
    }
}

struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(WolfTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(WolfTheme.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func screen() -> some View {
        modifier(ScreenModifier())
    }

    func wolfCard() -> some View {
        modifier(CardModifier())
    }
}

struct PhaseHeaderView: View {
    let phase: GamePhase
    let round: Int
    var subtitle: String?

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: phase.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(WolfTheme.accent)
                if round > 0 {
                    Text("ROUND \(round)")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundColor(WolfTheme.textSecondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(WolfTheme.surfaceElevated))

            Text(phase.title)
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)

            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundColor(WolfTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

struct PlayerAvatarView: View {
    let player: Player
    var size: CGFloat = 42
    var tint: Color = WolfTheme.accent

    var body: some View {
        ZStack {
            Circle()
                .fill(player.isAlive ? tint.opacity(0.24) : Color.gray.opacity(0.18))
                .frame(width: size, height: size)
            Circle()
                .stroke(player.isAlive ? tint.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 1.5)
                .frame(width: size, height: size)
            Text(player.initials)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundColor(player.isAlive ? WolfTheme.moon : WolfTheme.textTertiary)
        }
    }
}
