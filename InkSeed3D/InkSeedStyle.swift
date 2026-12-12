import SwiftUI

enum InkSeedStyle {
    static let background = Color(red: 0.026, green: 0.036, blue: 0.053)
    static let surface = Color(red: 0.063, green: 0.097, blue: 0.133)
    static let paintSurface = Color(red: 0.128, green: 0.101, blue: 0.095)
    static let mint = Color(red: 0.34, green: 0.89, blue: 0.80)
    static let amber = Color(red: 1, green: 0.66, blue: 0.40)
    static let glass = Color(red: 0.55, green: 0.73, blue: 0.77)

    struct BoardBackdrop: View {
        let painting: Bool

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 18)
            shape
                .fill(LinearGradient(
                    colors: painting
                        ? [Color(red: 0.20, green: 0.145, blue: 0.12), Color(red: 0.10, green: 0.076, blue: 0.072)]
                        : [Color(red: 0.123, green: 0.162, blue: 0.214), Color(red: 0.054, green: 0.070, blue: 0.105)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .overlay {
                    shape.fill(EllipticalGradient(
                        colors: [
                            (painting ? Color(red: 0.60, green: 0.34, blue: 0.23) : Color(red: 0.39, green: 0.59, blue: 0.65)).opacity(0.26),
                            .clear
                        ],
                        center: UnitPoint(x: 0.43, y: 0.57),
                        startRadiusFraction: 0.06,
                        endRadiusFraction: 0.76
                    ))
                }
                .overlay {
                    shape.strokeBorder(LinearGradient(
                        colors: [.white.opacity(0.14), .white.opacity(0.025)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                }
                .background(
                    shape.fill(.black.opacity(0.32)).shadow(color: .black.opacity(0.38), radius: 12, y: 8)
                )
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
                .padding(.horizontal, 12)
                .frame(minWidth: 44, minHeight: 44)
                .background(
                    isEnabled ? (accent ?? .white.opacity(0.09)) : .white.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 13)
                )
                .opacity(configuration.isPressed ? 0.76 : 1)
        }
    }
}
