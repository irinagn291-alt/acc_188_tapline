import CoreGraphics
import Foundation

struct SpawnPlan: Hashable, Sendable {
    let origin: CGPoint
    let isDecoy: Bool
    let sequenceIndex: Int
    let movement: MovementType
}

struct SpawnScheduler: Sendable {
    private var rng: DeterministicRNG
    private let parameters: TrainingParameters
    private let reduceMotion: Bool
    private let targetScale: Double
    private var nextSpawnElapsed: Double
    private var sequenceCounter: Int
    let sessionSeed: UInt64

    init(
        seed: UInt64,
        parameters: TrainingParameters,
        reduceMotion: Bool = false,
        targetScale: Double = 1
    ) {
        self.sessionSeed = seed
        self.rng = DeterministicRNG(seed: seed)
        self.parameters = parameters
        self.reduceMotion = reduceMotion
        self.targetScale = max(targetScale, 0.1)
        self.nextSpawnElapsed = 0
        self.sequenceCounter = 1
    }

    mutating func nextSpawnPlan(fieldSize: CGSize) -> SpawnPlan {
        makePlan(fieldSize: fieldSize)
    }

    mutating func update(
        elapsed: Double,
        aliveCount: Int,
        fieldSize: CGSize
    ) -> [SpawnPlan] {
        var plans: [SpawnPlan] = []
        let maxAlive = max(1, parameters.targetCount)
        while elapsed + 0.000_1 >= nextSpawnElapsed, aliveCount + plans.count < maxAlive {
            plans.append(makePlan(fieldSize: fieldSize))
            let minI = max(0.05, parameters.spawnIntervalMin)
            let maxI = max(minI, parameters.spawnIntervalMax)
            let span = maxI - minI
            nextSpawnElapsed += minI + span * rng.unitInterval()
        }
        return plans
    }

    private mutating func makePlan(fieldSize: CGSize) -> SpawnPlan {
        let inset = max(parameters.targetDiameter * targetScale, 40)
        let width = max(fieldSize.width - inset * 2, 1)
        let height = max(fieldSize.height - inset * 2, 1)
        let x = inset + rng.unitInterval() * width
        let y = inset + rng.unitInterval() * height
        let isDecoy = parameters.decoyRatio > 0 && rng.unitInterval() < parameters.decoyRatio
        let sequenceIndex: Int
        if parameters.sequenceLength > 1 {
            sequenceIndex = sequenceCounter
            sequenceCounter += 1
            if sequenceCounter > parameters.sequenceLength {
                sequenceCounter = 1
            }
        } else {
            sequenceIndex = 1
        }
        _ = rng.next()
        let movement = MovementSolver.effectiveType(parameters.movement, reduceMotion: reduceMotion)
        return SpawnPlan(
            origin: CGPoint(x: x, y: y),
            isDecoy: isDecoy,
            sequenceIndex: sequenceIndex,
            movement: movement
        )
    }
}

enum SpawnReplay {
    static func sequence(
        seed: UInt64,
        parameters: TrainingParameters,
        fieldSize: CGSize,
        count: Int
    ) -> [CGPoint] {
        var scheduler = SpawnScheduler(seed: seed, parameters: parameters)
        return (0..<count).map { _ in scheduler.nextSpawnPlan(fieldSize: fieldSize).origin }
    }
}
