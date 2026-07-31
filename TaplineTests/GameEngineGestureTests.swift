import CoreGraphics
import Foundation
import Testing
@testable import Tapline

@MainActor
struct GameEngineGestureTests {
    private static func parameters(
        requiresHold: Bool = false,
        holdDurationSeconds: Double = 0,
        requiresSwipe: Bool = false,
        swipeDirection: SwipeDirection? = nil,
        decoyRatio: Double = 0,
        movement: MovementType = .still,
        targetLifetime: Double = 5
    ) -> TrainingParameters {
        TrainingParameters(
            durationSeconds: 60,
            targetCount: 1,
            targetDiameter: 60,
            targetLifetime: targetLifetime,
            spawnIntervalMin: 0.4,
            spawnIntervalMax: 0.6,
            movement: movement,
            movementSpeed: 0,
            movementAmplitude: 0,
            movementPeriod: 1,
            shrinkRatePerSecond: 0,
            decoyRatio: decoyRatio,
            sequenceLength: 1,
            beatInterval: nil,
            beatToleranceSeconds: 0.08,
            requiresHold: requiresHold,
            holdDurationSeconds: holdDurationSeconds,
            requiresSwipe: requiresSwipe,
            swipeDirection: swipeDirection,
            parScore: 1_000
        )
    }

    private static func engine(_ parameters: TrainingParameters) -> GameEngine {
        let training = Training(
            id: UUID(uuidString: "11111111-1111-4111-8111-111111111111") ?? UUID(),
            archetypeID: "test",
            name: "Test drill",
            category: .precision,
            difficulty: .normal,
            parameters: parameters,
            isFavorite: false,
            isUnlocked: true
        )
        return GameEngine(
            training: training,
            mode: .scored,
            settings: .default,
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            fieldSize: CGSize(width: 390, height: 700),
            seedOverride: 42
        )
    }

    private static func firstLiveTargetCentre(_ engine: GameEngine) throws -> CGPoint {
        engine.start()
        while engine.elapsed <= GameEngine.fadeInSeconds {
            engine.renderTick(frameDelta: 0.05)
        }
        let target = try #require(engine.targets.first)
        #expect(target.isTappable(at: engine.elapsed))
        return engine.center(of: target)
    }

    @Test func aTapThatHitsATargetIsResolvedExactlyOnce() throws {
        let engine = Self.engine(Self.parameters())
        let centre = try Self.firstLiveTargetCentre(engine)

        let resolved = engine.resolveTouch(at: centre)
        #expect(resolved)
        #expect(engine.liveTally.hits == 1)

        let end = CGPoint(x: centre.x + GameEngine.swipeThreshold + 10, y: centre.y)
        let resolvedAgain = engine.resolveTouchEnd(from: centre, to: end, alreadyResolved: resolved)

        #expect(!resolvedAgain)
        #expect(engine.liveTally.hits == 1)
        #expect(engine.liveTally.misses == 0)
        #expect(engine.liveTally.combo == 1)
    }

    @Test func aTapOnEmptySpaceCountsOneMissAndNotTwo() throws {
        let engine = Self.engine(Self.parameters())
        let centre = try Self.firstLiveTargetCentre(engine)
        let empty = CGPoint(x: centre.x + 250, y: centre.y + 250)

        let resolved = engine.resolveTouch(at: empty)
        #expect(resolved)
        engine.resolveTouchEnd(
            from: empty,
            to: CGPoint(x: empty.x + 60, y: empty.y),
            alreadyResolved: resolved
        )

        #expect(engine.liveTally.misses == 1)
        #expect(engine.liveTally.hits == 0)
    }

    @Test func aHoldTargetIsResolvedOnlyWhenTheFingerLifts() throws {
        let engine = Self.engine(Self.parameters(requiresHold: true, holdDurationSeconds: 0.25))
        let centre = try Self.firstLiveTargetCentre(engine)

        let resolved = engine.resolveTouch(at: centre)
        #expect(!resolved)
        #expect(engine.liveTally.hits == 0)
        #expect(engine.liveTally.misses == 0)

        for _ in 0..<6 { engine.renderTick(frameDelta: 0.05) }
        engine.resolveTouchEnd(from: centre, to: centre, alreadyResolved: resolved)

        #expect(engine.liveTally.hits == 1)
        #expect(engine.liveTally.misses == 0)
    }

