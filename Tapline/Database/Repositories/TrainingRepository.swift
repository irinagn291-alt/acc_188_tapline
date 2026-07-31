import Foundation

struct TrainingRepository: Sendable {
    let database: SQLiteStore

    func count() async throws -> Int {
        try await database.trainingCount()
    }

    func fetchAll() async throws -> [Training] {
        try await database.fetchAllTrainings()
    }

    func fetch(id: UUID) async throws -> Training? {
        try await database.fetchTraining(id: id)
    }

    func fetchUnlockedIDs() async throws -> [UUID] {
        try await database.fetchUnlockedTrainingIDs()
    }

    @discardableResult
    func generateLibraryIfNeeded(archetypes: [TrainingArchetype], playerLevel: Int = 1) async throws -> Int {
        let existing = try await count()
        if existing > 0 { return existing }

        var trainings = LibraryGenerator.generate(archetypes: archetypes)
        LibraryGenerator.applyUnlocks(&trainings, playerLevel: playerLevel)
        guard trainings.count == LibraryGenerator.expectedCount else {
            throw LibraryError.unexpectedCount(trainings.count)
        }
        try await database.insertTrainings(trainings)
        return trainings.count
    }

    func setFavorite(id: UUID, isFavorite: Bool) async throws {
        try await database.setTrainingFavorite(id: id, isFavorite: isFavorite)
    }

    func refreshUnlocks(playerLevel: Int) async throws {
        try await database.refreshTrainingUnlocks(playerLevel: playerLevel)
    }

    func clearLibrary() async throws {
        try await database.clearTrainingLibrary()
    }
}

extension SQLiteStore {
    func trainingCount() throws -> Int {
        try scalarInt("SELECT COUNT(*) FROM training;")
    }

    func fetchAllTrainings() throws -> [Training] {
        try query(
            """
            SELECT id, archetype_id, name, category, difficulty, parameters_json, is_favorite, is_unlocked
            FROM training
            ORDER BY category, difficulty, name;
            """,
            map: Self.mapTraining
        )
    }

    func fetchTraining(id: UUID) throws -> Training? {
        try queryOne(
            """
            SELECT id, archetype_id, name, category, difficulty, parameters_json, is_favorite, is_unlocked
            FROM training WHERE id = ?;
            """,
            bind: { try $0.bind(id, at: 1) },
            map: Self.mapTraining
        )
    }

    func fetchUnlockedTrainingIDs() throws -> [UUID] {
        try query("SELECT id FROM training WHERE is_unlocked = 1 ORDER BY category, difficulty, name;") {
            try $0.uuid(at: 0)
        }
    }

    func insertTrainings(_ trainings: [Training]) throws {
        let encoder = JSONEncoder()
        try withTransaction {
            try withStatement(
                """
                INSERT INTO training (
                    id, archetype_id, name, category, difficulty,
                    parameters_json, is_favorite, is_unlocked
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
                """
            ) { statement in
                for training in trainings {
                    try statement.reset()
                    let json = try encoder.encode(training.parameters)
                    guard let jsonString = String(data: json, encoding: .utf8) else {
                        throw StoreFault.bindFailed("parameters_json encoding failed")
                    }
                    try statement.bind(training.id, at: 1)
                    try statement.bind(training.archetypeID, at: 2)
                    try statement.bind(training.name, at: 3)
                    try statement.bind(training.category.rawValue, at: 4)
                    try statement.bind(training.difficulty.rawValue, at: 5)
                    try statement.bind(jsonString, at: 6)
                    try statement.bind(training.isFavorite, at: 7)
                    try statement.bind(training.isUnlocked, at: 8)
                    _ = try statement.step()
                }
            }
        }
    }

    func setTrainingFavorite(id: UUID, isFavorite: Bool) throws {
        try run("UPDATE training SET is_favorite = ? WHERE id = ?;") { statement in
            try statement.bind(isFavorite, at: 1)
            try statement.bind(id, at: 2)
        }
    }

    func refreshTrainingUnlocks(playerLevel: Int) throws {
        try withTransaction {
            try withStatement("UPDATE training SET is_unlocked = ? WHERE difficulty = ?;") { statement in
                for difficulty in Difficulty.allCases {
                    try statement.reset()
                    try statement.bind(playerLevel >= Difficulty.unlockLevel(for: difficulty), at: 1)
                    try statement.bind(difficulty.rawValue, at: 2)
                    _ = try statement.step()
                }
            }
        }
    }

    func clearTrainingLibrary() throws {
        try withTransaction {
            try execute("DELETE FROM program_step;")
            try execute("DELETE FROM hit_sample;")
            try execute("DELETE FROM session_result;")
            try execute("DELETE FROM challenge;")
            try execute("DELETE FROM training;")
        }
    }

    private static func mapTraining(_ statement: RowHandle) throws -> Training {
        let paramsData = Data(try statement.string(at: 5).utf8)
        let parameters = try JSONDecoder().decode(TrainingParameters.self, from: paramsData)
        guard let category = TrainingCategory(rawValue: try statement.string(at: 3)),
              let difficulty = Difficulty(rawValue: try statement.string(at: 4)) else {
            throw StoreFault.stepFailed("Invalid category or difficulty")
        }
        return Training(
            id: try statement.uuid(at: 0),
            archetypeID: try statement.string(at: 1),
            name: try statement.string(at: 2),
            category: category,
            difficulty: difficulty,
            parameters: parameters,
            isFavorite: statement.bool(at: 6),
            isUnlocked: statement.bool(at: 7)
        )
    }
}
