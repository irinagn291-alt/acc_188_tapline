import SwiftUI

struct GlowPanel<Content: View>: View {
    @Environment(\.themePalette) private var palette
    var cornerRadius: CGFloat = Theme.cornerMedium
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(Theme.spaceS)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(palette.accent.opacity(GlowTokens.panelStrokeOpacity), lineWidth: GlowTokens.hairline)
            }
            .shadow(color: palette.accent.opacity(0.12), radius: GlowTokens.glowBlur, y: 2)
    }
}
