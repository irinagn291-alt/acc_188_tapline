import Foundation

struct SessionSnapshot: Sendable {
    var result: SessionResult
    var samples: [HitSample]
}

struct SessionRecorder: Sendable {
    let sessionID: UUID
    let trainingID: UUID
    let startedAt: Date
    let parameters: TrainingParameters
    let difficulty: Difficulty
    let scored: Bool

    private(set) var hitPointsSum = 0
    private(set) var penaltySum = 0
    private(set) var hits = 0
    private(set) var misses = 0
    private(set) var decoyHits = 0
    private(set) var expiredTargets = 0
    private(set) var maxCombo = 0
    private(set) var combo = 0
    private(set) var samples: [HitSample] = []
    private(set) var hitElapsedTimes: [Double] = []
    private(set) var hitReactionMs: [Double] = []
    private(set) var beatOffsets: [Double] = []
    private(set) var firstHalfPoints = 0
    private(set) var secondHalfPoints = 0
    private(set) var lastReactionMs: Double?

    var score: Int {
        ScoreEngine.sessionScore(hitPointsSum: hitPointsSum, penaltySum: penaltySum)
    }

    mutating func recordHit(
        elapsed: Double,
        reactionMs: Double,
        offsetFromCenter: Double,
        beatOffsetMs: Double?,
        durationSeconds: Double
    ) {
        let hasBeat = parameters.beatInterval != nil
        let beatSeconds = beatOffsetMs.map { $0 / 1000 }
        let points = ScoreEngine.hitPoints(
            reactionSeconds: reactionMs / 1000,
            offsetFromCenter: offsetFromCenter,
            comboBeforeHit: combo,
            difficulty: difficulty,
            beatOffsetSeconds: beatSeconds,
            beatToleranceSeconds: parameters.beatToleranceSeconds,
            hasBeat: hasBeat
        )
        combo += 1
        maxCombo = max(maxCombo, combo)
        hits += 1
        hitPointsSum += points
        hitElapsedTimes.append(elapsed)
        hitReactionMs.append(reactionMs)
        lastReactionMs = reactionMs
        if let beatSeconds { beatOffsets.append(beatSeconds) }
        addHalfPoints(points, elapsed: elapsed, duration: durationSeconds)
        samples.append(
            HitSample(
                id: UUID(),
                sessionID: sessionID,
                elapsed: elapsed,
                reactionMs: reactionMs,
                offsetFromCenter: offsetFromCenter,
                beatOffsetMs: beatOffsetMs,
                kind: .hit
            )
        )
    }

    mutating func recordPenalty(
        kind: HitKind,
        elapsed: Double,
        durationSeconds: Double,
        reactionMs: Double = 0,
        offsetFromCenter: Double = 0,
        beatOffsetMs: Double? = nil
    ) {
        let points = ScoreEngine.penaltyPoints(kind: kind, difficulty: difficulty)
        penaltySum += points
        combo = 0
        switch kind {
        case .miss: misses += 1
        case .decoyHit: decoyHits += 1
        case .expired: expiredTargets += 1
        case .wrongOrder, .badHold, .badSwipe: misses += 1
        case .hit: break
        }
        addHalfPoints(-points, elapsed: elapsed, duration: durationSeconds)
        samples.append(
            HitSample(
                id: UUID(),
                sessionID: sessionID,
                elapsed: elapsed,
                reactionMs: reactionMs,
                offsetFromCenter: offsetFromCenter,
                beatOffsetMs: beatOffsetMs,
                kind: kind
            )
        )
    }

    func finish(durationSeconds: Double, wasPersonalBest: Bool = false) -> SessionSnapshot {
        let sessionScore = score
        let rank = scored
            ? ScoreEngine.rank(sessionScore: sessionScore, parScore: parameters.parScore)
            : .d
        let result = SessionResult(
            id: sessionID,
            trainingID: trainingID,
            startedAt: startedAt,
            durationSeconds: durationSeconds,
            score: scored ? sessionScore : 0,
            hits: hits,
            misses: misses,
            decoyHits: decoyHits,
            expiredTargets: expiredTargets,
            accuracy: ScoreEngine.accuracy(
                hits: hits,
                misses: misses,
                decoyHits: decoyHits,
                expired: expiredTargets
            ),
            averageReactionMs: ScoreEngine.averageReactionMs(reactionSamples: hitReactionMs),
            bestReactionMs: hitReactionMs.min() ?? 0,
            stability: ScoreEngine.stability(hitElapsedTimes: hitElapsedTimes),
            rhythmAccuracy: parameters.beatInterval == nil
                ? nil
                : ScoreEngine.rhythmAccuracy(
                    absoluteBeatOffsets: beatOffsets,
                    beatToleranceSeconds: parameters.beatToleranceSeconds
                ),
            enduranceRatio: ScoreEngine.enduranceRatio(
                firstHalfPoints: max(0, firstHalfPoints),
                secondHalfPoints: max(0, secondHalfPoints)
            ),
            maxCombo: maxCombo,
            rank: rank,
            experienceEarned: scored
                ? ScoreEngine.experienceEarned(sessionScore: sessionScore, rank: rank)
                : 0,
            wasPersonalBest: wasPersonalBest
        )
        return SessionSnapshot(result: result, samples: samples)
    }

    private mutating func addHalfPoints(_ points: Int, elapsed: Double, duration: Double) {
        if elapsed < duration / 2 {
            firstHalfPoints += points
        } else {
            secondHalfPoints += points
        }
    }
}
