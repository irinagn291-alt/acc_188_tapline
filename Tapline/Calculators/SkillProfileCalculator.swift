import Foundation

enum SkillProfileCalculator {
    static let minimumSampleCount = 5

    static func profile(from sessions: [SessionResult]) -> SkillProfile {
        let recent = Array(sessions.prefix(SkillSnapshot.sampleWindow))
        guard !recent.isEmpty else { return .empty }

        let precision = recent.map(\.accuracy).reduce(0, +) / Double(recent.count)
        let avgReaction = recent.map(\.averageReactionMs).reduce(0, +) / Double(recent.count)
        let speed = ScoreEngine.clamp(100 * (450 - avgReaction) / 300, 0, 100)
        let rhythmSamples = recent.compactMap(\.rhythmAccuracy)
        let rhythm = rhythmSamples.isEmpty
            ? nil
            : rhythmSamples.reduce(0, +) / Double(rhythmSamples.count)
        let control = recent.map(\.stability).reduce(0, +) / Double(recent.count)
        let endurance = recent.map {
            ScoreEngine.clamp(100 * min(1.2, $0.enduranceRatio) / 1.2, 0, 100)
        }.reduce(0, +) / Double(recent.count)
        return SkillProfile(
            precision: precision,
            speed: speed,
            rhythm: rhythm,
            control: control,
            endurance: endurance,
            sampleCount: recent.count
        )
    }

    enum Axis: String, CaseIterable {
        case precision, speed, rhythm, control, endurance

        var displayName: String {
            switch self {
            case .precision: "Precision"
            case .speed: "Speed"
            case .rhythm: "Rhythm"
            case .control: "Control"
            case .endurance: "Endurance"
            }
        }

        var category: TrainingCategory {
            switch self {
            case .precision: .precision
            case .speed: .reaction
            case .rhythm: .rhythm
            case .control: .tracking
            case .endurance: .endurance
            }
        }
    }

    static func recommendation(
        profile: SkillProfile,
        sessionsByCategory: [TrainingCategory: Int]
    ) -> Axis? {
        guard profile.sampleCount >= minimumSampleCount else { return nil }
        let values: [(Axis, Double)] = [
            (.precision, profile.precision),
            (.speed, profile.speed),
            (.control, profile.control),
            (.endurance, profile.endurance)
        ] + (profile.rhythm.map { [(Axis.rhythm, $0)] } ?? [])
        guard let minValue = values.map(\.1).min() else { return nil }
        let tied = values.filter { abs($0.1 - minValue) < 0.000_1 }.map(\.0)
        return tied.min { a, b in
            (sessionsByCategory[a.category] ?? 0) < (sessionsByCategory[b.category] ?? 0)
        }
    }
}

enum AdaptiveDifficulty {
    enum Suggestion: Equatable {
        case stepUp
        case stepDown
    }

    static func suggest(recentRanks: [Rank]) -> Suggestion? {
        let lastThree = Array(recentRanks.prefix(3))
        guard lastThree.count >= 2 else { return nil }
        let high = lastThree.filter { $0 >= .s }.count
        let low = lastThree.filter { $0 == .d }.count
        if high >= 2 { return .stepUp }
        if low >= 2 { return .stepDown }
        return nil
    }
}
