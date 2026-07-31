import Foundation

enum ScoreEngine {
    static func difficultyFactor(for difficulty: Difficulty) -> Double {
        switch difficulty {
        case .beginner: 0.6
        case .easy: 0.8
        case .normal: 1.0
        case .advanced: 1.3
        case .expert: 1.6
        case .master: 2.0
        case .impossible: 2.5
        }
    }

    static func reactionFactor(reactionSeconds: Double) -> Double {
        clamp(1.8 - reactionSeconds, 0.5, 1.5)
    }

    static func comboMultiplier(combo: Int) -> Double {
        min(5.0, 1.0 + Double(combo) / 20.0)
    }

    static func precisionFactor(offsetFromCenter: Double) -> Double {
        1.0 + 0.5 * (1.0 - clamp(offsetFromCenter, 0, 1))
    }

    static func rhythmFactor(
        beatOffsetSeconds: Double?,
        beatToleranceSeconds: Double,
        hasBeat: Bool
    ) -> Double {
        guard hasBeat, let beatOffsetSeconds else { return 1.0 }
        let tolerance = max(beatToleranceSeconds, 0.000_1)
        return clamp(1.5 - (abs(beatOffsetSeconds) / tolerance), 0.5, 1.5)
    }

    static func hitPoints(
        reactionSeconds: Double,
        offsetFromCenter: Double,
        comboBeforeHit: Int,
        difficulty: Difficulty,
        beatOffsetSeconds: Double?,
        beatToleranceSeconds: Double,
        hasBeat: Bool
    ) -> Int {
        let points = 100.0
            * comboMultiplier(combo: comboBeforeHit)
            * difficultyFactor(for: difficulty)
            * reactionFactor(reactionSeconds: reactionSeconds)
            * precisionFactor(offsetFromCenter: offsetFromCenter)
            * rhythmFactor(
                beatOffsetSeconds: beatOffsetSeconds,
                beatToleranceSeconds: beatToleranceSeconds,
                hasBeat: hasBeat
            )
        return Int(points.rounded())
    }

    static func penaltyPoints(kind: HitKind, difficulty: Difficulty) -> Int {
        let base: Double
        switch kind {
        case .miss: base = 20
        case .decoyHit: base = 40
        case .expired: base = 15
        case .wrongOrder: base = 30
        case .badHold, .badSwipe: base = 10
        case .hit: return 0
        }
        return Int((base * difficultyFactor(for: difficulty)).rounded())
    }

    static func sessionScore(hitPointsSum: Int, penaltySum: Int) -> Int {
        max(0, hitPointsSum - penaltySum)
    }

    static func accuracy(hits: Int, misses: Int, decoyHits: Int, expired: Int) -> Double {
        let total = hits + misses + decoyHits + expired
        guard total > 0 else { return 0 }
        return Double(hits) / Double(total) * 100
    }

    static func averageReactionMs(reactionSamples: [Double]) -> Double {
        guard !reactionSamples.isEmpty else { return 0 }
        return reactionSamples.reduce(0, +) / Double(reactionSamples.count)
    }

    static func stability(hitElapsedTimes: [Double]) -> Double {
        guard hitElapsedTimes.count >= 2 else { return 0 }
        var intervals: [Double] = []
        intervals.reserveCapacity(hitElapsedTimes.count - 1)
        for i in 1..<hitElapsedTimes.count {
            intervals.append(hitElapsedTimes[i] - hitElapsedTimes[i - 1])
        }
        let mean = intervals.reduce(0, +) / Double(intervals.count)
        guard mean > 0 else { return 0 }
        let variance = intervals.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) } / Double(intervals.count)
        let sigma = sqrt(variance)
        let cv = sigma / mean
        return clamp(round(100 * (1 - min(1.0, cv))), 0, 100)
    }

    static func rhythmAccuracy(absoluteBeatOffsets: [Double], beatToleranceSeconds: Double) -> Double? {
        guard !absoluteBeatOffsets.isEmpty else { return nil }
        let tolerance = max(beatToleranceSeconds, 0.000_1)
        let average = absoluteBeatOffsets.map { abs($0) / tolerance }.reduce(0, +) / Double(absoluteBeatOffsets.count)
        return clamp(100 * (1 - average), 0, 100)
    }

    static func enduranceRatio(firstHalfPoints: Int, secondHalfPoints: Int) -> Double {
        guard firstHalfPoints > 0 else { return 0 }
        return Double(secondHalfPoints) / Double(firstHalfPoints)
    }

    static func rank(sessionScore: Int, parScore: Int) -> Rank {
        let ratio = parScore > 0 ? Double(sessionScore) / Double(parScore) : 0
        if ratio >= 1.60 { return .sss }
        if ratio >= 1.35 { return .ss }
        if ratio >= 1.15 { return .s }
        if ratio >= 0.95 { return .a }
        if ratio >= 0.75 { return .b }
        if ratio >= 0.50 { return .c }
        return .d
    }

    static func rankBonus(_ rank: Rank) -> Double {
        switch rank {
        case .d: 1.00
        case .c: 1.05
        case .b: 1.10
        case .a: 1.20
        case .s: 1.35
        case .ss: 1.50
        case .sss: 1.70
        }
    }

    static func experienceEarned(sessionScore: Int, rank: Rank) -> Int {
        max(1, Int((Double(sessionScore) / 20.0 * rankBonus(rank)).rounded()))
    }

    static func xpToAdvance(level: Int) -> Int {
        Int((500 * pow(Double(level), 1.5) / 50).rounded()) * 50
    }

    static func cumulativeXP(level: Int) -> Int {
        guard level > 1 else { return 0 }
        return (1..<level).reduce(0) { $0 + xpToAdvance(level: $1) }
    }

    static func level(forExperience experience: Int) -> Int {
        var level = 1
        while level < 60, cumulativeXP(level: level + 1) <= experience {
            level += 1
        }
        return level
    }

    static func clamp(_ value: Double, _ lo: Double, _ hi: Double) -> Double {
        min(hi, max(lo, value))
    }
}
