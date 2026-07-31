import SwiftUI

struct TrainingDetailView: View {
    let trainingID: UUID

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @Namespace private var drillTransition
    @State private var isFavorite = false
    @State private var bestScore: Int?

    private var training: Training? { environment.training(id: trainingID) }

    var body: some View {
        Group {
            if let training {
                content(training)
            } else {
                Text("Drill not found")
                    .foregroundStyle(palette.secondaryText)
            }
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(training.map(PlainLanguage.exerciseTitle(from:)) ?? "Drill")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            isFavorite = training?.isFavorite ?? false
            if let training {
                bestScore = try? await environment.sessions.bestScore(trainingID: training.id)
            }
        }
    }

    private func content(_ training: Training) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spaceS) {
                hero(training)

                if !training.isUnlocked {
                    Text("Reach level \(Difficulty.unlockLevel(for: training.difficulty)) to unlock this difficulty.")
                        .font(Theme.bodyFont())
                        .foregroundStyle(palette.warning)
                        .padding(Theme.spaceS)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: Theme.cornerMedium))
                }

                parVersusBest(training)

                Text("Parameters")
                    .font(Theme.headlineFont())
                    .foregroundStyle(palette.text)
                    .padding(.top, Theme.spaceXS)

                GlowPanel {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(PlainLanguage.describe(training.parameters), id: \.self) { line in
                            Text("• \(line)")
                                .font(Theme.bodyFont())
                                .foregroundStyle(palette.secondaryText)
                        }
                    }
                }

                Toggle("Favorite", isOn: $isFavorite)
                    .tint(palette.primary)
                    .onChange(of: isFavorite) { newValue in
                        Task {
                            try? await environment.trainings.setFavorite(id: training.id, isFavorite: newValue)
                            await environment.reloadTrainings()
                        }
                    }

                NavigationLink {
                    CountdownView(training: training, mode: .scored, transitionNamespace: drillTransition)
                } label: {
                    Text("Start")
                        .frame(maxWidth: .infinity)
                        .matchedGeometryEffect(id: "drill-start", in: drillTransition)
                }
                .buttonStyle(ArcadeButtonStyle())
                .padding(.top, Theme.spaceS)
                .disabled(!training.isUnlocked)
            }
            .padding(Theme.spaceS)
        }
    }

    private func hero(_ training: Training) -> some View {
        HStack(spacing: Theme.spaceS) {
            AppImage.category(training.category)
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
                .matchedGeometryEffect(id: "drill-art", in: drillTransition)
            VStack(alignment: .leading, spacing: 4) {
                Text(training.category.displayName)
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.accent)
                Text(training.difficulty.displayName)
                    .font(Theme.headlineFont())
                    .foregroundStyle(palette.text)
                Text(training.name)
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
            }
            Spacer()
        }
        .padding(Theme.spaceS)
        .background(GlowTokens.accentWash(for: palette), in: RoundedRectangle(cornerRadius: Theme.cornerMedium))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cornerMedium)
                .strokeBorder(palette.accent.opacity(GlowTokens.panelStrokeOpacity), lineWidth: GlowTokens.hairline)
        }
    }

    private func parVersusBest(_ training: Training) -> some View {
        let par = training.parameters.parScore
        let best = bestScore ?? 0
        let maxValue = max(par, best, 1)
        return GlowPanel {
            VStack(alignment: .leading, spacing: Theme.spaceXS) {
                Text("Par vs your best")
                    .font(Theme.headlineFont())
                    .foregroundStyle(palette.text)
                HStack {
                    Text("Par \(par)")
                        .font(Theme.numeralFont())
                        .foregroundStyle(palette.secondaryText)
                    Spacer()
                    Text(bestScore == nil ? "No best yet" : "Best \(best)")
                        .font(Theme.numeralFont())
                        .foregroundStyle(palette.accent)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.background.opacity(0.6))
                        Capsule()
                            .fill(palette.primary.opacity(0.55))
                            .frame(width: max(4, geo.size.width * CGFloat(par) / CGFloat(maxValue)))
                        Capsule()
                            .fill(palette.accent)
                            .frame(width: max(bestScore == nil ? 0 : 4, geo.size.width * CGFloat(best) / CGFloat(maxValue)))
                            .opacity(0.85)
                    }
                }
                .frame(height: 12)
                .accessibilityLabel("Par \(par), best \(bestScore.map(String.init) ?? "none")")
            }
        }
    }
}
