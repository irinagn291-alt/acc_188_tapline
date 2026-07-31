import SwiftUI

struct DifficultyRailItem: Identifiable, Hashable {
    let difficulty: Difficulty
    let trainingID: UUID
    let isUnlocked: Bool
    let isCompleted: Bool
    let unlockLevel: Int

    var id: UUID { trainingID }
}

struct DifficultyRail: View {
    let items: [DifficultyRailItem]
    var selected: Difficulty?
    var onSelect: (DifficultyRailItem) -> Void

    @Environment(\.themePalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spaceXS) {
            HStack(spacing: GlowTokens.railGap) {
                ForEach(items) { item in
                    Button {
                        onSelect(item)
                    } label: {
                        VStack(spacing: 4) {
                            Circle()
                                .fill(fill(for: item))
                                .frame(width: GlowTokens.railDot, height: GlowTokens.railDot)
                                .overlay {
                                    Circle()
                                        .strokeBorder(stroke(for: item), lineWidth: selected == item.difficulty ? 2 : 1)
                                }
                            Text(shortLabel(item.difficulty))
                                .font(Theme.captionFont())
                                .foregroundStyle(
                                    item.isUnlocked ? palette.text : palette.secondaryText
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .disabled(!item.isUnlocked)
                    .accessibilityLabel(accessibilityLabel(for: item))
                }
            }

            if let locked = items.first(where: { !$0.isUnlocked && (selected == nil || selected == $0.difficulty) })
                ?? items.first(where: { !$0.isUnlocked }) {
                Text(unlockText(for: locked))
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
            } else if let selectedItem = items.first(where: { $0.difficulty == selected }) {
                Text(selectedItem.isCompleted ? "Cleared" : "Unlocked")
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
            }
        }
    }

    private func shortLabel(_ difficulty: Difficulty) -> String {
        switch difficulty {
        case .beginner: "Beg"
        case .easy: "Easy"
        case .normal: "Norm"
        case .advanced: "Adv"
        case .expert: "Exp"
        case .master: "Mst"
        case .impossible: "Imp"
        }
    }

    private func fill(for item: DifficultyRailItem) -> Color {
        if item.isCompleted { return palette.success.opacity(0.85) }
        if item.isUnlocked { return palette.primary.opacity(0.55) }
        return palette.surface
    }

    private func stroke(for item: DifficultyRailItem) -> Color {
        if selected == item.difficulty { return palette.accent }
        if item.isUnlocked { return palette.primary.opacity(0.5) }
        return palette.secondaryText.opacity(0.4)
    }

    private func unlockText(for item: DifficultyRailItem) -> String {
        "Reach level \(item.unlockLevel) to unlock \(item.difficulty.displayName)"
    }

    private func accessibilityLabel(for item: DifficultyRailItem) -> String {
        if item.isUnlocked {
            return "\(item.difficulty.displayName)\(item.isCompleted ? ", cleared" : "")"
        }
        return "\(item.difficulty.displayName), locked. \(unlockText(for: item))"
    }
}
