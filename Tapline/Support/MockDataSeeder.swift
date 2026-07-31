import Foundation

#if DEBUG
enum MockDataSeeder {
    @MainActor
    static func seedIfNeeded(environment: AppEnvironment) async throws {
        let sessionCount = (try? await environment.sessions.count()) ?? 0
        guard sessionCount == 0 else { return }

        UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.didSeedMockData)

        let calendar = Calendar.current
        let now = Date()
        func daysAgo(_ days: Int, hours: Int = 0) -> Date {
            calendar.date(byAdding: .day, value: -days, to: now)?
                .addingTimeInterval(TimeInterval(-hours * 3600)) ?? now
        }

        var trainings = environment.cachedTrainings
        if trainings.isEmpty {
            trainings = (try? await environment.trainings.fetchAll()) ?? []
        }
        guard !trainings.isEmpty else { return }

        let unlocked = trainings.filter(\.isUnlocked)
        let pool = unlocked.isEmpty ? trainings : unlocked

        struct Spec {
            var daysAgo: Int
            var category: TrainingCategory?
            var difficulty: Difficulty?
            var scoreFactor: Double
            var withSamples: Bool
        }

        let specs: [Spec] = [
            .init(daysAgo: 55, category: .reaction, difficulty: .beginner, scoreFactor: 0.55, withSamples: false),
            .init(daysAgo: 52, category: .precision, difficulty: .easy, scoreFactor: 0.8, withSamples: false),
            .init(daysAgo: 48, category: .rhythm, difficulty: .normal, scoreFactor: 0.85, withSamples: false),
            .init(daysAgo: 45, category: .tracking, difficulty: .normal, scoreFactor: 1.0, withSamples: false),
            .init(daysAgo: 42, category: .control, difficulty: .easy, scoreFactor: 0.6, withSamples: false),
            .init(daysAgo: 38, category: .sequence, difficulty: .normal, scoreFactor: 0.78, withSamples: false),
            .init(daysAgo: 35, category: .endurance, difficulty: .normal, scoreFactor: 0.98, withSamples: false),
            .init(daysAgo: 32, category: .mixed, difficulty: .advanced, scoreFactor: 0.82, withSamples: false),
            .init(daysAgo: 28, category: .reaction, difficulty: .normal, scoreFactor: 1.05, withSamples: false),
            .init(daysAgo: 25, category: .precision, difficulty: .advanced, scoreFactor: 1.2, withSamples: false),
            .init(daysAgo: 22, category: .rhythm, difficulty: .easy, scoreFactor: 0.75, withSamples: false),
            .init(daysAgo: 18, category: .tracking, difficulty: .normal, scoreFactor: 1.1, withSamples: false),
            .init(daysAgo: 15, category: .control, difficulty: .normal, scoreFactor: 0.58, withSamples: false),
            .init(daysAgo: 12, category: .sequence, difficulty: .advanced, scoreFactor: 0.88, withSamples: false),
            .init(daysAgo: 10, category: .endurance, difficulty: .easy, scoreFactor: 1.0, withSamples: false),
            .init(daysAgo: 8, category: .reaction, difficulty: .advanced, scoreFactor: 1.25, withSamples: true),
            .init(daysAgo: 6, category: .precision, difficulty: .normal, scoreFactor: 1.08, withSamples: true),
            .init(daysAgo: 5, category: .mixed, difficulty: .normal, scoreFactor: 0.9, withSamples: false),
            .init(daysAgo: 4, category: .rhythm, difficulty: .normal, scoreFactor: 1.02, withSamples: true),
            .init(daysAgo: 3, category: .tracking, difficulty: .advanced, scoreFactor: 1.18, withSamples: true),
            .init(daysAgo: 2, category: .control, difficulty: .easy, scoreFactor: 0.8, withSamples: false),
            .init(daysAgo: 1, category: .reaction, difficulty: .normal, scoreFactor: 1.4, withSamples: true),
            .init(daysAgo: 0, category: .precision, difficulty: .normal, scoreFactor: 1.05, withSamples: true)
        ]

        var totalXP = 0
        var bestRank: Rank = .d
        var totalSeconds: Double = 0

