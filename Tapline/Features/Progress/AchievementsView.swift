import SwiftUI

struct AchievementsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var rows: [Achievement] = []

    var body: some View {
        List {
            if rows.isEmpty {
                EmptyListPlaceholder(
                    image: .emptyAchievements,
                    title: "No achievements yet",
                    message: "Play sessions to unlock badges and track progress."
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(rows) { row in
                    HStack(spacing: Theme.spaceS) {
                        ZStack {
                            Circle()
                                .stroke(palette.primary.opacity(0.3), lineWidth: 4)
                            Circle()
                                .trim(from: 0, to: row.progress)
                                .stroke(palette.primary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Image(systemName: row.unlockedAt == nil ? "lock.fill" : "checkmark")
                                .foregroundStyle(row.unlockedAt == nil ? palette.secondaryText : palette.success)
                        }
                        .frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.title)
                                .foregroundStyle(palette.text)
                            Text(row.detail)
                                .font(Theme.captionFont())
                                .foregroundStyle(palette.secondaryText)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(row.title), \(Int(row.progress * 100)) percent")
                }
            }
        }
        .navigationTitle("Achievements")
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .task {
            rows = (try? await environment.achievements.fetchAll()) ?? environment.cachedAchievements
        }
    }
}
