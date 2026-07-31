import SwiftUI

struct DrillCard: View {
    let title: String
    var subtitle: String?
    var detail: String?
    var category: TrainingCategory?
    var systemImage: String?
    var artworkSize: CGFloat = 56

    @Environment(\.themePalette) private var palette

    var body: some View {
        HStack(spacing: Theme.spaceS) {
            if let category {
                AppImage.category(category)
                    .resizable()
                    .scaledToFit()
                    .frame(width: artworkSize, height: artworkSize)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cornerSmall, style: .continuous))
                    .accessibilityHidden(true)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(palette.primary)
                    .frame(width: artworkSize, height: artworkSize)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.captionFont())
                        .foregroundStyle(palette.accent)
                }
                Text(title)
                    .font(Theme.headlineFont())
                    .foregroundStyle(palette.text)
                    .lineLimit(2)
                if let detail {
                    Text(detail)
                        .font(Theme.captionFont())
                        .foregroundStyle(palette.secondaryText)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.spaceS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: Theme.cornerMedium))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cornerMedium)
                .strokeBorder(palette.primary.opacity(0.25), lineWidth: GlowTokens.hairline)
        }
    }
}
