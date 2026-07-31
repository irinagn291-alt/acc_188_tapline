import Foundation

struct SessionTotals: Sendable {
    var rankCounts: [Rank: Int] = [:]
    var totalHits = 0
}

struct SessionRepository: Sendable {
    let database: SQLiteStore

    func insert(_ snapshot: SessionSnapshot) async throws {
        try await database.insertSession(snapshot)
    }

    func fetchRecent(limit: Int = 100) async throws -> [SessionResult] {
        try await database.fetchSessions(limit: limit)
    }

    func fetch(id: UUID) async throws -> SessionResult? {
        try await database.fetchSession(id: id)
    }

    func fetchSamples(sessionID: UUID) async throws -> [HitSample] {
        try await database.fetchHitSamples(sessionID: sessionID)
    }

    func bestScore(trainingID: UUID) async throws -> Int? {
        try await database.bestScore(trainingID: trainingID)
    }

    func fetchSince(_ date: Date) async throws -> [SessionResult] {
        try await database.fetchSessions(since: date)
    }

    func fetchForArchetype(_ archetypeID: String, difficulty: Difficulty, limit: Int) async throws -> [SessionResult] {
        try await database.fetchSessions(archetypeID: archetypeID, difficulty: difficulty, limit: limit)
    }

    func totals() async throws -> SessionTotals {
        try await database.sessionTotals()
    }

    func bestRankByCategory() async throws -> [TrainingCategory: Rank] {
        try await database.bestRankByCategory()
    }

    func pruneHitSamples(keepingRecentSessions: Int = 200) async throws {
        try await database.pruneHitSamples(keepingRecentSessions: keepingRecentSessions)
    }

    func deleteAll() async throws {
        try await database.deleteAllSessions()
    }

    func count() async throws -> Int {
        try await database.sessionCount()
    }
}

extension SQLiteStore {
    private static let sessionColumns = """
        id, training_id, started_at, duration_seconds, score, hits, misses,
        decoy_hits, expired_targets, accuracy, average_reaction_ms, best_reaction_ms,
        stability, rhythm_accuracy, endurance_ratio, max_combo, rank,
        experience_earned, was_personal_best
        """

    func insertSession(_ snapshot: SessionSnapshot) throws {
        let result = snapshot.result
        try withTransaction {
            try run(
                """
                INSERT INTO session_result (\(Self.sessionColumns))
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """
            ) { statement in
                try statement.bind(result.id, at: 1)
                try statement.bind(result.trainingID, at: 2)
                try statement.bind(result.startedAt, at: 3)
                try statement.bind(result.durationSeconds, at: 4)
                try statement.bind(result.score, at: 5)
                try statement.bind(result.hits, at: 6)
                try statement.bind(result.misses, at: 7)
                try statement.bind(result.decoyHits, at: 8)
                try statement.bind(result.expiredTargets, at: 9)
                try statement.bind(result.accuracy, at: 10)
                try statement.bind(result.averageReactionMs, at: 11)
                try statement.bind(result.bestReactionMs, at: 12)
                try statement.bind(result.stability, at: 13)
                try statement.bindOptional(result.rhythmAccuracy, at: 14)
                try statement.bind(result.enduranceRatio, at: 15)
                try statement.bind(result.maxCombo, at: 16)
                try statement.bind(result.rank.rawValue, at: 17)
                try statement.bind(result.experienceEarned, at: 18)
                try statement.bind(result.wasPersonalBest, at: 19)
            }

            guard !snapshot.samples.isEmpty else { return }
            try withStatement(
                """
                INSERT INTO hit_sample (
                    id, session_id, elapsed, reaction_ms, offset_from_center, beat_offset_ms, kind
                ) VALUES (?, ?, ?, ?, ?, ?, ?);
                """
            ) { sample in
                for row in snapshot.samples {
                    try sample.reset()
                    try sample.bind(row.id, at: 1)
                    try sample.bind(row.sessionID, at: 2)
                    try sample.bind(row.elapsed, at: 3)
                    try sample.bind(row.reactionMs, at: 4)
                    try sample.bind(row.offsetFromCenter, at: 5)
                    try sample.bindOptional(row.beatOffsetMs, at: 6)
                    try sample.bind(row.kind.rawValue, at: 7)
                    _ = try sample.step()
                }
            }
        }
    }

    func commitSession(
        _ snapshot: SessionSnapshot,
        profile: PlayerProfile,
        achievements: [Achievement]
    ) throws {
        try withTransaction {
            try insertSession(snapshot)
            try savePlayerProfile(profile)
            try upsertAchievements(achievements)
        }
    }

    func fetchSessions(limit: Int) throws -> [SessionResult] {
        try query(
            """
            SELECT \(Self.sessionColumns)
            FROM session_result
            ORDER BY started_at DESC
            LIMIT ?;
            """,
            bind: { try $0.bind(limit, at: 1) },
            map: Self.mapSession
        )
    }

    func fetchSessions(since date: Date) throws -> [SessionResult] {
        try query(
            """
            SELECT \(Self.sessionColumns)
            FROM session_result
            WHERE started_at >= ?
            ORDER BY started_at ASC;
            """,
            bind: { try $0.bind(date, at: 1) },
            map: Self.mapSession
        )
    }

