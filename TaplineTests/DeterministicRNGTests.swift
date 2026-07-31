import Testing
@testable import Tapline

struct DeterministicRNGTests {
    @Test func knownSeedSequence() {
        var rng = DeterministicRNG(seed: 12_345)
        let values = (0..<5).map { _ in rng.next() }
        #expect(values == [
            2_454_886_589_211_414_944,
            3_778_200_017_661_327_597,
            2_205_171_434_679_333_405,
            3_248_800_117_070_709_450,
            9_350_289_611_492_784_363
        ])
    }

    @Test func splitmix64MatchesNextFromSeed() {
        let input: UInt64 = 99
        #expect(DeterministicRNG.splitmix64(input) == {
            var rng = DeterministicRNG(seed: input)
            return rng.next()
        }())
    }

    @Test func fnv1aIsStableAcrossCalls() {
        let a = DeterministicRNG.fnv1a64("deadbeef")
        let b = DeterministicRNG.fnv1a64("deadbeef")
        #expect(a == b)
        #expect(a != DeterministicRNG.fnv1a64("deadbeee"))
    }
}
