import SwiftUI

struct ResultView: View {
    let training: Training?
    let mode: PlayMode
    let snapshot: SessionSnapshot

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @Environment(\.dismiss) private var dismiss

    @State private var committed: SessionCommitResult?
    @State private var commitError: String?
    @State private var isCommitting = false
    @State private var displayedScore = 0

    private var result: SessionResult { committed?.snapshot.result ?? snapshot.result }
    private var par: Int { training?.parameters.parScore ?? 0 }
    private var scored: Bool { mode == .scored }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.spaceM) {
                Text(scored ? "Result" : "Session complete")
                    .font(Theme.titleFont())
                    .foregroundStyle(palette.text)

                if scored {
                    RankPlate(rank: result.rank)

                    Text("\(displayedScore)")
                        .font(Theme.hudFont())
                        .foregroundStyle(palette.accent)
                        .contentTransition(.numericText())
                        .padding(.top, Theme.spaceXS)

                    parBar

                    if result.wasPersonalBest {
                        Text("Personal best")
                            .font(Theme.captionFont())
                            .foregroundStyle(palette.warning)
                    }

                    Text("+\(result.experienceEarned) XP · Level \(committed?.profile.level ?? environment.playerProfile.level)")
                        .font(Theme.headlineFont())
                        .foregroundStyle(palette.primary)

                    if let suggestion = committed?.suggestion {
                        suggestionRow(suggestion)
                    }

                    if let unlocked = committed?.newlyUnlocked, !unlocked.isEmpty {
                        GlowPanel {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Achievements")
                                    .font(Theme.captionFont())
                                    .foregroundStyle(palette.secondaryText)
                                ForEach(unlocked) { item in
                                    Text(item.title)
                                        .foregroundStyle(palette.success)
                                }
                            }
                        }
                    }
                } else {
                    Text("Unscored \(modeLabel)")
                        .font(Theme.headlineFont())
                        .foregroundStyle(palette.secondaryText)
                }

                GlowPanel {
                    metricsGrid
                }

                if let commitError {
                    saveFailureBanner(commitError)
                }

                HStack(spacing: Theme.spaceS) {
                    if let training, scored {
                        NavigationLink("Retry") {
                            CountdownView(training: training, mode: mode)
                        }
                        .buttonStyle(ArcadeButtonStyle())
                    }

                    if let next = nextTraining() {
                        NavigationLink("Next") {
                            CountdownView(training: next, mode: .scored)
                        }
                        .buttonStyle(ArcadeButtonStyle(prominent: false))
                    }

                    Button("Done") { dismiss() }
                        .buttonStyle(ArcadeButtonStyle(prominent: false))
                        .disabled(isCommitting)
                }
                .padding(.top, Theme.spaceS)
            }
            .padding(Theme.spaceM)
        }
        .background {
            GlowTokens.atmosphere(for: palette).ignoresSafeArea()
        }
        .navigationTitle("Result")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await commit()
            await animateScore()
        }
    }

    private func animateScore() async {
        let target = result.score
        guard target > 0 else {
            displayedScore = target
            return
        }
        displayedScore = 0
        let steps = 18
        for step in 1...steps {
            try? await Task.sleep(nanoseconds: 30_000_000)
            withAnimation(.easeOut(duration: 0.05)) {
                displayedScore = target * step / steps
            }
        }
        withAnimation(.easeOut(duration: 0.1)) {
            displayedScore = target
        }
    }

    private func saveFailureBanner(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.spaceS) {
            Text("This session was not saved")
                .font(Theme.headlineFont())
                .foregroundStyle(palette.warning)
            Text(message)
                .font(Theme.captionFont())
                .foregroundStyle(palette.secondaryText)
            Button("Try again") {
                Task { await commit() }
            }
            .buttonStyle(ArcadeButtonStyle())
            .disabled(isCommitting)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerMedium))
    }

    private func suggestionRow(_ suggestion: AdaptiveDifficulty.Suggestion) -> some View {
        let text: String
        switch suggestion {
        case .stepUp: text = "Looking strong — try a harder difficulty next."
        case .stepDown: text = "Consider stepping down a difficulty for cleaner reps."
        }
        return NavigationLink {
            if let training {
                LibraryView(initialCategory: training.category)
            } else {
                LibraryView()
            }
        } label: {
            Text(text)
                .font(Theme.bodyFont())
                .foregroundStyle(palette.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cornerMedium))
        }
        .accessibilityHint("Opens the library to change difficulty")
    }

    private var parBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Par \(par)")
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                Text(String(format: "%.0f%%", par > 0 ? Double(result.score) / Double(par) * 100 : 0))
                    .font(Theme.numeralFont())
                    .foregroundStyle(palette.secondaryText)
            }
            GeometryReader { geo in
                let ratio = par > 0 ? min(1.6, Double(result.score) / Double(par)) / 1.6 : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.surface)
                    Capsule()
                        .fill(palette.primary)
                        .frame(width: max(4, geo.size.width * ratio))
                    Rectangle()
                        .fill(palette.accent)
                        .frame(width: 2, height: 14)
                        .offset(x: geo.size.width * (1.0 / 1.6) - 1)
                }
            }
            .frame(height: 12)
            .accessibilityLabel("Par comparison")
        }
    }

    private var metricsGrid: some View {
        VStack(alignment: .leading, spacing: Theme.spaceS) {
            metric("Accuracy", String(format: "%.0f%%", result.accuracy))
            metric("Avg reaction", String(format: "%.0f ms", result.averageReactionMs))
            metric("Best reaction", String(format: "%.0f ms", result.bestReactionMs))
            metric("Stability", String(format: "%.0f", result.stability))
            if let rhythm = result.rhythmAccuracy {
                metric("Rhythm", String(format: "%.0f%%", rhythm))
            }
            metric("Endurance", String(format: "%.2f", result.enduranceRatio))
            metric("Max combo", "\(result.maxCombo)")
            metric("Hits / misses", "\(result.hits) / \(result.misses)")
            metric("Decoys / expired", "\(result.decoyHits) / \(result.expiredTargets)")
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(Theme.bodyFont())
                .foregroundStyle(palette.secondaryText)
            Spacer()
            Text(value)
                .font(Theme.numeralFont())
                .foregroundStyle(palette.text)
        }
        .accessibilityElement(children: .combine)
    }

    private var modeLabel: String {
        switch mode {
        case .scored: "session"
        case .warmup: "warm-up"
        case .freePractice: "free practice"
        case .calibration: "calibration"
        }
    }

    private func nextTraining() -> Training? {
        guard let training else { return nil }
        let same = environment.cachedTrainings.filter {
            $0.isUnlocked && $0.category == training.category && $0.id != training.id
        }
        return same.first
    }

    private func commit() async {
        guard mode == .scored, committed == nil, !isCommitting else { return }
        isCommitting = true
        commitError = nil
        do {
            let result = try await environment.progression().commit(snapshot: snapshot, training: training)
            committed = result
            if result.snapshot.result.wasPersonalBest {
                environment.haptics.personalBest()
            }
            environment.audio.playFinish()
        } catch {
            commitError = error.localizedDescription
        }
        isCommitting = false
    }
}
