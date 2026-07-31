import Foundation
import Testing
@testable import Tapline

private enum Fixture {
    static func database() async throws -> SQLiteStore {
        let database = try SQLiteStore(inMemory: true)
        try await Migrator.migrate(database)
        return database
    }

    static func parameters(parScore: Int = 1_000) -> TrainingParameters {
        TrainingParameters(
            durationSeconds: 60,
            targetCount: 3,
            targetDiameter: 60,
            targetLifetime: 2,
            spawnIntervalMin: 0.4,
            spawnIntervalMax: 0.6,
            movement: .still,
            movementSpeed: 0,
            movementAmplitude: 0,
            movementPeriod: 1,
            shrinkRatePerSecond: 0,
            decoyRatio: 0,
            sequenceLength: 1,
            beatInterval: nil,
            beatToleranceSeconds: 0.08,
            requiresHold: false,
            holdDurationSeconds: 0,
            requiresSwipe: false,
            swipeDirection: nil,
            parScore: parScore
        )
    }

    static func training(
        id: UUID = UUID(),
        category: TrainingCategory = .precision,
        difficulty: Difficulty = .normal
    ) -> Training {
        Training(
            id: id,
            archetypeID: "archetype-\(category.rawValue)",
            name: "Drill \(difficulty.rawValue)",
            category: category,
            difficulty: difficulty,
            parameters: parameters(),
            isFavorite: false,
            isUnlocked: true
        )
    }

    static func result(
        trainingID: UUID,
        score: Int = 900,
        hits: Int = 20,
        rank: Rank = .a,
        rhythmAccuracy: Double? = nil,
        startedAt: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> SessionResult {
        SessionResult(
            id: UUID(),
            trainingID: trainingID,
            startedAt: startedAt,
            durationSeconds: 60,
            score: score,
            hits: hits,
            misses: 2,
            decoyHits: 0,
            expiredTargets: 1,
            accuracy: 85,
            averageReactionMs: 320,
            bestReactionMs: 240,
            stability: 70,
            rhythmAccuracy: rhythmAccuracy,
            enduranceRatio: 1,
            maxCombo: 12,
            rank: rank,
            experienceEarned: 120,
            wasPersonalBest: false
        )
    }

    static func snapshot(
        trainingID: UUID,
        score: Int = 900,
        hits: Int = 20,
        rank: Rank = .a,
        startedAt: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> SessionSnapshot {
        let result = result(
            trainingID: trainingID,
            score: score,
            hits: hits,
            rank: rank,
            startedAt: startedAt
        )
        return SessionSnapshot(
            result: result,
            samples: [
                HitSample(
                    id: UUID(),
                    sessionID: result.id,
                    elapsed: 1.2,
                    reactionMs: 300,
                    offsetFromCenter: 0.2,
                    beatOffsetMs: nil,
                    kind: .hit
                )
            ]
        )
    }
}

extension SQLiteStore {
    func nestedProfileAndSessionForTests(level: Int, snapshot: SessionSnapshot) throws {
        try withTransaction {
            var profile = try fetchPlayerProfile()
            profile.level = level
            try savePlayerProfile(profile)
            try withTransaction {
                try insertSession(snapshot)
            }
        }
    }

    func nestedLevelUpdateRecoveringFromInnerFailureForTests(
        outerLevel: Int,
        innerLevel: Int
    ) throws {
        try withTransaction {
            try run("UPDATE player_profile SET level = ? WHERE id = 1;") {
                try $0.bind(outerLevel, at: 1)
            }
            do {
                try withTransaction {
                    try run("UPDATE player_profile SET level = ? WHERE id = 1;") {
                        try $0.bind(innerLevel, at: 1)
                    }
                    throw StoreFault.notOpen
                }
            } catch {}
        }
    }

    func nestedLevelUpdateFailingOuterForTests(innerLevel: Int) throws {
        try withTransaction {
            try withTransaction {
                try run("UPDATE player_profile SET level = ? WHERE id = 1;") {
                    try $0.bind(innerLevel, at: 1)
                }
            }
            throw StoreFault.notOpen
        }
    }
}

struct NestedTransactionTests {
    @Test func aNestedTransactionCommitsBothLevels() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])

        try await database.nestedProfileAndSessionForTests(
            level: 4,
            snapshot: Fixture.snapshot(trainingID: training.id)
        )

