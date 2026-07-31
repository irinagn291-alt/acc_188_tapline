import Foundation

struct ChallengeRepository: Sendable {
    let database: SQLiteStore

    func fetch(kind: ChallengeKind, periodKey: Int) async throws -> Challenge? {
        try await database.fetchChallenge(kind: kind, periodKey: periodKey)
    }

    func upsert(_ challenge: Challenge) async throws {
        try await database.upsertChallenge(challenge)
    }

    func completedWeeklyCount() async throws -> Int {
        try await database.completedWeeklyChallengeCount()
    }
}

extension SQLiteStore {
    func fetchChallenge(kind: ChallengeKind, periodKey: Int) throws -> Challenge? {
        try queryOne(
            """
            SELECT id, kind, period_key, training_ids_json, required_rank,
                   completed_training_ids_json, is_complete, expires_at
            FROM challenge WHERE kind = ? AND period_key = ? LIMIT 1;
            """,
            bind: { statement in
                try statement.bind(kind.rawValue, at: 1)
                try statement.bind(periodKey, at: 2)
            },
            map: Self.mapChallenge
        )
    }

    func upsertChallenge(_ challenge: Challenge) throws {
        let encoder = JSONEncoder()
        let trainingIDs = try String(data: encoder.encode(challenge.trainingIDs), encoding: .utf8) ?? "[]"
        let completed = try String(data: encoder.encode(challenge.completedTrainingIDs), encoding: .utf8) ?? "[]"
        try run(
            """
            INSERT INTO challenge (
                id, kind, period_key, training_ids_json, required_rank,
                completed_training_ids_json, is_complete, expires_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                training_ids_json = excluded.training_ids_json,
                completed_training_ids_json = excluded.completed_training_ids_json,
                is_complete = excluded.is_complete,
                expires_at = excluded.expires_at;
            """
        ) { statement in
            try statement.bind(challenge.id, at: 1)
            try statement.bind(challenge.kind.rawValue, at: 2)
            try statement.bind(challenge.periodKey, at: 3)
            try statement.bind(trainingIDs, at: 4)
            try statement.bind(challenge.requiredRank.rawValue, at: 5)
            try statement.bind(completed, at: 6)
            try statement.bind(challenge.isComplete, at: 7)
            try statement.bind(challenge.expiresAt, at: 8)
        }
    }

    func completedWeeklyChallengeCount() throws -> Int {
        try scalarInt("SELECT COUNT(*) FROM challenge WHERE kind = ? AND is_complete = 1;") {
            try $0.bind(ChallengeKind.weekly.rawValue, at: 1)
        }
    }

    private static func mapChallenge(_ statement: RowHandle) throws -> Challenge {
        let decoder = JSONDecoder()
        let trainingIDs = try decoder.decode([UUID].self, from: Data(try statement.string(at: 3).utf8))
        let completed = try decoder.decode([UUID].self, from: Data(try statement.string(at: 5).utf8))
        guard let kind = ChallengeKind(rawValue: try statement.string(at: 1)),
              let rank = Rank(rawValue: try statement.string(at: 4)) else {
            throw StoreFault.stepFailed("Invalid challenge row")
        }
        return Challenge(
            id: try statement.uuid(at: 0),
            kind: kind,
            periodKey: statement.int(at: 2),
            trainingIDs: trainingIDs,
            requiredRank: rank,
            completedTrainingIDs: completed,
            isComplete: statement.bool(at: 6),
            expiresAt: statement.date(at: 7)
        )
    }
}
