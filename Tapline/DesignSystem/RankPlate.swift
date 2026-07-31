import SwiftUI

struct RankPlate: View {
    let rank: Rank
    var size: CGFloat = GlowTokens.rankPlateSize

    @Environment(\.themePalette) private var palette

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.rankColor(rank).opacity(0.22))
                .blur(radius: GlowTokens.glowBlur)
                .frame(width: size * 1.15, height: size * 1.15)
            AppImage.rank(rank)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        }
        .accessibilityLabel("Rank \(rank.displayName)")
        .accessibilityAddTraits(.isImage)
        .overlay(alignment: .bottom) {
            Text(rank.displayName)
                .font(Theme.captionFont())
                .foregroundStyle(palette.text)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(palette.surface.opacity(0.9), in: Capsule())
                .offset(y: 6)
        }
    }
}
