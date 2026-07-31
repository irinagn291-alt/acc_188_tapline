import SwiftUI

struct EmptyListPlaceholder: View {
    let image: AppImage
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    @Environment(\.themePalette) private var palette

    init(
        image: AppImage,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.image = image
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    private var hasAction: Bool { actionTitle != nil && action != nil }

    var body: some View {
        VStack(spacing: Theme.spaceM) {
            image.image
                .resizable()
                .scaledToFit()
                .frame(width: 180, height: 180)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerMedium, style: .continuous))
                .accessibilityHidden(true)

            VStack(spacing: Theme.spaceXS) {
                Text(title)
                    .font(Theme.headlineFont())
                    .foregroundStyle(palette.text)
                Text(message)
                    .font(Theme.bodyFont())
                    .foregroundStyle(palette.secondaryText)
            }
            .multilineTextAlignment(.center)

            if hasAction, let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.spaceL)
        .accessibilityElement(children: .combine)
    }
}