        for (index, spec) in specs.enumerated() {
            let training = pool.first {
                (spec.category == nil || $0.category == spec.category)
                    && (spec.difficulty == nil || $0.difficulty == spec.difficulty)
                    && $0.isUnlocked
            } ?? pool[index % pool.count]

            let par = max(training.parameters.parScore, 100)
            let score = max(20, Int(Double(par) * spec.scoreFactor))
            let rank = ScoreEngine.rank(sessionScore: score, parScore: par)
            let hits = max(8, Int(Double(training.parameters.targetCount) * min(spec.scoreFactor, 1.2)))
            let misses = max(0, Int(Double(hits) * (1.1 - min(spec.scoreFactor, 1.0))))
            let duration = Double(training.parameters.durationSeconds)
            let xp = ScoreEngine.experienceEarned(sessionScore: score, rank: rank)
            let sessionID = UUID()
            let startedAt = daysAgo(spec.daysAgo, hours: index % 5)

            var samples: [HitSample] = []
            if spec.withSamples {
                for sampleIndex in 0..<min(12, hits) {
                    samples.append(
                        HitSample(
                            id: UUID(),
                            sessionID: sessionID,
                            elapsed: Double(sampleIndex) * (duration / 12),
                            reactionMs: 220 + Double(sampleIndex % 5) * 18,
                            offsetFromCenter: Double(sampleIndex % 4) * 0.04,
                            beatOffsetMs: training.category == .rhythm ? Double(sampleIndex % 3) * 12 : nil,
                            kind: .hit
                        )
                    )
                }
            }

            let result = SessionResult(
                id: sessionID,
                trainingID: training.id,
                startedAt: startedAt,
                durationSeconds: duration,
                score: score,
                hits: hits,
                misses: misses,
                decoyHits: index % 3,
                expiredTargets: max(0, misses / 3),
                accuracy: Double(hits) / Double(max(hits + misses, 1)),
                averageReactionMs: 260 - Double(index % 8) * 6,
                bestReactionMs: 180,
                stability: 70 + Double(index % 20),
                rhythmAccuracy: training.category == .rhythm ? 78 + Double(index % 15) : nil,
                enduranceRatio: 0.85 + Double(index % 10) / 100,
                maxCombo: 8 + index % 20,
                rank: rank,
                experienceEarned: xp,
                wasPersonalBest: index % 4 == 0
            )

            try await environment.sessions.insert(SessionSnapshot(result: result, samples: samples))
            totalXP += xp
            totalSeconds += duration
            if rank > bestRank { bestRank = rank }
        }

        let targetLevel = 9
        let targetXP = max(totalXP, ScoreEngine.cumulativeXP(level: targetLevel) + 200)
        let profile = PlayerProfile(
            level: ScoreEngine.level(forExperience: targetXP),
            experience: targetXP,
            totalSessions: specs.count,
            totalPlaySeconds: totalSeconds,
            bestRank: max(bestRank, .s),
            currentStreakDays: 4,
            longestStreakDays: 9,
            lastPlayedDay: DayNumber.current()
        )
        try await environment.profile.save(profile)
        environment.playerProfile = profile
        try await environment.trainings.refreshUnlocks(playerLevel: profile.level)

        let favorites = pool.filter { $0.difficulty == .normal }.prefix(4)
        for training in favorites {
            try await environment.trainings.setFavorite(id: training.id, isFavorite: true)
        }

        let programTrainings = Array(pool.filter { $0.difficulty == .normal || $0.difficulty == .easy }.prefix(4))
        if programTrainings.count >= 3 {
            try await environment.programs.upsert(
                CustomProgram(
                    id: UUID(),
                    name: "Evening focus loop",
                    trainingIDs: programTrainings.map(\.id),
                    restBetweenSeconds: 20,
                    createdAt: daysAgo(7),
                    lastRunAt: daysAgo(1)
                )
            )
        }

        var achievements = (try? await environment.achievements.fetchAll()) ?? []
        let unlockIDs: Set<String> = ["sessions-10", "level-5", "rank-first-s", "combo-25"]
        for index in achievements.indices {
            if unlockIDs.contains(achievements[index].id) {
                achievements[index].unlockedAt = daysAgo(10 - index % 5)
                achievements[index].progress = 1
            } else if achievements[index].id == "sessions-50" {
                achievements[index].progress = Double(specs.count) / 50
            } else if achievements[index].id == "level-12" {
                achievements[index].progress = Double(profile.level) / 12
            }
        }
        try await environment.achievements.upsert(achievements)

        await environment.progression().ensureChallenges()
        if var daily = try? await environment.challenges.fetch(kind: .daily, periodKey: DayNumber.current()),
           let first = daily.trainingIDs.first {
            daily.completedTrainingIDs = [first]
            daily.isComplete = false
            try await environment.challenges.upsert(daily)
        }
        if var weekly = try? await environment.challenges.fetch(kind: .weekly, periodKey: DayNumber.weekNumber()) {
            let partial = Array(weekly.trainingIDs.prefix(max(1, weekly.trainingIDs.count / 2)))
            weekly.completedTrainingIDs = partial
            weekly.isComplete = false
            try await environment.challenges.upsert(weekly)
        }

        UserDefaults.standard.set(true, forKey: UserDefaultsKeys.didSeedMockData)
        UserDefaults.standard.set(true, forKey: UserDefaultsKeys.onboardingCompleted)
    }
}
#endif
