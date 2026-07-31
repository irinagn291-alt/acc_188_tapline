import SwiftUI

struct PracticeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @StateObject private var viewModel = PracticeViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spaceM) {
                ArcadeBanner(
                    image: .practiceBanner,
                    caption: "Pick a drill and climb the ranks",
                    height: 160
                )
                .padding(.horizontal, Theme.spaceS)

                VStack(alignment: .leading, spacing: Theme.spaceM) {
                    if let recommended = viewModel.recommended {
                        NavigationLink {
                            TrainingDetailView(trainingID: recommended.id)
                        } label: {
                            DrillCard(
                                title: recommended.name,
                                subtitle: "Recommended",
                                detail: recommended.category.displayName,
                                category: recommended.category,
                                artworkSize: 72
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    if let daily = viewModel.daily {
                        NavigationLink {
                            TrainingDetailView(trainingID: daily.id)
                        } label: {
                            DrillCard(
                                title: daily.name,
                                subtitle: "Daily challenge",
                                detail: "Reach rank B",
                                category: daily.category,
                                artworkSize: 72
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    NavigationLink {
                        LibraryView()
                    } label: {
                        DrillCard(title: "Drill library", systemImage: "books.vertical")
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        WarmupStubView()
                    } label: {
                        DrillCard(title: "Warm-up", systemImage: "flame")
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        FreePracticeView()
                    } label: {
                        DrillCard(title: "Free practice", systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(.plain)

                    Text("Categories")
                        .font(Theme.headlineFont())
                        .foregroundStyle(palette.text)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Theme.spaceS) {
                        ForEach(TrainingCategory.allCases, id: \.self) { category in
                            NavigationLink {
                                LibraryView(initialCategory: category)
                            } label: {
                                DrillCard(
                                    title: category.displayName,
                                    detail: "\(viewModel.count(for: category)) drills",
                                    category: category,
                                    artworkSize: 64
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(category.displayName) drills")
                        }
                    }
                }
                .padding(.horizontal, Theme.spaceS)
            }
            .padding(.vertical, Theme.spaceS)
        }
        .background {
            GlowTokens.atmosphere(for: palette).ignoresSafeArea()
        }
        .arcadeRootChrome(title: "Practice", subtitle: "Recommended drills and categories")
        .task { viewModel.reload(using: environment) }
        .onAppear { viewModel.reload(using: environment) }
    }
}

@MainActor
final class PracticeViewModel: ObservableObject {
    @Published var recommended: Training?
    @Published var daily: Training?
    @Published private(set) var trainings: [Training] = []

    func reload(using environment: AppEnvironment) {
        trainings = environment.cachedTrainings
        recommended = environment.recommendedTraining()
        daily = environment.dailyChallengeTraining()
    }

    func count(for category: TrainingCategory) -> Int {
        trainings.filter { $0.category == category }.count
    }
}

struct WarmupStubView: View {
    @Environment(\.themePalette) private var palette

    var body: some View {
        VStack(spacing: Theme.spaceS) {
            Text("Warm-up")
                .font(Theme.titleFont())
            Text("Fixed 60-second mixed drill. Scoring arrives with the game engine.")
                .font(Theme.bodyFont())
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .padding()
            NavigationLink {
                CountdownView(training: nil, mode: .warmup)
            } label: {
                Text("Start")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ArcadeButtonStyle())
            .padding(.horizontal, Theme.spaceM)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Warm-up")
    }
}
