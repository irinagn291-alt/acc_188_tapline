import Combine
import CoreGraphics
import Foundation

@MainActor
final class GameEngine: ObservableObject {
    static let fixedDt = 1.0 / 120.0
    static let fadeInSeconds = 0.12
    static let hitForgiveness = 1.15
    static let swipeThreshold: Double = 24
    static let holdTolerance = 0.02

    let training: Training?
    let mode: PlayMode
    let parameters: TrainingParameters
    let difficulty: Difficulty
    let sessionSeed: UInt64
    let startedAt: Date
    let scored: Bool
    let settings: AppSettings

    @Published private(set) var phase: GamePhase = .ready
    @Published private(set) var lastEvent: GameEvent?
    @Published private(set) var snapshot: SessionSnapshot?

    @Published private(set) var score: Int = 0
    @Published private(set) var combo: Int = 0
    @Published private(set) var lastReactionMs: Double?
    @Published private(set) var remainingTime: Double = 0

    private(set) var elapsed: Double = 0
    private(set) var targets: [LiveTarget] = []
    private(set) var fieldSize: CGSize = CGSize(width: 390, height: 700)

    static let hudInterval = 1.0 / 10.0

    private var scheduler: SpawnScheduler
    private var recorder: SessionRecorder
    private var rhythm: RhythmClock?
    private var accumulator: Double = 0
    private var expectedSequence = 1
    private var holdingTargetID: UUID?
    private var lastHudPublish: Double = -.greatestFiniteMagnitude
    private var lastFrameDate: Date?
    private var frameClockTask: Task<Void, Never>?

    init(
        training: Training?,
        mode: PlayMode,
        settings: AppSettings,
        startedAt: Date = Date(),
        fieldSize: CGSize = CGSize(width: 390, height: 700),
        seedOverride: UInt64? = nil
    ) {
        self.training = training
        self.mode = mode
        self.settings = settings
        self.startedAt = startedAt
        self.fieldSize = fieldSize
        self.remainingTime = 0

        let params: TrainingParameters
        let difficulty: Difficulty
        let trainingID: UUID
        switch mode {
        case .scored:
            if let drill = training {
                params = drill.parameters
                difficulty = drill.difficulty
                trainingID = drill.id
            } else {
                params = SyntheticDrills.warmup()
                difficulty = .normal
                trainingID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
            }
        case .warmup:
            params = training?.parameters ?? SyntheticDrills.warmup()
            difficulty = .normal
            trainingID = training?.id ?? UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
        case .freePractice:
            params = training?.parameters ?? SyntheticDrills.freePractice()
            difficulty = .normal
            trainingID = training?.id ?? UUID(uuidString: "00000000-0000-4000-8000-000000000002")!
        case .calibration:
            params = training?.parameters ?? SyntheticDrills.calibration()
            difficulty = .beginner
            trainingID = training?.id ?? UUID(uuidString: "00000000-0000-4000-8000-000000000003")!
        }

        self.parameters = params
        self.difficulty = difficulty
        self.scored = mode == .scored
        let seed = seedOverride ?? DeterministicRNG.sessionSeed(trainingID: trainingID, startedAt: startedAt)
        self.sessionSeed = seed
        self.scheduler = SpawnScheduler(
            seed: seed,
            parameters: params,
            reduceMotion: settings.reduceMotion,
            targetScale: settings.targetScale
        )
        self.rhythm = RhythmClock(
            beatInterval: params.beatInterval,
            toleranceSeconds: params.beatToleranceSeconds
        )
        self.recorder = SessionRecorder(
            sessionID: UUID(),
            trainingID: trainingID,
            startedAt: startedAt,
            parameters: params,
            difficulty: difficulty,
            scored: mode == .scored
        )
    }

    func start() {
        guard phase == .ready else { return }
        phase = .playing
        spawnIfNeeded()
        publish(force: true)
    }

    func attachFrameClock() {
        guard frameClockTask == nil else { return }
        lastFrameDate = nil
        frameClockTask = Task { @MainActor [weak self] in
            while let engine = self, !Task.isCancelled {
                switch engine.phase {
                case .playing:
                    let now = Date()
                    let delta = engine.lastFrameDate.map { now.timeIntervalSince($0) } ?? Self.fixedDt
                    engine.lastFrameDate = now
                    engine.renderTick(frameDelta: delta)
                case .finished, .abandoned:
                    break
                case .ready:
                    break
                }
                if case .finished = engine.phase { break }
                if case .abandoned = engine.phase { break }
                try? await Task.sleep(nanoseconds: 8_333_333)
            }
            self?.frameClockTask = nil
        }
    }

