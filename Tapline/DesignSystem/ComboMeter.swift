import SwiftUI

struct ComboMeter: View {
    let combo: Int

    @Environment(\.themePalette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            Text("Combo")
                .font(Theme.captionFont())
                .foregroundStyle(palette.secondaryText)
            Text("\(combo)")
                .font(Theme.hudFont())
                .foregroundStyle(combo > 0 ? palette.accent : palette.secondaryText)
                .contentTransition(.numericText())
                .scaleEffect(combo > 0 ? 1 + min(GlowTokens.comboPulse, Double(combo) * 0.01) : 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Combo \(combo)")
    }
}
