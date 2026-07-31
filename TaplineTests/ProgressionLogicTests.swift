import Foundation
import Testing
@testable import Tapline

struct ProgressionLogicTests {
    @Test func adaptiveSuggestionRequiresTwoHighOrLowRanks() {
        #expect(AdaptiveDifficulty.suggest(recentRanks: [.s, .s, .b]) == .stepUp)
        #expect(AdaptiveDifficulty.suggest(recentRanks: [.d, .d, .c]) == .stepDown)
        #expect(AdaptiveDifficulty.suggest(recentRanks: [.a, .b, .c]) == nil)
    }

    @Test func skillRecommendationMapsLowestAxis() {
        let profile = SkillProfile(
            precision: 80, speed: 20, rhythm: 70, control: 75, endurance: 60, sampleCount: 8
        )

        let axis = SkillProfileCalculator.recommendation(
            profile: profile,
            sessionsByCategory: [:]
        )
        #expect(axis == .speed)
        #expect(axis?.category == .reaction)
    }

    @Test func achievementCatalogHasThirtySix() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Tapline/Resources/Achievements.json")
        let definitions = try AchievementCatalog.load(from: Data(contentsOf: url))
        #expect(definitions.count == 36)
    }
}

struct SkillProfileTests {
    private static func result(rhythmAccuracy: Double?, accuracy: Double = 60) -> SessionResult {
        SessionResult(
            id: UUID(),
            trainingID: UUID(),
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            durationSeconds: 60,
            score: 800,
            hits: 20,
            misses: 3,
            decoyHits: 0,
            expiredTargets: 0,
            accuracy: accuracy,
            averageReactionMs: 320,
            bestReactionMs: 250,
            stability: 65,
            rhythmAccuracy: rhythmAccuracy,
            enduranceRatio: 1,
            maxCombo: 10,
            rank: .b,
            experienceEarned: 100,
            wasPersonalBest: false
        )
    }

    @Test func rhythmIsUnmeasuredRatherThanZeroWhenNoRhythmDrillWasPlayed() {
        let sessions = (0..<6).map { _ in Self.result(rhythmAccuracy: nil) }

        let profile = SkillProfileCalculator.profile(from: sessions)

        #expect(profile.rhythm == nil)
        #expect(profile.sampleCount == 6)
    }

    @Test func anUnmeasuredRhythmIsNotRecommendedAsTheWeakestAxis() {
        let sessions = (0..<6).map { _ in Self.result(rhythmAccuracy: nil, accuracy: 90) }
        var profile = SkillProfileCalculator.profile(from: sessions)
        profile.speed = 10
        profile.control = 80
        profile.endurance = 80
        profile.precision = 90

        let axis = SkillProfileCalculator.recommendation(profile: profile, sessionsByCategory: [:])

        #expect(axis == .speed)
    }

    @Test func rhythmIsAveragedOverOnlyTheSessionsThatMeasuredIt() {
        var sessions = (0..<4).map { _ in Self.result(rhythmAccuracy: nil) }
        sessions.append(Self.result(rhythmAccuracy: 80))
        sessions.append(Self.result(rhythmAccuracy: 60))

        let profile = SkillProfileCalculator.profile(from: sessions)

        #expect(profile.rhythm == 70)
    }

    @Test func rhythmCanStillBeTheWeakestAxisWhenItWasMeasured() {
        var profile = SkillProfileCalculator.profile(
            from: (0..<6).map { _ in Self.result(rhythmAccuracy: 5) }
        )
        profile.precision = 80
        profile.speed = 70
        profile.control = 75
        profile.endurance = 60

        let axis = SkillProfileCalculator.recommendation(profile: profile, sessionsByCategory: [:])

        #expect(axis == .rhythm)
        #expect(axis?.category == .rhythm)
    }
}

struct AchievementCatalogTests {
    private static func dto(kind: String) -> String {
        """
        [{"id":"x","title":"X","detail":"D","kind":"\(kind)","intValue":3}]
        """
    }

    @Test func anUnknownConditionKindFailsLoudly() {
        let data = Data(Self.dto(kind: "totalSesions").utf8)

        do {
            _ = try AchievementCatalog.load(from: data)
            Issue.record("Expected an unknown condition kind to throw")
        } catch let error as AchievementCatalogError {
            guard case .unknownCondition(let id, let kind) = error else {
                Issue.record("Unexpected error \(error)")
                return
            }
            #expect(id == "x")
            #expect(kind == "totalSesions")
        } catch {
            Issue.record("Unexpected error \(error)")
        }
    }

    @Test func aKnownConditionKindStillDecodes() throws {
        let data = Data(Self.dto(kind: "totalSessions").utf8)

        let definitions = try AchievementCatalog.load(from: data)

        #expect(definitions.count == 1)
        #expect(definitions.first?.condition == .totalSessions(3))
    }

    @Test func aZeroThresholdDoesNotProduceANonFiniteProgress() {
        let definitions = [
            AchievementDefinition(
                id: "acc",
                title: "Accurate",
                detail: "",
                condition: .accuracyAtLeast(0, minimumHits: 100)
            ),
            AchievementDefinition(
                id: "stab",
                title: "Stable",
                detail: "",
                condition: .stabilityAtLeast(0)
            )
        ]
        let evaluated = AchievementEvaluator.evaluate(
            definitions: definitions,
            existing: [],
            context: AchievementEvaluationContext(
                profile: .fresh,
                totalHits: 0,
                rankCounts: [:],
                categoryBestRank: [:],
                weeklyChallengesCompleted: 0,
                latest: SessionResult(
                    id: UUID(),
                    trainingID: UUID(),
                    startedAt: Date(timeIntervalSince1970: 1_700_000_000),
                    durationSeconds: 60,
                    score: 0,
                    hits: 1,
                    misses: 0,
                    decoyHits: 0,
                    expiredTargets: 0,
                    accuracy: 50,
                    averageReactionMs: 300,
                    bestReactionMs: 300,
                    stability: 40,
                    rhythmAccuracy: nil,
                    enduranceRatio: 1,
                    maxCombo: 1,
                    rank: .d,
                    experienceEarned: 0,
                    wasPersonalBest: false
                ),
                trainingCategory: nil
            )
        )

        for row in evaluated {
            #expect(row.progress.isFinite)
            #expect(row.progress >= 0)
            #expect(row.progress <= 1)
        }
    }
}
