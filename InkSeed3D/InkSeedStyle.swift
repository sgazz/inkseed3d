import SwiftUI

enum InkSeedTheme: String, CaseIterable {
    case dark, neon, light, cartoon

    var title: String { rawValue.capitalized }
    var colorScheme: ColorScheme { self == .light || self == .cartoon ? .light : .dark }

    var appearance: InkSeedAppearance {
        switch self {
        case .dark: .dark
        case .neon: .neon
        case .light: .light
        case .cartoon: .cartoon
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

    static let cartoon = Self(
        background: rgb(0xFFF0CF), surface: rgb(0xFFF9E9), paintSurface: rgb(0xFFDDAF),
        boardTop: rgb(0xD0F4EE), boardBottom: rgb(0x98DADD), boardLight: rgb(0xFFFBDD),
        paintTop: rgb(0xFFF0C4), paintBottom: rgb(0xFFB883), paintLight: rgb(0xFFF9D9),
        playerColors: [rgb(0x243DD6), rgb(0xBA294C)], glass: rgb(0x366381),
        rimReflection: rgb(0x283457), inkContrast: rgb(0xFFF9E9), neutralInk: rgb(0x283457), accentLabel: .white
    )

    fileprivate static func rgb(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 255) / 255,
              green: Double((value >> 8) & 255) / 255,
              blue: Double(value & 255) / 255)
    }
}

enum InkSeedStyle {
    private static let paintSwatches: [(String, UInt32)] = [
        ("Jade", 0x00B87D), ("Sunflower", 0xFFD326), ("Tangerine", 0xFF8B16),
        ("Scarlet", 0xF44343), ("Coral", 0xFF687D), ("Hot Pink", 0xF53D9A),
        ("Magenta", 0xD42BC2), ("Violet", 0x9750F7), ("Indigo", 0x554FE8),
        ("Cobalt", 0x216CF5), ("Sky Blue", 0x18A9FF), ("Cyan", 0x00D5E7),
        ("Teal", 0x008F98), ("Emerald", 0x159B46), ("Lime", 0x8AD51E),
        ("Gold", 0xE6A825)
    ]
    static let paintPalette: [(name: String, color: Color)] = paintSwatches.map { name, hex in
        (name, InkSeedAppearance.rgb(hex))
    }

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
                    ), lineWidth: theme == .cartoon ? 2 : 1)
                }
                .background(
                    shape.fill(.black.opacity(0.20))
                        .shadow(color: .black.opacity(theme.colorScheme == .light ? 0.16 : 0.38), radius: 12, y: 8)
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
