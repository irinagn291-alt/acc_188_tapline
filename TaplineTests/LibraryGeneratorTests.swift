import Foundation
import Testing
@testable import Tapline

struct LibraryGeneratorTests {
    @Test func generatesOneHundredSixtyEightTrainings() throws {
        let archetypes = try loadArchetypes()
        #expect(archetypes.count == 24)
        let trainings = LibraryGenerator.generate(archetypes: archetypes)
        #expect(trainings.count == 168)
        #expect(Set(trainings.map(\.id)).count == 168)
    }

    @Test func difficultyScalingIsMonotonic() throws {
        let archetypes = try loadArchetypes()
        let scalable = try #require(archetypes.first(where: { $0.scalesWithDifficulty }))
        let beginner = LibraryGenerator.makeTraining(archetype: scalable, difficulty: .beginner)
        let impossible = LibraryGenerator.makeTraining(archetype: scalable, difficulty: .impossible)

        #expect(impossible.parameters.targetDiameter < beginner.parameters.targetDiameter)
        #expect(impossible.parameters.movementSpeed > beginner.parameters.movementSpeed)
        #expect(impossible.parameters.parScore > beginner.parameters.parScore)

        var lastSize = Double.greatestFiniteMagnitude
        var lastSpeed = -1.0
        var lastPar = -1
        for difficulty in Difficulty.allCases {
            let training = LibraryGenerator.makeTraining(archetype: scalable, difficulty: difficulty)
            #expect(training.parameters.targetDiameter <= lastSize)
            #expect(training.parameters.movementSpeed >= lastSpeed)
            #expect(training.parameters.parScore >= lastPar)
            lastSize = training.parameters.targetDiameter
            lastSpeed = training.parameters.movementSpeed
            lastPar = training.parameters.parScore
        }
    }

    @Test func fixedFormScalesOnlyToleranceAndPar() throws {
        let archetypes = try loadArchetypes()
        let fixed = try #require(archetypes.first(where: { !$0.scalesWithDifficulty }))
        let easy = LibraryGenerator.makeTraining(archetype: fixed, difficulty: .easy)
        let master = LibraryGenerator.makeTraining(archetype: fixed, difficulty: .master)
        #expect(easy.parameters.targetDiameter == master.parameters.targetDiameter)
        #expect(easy.parameters.movementSpeed == master.parameters.movementSpeed)
        #expect(master.parameters.beatToleranceSeconds < easy.parameters.beatToleranceSeconds)
        #expect(master.parameters.parScore > easy.parameters.parScore)
    }

    @Test func libraryInsertIsIdempotent() async throws {
        let database = try SQLiteStore(inMemory: true)
        try await Migrator.migrate(database)
        let repo = TrainingRepository(database: database)
        let archetypes = try loadArchetypes()
        let first = try await repo.generateLibraryIfNeeded(archetypes: archetypes)
        let second = try await repo.generateLibraryIfNeeded(archetypes: archetypes)
        #expect(first == 168)
        #expect(second == 168)
        #expect(try await repo.count() == 168)
    }

    private func loadArchetypes() throws -> [TrainingArchetype] {
        if let url = Bundle.main.url(forResource: "Archetypes", withExtension: "json") {
            return try LibraryGenerator.loadArchetypes(from: Data(contentsOf: url))
        }
        let path = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Tapline/Resources/Archetypes.json")
        return try LibraryGenerator.loadArchetypes(from: Data(contentsOf: path))
    }
}
