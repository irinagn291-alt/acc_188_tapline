import Foundation

struct PlayerProfileRepository: Sendable {
    let database: SQLiteStore

    func fetch() async throws -> PlayerProfile {
        try await database.fetchPlayerProfile()
    }

    func save(_ profile: PlayerProfile) async throws {
        try await database.savePlayerProfile(profile)
    }

    func resetProgress() async throws {
        try await database.resetProgress()
    }
}

extension SQLiteStore {
    func fetchPlayerProfile() throws -> PlayerProfile {
        let profile = try queryOne(
            """
            SELECT level, experience, total_sessions, total_play_seconds, best_rank,
                   current_streak_days, longest_streak_days, last_played_day
            FROM player_profile WHERE id = 1;
            """
        ) { statement in
            guard let bestRank = Rank(rawValue: try statement.string(at: 4)) else {
                throw StoreFault.stepFailed("Invalid best_rank")
            }
            return PlayerProfile(
                level: statement.int(at: 0),
                experience: statement.int(at: 1),
                totalSessions: statement.int(at: 2),
                totalPlaySeconds: statement.double(at: 3),
                bestRank: bestRank,
                currentStreakDays: statement.int(at: 5),
                longestStreakDays: statement.int(at: 6),
                lastPlayedDay: statement.optionalInt(at: 7)
            )
        }
        return profile ?? .fresh
    }

    func savePlayerProfile(_ profile: PlayerProfile) throws {
        try run(
            """
            UPDATE player_profile SET
                level = ?, experience = ?, total_sessions = ?, total_play_seconds = ?,
                best_rank = ?, current_streak_days = ?, longest_streak_days = ?, last_played_day = ?
            WHERE id = 1;
            """
        ) { statement in
            try statement.bind(profile.level, at: 1)
            try statement.bind(profile.experience, at: 2)
            try statement.bind(profile.totalSessions, at: 3)
            try statement.bind(profile.totalPlaySeconds, at: 4)
            try statement.bind(profile.bestRank.rawValue, at: 5)
            try statement.bind(profile.currentStreakDays, at: 6)
            try statement.bind(profile.longestStreakDays, at: 7)
            try statement.bindOptional(profile.lastPlayedDay, at: 8)
        }
    }

    func resetProgress() throws {
        try withTransaction {
            try execute("DELETE FROM hit_sample;")
            try execute("DELETE FROM session_result;")
            try execute("DELETE FROM challenge;")
            try execute("DELETE FROM program_step;")
            try execute("DELETE FROM custom_program;")
            try execute(
                """
                UPDATE player_profile SET
                    level = 1, experience = 0, total_sessions = 0, total_play_seconds = 0,
                    best_rank = 'd', current_streak_days = 0, longest_streak_days = 0,
                    last_played_day = NULL
                WHERE id = 1;
                """
            )
        }
    }
}
