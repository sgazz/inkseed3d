import SwiftUI

enum InkSeedStyle {
    static let background = Color(red: 0.027, green: 0.051, blue: 0.078)
    static let surface = Color(red: 0.063, green: 0.097, blue: 0.133)
    static let paintSurface = Color(red: 0.128, green: 0.101, blue: 0.095)
    static let mint = Color(red: 0.34, green: 0.89, blue: 0.80)
    static let amber = Color(red: 1, green: 0.66, blue: 0.40)
    static let glass = Color(red: 0.55, green: 0.73, blue: 0.77)

    struct BoardBackdrop: View {
        let painting: Bool

        var body: some View {
            RoundedRectangle(cornerRadius: 28)
                .fill(
                    RadialGradient(
                        colors: [
                            painting ? Color(red: 0.20, green: 0.124, blue: 0.112) : Color(red: 0.072, green: 0.137, blue: 0.159),
                            InkSeedStyle.background
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: 440
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 28)
                        .strokeBorder(.white.opacity(0.075))
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    struct ToolIcon: View {
        let symbol: String
        var selected = false

        var body: some View {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(selected ? mint : Color.secondary)
                .frame(width: 44, height: 44)
                .background(selected ? mint.opacity(0.13) : surface, in: Circle())
                .contentShape(Circle())
        }
    }

    struct ActionButton: ButtonStyle {
        @Environment(\.isEnabled) private var isEnabled
        var accent: Color?

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent != nil && isEnabled ? Color.black : Color.white.opacity(isEnabled ? 1 : 0.44))
                .padding(.horizontal, 15)
                .frame(minHeight: 44)
                .background(
                    isEnabled ? (accent ?? .white.opacity(0.09)) : .white.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 13)
                )
                .opacity(configuration.isPressed ? 0.76 : 1)
        }
    }
}
