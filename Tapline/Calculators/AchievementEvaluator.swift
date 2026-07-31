import Foundation

struct AchievementDefinition: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let detail: String
    let condition: AchievementCondition
}

enum AchievementCatalogError: Error, LocalizedError {
    case missingCatalog
    case unknownCondition(id: String, kind: String)

    var errorDescription: String? {
        switch self {
        case .missingCatalog: "Achievements.json is missing from the bundle."
        case .unknownCondition(let id, let kind):
            "Achievement \"\(id)\" declares an unsupported condition kind \"\(kind)\"."
        }
    }
}

enum AchievementCatalog {
    struct DTO: Codable {
        let id: String
        let title: String
        let detail: String
        let kind: String
        let intValue: Int?
        let doubleValue: Double?
        let rank: String?
        let category: String?
        let count: Int?
        let minimumHits: Int?
    }

    static func load(from data: Data) throws -> [AchievementDefinition] {
        try JSONDecoder().decode([DTO].self, from: data).map(map)
    }

    static func loadBundled(bundle: Bundle = .main) throws -> [AchievementDefinition] {
        guard let url = bundle.url(forResource: "Achievements", withExtension: "json") else {
            throw AchievementCatalogError.missingCatalog
        }
        return try load(from: Data(contentsOf: url))
    }

    private static func map(_ dto: DTO) throws -> AchievementDefinition {
        let condition: AchievementCondition
        switch dto.kind {
        case "totalSessions":
            condition = .totalSessions(dto.intValue ?? 0)
        case "totalHits":
            condition = .totalHits(dto.intValue ?? 0)
        case "reachLevel":
            condition = .reachLevel(dto.intValue ?? 1)
        case "reachRank":
            condition = .reachRank(Rank(rawValue: dto.rank ?? "s") ?? .s, count: dto.count ?? 1)
        case "comboAtLeast":
            condition = .comboAtLeast(dto.intValue ?? 0)
        case "accuracyAtLeast":
            condition = .accuracyAtLeast(dto.doubleValue ?? 0, minimumHits: dto.minimumHits ?? 0)
        case "reactionUnderMs":
            condition = .reactionUnderMs(dto.doubleValue ?? 0)
        case "stabilityAtLeast":
            condition = .stabilityAtLeast(dto.doubleValue ?? 0)
        case "dailyStreak":
            condition = .dailyStreak(dto.intValue ?? 0)
        case "completeCategory":
            condition = .completeCategory(
                TrainingCategory(rawValue: dto.category ?? "mixed") ?? .mixed,
                rank: Rank(rawValue: dto.rank ?? "a") ?? .a
            )
        case "completeWeeklyChallenges":
            condition = .completeWeeklyChallenges(dto.intValue ?? 0)
        case "perfectSession":
            condition = .perfectSession(minimumHits: dto.minimumHits ?? 0)
        default:
            throw AchievementCatalogError.unknownCondition(id: dto.id, kind: dto.kind)
        }
        return AchievementDefinition(id: dto.id, title: dto.title, detail: dto.detail, condition: condition)
    }
}

struct AchievementEvaluationContext: Sendable {
    var profile: PlayerProfile
    var totalHits: Int
    var rankCounts: [Rank: Int]
    var categoryBestRank: [TrainingCategory: Rank]
    var weeklyChallengesCompleted: Int
    var latest: SessionResult
    var trainingCategory: TrainingCategory?
}

enum AchievementEvaluator {
    static func evaluate(
        definitions: [AchievementDefinition],
        existing: [Achievement],
        context: AchievementEvaluationContext
    ) -> [Achievement] {
        let unlocked = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        return definitions.map { definition in
            var row = unlocked[definition.id] ?? Achievement(
                id: definition.id,
                title: definition.title,
                detail: definition.detail,
                condition: definition.condition,
                unlockedAt: nil,
                progress: 0
            )
            if row.unlockedAt != nil { return row }
            let (progress, done) = progress(for: definition.condition, context: context)
            row.progress = ScoreEngine.clamp(progress, 0, 1)
            if done {
                row.unlockedAt = Date()
                row.progress = 1
            }
            return row
        }
    }

    private static func ratio(_ value: Double, of threshold: Double) -> Double {
        guard threshold > 0 else { return value > 0 ? 1 : 0 }
        return min(1, value / threshold)
    }

    private static func progress(
        for condition: AchievementCondition,
        context: AchievementEvaluationContext
    ) -> (Double, Bool) {
        switch condition {
        case .totalSessions(let n):
            let p = Double(context.profile.totalSessions) / Double(max(n, 1))
            return (p, context.profile.totalSessions >= n)
        case .totalHits(let n):
            let p = Double(context.totalHits) / Double(max(n, 1))
            return (p, context.totalHits >= n)
        case .reachLevel(let n):
            let p = Double(context.profile.level) / Double(max(n, 1))
            return (p, context.profile.level >= n)
        case .reachRank(let rank, let count):
            let have = context.rankCounts.filter { $0.key >= rank }.values.reduce(0, +)
            return (Double(have) / Double(max(count, 1)), have >= count)
        case .comboAtLeast(let n):
            let p = Double(context.latest.maxCombo) / Double(max(n, 1))
            return (min(1, p), context.latest.maxCombo >= n)
        case .accuracyAtLeast(let value, let minimumHits):
            let ok = context.latest.hits >= minimumHits && context.latest.accuracy + 0.000_1 >= value
            return (ok ? 1 : ratio(context.latest.accuracy, of: value), ok)
        case .reactionUnderMs(let ms):
            let ok = context.latest.hits > 0 && context.latest.averageReactionMs > 0
                && context.latest.averageReactionMs <= ms
            return (ok ? 1 : 0, ok)
        case .stabilityAtLeast(let value):
            let ok = context.latest.stability + 0.000_1 >= value
            return (ratio(context.latest.stability, of: value), ok)
        case .dailyStreak(let n):
            let p = Double(context.profile.currentStreakDays) / Double(max(n, 1))
            return (p, context.profile.currentStreakDays >= n)
        case .completeCategory(let category, let rank):
            if let best = context.categoryBestRank[category], best >= rank {
                return (1, true)
            }
            if context.trainingCategory == category, context.latest.rank >= rank {
                return (1, true)
            }
            return (0, false)
        case .completeWeeklyChallenges(let n):
            let p = Double(context.weeklyChallengesCompleted) / Double(max(n, 1))
            return (p, context.weeklyChallengesCompleted >= n)
        case .perfectSession(let minimumHits):
            let ok = context.latest.hits >= minimumHits
                && context.latest.misses == 0
                && context.latest.decoyHits == 0
                && context.latest.expiredTargets == 0
            return (ok ? 1 : 0, ok)
        }
    }
}
