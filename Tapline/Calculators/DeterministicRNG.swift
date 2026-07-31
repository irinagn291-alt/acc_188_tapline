import Foundation

struct DeterministicRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func unitInterval() -> Double {
        Double(next() >> 11) * (1.0 / 9_007_199_254_740_992.0)
    }

    static func splitmix64(_ input: UInt64) -> UInt64 {
        var rng = DeterministicRNG(seed: input)
        return rng.next()
    }

    static func fnv1a64(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }

    static func sessionSeed(trainingID: UUID, startedAt: Date) -> UInt64 {
        fnv1a64(trainingID.uuidString) ^ UInt64(bitPattern: Int64(startedAt.timeIntervalSince1970.rounded()))
    }

    static func sessionSeed(trainingID: UUID, startedAtUnix: Int64) -> UInt64 {
        fnv1a64(trainingID.uuidString) ^ UInt64(bitPattern: startedAtUnix)
    }
}

enum DayNumber {
    static func current(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: now)
        return Int(floor(start.timeIntervalSince1970 / 86_400))
    }

    static func weekNumber(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let year = calendar.component(.yearForWeekOfYear, from: now)
        let week = calendar.component(.weekOfYear, from: now)
        return year * 100 + week
    }
}

enum ChallengeResolver {
    static func dailyTrainingID(dayNumber: Int, unlockedTrainingIDs: [UUID]) -> UUID? {
        guard !unlockedTrainingIDs.isEmpty else { return nil }
        let input = UInt64(bitPattern: Int64(dayNumber)) ^ 0x5DEECE66D
        let seed = DeterministicRNG.splitmix64(input)
        let index = Int(seed % UInt64(unlockedTrainingIDs.count))
        return unlockedTrainingIDs[index]
    }

    static func weeklyTrainingIDs(weekNumber: Int, unlockedTrainingIDs: [UUID], count: Int = 7) -> [UUID] {
        guard !unlockedTrainingIDs.isEmpty else { return [] }
        var rng = DeterministicRNG(seed: UInt64(bitPattern: Int64(weekNumber)) ^ 0x5DEECE66D)
        var remaining = unlockedTrainingIDs
        var picked: [UUID] = []
        let target = min(count, remaining.count)
        for _ in 0..<target {
            let index = Int(rng.next() % UInt64(remaining.count))
            picked.append(remaining.remove(at: index))
        }
        return picked
    }
}
