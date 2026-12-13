import SwiftUI

enum InkSeedTheme: String, CaseIterable {
    case dark, neon, light

    var title: String { rawValue.capitalized }
    var colorScheme: ColorScheme { self == .light ? .light : .dark }

    var appearance: InkSeedAppearance {
        switch self {
        case .dark: .dark
        case .neon: .neon
        case .light: .light
        }
    }
}

struct InkSeedAppearance {
    let background: Color
    let surface: Color
    let paintSurface: Color
    let boardTop: Color
    let boardBottom: Color
    let boardLight: Color
    let paintTop: Color
    let paintBottom: Color
    let paintLight: Color
    let playerColors: [Color]
    let glass: Color
    let rimReflection: Color
    let inkContrast: Color
    let neutralInk: Color
    let accentLabel: Color

    static let dark = Self(
        background: rgb(0x07090E), surface: rgb(0x101922), paintSurface: rgb(0x211A18),
        boardTop: rgb(0x1F2937), boardBottom: rgb(0x0E121B), boardLight: rgb(0x6396A6),
        paintTop: rgb(0x33251F), paintBottom: rgb(0x1A1312), paintLight: rgb(0x99573B),
        playerColors: [rgb(0x57E3CC), rgb(0xFFA866)], glass: rgb(0x8CBAC4),
        rimReflection: .white, inkContrast: .white, neutralInk: .white, accentLabel: .black
    )

    static let neon = Self(
        background: rgb(0x0D0819), surface: rgb(0x1B112C), paintSurface: rgb(0x27122D),
        boardTop: rgb(0x23174A), boardBottom: rgb(0x100B26), boardLight: rgb(0x7244DA),
        paintTop: rgb(0x391442), paintBottom: rgb(0x180D28), paintLight: rgb(0xB859AC),
        playerColors: [rgb(0x4FFFF3), rgb(0xFF83D5)], glass: rgb(0xA691FB),
        rimReflection: rgb(0xC7F9FF), inkContrast: rgb(0xF1ECFF), neutralInk: rgb(0xF1ECFF), accentLabel: rgb(0x1A1027)
    )

    static let light = Self(
        background: rgb(0xEEF2F5), surface: rgb(0xFFFFFF), paintSurface: rgb(0xFFF7EC),
        boardTop: rgb(0xFEFEFF), boardBottom: rgb(0xCEDBE5), boardLight: rgb(0xFFFFFF),
        paintTop: rgb(0xFFFCF5), paintBottom: rgb(0xF3E2CC), paintLight: rgb(0xFFFFFF),
        playerColors: [rgb(0x00675F), rgb(0xA34318)], glass: rgb(0x456D84),
        rimReflection: rgb(0x3D657D), inkContrast: .white, neutralInk: rgb(0x193C4D), accentLabel: .white
    )

    private static func rgb(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 255) / 255,
              green: Double((value >> 8) & 255) / 255,
              blue: Double(value & 255) / 255)
    }
}

enum InkSeedStyle {

    struct BoardBackdrop: View {
        let painting: Bool
        let theme: InkSeedTheme

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 18)
            let colors = theme.appearance
            shape
                .fill(LinearGradient(
                    colors: painting
                        ? [colors.paintTop, colors.paintBottom]
                        : [colors.boardTop, colors.boardBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .overlay {
                    shape.fill(EllipticalGradient(
                        colors: [
                            (painting ? colors.paintLight : colors.boardLight).opacity(0.32),
                            .clear
                        ],
                        center: UnitPoint(x: 0.43, y: 0.57),
                        startRadiusFraction: 0.06,
                        endRadiusFraction: 0.76
                    ))
                }
                .overlay {
                    shape.strokeBorder(LinearGradient(
                        colors: [colors.rimReflection.opacity(0.14), colors.rimReflection.opacity(0.025)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                }
                .background(
                    shape.fill(.black.opacity(0.20))
                        .shadow(color: .black.opacity(theme == .light ? 0.16 : 0.38), radius: 12, y: 8)
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    struct ToolIcon: View {
        let symbol: String
        var selected = false
        let theme: InkSeedTheme

        var body: some View {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(selected ? theme.appearance.playerColors[0] : Color.secondary)
                .frame(width: 44, height: 44)
                .background(selected ? theme.appearance.playerColors[0].opacity(0.13) : theme.appearance.surface, in: Circle())
                .contentShape(Circle())
        }
    }

    struct ActionButton: ButtonStyle {
        @Environment(\.isEnabled) private var isEnabled
        let theme: InkSeedTheme
        var accent: Color?

        func makeBody(configuration: Configuration) -> some View {
            let colors = theme.appearance
            return configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent != nil && isEnabled ? colors.accentLabel : colors.neutralInk.opacity(isEnabled ? 1 : 0.44))
                .padding(.horizontal, 12)
                .frame(minWidth: 44, minHeight: 44)
                .background(
                    isEnabled ? (accent ?? colors.neutralInk.opacity(0.09)) : colors.neutralInk.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 13)
                )
                .opacity(configuration.isPressed ? 0.76 : 1)
        }
    }
}