    func fetchSessions(archetypeID: String, difficulty: Difficulty, limit: Int) throws -> [SessionResult] {
        try query(
            """
            SELECT \(Self.sessionColumns)
            FROM session_result
            WHERE training_id IN (
                SELECT id FROM training WHERE archetype_id = ? AND difficulty = ?
            )
            ORDER BY started_at DESC
            LIMIT ?;
            """,
            bind: { statement in
                try statement.bind(archetypeID, at: 1)
                try statement.bind(difficulty.rawValue, at: 2)
                try statement.bind(limit, at: 3)
            },
            map: Self.mapSession
        )
    }

    func fetchSession(id: UUID) throws -> SessionResult? {
        try queryOne(
            "SELECT \(Self.sessionColumns) FROM session_result WHERE id = ?;",
            bind: { try $0.bind(id, at: 1) },
            map: Self.mapSession
        )
    }

    func fetchHitSamples(sessionID: UUID) throws -> [HitSample] {
        try query(
            """
            SELECT id, session_id, elapsed, reaction_ms, offset_from_center, beat_offset_ms, kind
            FROM hit_sample WHERE session_id = ? ORDER BY elapsed ASC;
            """,
            bind: { try $0.bind(sessionID, at: 1) }
        ) { statement in
            let raw = try statement.string(at: 6)
            guard let kind = HitKind(rawValue: raw) else {
                throw StoreFault.stepFailed("Unknown hit kind \"\(raw)\"")
            }
            return HitSample(
                id: try statement.uuid(at: 0),
                sessionID: try statement.uuid(at: 1),
                elapsed: statement.double(at: 2),
                reactionMs: statement.double(at: 3),
                offsetFromCenter: statement.double(at: 4),
                beatOffsetMs: statement.optionalDouble(at: 5),
                kind: kind
            )
        }
    }

    func bestScore(trainingID: UUID) throws -> Int? {
        try optionalScalarInt("SELECT MAX(score) FROM session_result WHERE training_id = ?;") {
            try $0.bind(trainingID, at: 1)
        }
    }

    func sessionTotals() throws -> SessionTotals {
        var totals = SessionTotals()
        totals.totalHits = try scalarInt("SELECT COALESCE(SUM(hits), 0) FROM session_result;")
        let rankRows = try query(
            "SELECT rank, COUNT(*) FROM session_result GROUP BY rank;",
            map: { statement -> (String, Int) in
                (try statement.string(at: 0), statement.int(at: 1))
            }
        )
        for row in rankRows {
            guard let rank = Rank(rawValue: row.0) else {
                throw StoreFault.stepFailed("Unknown rank \"\(row.0)\"")
            }
            totals.rankCounts[rank] = row.1
        }
        return totals
    }

    func bestRankByCategory() throws -> [TrainingCategory: Rank] {
        let rows = try query(
            """
            SELECT t.category, s.rank
            FROM session_result s
            JOIN training t ON t.id = s.training_id;
            """
        ) { statement -> (String, String) in
            (try statement.string(at: 0), try statement.string(at: 1))
        }

        var best: [TrainingCategory: Rank] = [:]
        for row in rows {
            guard let category = TrainingCategory(rawValue: row.0) else {
                throw StoreFault.stepFailed("Unknown training category \"\(row.0)\"")
            }
            guard let rank = Rank(rawValue: row.1) else {
                throw StoreFault.stepFailed("Unknown rank \"\(row.1)\"")
            }
            if rank > (best[category] ?? .d) {
                best[category] = rank
            }
        }
        return best
    }

    func pruneHitSamples(keepingRecentSessions: Int) throws {
        try run(
            """
            DELETE FROM hit_sample WHERE session_id NOT IN (
                SELECT id FROM session_result ORDER BY started_at DESC LIMIT ?
            );
            """
        ) { try $0.bind(keepingRecentSessions, at: 1) }
    }

    func deleteAllSessions() throws {
        try withTransaction {
            try execute("DELETE FROM hit_sample;")
            try execute("DELETE FROM session_result;")
        }
    }

    func sessionCount() throws -> Int {
        try scalarInt("SELECT COUNT(*) FROM session_result;")
    }

    private static func mapSession(_ statement: RowHandle) throws -> SessionResult {
        let rawRank = try statement.string(at: 16)
        guard let rank = Rank(rawValue: rawRank) else {
            throw StoreFault.stepFailed("Unknown rank \"\(rawRank)\"")
        }
        return SessionResult(
            id: try statement.uuid(at: 0),
            trainingID: try statement.uuid(at: 1),
            startedAt: statement.date(at: 2),
            durationSeconds: statement.double(at: 3),
            score: statement.int(at: 4),
            hits: statement.int(at: 5),
            misses: statement.int(at: 6),
            decoyHits: statement.int(at: 7),
            expiredTargets: statement.int(at: 8),
            accuracy: statement.double(at: 9),
            averageReactionMs: statement.double(at: 10),
            bestReactionMs: statement.double(at: 11),
            stability: statement.double(at: 12),
            rhythmAccuracy: statement.optionalDouble(at: 13),
            enduranceRatio: statement.double(at: 14),
            maxCombo: statement.int(at: 15),
            rank: rank,
            experienceEarned: statement.int(at: 17),
            wasPersonalBest: statement.bool(at: 18)
        )
    }
}
