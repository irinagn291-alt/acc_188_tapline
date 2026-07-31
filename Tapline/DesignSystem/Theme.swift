import SwiftUI

struct ThemePalette: Hashable, Sendable {
    let id: ThemeID
    let primary: Color
    let background: Color
    let surface: Color
    let text: Color
    let secondaryText: Color
    let accent: Color
    let success: Color
    let warning: Color
    let error: Color
    let target: Color
    let decoy: Color
    let targetGlowRadius: CGFloat
    let targetGlowOpacity: Double

    static let midnight = ThemePalette(
        id: .midnight,
        primary: Color(hex: 0x3A86FF),
        background: Color(hex: 0x121212),
        surface: Color(hex: 0x1E1E1E),
        text: Color(hex: 0xFFFFFF),
        secondaryText: Color(hex: 0xD0D0D0),
        accent: Color(hex: 0x00E5FF),
        success: Color(hex: 0x4CAF50),
        warning: Color(hex: 0xFFC107),
        error: Color(hex: 0xF44336),
        target: Color(hex: 0x3A86FF),
        decoy: Color(hex: 0xF44336),
        targetGlowRadius: 6,
        targetGlowOpacity: 0.4
    )

    static let neon = ThemePalette(
        id: .neon,
        primary: Color(hex: 0xFF2E97),
        background: Color(hex: 0x08060F),
        surface: Color(hex: 0x150F24),
        text: Color(hex: 0xF5F0FF),
        secondaryText: Color(hex: 0x9A8CB8),
        accent: Color(hex: 0x00FFC6),
        success: Color(hex: 0x00FFC6),
        warning: Color(hex: 0xFFD166),
        error: Color(hex: 0xFF3860),
        target: Color(hex: 0x00FFC6),
        decoy: Color(hex: 0xFF2E97),
        targetGlowRadius: 12,
        targetGlowOpacity: 0.6
    )

    static let paper = ThemePalette(
        id: .paper,
        primary: Color(hex: 0x1F2933),
        background: Color(hex: 0xFAF9F6),
        surface: Color(hex: 0xFFFFFF),
        text: Color(hex: 0x101720),
        secondaryText: Color(hex: 0x5A6472),
        accent: Color(hex: 0x0B7285),
        success: Color(hex: 0x2B8A3E),
        warning: Color(hex: 0xB26A00),
        error: Color(hex: 0xC92A2A),
        target: Color(hex: 0x1F2933),
        decoy: Color(hex: 0xC92A2A),
        targetGlowRadius: 0,
        targetGlowOpacity: 0
    )

    static func palette(for id: ThemeID) -> ThemePalette {
        switch id {
        case .midnight: .midnight
        case .neon: .neon
        case .paper: .paper
        }
    }
}

enum Theme {
    static let cornerSmall: CGFloat = 10
    static let cornerMedium: CGFloat = 16
    static let cornerLarge: CGFloat = 24

    static let spaceXS: CGFloat = 8
    static let spaceS: CGFloat = 16
    static let spaceM: CGFloat = 24
    static let spaceL: CGFloat = 40

    static func titleFont() -> Font { .title2.weight(.bold) }
    static func headlineFont() -> Font { .headline.weight(.semibold) }
    static func bodyFont() -> Font { .body }
    static func captionFont() -> Font { .caption.weight(.medium) }
    static func hudFont() -> Font { .headline.weight(.semibold).monospacedDigit() }
    static func numeralFont() -> Font { .body.monospacedDigit().weight(.semibold) }

    static let transition = Animation.easeOut(duration: 0.25)

    static func rankColor(_ rank: Rank) -> Color {
        switch rank {
        case .d: Color(hex: 0x9E9E9E)
        case .c: Color(hex: 0x8BC34A)
        case .b: Color(hex: 0x4CAF50)
        case .a: Color(hex: 0x03A9F4)
        case .s: Color(hex: 0x3A86FF)
        case .ss: Color(hex: 0x9C27B0)
        case .sss: Color(hex: 0xFFD700)
        }
    }
}

@MainActor
final class ThemeManager: ObservableObject {
    @Published private(set) var palette: ThemePalette

    init(themeID: ThemeID = .midnight) {
        palette = .palette(for: themeID)
        ArcadeChrome.configure(for: themeID)
    }

    func apply(_ id: ThemeID) {
        palette = .palette(for: id)
        ArcadeChrome.configure(for: id)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

private struct ThemePaletteKey: EnvironmentKey {
    static let defaultValue = ThemePalette.midnight
}

extension EnvironmentValues {
    var themePalette: ThemePalette {
        get { self[ThemePaletteKey.self] }
        set { self[ThemePaletteKey.self] = newValue }
    }
}
