import SwiftUI

enum GlowTokens {
    static let hairline: CGFloat = 1
    static let panelStrokeOpacity: Double = 0.35
    static let glowBlur: CGFloat = 10
    static let glowOpacity: Double = 0.45
    static let railDot: CGFloat = 10
    static let railGap: CGFloat = 6
    static let comboPulse: Double = 0.18
    static let radarRings = 4
    static let rankPlateSize: CGFloat = 112

    static func atmosphere(for palette: ThemePalette) -> LinearGradient {
        LinearGradient(
            colors: [
                palette.background,
                palette.primary.opacity(0.18),
                palette.background
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func accentWash(for palette: ThemePalette) -> LinearGradient {
        LinearGradient(
            colors: [palette.accent.opacity(0.55), palette.primary.opacity(0.25)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