        #expect(try await database.sessionCount() == 1)
        #expect(try await database.fetchPlayerProfile().level == 4)
    }

    @Test func anInnerFailureRollsBackOnlyToItsSavepoint() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])

        try await database.nestedLevelUpdateRecoveringFromInnerFailureForTests(
            outerLevel: 7,
            innerLevel: 9
        )

        #expect(try await database.fetchPlayerProfile().level == 7)
    }

    @Test func anOuterFailureRollsBackEverything() async throws {
        let database = try await Fixture.database()

        await #expect(throws: StoreFault.self) {
            try await database.nestedLevelUpdateFailingOuterForTests(innerLevel: 5)
        }

        #expect(try await database.fetchPlayerProfile().level == 1)
    }
}

struct ProgressionCommitTests {
    @Test func resultProfileAndAchievementsCommitInOneTransaction() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])
        let definitions = [
            AchievementDefinition(
                id: "first-session",
                title: "First session",
                detail: "Finish a session",
                condition: .totalSessions(1)
            )
        ]
        try await AchievementRepository(database: database).seedIfNeeded(definitions)

        var profile = try await PlayerProfileRepository(database: database).fetch()
        profile.level = 3
        profile.experience = 400
        profile.totalSessions = 1

        let evaluated = AchievementEvaluator.evaluate(
            definitions: definitions,
            existing: try await AchievementRepository(database: database).fetchAll(),
            context: AchievementEvaluationContext(
                profile: profile,
                totalHits: 20,
                rankCounts: [.a: 1],
                categoryBestRank: [.precision: .a],
                weeklyChallengesCompleted: 0,
                latest: Fixture.result(trainingID: training.id),
                trainingCategory: .precision
            )
        )

        try await database.commitSession(
            Fixture.snapshot(trainingID: training.id),
            profile: profile,
            achievements: evaluated
        )

        #expect(try await database.sessionCount() == 1)
        #expect(try await database.fetchPlayerProfile().level == 3)
        let stored = try await AchievementRepository(database: database).fetchAll()
        #expect(stored.first?.unlockedAt != nil)
    }

    @Test func aFailedCommitLeavesNoPartialSession() async throws {
        let database = try await Fixture.database()
        let orphan = Fixture.snapshot(trainingID: UUID())
        var profile = try await PlayerProfileRepository(database: database).fetch()
        profile.level = 8

        do {
            try await database.commitSession(orphan, profile: profile, achievements: [])
            Issue.record("Expected the commit to fail on the missing training row")
        } catch {}

        #expect(try await database.sessionCount() == 0)
        #expect(try await database.fetchPlayerProfile().level == 1)
    }
}

struct TrainingUnlockTests {
    @Test func refreshingUnlocksUpdatesEveryDifficultyInOnePass() async throws {
        let database = try await Fixture.database()
        let repository = TrainingRepository(database: database)
        let archetypes = try LibraryGenerator.loadBundledArchetypes()
        try await repository.generateLibraryIfNeeded(archetypes: archetypes, playerLevel: 1)

        try await repository.refreshUnlocks(playerLevel: 5)

        let all = try await repository.fetchAll()
        for training in all {
            let expected = 5 >= Difficulty.unlockLevel(for: training.difficulty)
            #expect(training.isUnlocked == expected)
        }
        #expect(all.contains { $0.difficulty == .advanced && $0.isUnlocked })
        #expect(all.contains { $0.difficulty == .expert && !$0.isUnlocked })
    }

    @Test func refreshingUnlocksAtHighLevelOpensEverything() async throws {
        let database = try await Fixture.database()
        let repository = TrainingRepository(database: database)
        try await repository.generateLibraryIfNeeded(
            archetypes: try LibraryGenerator.loadBundledArchetypes(),
            playerLevel: 1
        )

        try await repository.refreshUnlocks(playerLevel: 40)

        let unlocked = try await repository.fetchUnlockedIDs()
        #expect(unlocked.count == LibraryGenerator.expectedCount)
    }
}

