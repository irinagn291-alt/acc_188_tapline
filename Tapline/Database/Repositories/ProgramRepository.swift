import Foundation

struct ProgramRepository: Sendable {
    let database: SQLiteStore

    func fetchAll() async throws -> [CustomProgram] {
        try await database.fetchPrograms()
    }

    func upsert(_ program: CustomProgram) async throws {
        try await database.upsertProgram(program)
    }

    func delete(id: UUID) async throws {
        try await database.deleteProgram(id: id)
    }
}

extension SQLiteStore {
    func fetchPrograms() throws -> [CustomProgram] {
        let stepRows = try query(
            "SELECT program_id, training_id FROM program_step ORDER BY program_id, sort_index ASC;",
            map: { statement -> (UUID, UUID) in
                (try statement.uuid(at: 0), try statement.uuid(at: 1))
            }
        )
        var stepsByProgram: [UUID: [UUID]] = [:]
        for row in stepRows {
            stepsByProgram[row.0, default: []].append(row.1)
        }

        return try query(
            """
            SELECT id, name, rest_between_seconds, created_at, last_run_at
            FROM custom_program ORDER BY created_at DESC;
            """
        ) { statement in
            let id = try statement.uuid(at: 0)
            return CustomProgram(
                id: id,
                name: try statement.string(at: 1),
                trainingIDs: stepsByProgram[id] ?? [],
                restBetweenSeconds: statement.int(at: 2),
                createdAt: statement.date(at: 3),
                lastRunAt: statement.optionalDate(at: 4)
            )
        }
    }

    func upsertProgram(_ program: CustomProgram) throws {
        try withTransaction {
            try run(
                """
                INSERT INTO custom_program (id, name, rest_between_seconds, created_at, last_run_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    name = excluded.name,
                    rest_between_seconds = excluded.rest_between_seconds,
                    last_run_at = excluded.last_run_at;
                """
            ) { statement in
                try statement.bind(program.id, at: 1)
                try statement.bind(program.name, at: 2)
                try statement.bind(program.restBetweenSeconds, at: 3)
                try statement.bind(program.createdAt, at: 4)
                try statement.bindOptional(program.lastRunAt, at: 5)
            }

            try run("DELETE FROM program_step WHERE program_id = ?;") {
                try $0.bind(program.id, at: 1)
            }

            guard !program.trainingIDs.isEmpty else { return }
            try withStatement(
                "INSERT INTO program_step (program_id, sort_index, training_id) VALUES (?, ?, ?);"
            ) { insert in
                for (index, trainingID) in program.trainingIDs.enumerated() {
                    try insert.reset()
                    try insert.bind(program.id, at: 1)
                    try insert.bind(index, at: 2)
                    try insert.bind(trainingID, at: 3)
                    _ = try insert.step()
                }
            }
        }
    }

    func deleteProgram(id: UUID) throws {
        try withTransaction {
            try run("DELETE FROM program_step WHERE program_id = ?;") { try $0.bind(id, at: 1) }
            try run("DELETE FROM custom_program WHERE id = ?;") { try $0.bind(id, at: 1) }
        }
    }
}
