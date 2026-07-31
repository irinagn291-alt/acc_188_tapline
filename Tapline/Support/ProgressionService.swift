import Foundation

struct SessionCommitResult: Sendable {
    var snapshot: SessionSnapshot
    var newlyUnlocked: [Achievement]
    var suggestion: AdaptiveDifficulty.Suggestion?
    var profile: PlayerProfile
}

@MainActor
final class ProgressionService {
    private let environment: AppEnvironment

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    func commit(snapshot: SessionSnapshot, training: Training?) async throws -> SessionCommitResult {
        var snapshot = snapshot
        var profile = environment.playerProfile
        let sessions = environment.sessions
        let scored = snapshot.result.score > 0 || snapshot.result.hits > 0

        if scored, let training {
            let previousBest = try await sessions.bestScore(trainingID: training.id) ?? 0
            let isPB = snapshot.result.score > previousBest
            snapshot.result.wasPersonalBest = isPB
        }

        if scored {
            profile.experience += snapshot.result.experienceEarned
            profile.level = ScoreEngine.level(forExperience: profile.experience)
            profile.totalSessions += 1
            profile.totalPlaySeconds += snapshot.result.durationSeconds
            if snapshot.result.rank > profile.bestRank {
                profile.bestRank = snapshot.result.rank
            }
            let day = DayNumber.current(now: snapshot.result.startedAt)
            if let last = profile.lastPlayedDay {
                if day == last + 1 {
                    profile.currentStreakDays += 1
                } else if day != last {
                    profile.currentStreakDays = 1
                }
            } else {
                profile.currentStreakDays = 1
            }
            profile.longestStreakDays = max(profile.longestStreakDays, profile.currentStreakDays)
            profile.lastPlayedDay = day
        }

        let previouslyUnlocked = Set(
            (try await environment.achievements.fetchAll())
                .filter { $0.unlockedAt != nil }
                .map(\.id)
        )

        let evaluated = try await commitAtomically(snapshot: snapshot, profile: profile, training: training)

        if scored {
            await updateChallenges(result: snapshot.result, training: training)
        }

        try await environment.trainings.refreshUnlocks(playerLevel: profile.level)
        await environment.reloadTrainings()
        await environment.reloadChallenges()
        environment.playerProfile = profile

        var suggestion: AdaptiveDifficulty.Suggestion?
        if let training {
            let recent = try await sessions.fetchForArchetype(
                training.archetypeID,
                difficulty: training.difficulty,
                limit: 3
            )
            suggestion = AdaptiveDifficulty.suggest(recentRanks: recent.map(\.rank))
        }

        let newlyUnlocked = evaluated.filter { $0.unlockedAt != nil && !previouslyUnlocked.contains($0.id) }
        return SessionCommitResult(
            snapshot: snapshot,
            newlyUnlocked: newlyUnlocked,
            suggestion: suggestion,
            profile: profile
        )
    }

    func ensureChallenges() async {
        let unlocked = environment.cachedTrainings.filter(\.isUnlocked)
        let ids = unlocked.map(\.id)
        guard !ids.isEmpty else { return }

        let day = DayNumber.current()
        if (try? await environment.challenges.fetch(kind: .daily, periodKey: day)) == nil {
            if let trainingID = ChallengeResolver.dailyTrainingID(dayNumber: day, unlockedTrainingIDs: ids) {
                let expires = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
                let challenge = Challenge(
                    id: UUID(),
                    kind: .daily,
                    periodKey: day,
                    trainingIDs: [trainingID],
                    requiredRank: .b,
                    completedTrainingIDs: [],
                    isComplete: false,
                    expiresAt: expires
                )
                try? await environment.challenges.upsert(challenge)
            }
        }

        let week = DayNumber.weekNumber()
        if (try? await environment.challenges.fetch(kind: .weekly, periodKey: week)) == nil {
            let weeklyIDs = ChallengeResolver.weeklyTrainingIDs(weekNumber: week, unlockedTrainingIDs: ids)
            let expires = Date().addingTimeInterval(7 * 86_400)
            let challenge = Challenge(
                id: UUID(),
                kind: .weekly,
                periodKey: week,
                trainingIDs: weeklyIDs,
                requiredRank: .c,
                completedTrainingIDs: [],
                isComplete: false,
                expiresAt: expires
            )
            try? await environment.challenges.upsert(challenge)
        }
    }

    private func updateChallenges(result: SessionResult, training: Training?) async {
        guard let training else { return }
        let day = DayNumber.current(now: result.startedAt)
        if var daily = try? await environment.challenges.fetch(kind: .daily, periodKey: day),
           daily.trainingIDs.contains(training.id),
           result.rank >= daily.requiredRank {
            if !daily.completedTrainingIDs.contains(training.id) {
                daily.completedTrainingIDs.append(training.id)
            }
            daily.isComplete = Set(daily.completedTrainingIDs).isSuperset(of: Set(daily.trainingIDs))
            try? await environment.challenges.upsert(daily)
        }

        let week = DayNumber.weekNumber(now: result.startedAt)
        if var weekly = try? await environment.challenges.fetch(kind: .weekly, periodKey: week),
           weekly.trainingIDs.contains(training.id),
           result.rank >= weekly.requiredRank {
            if !weekly.completedTrainingIDs.contains(training.id) {
                weekly.completedTrainingIDs.append(training.id)
            }
            weekly.isComplete = Set(weekly.completedTrainingIDs).isSuperset(of: Set(weekly.trainingIDs))
            try? await environment.challenges.upsert(weekly)
        }
    }

    private func commitAtomically(
        snapshot: SessionSnapshot,
        profile: PlayerProfile,
        training: Training?
    ) async throws -> [Achievement] {
        let achievements = try await evaluateAchievements(
            latest: snapshot.result,
            training: training,
            profile: profile
        )
        try await environment.database.commitSession(
            snapshot,
            profile: profile,
            achievements: achievements
        )
        return achievements
    }

    private func evaluateAchievements(
        latest: SessionResult,
        training: Training?,
        profile: PlayerProfile
    ) async throws -> [Achievement] {
        let existing = try await environment.achievements.fetchAll()

        var totals = try await environment.sessions.totals()
        totals.rankCounts[latest.rank, default: 0] += 1
        totals.totalHits += latest.hits

        var categoryBest = try await environment.sessions.bestRankByCategory()
        if let category = training?.category, latest.rank > (categoryBest[category] ?? .d) {
            categoryBest[category] = latest.rank
        }

        let weeklyDone = try await environment.challenges.completedWeeklyCount()
        let definitions = try AchievementCatalog.loadBundled()
        let context = AchievementEvaluationContext(
            profile: profile,
            totalHits: totals.totalHits,
            rankCounts: totals.rankCounts,
            categoryBestRank: categoryBest,
            weeklyChallengesCompleted: weeklyDone,
            latest: latest,
            trainingCategory: training?.category
        )
        return AchievementEvaluator.evaluate(
            definitions: definitions,
            existing: existing,
            context: context
        )
    }
}
