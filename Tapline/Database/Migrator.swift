import Foundation

enum Migrator {
    static let currentVersion = 1

    static func migrate(_ database: SQLiteStore) async throws {
        let version = try await database.userVersion()
        if version > currentVersion {
            throw StoreFault.futureVersion(version)
        }
        if version < 1 {
            try await database.applySchema(SchemaV1.sql, version: 1)
        }
    }
}

enum SchemaV1 {
    static let sql = """
    CREATE TABLE IF NOT EXISTS training (
        id TEXT PRIMARY KEY NOT NULL,
        archetype_id TEXT NOT NULL,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        parameters_json TEXT NOT NULL,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_unlocked INTEGER NOT NULL DEFAULT 1
    );

    CREATE TABLE IF NOT EXISTS session_result (
        id TEXT PRIMARY KEY NOT NULL,
        training_id TEXT NOT NULL REFERENCES training(id),
        started_at INTEGER NOT NULL,
        duration_seconds REAL NOT NULL,
        score INTEGER NOT NULL,
        hits INTEGER NOT NULL,
        misses INTEGER NOT NULL,
        decoy_hits INTEGER NOT NULL,
        expired_targets INTEGER NOT NULL,
        accuracy REAL NOT NULL,
        average_reaction_ms REAL NOT NULL,
        best_reaction_ms REAL NOT NULL,
        stability REAL NOT NULL,
        rhythm_accuracy REAL,
        endurance_ratio REAL NOT NULL,
        max_combo INTEGER NOT NULL,
        rank TEXT NOT NULL,
        experience_earned INTEGER NOT NULL,
        was_personal_best INTEGER NOT NULL
    );

    CREATE TABLE IF NOT EXISTS hit_sample (
        id TEXT PRIMARY KEY NOT NULL,
        session_id TEXT NOT NULL REFERENCES session_result(id) ON DELETE CASCADE,
        elapsed REAL NOT NULL,
        reaction_ms REAL NOT NULL,
        offset_from_center REAL NOT NULL,
        beat_offset_ms REAL,
        kind TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS achievement (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        detail TEXT NOT NULL,
        condition_json TEXT NOT NULL,
        unlocked_at INTEGER,
        progress REAL NOT NULL DEFAULT 0
    );

    CREATE TABLE IF NOT EXISTS custom_program (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        rest_between_seconds INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        last_run_at INTEGER
    );

    CREATE TABLE IF NOT EXISTS program_step (
        program_id TEXT NOT NULL REFERENCES custom_program(id) ON DELETE CASCADE,
        sort_index INTEGER NOT NULL,
        training_id TEXT NOT NULL REFERENCES training(id),
        PRIMARY KEY (program_id, sort_index)
    );

    CREATE TABLE IF NOT EXISTS challenge (
        id TEXT PRIMARY KEY NOT NULL,
        kind TEXT NOT NULL,
        period_key INTEGER NOT NULL,
        training_ids_json TEXT NOT NULL,
        required_rank TEXT NOT NULL,
        completed_training_ids_json TEXT NOT NULL,
        is_complete INTEGER NOT NULL,
        expires_at INTEGER NOT NULL
    );

    CREATE TABLE IF NOT EXISTS player_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        level INTEGER NOT NULL,
        experience INTEGER NOT NULL,
        total_sessions INTEGER NOT NULL,
        total_play_seconds REAL NOT NULL,
        best_rank TEXT NOT NULL,
        current_streak_days INTEGER NOT NULL,
        longest_streak_days INTEGER NOT NULL,
        last_played_day INTEGER
    );

    CREATE INDEX IF NOT EXISTS idx_session_result_training_started
        ON session_result(training_id, started_at);
    CREATE INDEX IF NOT EXISTS idx_session_result_started
        ON session_result(started_at);
    CREATE INDEX IF NOT EXISTS idx_hit_sample_session
        ON hit_sample(session_id);
    CREATE INDEX IF NOT EXISTS idx_training_category_difficulty
        ON training(category, difficulty);

    INSERT OR IGNORE INTO player_profile (
        id, level, experience, total_sessions, total_play_seconds,
        best_rank, current_streak_days, longest_streak_days, last_played_day
    ) VALUES (1, 1, 0, 0, 0.0, 'd', 0, 0, NULL);
    """
}
