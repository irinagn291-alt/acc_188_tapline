import Foundation
import Testing
@testable import Tapline

struct DailyChallengeDeterminismTests {
    @Test func dailyChallengeStableAcrossSeparateLaunches() throws {
        let unlocked = (0..<50).map { _ in UUID() }
        let dayNumber = 20_000

        let first = ChallengeResolver.dailyTrainingID(dayNumber: dayNumber, unlockedTrainingIDs: unlocked)
        let second = ChallengeResolver.dailyTrainingID(dayNumber: dayNumber, unlockedTrainingIDs: unlocked)
        let third = ChallengeResolver.dailyTrainingID(dayNumber: dayNumber, unlockedTrainingIDs: unlocked)

        #expect(first != nil)
        #expect(first == second)
        #expect(second == third)

        let input = UInt64(bitPattern: Int64(dayNumber)) ^ 0x5DEECE66D
        let seed = DeterministicRNG.splitmix64(input)
        #expect(seed == 14_183_203_699_786_460_843)
        let expectedIndex = Int(seed % UInt64(unlocked.count))
        #expect(expectedIndex == 43)
        #expect(first == unlocked[expectedIndex])
    }

    @Test func differentDaysProduceDifferentSeeds() {
        let unlocked = (0..<20).map { _ in UUID() }
        let a = ChallengeResolver.dailyTrainingID(dayNumber: 1, unlockedTrainingIDs: unlocked)
        let b = ChallengeResolver.dailyTrainingID(dayNumber: 2, unlockedTrainingIDs: unlocked)
        #expect(a != b)
    }
}