    func detachFrameClock() {
        frameClockTask?.cancel()
        frameClockTask = nil
        lastFrameDate = nil
    }

    func renderTick(frameDelta: Double) {
        guard phase == .playing else { return }
        let clamped = min(max(frameDelta, 0), 0.1)
        accumulator += clamped
        while accumulator >= Self.fixedDt {
            step(Self.fixedDt)
            accumulator -= Self.fixedDt
            if phase != .playing { break }
        }
        publish()
    }

    func updateFieldSize(_ size: CGSize) {
        if size.width > 1, size.height > 1 {
            fieldSize = size
        }
    }

    func abandon(reason: String) {
        guard phase == .playing || phase == .ready else { return }
        detachFrameClock()
        phase = .abandoned(reason: reason)
        snapshot = nil
        lastEvent = .abandoned
        targets.removeAll()
    }

    @discardableResult
    func resolveTouch(at point: CGPoint) -> Bool {
        guard phase == .playing else { return false }
        guard let hit = topmostTarget(near: point) else {
            recorder.recordPenalty(kind: .miss, elapsed: elapsed, durationSeconds: Double(parameters.durationSeconds))
            lastEvent = .miss
            publish(force: true)
            return true
        }

        if !hit.isTappable(at: elapsed) {
            return true
        }

        if parameters.sequenceLength > 1, !hit.isDecoy, hit.sequenceIndex != expectedSequence {
            removeTarget(id: hit.id)
            recorder.recordPenalty(
                kind: .wrongOrder,
                elapsed: elapsed,
                durationSeconds: Double(parameters.durationSeconds)
            )
            lastEvent = .miss
            publish(force: true)
            return true
        }

        if hit.isDecoy {
            penalise(hit, kind: .decoyHit, event: .decoy)
            return true
        }

        if hit.requiresHold {
            holdingTargetID = hit.id
            if let index = targets.firstIndex(where: { $0.id == hit.id }) {
                targets[index].holdStartedAt = elapsed
            }
            return false
        }

        if hit.requiresSwipe {
            return false
        }

        registerCleanHit(hit, at: point)
        return true
    }

    @discardableResult
    func resolveTouchEnd(from start: CGPoint, to end: CGPoint, alreadyResolved: Bool) -> Bool {
        guard !alreadyResolved else { return false }
        let travelled = hypot(end.x - start.x, end.y - start.y)
        if travelled >= Self.swipeThreshold {
            return resolveSwipe(from: start, to: end)
        }
        if resolveTouchEnded() {
            return true
        }
        return resolveFailedSwipe(at: start)
    }

    var liveTally: (hits: Int, misses: Int, decoyHits: Int, combo: Int) {
        (recorder.hits, recorder.misses, recorder.decoyHits, recorder.combo)
    }

    @discardableResult
    func resolveTouchEnded() -> Bool {
        guard phase == .playing, let id = holdingTargetID else { return false }
        holdingTargetID = nil
        guard let target = targets.first(where: { $0.id == id }),
              let holdStarted = target.holdStartedAt else { return false }
        let held = elapsed - holdStarted
        if held + Self.holdTolerance >= target.holdDurationSeconds {
            registerCleanHit(target, at: center(of: target))
        } else {
            penalise(target, kind: .badHold, event: .miss)
        }
        return true
    }

    @discardableResult
    func resolveFailedSwipe(at point: CGPoint) -> Bool {
        guard phase == .playing, let hit = topmostTarget(near: point), hit.requiresSwipe else {
            return false
        }
        penalise(hit, kind: .badSwipe, event: .miss)
        return true
    }

    @discardableResult
    func resolveSwipe(from start: CGPoint, to end: CGPoint) -> Bool {
        guard phase == .playing else { return false }
        guard let hit = topmostTarget(near: start), hit.requiresSwipe, hit.isTappable(at: elapsed) else {
            return resolveTouch(at: start)
        }
        if hit.isDecoy {
            penalise(hit, kind: .decoyHit, event: .decoy)
            return true
        }
        let dx = end.x - start.x
        let dy = end.y - start.y
        guard hypot(dx, dy) >= Self.swipeThreshold else {
            penalise(hit, kind: .badSwipe, event: .miss)
            return true
        }
        if let required = hit.swipeDirection, required != .any {
            let dir: SwipeDirection
            if abs(dx) > abs(dy) {
                dir = dx > 0 ? .right : .left
            } else {
                dir = dy > 0 ? .down : .up
            }
            if dir != required {
                penalise(hit, kind: .badSwipe, event: .miss)
                return true
            }
        }
        registerCleanHit(hit, at: start)
        return true
    }

