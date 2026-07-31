import SwiftUI

struct ArcadeButtonStyle: ButtonStyle {
    @Environment(\.themePalette) private var palette
    @Environment(\.isEnabled) private var isEnabled
    var prominent: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headlineFont())
            .padding(.horizontal, Theme.spaceM)
            .padding(.vertical, Theme.spaceS)
            .frame(minWidth: 88)
            .foregroundStyle(prominent ? Color.white : palette.accent)
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerMedium)
                    .fill(prominent ? palette.primary : palette.surface)
            )
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cornerMedium)
                    .strokeBorder(
                        palette.accent.opacity(configuration.isPressed ? 0.8 : GlowTokens.panelStrokeOpacity),
                        lineWidth: GlowTokens.hairline
                    )
            }
            .shadow(
                color: palette.accent.opacity(configuration.isPressed || !isEnabled ? 0 : 0.25),
                radius: GlowTokens.glowBlur,
                y: 2
            )
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.transition, value: configuration.isPressed)
    }
}