struct SessionAggregateTests {
    @Test func lifetimeTotalsCoverEverySessionNotJustARecentWindow() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])
        let repository = SessionRepository(database: database)
        for index in 0..<40 {
            try await repository.insert(
                Fixture.snapshot(
                    trainingID: training.id,
                    hits: 10,
                    rank: index.isMultiple(of: 2) ? .s : .b
                )
            )
        }

        let totals = try await repository.totals()

        #expect(totals.totalHits == 400)
        #expect(totals.rankCounts[.s] == 20)
        #expect(totals.rankCounts[.b] == 20)
    }

    @Test func bestRankPerCategoryUsesTheStrongestSession() async throws {
        let database = try await Fixture.database()
        let precision = Fixture.training(category: .precision)
        let reaction = Fixture.training(category: .reaction)
        try await database.insertTrainings([precision, reaction])
        let repository = SessionRepository(database: database)
        try await repository.insert(Fixture.snapshot(trainingID: precision.id, rank: .c))
        try await repository.insert(Fixture.snapshot(trainingID: precision.id, rank: .s))
        try await repository.insert(Fixture.snapshot(trainingID: reaction.id, rank: .b))

        let best = try await repository.bestRankByCategory()

        #expect(best[.precision] == .s)
        #expect(best[.reaction] == .b)
    }

    @Test func anUnknownRankIsReportedRatherThanSkipped() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])
        try await database.insertSession(Fixture.snapshot(trainingID: training.id))
        try await database.run("UPDATE session_result SET rank = 'zz';")

        do {
            _ = try await database.fetchSessions(limit: 10)
            Issue.record("Expected an unknown rank to be surfaced")
        } catch let error as StoreFault {
            guard case .stepFailed(let message) = error else {
                Issue.record("Unexpected error \(error)")
                return
            }
            #expect(message.contains("zz"))
        }
    }

    @Test func pruningHitSamplesKeepsOnlyTheRequestedSessions() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])
        let repository = SessionRepository(database: database)
        for index in 0..<5 {
            try await repository.insert(
                Fixture.snapshot(
                    trainingID: training.id,
                    startedAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(index) * 60)
                )
            )
        }

        try await repository.pruneHitSamples(keepingRecentSessions: 2)

        #expect(try await database.scalarInt("SELECT COUNT(*) FROM hit_sample;") == 2)
        #expect(try await repository.count() == 5)
    }
}

struct ProgramRepositoryTests {
    @Test func programStepsRoundTripInOrder() async throws {
        let database = try await Fixture.database()
        let drills = [
            Fixture.training(category: .precision),
            Fixture.training(category: .reaction),
            Fixture.training(category: .tracking)
        ]
        try await database.insertTrainings(drills)
        let repository = ProgramRepository(database: database)
        let program = CustomProgram(
            id: UUID(),
            name: "Warm then work",
            trainingIDs: drills.map(\.id),
            restBetweenSeconds: 20,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            lastRunAt: nil
        )

        try await repository.upsert(program)
        let loaded = try await repository.fetchAll()

        #expect(loaded.count == 1)
        #expect(loaded.first?.trainingIDs == drills.map(\.id))
        #expect(loaded.first?.restBetweenSeconds == 20)
    }

    @Test func replacingAProgramReplacesItsSteps() async throws {
        let database = try await Fixture.database()
        let drills = [Fixture.training(), Fixture.training(category: .reaction)]
        try await database.insertTrainings(drills)
        let repository = ProgramRepository(database: database)
        var program = CustomProgram(
            id: UUID(),
            name: "Program",
            trainingIDs: drills.map(\.id),
            restBetweenSeconds: 10,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            lastRunAt: nil
        )
        try await repository.upsert(program)

        program.trainingIDs = [drills[1].id]
        try await repository.upsert(program)

        let loaded = try await repository.fetchAll()
        #expect(loaded.first?.trainingIDs == [drills[1].id])
        #expect(try await database.scalarInt("SELECT COUNT(*) FROM program_step;") == 1)
    }
}

struct StatementConstraintTests {
    @Test func uuidsAreStoredLowercase() async throws {
        let database = try await Fixture.database()
        let training = Fixture.training()
        try await database.insertTrainings([training])

        let stored = try await database.queryOne("SELECT id FROM training LIMIT 1;") {
            try $0.string(at: 0)
        }

        #expect(stored == training.id.uuidString.lowercased())
        #expect(try await database.fetchTraining(id: training.id) != nil)
    }

    @Test func anOutOfRangeDateIsRejectedInsteadOfTrapping() throws {
        let unrepresentable = Date(timeIntervalSince1970: .infinity)

        do {
            _ = try RowHandle.epochSeconds(unrepresentable)
            Issue.record("Expected an out-of-range date to throw")
        } catch let error as StoreFault {
            guard case .bindFailed = error else {
                Issue.record("Unexpected error \(error)")
                return
            }
        }
    }

    @Test func anInvalidSchemaVersionIsRejected() async throws {
        let database = try await Fixture.database()

        do {
            try await database.setUserVersion(-1)
            Issue.record("Expected a negative schema version to throw")
        } catch {}

        #expect(try await database.userVersion() == 1)
    }
}
