import Foundation
import Testing
@testable import Tapline

struct ScoreEngineTests {
    @Test func reactionFactorClampedAndAppliedOnce() {
        #expect(ScoreEngine.reactionFactor(reactionSeconds: -1) == 1.5)
        #expect(ScoreEngine.reactionFactor(reactionSeconds: 0) == 1.5)
        #expect(ScoreEngine.reactionFactor(reactionSeconds: 0.3) == 1.5)
        #expect(abs(ScoreEngine.reactionFactor(reactionSeconds: 0.5) - 1.3) < 0.000_1)
        #expect(ScoreEngine.reactionFactor(reactionSeconds: 2) == 0.5)

        let once = ScoreEngine.hitPoints(
            reactionSeconds: 0.5,
            offsetFromCenter: 0,
            comboBeforeHit: 0,
            difficulty: .normal,
            beatOffsetSeconds: nil,
            beatToleranceSeconds: 0.1,
            hasBeat: false
        )
        #expect(once == 195)
    }

    @Test func comboMultiplierCapsAtFive() {
        #expect(ScoreEngine.comboMultiplier(combo: 0) == 1.0)
        #expect(ScoreEngine.comboMultiplier(combo: 20) == 2.0)
        #expect(ScoreEngine.comboMultiplier(combo: 80) == 5.0)
        #expect(ScoreEngine.comboMultiplier(combo: 10_000) == 5.0)
    }

    @Test func sessionScoreNeverNegative() {
        #expect(ScoreEngine.sessionScore(hitPointsSum: 10, penaltySum: 100) == 0)
        #expect(ScoreEngine.sessionScore(hitPointsSum: 200, penaltySum: 40) == 160)
    }

    @Test func precisionAndRhythmFactorsClamp() {
        #expect(ScoreEngine.precisionFactor(offsetFromCenter: 0) == 1.5)
        #expect(ScoreEngine.precisionFactor(offsetFromCenter: 1) == 1.0)
        #expect(ScoreEngine.rhythmFactor(beatOffsetSeconds: nil, beatToleranceSeconds: 0.1, hasBeat: false) == 1.0)
        #expect(ScoreEngine.rhythmFactor(beatOffsetSeconds: 0, beatToleranceSeconds: 0.1, hasBeat: true) == 1.5)
        #expect(ScoreEngine.rhythmFactor(beatOffsetSeconds: 1, beatToleranceSeconds: 0.1, hasBeat: true) == 0.5)
    }

    @Test func stabilityIdenticalIntervalsIs100() {
        let times = [0.0, 0.5, 1.0, 1.5, 2.0]
        #expect(ScoreEngine.stability(hitElapsedTimes: times) == 100)
    }

    @Test func stabilitySingleHitIsZero() {
        #expect(ScoreEngine.stability(hitElapsedTimes: [0.4]) == 0)
        #expect(ScoreEngine.stability(hitElapsedTimes: []) == 0)
    }

    @Test func accuracyZeroEventsIsZero() {
        #expect(ScoreEngine.accuracy(hits: 0, misses: 0, decoyHits: 0, expired: 0) == 0)
    }

    @Test func rankBoundaries() {
        let par = 1000
        #expect(ScoreEngine.rank(sessionScore: 499, parScore: par) == .d)
        #expect(ScoreEngine.rank(sessionScore: 500, parScore: par) == .c)
        #expect(ScoreEngine.rank(sessionScore: 749, parScore: par) == .c)
        #expect(ScoreEngine.rank(sessionScore: 750, parScore: par) == .b)
        #expect(ScoreEngine.rank(sessionScore: 949, parScore: par) == .b)
        #expect(ScoreEngine.rank(sessionScore: 950, parScore: par) == .a)
        #expect(ScoreEngine.rank(sessionScore: 1149, parScore: par) == .a)
        #expect(ScoreEngine.rank(sessionScore: 1150, parScore: par) == .s)
        #expect(ScoreEngine.rank(sessionScore: 1349, parScore: par) == .s)
        #expect(ScoreEngine.rank(sessionScore: 1350, parScore: par) == .ss)
        #expect(ScoreEngine.rank(sessionScore: 1599, parScore: par) == .ss)
        #expect(ScoreEngine.rank(sessionScore: 1600, parScore: par) == .sss)
    }

    @Test func xpCurveMonotonicAndLevelCap() {
        var previous = 0
        for level in 1...60 {
            let cost = ScoreEngine.xpToAdvance(level: level)
            #expect(cost >= previous)
            previous = cost
        }
        #expect(ScoreEngine.level(forExperience: 0) == 1)
        let huge = ScoreEngine.cumulativeXP(level: 60) + 1_000_000
        #expect(ScoreEngine.level(forExperience: huge) == 60)
    }

    @Test func difficultyFactorTable() {
        #expect(ScoreEngine.difficultyFactor(for: .beginner) == 0.6)
        #expect(ScoreEngine.difficultyFactor(for: .impossible) == 2.5)
    }
}
