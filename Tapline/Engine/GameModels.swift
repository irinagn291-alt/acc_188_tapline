import CoreGraphics
import Foundation

struct LiveTarget: Identifiable, Hashable, Sendable {
    let id: UUID
    var origin: CGPoint
    var spawnElapsed: Double
    var tappableAt: Double
    var expiresAt: Double?
    var isDecoy: Bool
    var sequenceIndex: Int
    var baseRadius: Double
    var movement: MovementType
    var movementSpeed: Double
    var movementAmplitude: Double
    var movementPeriod: Double
    var shrinkRatePerSecond: Double
    var requiresHold: Bool
    var holdDurationSeconds: Double
    var requiresSwipe: Bool
    var swipeDirection: SwipeDirection?
    var holdStartedAt: Double?

    func radius(at elapsed: Double) -> Double {
        let age = max(0, elapsed - spawnElapsed)
        let shrunk = baseRadius - shrinkRatePerSecond * age
        return max(8, shrunk)
    }

    func center(at elapsed: Double, in fieldSize: CGSize? = nil) -> CGPoint {
        let age = max(0, elapsed - spawnElapsed)
        let offset = MovementSolver.offset(
            type: movement,
            elapsed: age,
            speed: movementSpeed,
            amplitude: movementAmplitude,
            period: movementPeriod
        )
        let point = CGPoint(x: origin.x + offset.x, y: origin.y + offset.y)
        guard let fieldSize, fieldSize.width > 0, fieldSize.height > 0 else { return point }

        let inset = radius(at: elapsed)
        return CGPoint(
            x: clamp(point.x, inset, max(inset, fieldSize.width - inset)),
            y: clamp(point.y, inset, max(inset, fieldSize.height - inset))
        )
    }

    private func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
        min(max(value, lower), upper)
    }

    func isTappable(at elapsed: Double) -> Bool {
        elapsed >= tappableAt
    }
}

enum GamePhase: Equatable, Sendable {
    case ready
    case playing
    case finished
    case abandoned(reason: String)
}

enum GameEvent: Equatable, Sendable {
    case hit
    case miss
    case decoy
    case expired
    case finished
    case abandoned
}

struct SyntheticDrills {
    static func warmup() -> TrainingParameters {
        TrainingParameters(
            durationSeconds: 60,
            targetCount: 2,
            targetDiameter: 56,
            targetLifetime: 2.0,
            spawnIntervalMin: 0.45,
            spawnIntervalMax: 0.95,
            movement: .sine,
            movementSpeed: 80,
            movementAmplitude: 50,
            movementPeriod: 2.0,
            shrinkRatePerSecond: 0,
            decoyRatio: 0.1,
            sequenceLength: 1,
            beatInterval: nil,
            beatToleranceSeconds: 0.15,
            requiresHold: false,
            holdDurationSeconds: 0,
            requiresSwipe: false,
            swipeDirection: nil,
            parScore: 0
        )
    }

    static func freePractice() -> TrainingParameters {
        TrainingParameters(
            durationSeconds: 90,
            targetCount: 1,
            targetDiameter: 64,
            targetLifetime: 2.5,
            spawnIntervalMin: 0.6,
            spawnIntervalMax: 1.2,
            movement: .still,
            movementSpeed: 60,
            movementAmplitude: 40,
            movementPeriod: 2.0,
            shrinkRatePerSecond: 0,
            decoyRatio: 0,
            sequenceLength: 1,
            beatInterval: nil,
            beatToleranceSeconds: 0.15,
            requiresHold: false,
            holdDurationSeconds: 0,
            requiresSwipe: false,
            swipeDirection: nil,
            parScore: 0
        )
    }

    static func calibration() -> TrainingParameters {
        TrainingParameters(
            durationSeconds: 30,
            targetCount: 1,
            targetDiameter: 72,
            targetLifetime: 2.2,
            spawnIntervalMin: 0.5,
            spawnIntervalMax: 0.9,
            movement: .still,
            movementSpeed: 0,
            movementAmplitude: 0,
            movementPeriod: 1,
            shrinkRatePerSecond: 0,
            decoyRatio: 0,
            sequenceLength: 1,
            beatInterval: nil,
            beatToleranceSeconds: 0.15,
            requiresHold: false,
            holdDurationSeconds: 0,
            requiresSwipe: false,
            swipeDirection: nil,
            parScore: 0
        )
    }
}
