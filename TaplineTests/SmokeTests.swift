import Testing
@testable import Tapline

struct SmokeTests {
    @Test func moduleImports() {
        #expect(ThemeID.allCases.count == 3)
        #expect(Difficulty.allCases.count == 7)
        #expect(TrainingCategory.allCases.count == 8)
    }
}
