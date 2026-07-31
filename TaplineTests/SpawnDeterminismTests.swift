import CoreGraphics
import Foundation
import Testing
@testable import Tapline

struct SpawnDeterminismTests {
    @Test func replayingStoredSessionSeedProducesIdenticalSpawnSequence() {
        let trainingID = UUID(uuidString: "AAAAAAAA-BBBB-4CCC-8DDD-EEEEEEEEEEEE")!
        let startedAtUnix: Int64 = 1_700_000_000
        let seed = DeterministicRNG.sessionSeed(trainingID: trainingID, startedAtUnix: startedAtUnix)
        let params = TrainingParameters(
            durationSeconds: 40,
            targetCount: 3,
            targetDiameter: 50,
            targetLifetime: 2,
            spawnIntervalMin: 0.4,
            spawnIntervalMax: 0.8,
            movement: .linear,
            movementSpeed: 90,
            movementAmplitude: 40,
            movementPeriod: 2,
            shrinkRatePerSecond: 0,
            decoyRatio: 0.1,
            sequenceLength: 1,
            beatInterval: nil,
            beatToleranceSeconds: 0.12,
            requiresHold: false,
            holdDurationSeconds: 0,
            requiresSwipe: false,
            swipeDirection: nil,
            parScore: 1200
        )
        let field = CGSize(width: 390, height: 700)
        let first = SpawnReplay.sequence(seed: seed, parameters: params, fieldSize: field, count: 32)
        let second = SpawnReplay.sequence(seed: seed, parameters: params, fieldSize: field, count: 32)
        #expect(first.count == 32)
        #expect(first == second)

        let otherSeed = seed &+ 1
        let third = SpawnReplay.sequence(seed: otherSeed, parameters: params, fieldSize: field, count: 32)
        #expect(first != third)
    }

    @Test func sessionSeedUsesUnixSecondsNotHashValue() {
        let id = UUID(uuidString: "11111111-2222-4333-8444-555555555555")!
        let a = DeterministicRNG.sessionSeed(trainingID: id, startedAtUnix: 100)
        let b = DeterministicRNG.sessionSeed(trainingID: id, startedAtUnix: 100)
        let c = DeterministicRNG.sessionSeed(trainingID: id, startedAtUnix: 101)
        #expect(a == b)
        #expect(a != c)
    }
}