    private func penalise(_ target: LiveTarget, kind: HitKind, event: GameEvent) {
        removeTarget(id: target.id)
        recorder.recordPenalty(
            kind: kind,
            elapsed: elapsed,
            durationSeconds: Double(parameters.durationSeconds)
        )
        lastEvent = event
        publish(force: true)
    }

    private func step(_ dt: Double) {
        elapsed += dt
        expireTargets()
        spawnIfNeeded()
        if elapsed >= Double(parameters.durationSeconds) {
            finish()
        }
    }

    private func spawnIfNeeded() {
        let plans = scheduler.update(
            elapsed: elapsed,
            aliveCount: targets.count,
            fieldSize: fieldSize
        )
        for plan in plans {
            let radius = parameters.targetDiameter / 2 * settings.targetScale
            let lifetime = parameters.targetLifetime
            let expires: Double? = lifetime > 0 ? elapsed + lifetime : nil
            let target = LiveTarget(
                id: UUID(),
                origin: plan.origin,
                spawnElapsed: elapsed,
                tappableAt: elapsed + Self.fadeInSeconds,
                expiresAt: expires,
                isDecoy: plan.isDecoy,
                sequenceIndex: plan.sequenceIndex,
                baseRadius: radius,
                movement: plan.movement,
                movementSpeed: parameters.movementSpeed * settings.speedScale,
                movementAmplitude: parameters.movementAmplitude,
                movementPeriod: parameters.movementPeriod,
                shrinkRatePerSecond: parameters.shrinkRatePerSecond,
                requiresHold: parameters.requiresHold,
                holdDurationSeconds: parameters.holdDurationSeconds,
                requiresSwipe: parameters.requiresSwipe,
                swipeDirection: parameters.swipeDirection,
                holdStartedAt: nil
            )
            targets.append(target)
        }
    }

    private func expireTargets() {
        var kept: [LiveTarget] = []
        for target in targets {
            if let expiresAt = target.expiresAt, elapsed >= expiresAt {
                if !target.isDecoy {
                    recorder.recordPenalty(
                        kind: .expired,
                        elapsed: elapsed,
                        durationSeconds: Double(parameters.durationSeconds)
                    )
                    lastEvent = .expired
                }
            } else {
                kept.append(target)
            }
        }
        targets = kept
    }

    func center(of target: LiveTarget) -> CGPoint {
        target.center(at: elapsed, in: fieldSize)
    }

    private func topmostTarget(near point: CGPoint) -> LiveTarget? {
        for target in targets.reversed() {
            let center = center(of: target)
            let radius = target.radius(at: elapsed)
            let limit = radius * Self.hitForgiveness
            if hypot(point.x - center.x, point.y - center.y) <= limit {
                return target
            }
        }
        return nil
    }

    private func registerCleanHit(_ target: LiveTarget, at point: CGPoint) {
        let center = center(of: target)
        let radius = max(target.radius(at: elapsed), 0.001)
        let distance = hypot(point.x - center.x, point.y - center.y)
        let offset = min(1, distance / radius)
        let reactionMs = max(0, (elapsed - target.tappableAt) * 1000)
        let beatMs: Double? = rhythm.map { $0.beatOffset(at: elapsed) * 1000 }
        removeTarget(id: target.id)
        if parameters.sequenceLength > 1 {
            expectedSequence += 1
            if expectedSequence > parameters.sequenceLength {
                expectedSequence = 1
            }
        }
        recorder.recordHit(
            elapsed: elapsed,
            reactionMs: reactionMs,
            offsetFromCenter: offset,
            beatOffsetMs: beatMs,
            durationSeconds: Double(parameters.durationSeconds)
        )
        lastEvent = .hit
        publish(force: true)
    }

    private func removeTarget(id: UUID) {
        targets.removeAll { $0.id == id }
        if holdingTargetID == id { holdingTargetID = nil }
    }

    private func finish() {
        detachFrameClock()
        phase = .finished
        snapshot = recorder.finish(durationSeconds: Double(parameters.durationSeconds))
        lastEvent = .finished
        targets.removeAll()
        publish(force: true)
    }

    private func publish(force: Bool = false) {
        let remaining = max(0, Double(parameters.durationSeconds) - elapsed)
        guard force || elapsed - lastHudPublish >= Self.hudInterval else { return }
        lastHudPublish = elapsed

        if score != recorder.score { score = recorder.score }
        if combo != recorder.combo { combo = recorder.combo }
        if lastReactionMs != recorder.lastReactionMs { lastReactionMs = recorder.lastReactionMs }
        let rounded = (remaining * 10).rounded() / 10
        if remainingTime != rounded { remainingTime = rounded }
    }
}
