import SwiftUI

struct ChallengesView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette

    var body: some View {
        List {
            Section {
                ArcadeBanner(
                    image: .practiceBanner,
                    caption: "Daily and weekly targets",
                    height: 140
                )
                .listRowInsets(EdgeInsets(
                    top: Theme.spaceXS,
                    leading: Theme.spaceS,
                    bottom: Theme.spaceXS,
                    trailing: Theme.spaceS
                ))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            Section("Daily") {
                if let daily = environment.dailyChallenge,
                   let id = daily.trainingIDs.first,
                   let training = environment.training(id: id) {
                    NavigationLink {
                        TrainingDetailView(trainingID: training.id)
                    } label: {
                        HStack(spacing: Theme.spaceS) {
                            RankPlate(rank: daily.requiredRank, size: 44)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(training.name)
                                Text("Reach rank \(daily.requiredRank.displayName)")
                                    .font(Theme.captionFont())
                                    .foregroundStyle(palette.secondaryText)
                                Text(daily.isComplete ? "Complete" : "Expires \(daily.expiresAt.formatted(date: .omitted, time: .shortened))")
                                    .font(Theme.captionFont())
                                    .foregroundStyle(daily.isComplete ? palette.success : palette.warning)
                            }
                        }
                    }
                    .accessibilityHint("Opens the daily challenge drill")
                } else if let training = environment.dailyChallengeTraining() {
                    NavigationLink {
                        TrainingDetailView(trainingID: training.id)
                    } label: {
                        HStack(spacing: Theme.spaceS) {
                            AppImage.category(training.category)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerSmall, style: .continuous))
                                .accessibilityHidden(true)
                            Text(training.name)
                        }
                    }
                } else {
                    Text("Unlock drills to receive a daily challenge.")
                        .foregroundStyle(palette.secondaryText)
                }
            }

            Section("Weekly") {
                if let weekly = environment.weeklyChallenge {
                    ForEach(Array(weekly.trainingIDs.enumerated()), id: \.offset) { index, id in
                        let done = weekly.completedTrainingIDs.contains(id)
                        if let training = environment.training(id: id) {
                            NavigationLink {
                                TrainingDetailView(trainingID: training.id)
                            } label: {
                                HStack {
                                    Text("Day \(index + 1): \(training.name)")
                                    Spacer()
                                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(done ? palette.success : palette.secondaryText)
                                }
                            }
                            .accessibilityLabel("Weekly slot \(index + 1), \(done ? "complete" : "incomplete")")
                        }
                    }
                    Text("Required rank \(weekly.requiredRank.displayName)")
                        .font(Theme.captionFont())
                        .foregroundStyle(palette.secondaryText)
                } else {
                    Text("Weekly grid appears after library unlock.")
                        .foregroundStyle(palette.secondaryText)
                }
            }

            Section("Streak") {
                Text("Current streak \(environment.playerProfile.currentStreakDays) days")
                Text("Longest \(environment.playerProfile.longestStreakDays) days")
            }
        }
        .scrollContentBackground(.hidden)
        .arcadeRootChrome(title: "Challenges", subtitle: "Daily and weekly targets")
        .background(palette.background.ignoresSafeArea())
        .task {
            await environment.progression().ensureChallenges()
            await environment.reloadChallenges()
        }
    }
}
