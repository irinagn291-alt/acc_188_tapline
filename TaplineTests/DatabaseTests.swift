import Foundation
import Testing
@testable import Tapline

struct DatabaseTests {
    @Test func migratesToSchemaVersionOne() async throws {
        let database = try SQLiteStore(inMemory: true)
        #expect(try await database.userVersion() == 0)
        try await Migrator.migrate(database)
        #expect(try await database.userVersion() == 1)
        try await Migrator.migrate(database)
        #expect(try await database.userVersion() == 1)
    }

    @Test func refusesFutureVersions() async throws {
        let database = try SQLiteStore(inMemory: true)
        try await database.setUserVersion(99)
        do {
            try await Migrator.migrate(database)
            Issue.record("Expected futureVersion error")
        } catch let error as StoreFault {
            guard case .futureVersion(99) = error else {
                Issue.record("Unexpected error \(error)")
                return
            }
        }
    }

    @Test func bindsValuesWithoutInterpolation() async throws {
        let database = try SQLiteStore(inMemory: true)
        try await Migrator.migrate(database)
        let id = UUID()
        try await database.withStatement(
            """
            INSERT INTO challenge (
                id, kind, period_key, training_ids_json, required_rank,
                completed_training_ids_json, is_complete, expires_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """
        ) { statement in
            try statement.bind(id, at: 1)
            try statement.bind("daily", at: 2)
            try statement.bind(20_000, at: 3)
            try statement.bind("[]", at: 4)
            try statement.bind("b", at: 5)
            try statement.bind("[]", at: 6)
            try statement.bind(false, at: 7)
            try statement.bind(Date(timeIntervalSince1970: 1_700_000_000), at: 8)
            _ = try statement.step()
        }

        let periodKey = try await database.withStatement(
            "SELECT period_key, kind FROM challenge WHERE id = ?;"
        ) { statement -> Int in
            try statement.bind(id, at: 1)
            #expect(try statement.step())
            #expect(try statement.string(at: 1) == "daily")
            return statement.int(at: 0)
        }
        #expect(periodKey == 20_000)
    }

    @Test func playerProfileRoundTrip() async throws {
        let database = try SQLiteStore(inMemory: true)
        try await Migrator.migrate(database)
        let repo = PlayerProfileRepository(database: database)
        var profile = try await repo.fetch()
        profile.level = 12
        profile.experience = 4_200
        profile.bestRank = .s
        profile.currentStreakDays = 3
        profile.lastPlayedDay = 20_000
        try await repo.save(profile)
        let loaded = try await repo.fetch()
        #expect(loaded.level == 12)
        #expect(loaded.experience == 4_200)
        #expect(loaded.bestRank == .s)
        #expect(loaded.currentStreakDays == 3)
        #expect(loaded.lastPlayedDay == 20_000)
    }
}
