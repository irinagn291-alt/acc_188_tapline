import Foundation

struct AchievementRepository: Sendable {
    let database: SQLiteStore

    func fetchAll() async throws -> [Achievement] {
        try await database.fetchAchievements()
    }

    func upsert(_ achievements: [Achievement]) async throws {
        try await database.upsertAchievements(achievements)
    }

    func seedIfNeeded(_ definitions: [AchievementDefinition]) async throws {
        try await database.seedAchievementsIfNeeded(definitions)
    }
}

extension SQLiteStore {
    func fetchAchievements() throws -> [Achievement] {
        let decoder = JSONDecoder()
        return try query(
            """
            SELECT id, title, detail, condition_json, unlocked_at, progress
            FROM achievement ORDER BY id;
            """
        ) { statement in
            let data = Data(try statement.string(at: 3).utf8)
            return Achievement(
                id: try statement.string(at: 0),
                title: try statement.string(at: 1),
                detail: try statement.string(at: 2),
                condition: try decoder.decode(AchievementCondition.self, from: data),
                unlockedAt: statement.optionalDate(at: 4),
                progress: statement.double(at: 5)
            )
        }
    }

    func seedAchievementsIfNeeded(_ definitions: [AchievementDefinition]) throws {
        guard try scalarInt("SELECT COUNT(*) FROM achievement;") == 0 else { return }
        try upsertAchievements(
            definitions.map {
                Achievement(
                    id: $0.id,
                    title: $0.title,
                    detail: $0.detail,
                    condition: $0.condition,
                    unlockedAt: nil,
                    progress: 0
                )
            }
        )
    }

    func upsertAchievements(_ achievements: [Achievement]) throws {
        let encoder = JSONEncoder()
        try withTransaction {
            try withStatement(
                """
                INSERT INTO achievement (id, title, detail, condition_json, unlocked_at, progress)
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    title = excluded.title,
                    detail = excluded.detail,
                    condition_json = excluded.condition_json,
                    unlocked_at = excluded.unlocked_at,
                    progress = excluded.progress;
                """
            ) { statement in
                for row in achievements {
                    try statement.reset()
                    let json = try encoder.encode(row.condition)
                    guard let jsonString = String(data: json, encoding: .utf8) else {
                        throw StoreFault.bindFailed("condition_json")
                    }
                    try statement.bind(row.id, at: 1)
                    try statement.bind(row.title, at: 2)
                    try statement.bind(row.detail, at: 3)
                    try statement.bind(jsonString, at: 4)
                    try statement.bindOptional(row.unlockedAt, at: 5)
                    try statement.bind(row.progress, at: 6)
                    _ = try statement.step()
                }
            }
        }
    }
}
