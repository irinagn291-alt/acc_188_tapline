import CoreGraphics
import Foundation
import Testing
@testable import Tapline

struct MovementSolverTests {
    @Test func noNaNAtElapsedZero() {
        for type in MovementType.allCases {
            let point = MovementSolver.offset(
                type: type,
                elapsed: 0,
                speed: 80,
                amplitude: 60,
                period: 2
            )
            #expect(point.x.isFinite)
            #expect(point.y.isFinite)
            #expect(!point.x.isNaN && !point.y.isNaN)
        }
    }

    @Test func positionsStayBounded() {
        for type in MovementType.allCases {
            for step in 0...240 {
                let t = Double(step) / 120
                let point = MovementSolver.offset(
                    type: type,
                    elapsed: t,
                    speed: 100,
                    amplitude: 80,
                    period: 1.5
                )
                #expect(abs(point.x) < 50_000)
                #expect(abs(point.y) < 50_000)
                #expect(point.x.isFinite && point.y.isFinite)
            }
        }
    }

    @Test func periodicMotionsAreContinuousAtCycleBoundary() {
        let periodic: [MovementType] = [
            .circle, .orbit, .sine, .pendulum, .ellipse, .figureEight, .zigzag, .reverse
        ]
        for type in periodic {
            let period = 2.0
            let before = MovementSolver.offset(
                type: type, elapsed: period - 0.000_1, speed: 80, amplitude: 60, period: period
            )
            let at = MovementSolver.offset(
                type: type, elapsed: period, speed: 80, amplitude: 60, period: period
            )
            let after = MovementSolver.offset(
                type: type, elapsed: period + 0.000_1, speed: 80, amplitude: 60, period: period
            )
            #expect(hypot(before.x - at.x, before.y - at.y) < 2)
            #expect(hypot(after.x - at.x, after.y - at.y) < 2)
        }
    }

    @Test func reduceMotionSubstitutesHighMotionTypes() {
        #expect(MovementSolver.effectiveType(.teleport, reduceMotion: true) == .still)
        #expect(MovementSolver.effectiveType(.spiral, reduceMotion: true) == .still)
        #expect(MovementSolver.effectiveType(.figureEight, reduceMotion: true) == .still)
        #expect(MovementSolver.effectiveType(.linear, reduceMotion: true) == .linear)
    }
}