    @Test func releasingAHoldTooEarlyCountsOneMiss() throws {
        let engine = Self.engine(Self.parameters(requiresHold: true, holdDurationSeconds: 0.5))
        let centre = try Self.firstLiveTargetCentre(engine)

        let resolved = engine.resolveTouch(at: centre)
        engine.renderTick(frameDelta: 0.1)
        engine.resolveTouchEnd(from: centre, to: centre, alreadyResolved: resolved)

        #expect(engine.liveTally.misses == 1)
        #expect(engine.liveTally.hits == 0)
    }

    @Test func aSwipeTargetIsResolvedOnceOnTheGestureEnd() throws {
        let engine = Self.engine(Self.parameters(requiresSwipe: true, swipeDirection: .right))
        let centre = try Self.firstLiveTargetCentre(engine)

        let resolved = engine.resolveTouch(at: centre)
        #expect(!resolved)

        let end = CGPoint(x: centre.x + GameEngine.swipeThreshold + 20, y: centre.y)
        engine.resolveTouchEnd(from: centre, to: end, alreadyResolved: resolved)

        #expect(engine.liveTally.hits == 1)
        #expect(engine.liveTally.misses == 0)
    }

    @Test func swipingTheWrongWayCountsOneMiss() throws {
        let engine = Self.engine(Self.parameters(requiresSwipe: true, swipeDirection: .right))
        let centre = try Self.firstLiveTargetCentre(engine)

        let resolved = engine.resolveTouch(at: centre)
        let end = CGPoint(x: centre.x - GameEngine.swipeThreshold - 20, y: centre.y)
        engine.resolveTouchEnd(from: centre, to: end, alreadyResolved: resolved)

        #expect(engine.liveTally.misses == 1)
        #expect(engine.liveTally.hits == 0)
    }

    @Test func aTapDuringFadeInIsNeitherHitNorMiss() throws {
        let engine = Self.engine(Self.parameters())
        engine.start()
        engine.renderTick(frameDelta: GameEngine.fixedDt)
        let target = try #require(engine.targets.first)
        let centre = engine.center(of: target)
        #expect(!target.isTappable(at: engine.elapsed))

        let resolved = engine.resolveTouch(at: centre)

        #expect(resolved)
        #expect(engine.liveTally.misses == 0)
        #expect(engine.liveTally.hits == 0)
    }

    @Test func everyTargetStaysInsideTheFieldForTheWholeDrill() throws {
        for movement in [MovementType.sine, .zigzag, .linear, .drift, .spiral, .accelerate] {
            let parameters = TrainingParameters(
                durationSeconds: 120,
                targetCount: 4,
                targetDiameter: 60,
                targetLifetime: 0,
                spawnIntervalMin: 0.4,
                spawnIntervalMax: 0.6,
                movement: movement,
                movementSpeed: 200,
                movementAmplitude: 90,
                movementPeriod: 1.5,
                shrinkRatePerSecond: 0,
                decoyRatio: 0,
                sequenceLength: 1,
                beatInterval: nil,
                beatToleranceSeconds: 0.08,
                requiresHold: false,
                holdDurationSeconds: 0,
                requiresSwipe: false,
                swipeDirection: nil,
                parScore: 1_000
            )
            let engine = Self.engine(parameters)
            let field = engine.fieldSize
            engine.start()

            for _ in 0..<600 {
                engine.renderTick(frameDelta: 0.2)
                for target in engine.targets {
                    let centre = engine.center(of: target)
                    let radius = target.radius(at: engine.elapsed)
                    #expect(centre.x >= -0.001)
                    #expect(centre.y >= -0.001)
                    #expect(centre.x <= field.width + 0.001)
                    #expect(centre.y <= field.height + 0.001)
                    #expect(centre.x + 0.001 >= min(radius, field.width / 2))
                    #expect(centre.y + 0.001 >= min(radius, field.height / 2))
                }
            }
        }
    }

    @Test func spawnOriginsRespectTheTargetScaleInset() {
        var settings = AppSettings.default
        settings.targetScale = 1.3
        let parameters = Self.parameters()
        var scheduler = SpawnScheduler(
            seed: 7,
            parameters: parameters,
            targetScale: settings.targetScale
        )
        let field = CGSize(width: 390, height: 700)
        let inset = max(parameters.targetDiameter * settings.targetScale, 40)

        for _ in 0..<200 {
            let plan = scheduler.nextSpawnPlan(fieldSize: field)
            #expect(plan.origin.x + 0.001 >= inset)
            #expect(plan.origin.y + 0.001 >= inset)
            #expect(plan.origin.x <= field.width - inset + 0.001)
            #expect(plan.origin.y <= field.height - inset + 0.001)
        }
    }
}
