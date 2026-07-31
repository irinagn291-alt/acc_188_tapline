import Foundation

enum LibraryGenerator {
    static let expectedCount = 24 * Difficulty.allCases.count

    static func loadArchetypes(from data: Data) throws -> [TrainingArchetype] {
        let decoder = JSONDecoder()
        return try decoder.decode([TrainingArchetype].self, from: data)
    }

    static func loadBundledArchetypes(bundle: Bundle = .main) throws -> [TrainingArchetype] {
        guard let url = bundle.url(forResource: "Archetypes", withExtension: "json") else {
            throw LibraryError.missingArchetypes
        }
        return try loadArchetypes(from: Data(contentsOf: url))
    }

    static func generate(archetypes: [TrainingArchetype]) -> [Training] {
        var result: [Training] = []
        result.reserveCapacity(archetypes.count * Difficulty.allCases.count)
        for archetype in archetypes {
            for difficulty in Difficulty.allCases {
                result.append(makeTraining(archetype: archetype, difficulty: difficulty))
            }
        }
        return result
    }

    static func makeTraining(archetype: TrainingArchetype, difficulty: Difficulty) -> Training {
        let parameters = scale(base: archetype.baseParameters, difficulty: difficulty, scales: archetype.scalesWithDifficulty)
        let name = "\(archetype.name) · \(difficulty.displayName)"
        return Training(
            id: stableID(archetypeID: archetype.id, difficulty: difficulty),
            archetypeID: archetype.id,
            name: name,
            category: archetype.category,
            difficulty: difficulty,
            parameters: parameters,
            isFavorite: false,
            isUnlocked: Difficulty.unlockLevel(for: difficulty) <= 1
        )
    }

    static func scale(base: TrainingParameters, difficulty: Difficulty, scales: Bool) -> TrainingParameters {
        let d = Double(difficulty.index)
        var p = base

        let toleranceScale = 1.40 - 0.13 * d
        let parScore = Int((Double(base.parScore) * (1 + 0.18 * d)).rounded())

        if !scales {
            p.beatToleranceSeconds = base.beatToleranceSeconds * toleranceScale
            p.parScore = parScore
            return p
        }

        let sizeScale = 1.30 - 0.10 * d
        let speedScale = 0.70 + 0.15 * d
        let lifetimeScale = 1.40 - 0.12 * d
        let spawnScale = 1.35 - 0.11 * d

        p.targetDiameter = base.targetDiameter * sizeScale
        p.movementSpeed = base.movementSpeed * speedScale
        if base.targetLifetime > 0 {
            p.targetLifetime = base.targetLifetime * lifetimeScale
        }
        p.spawnIntervalMin = base.spawnIntervalMin * spawnScale
        p.spawnIntervalMax = base.spawnIntervalMax * spawnScale
        p.beatToleranceSeconds = base.beatToleranceSeconds * toleranceScale
        p.decoyRatio = min(0.5, base.decoyRatio + 0.03 * d)
        p.targetCount = base.targetCount
            + (difficulty.index >= 4 ? 1 : 0)
            + (difficulty.index == 6 ? 1 : 0)
        p.parScore = parScore
        return p
    }

    static func applyUnlocks(_ trainings: inout [Training], playerLevel: Int) {
        for i in trainings.indices {
            trainings[i].isUnlocked = playerLevel >= Difficulty.unlockLevel(for: trainings[i].difficulty)
        }
    }

    static func stableID(archetypeID: String, difficulty: Difficulty) -> UUID {
        let key = "tapline.training.\(archetypeID).\(difficulty.rawValue)"
        var hash = DeterministicRNG.fnv1a64(key)
        var bytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<8 {
            bytes[i] = UInt8((hash >> (i * 8)) & 0xFF)
        }
        hash = DeterministicRNG.fnv1a64(key + "#2")
        for i in 0..<8 {
            bytes[8 + i] = UInt8((hash >> (i * 8)) & 0xFF)
        }
        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}

enum LibraryError: Error, LocalizedError {
    case missingArchetypes
    case unexpectedCount(Int)

    var errorDescription: String? {
        switch self {
        case .missingArchetypes: "Archetypes.json is missing from the bundle."
        case .unexpectedCount(let n): "Expected 168 trainings, got \(n)."
        }
    }
}
