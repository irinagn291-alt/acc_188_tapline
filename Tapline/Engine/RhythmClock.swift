import Foundation

struct RhythmClock: Sendable {
    let beatInterval: Double
    let toleranceSeconds: Double

    init?(beatInterval: Double?, toleranceSeconds: Double) {
        guard let beatInterval, beatInterval > 0 else { return nil }
        self.beatInterval = beatInterval
        self.toleranceSeconds = max(toleranceSeconds, 0.000_1)
    }

    func beatOffset(at elapsed: Double) -> Double {
        let t = max(0, elapsed)
        let nearest = (t / beatInterval).rounded() * beatInterval
        return t - nearest
    }

    func isOnBeat(at elapsed: Double) -> Bool {
        abs(beatOffset(at: elapsed)) <= toleranceSeconds
    }
}
