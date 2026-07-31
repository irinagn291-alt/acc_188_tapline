import Combine
import CoreHaptics
import UIKit

@MainActor
final class HapticsService: ObservableObject {
    @Published var isEnabled = true

    private var engine: CHHapticEngine?
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let success = UINotificationFeedbackGenerator()

    init() {
        light.prepare()
        rigid.prepare()
        success.prepare()
        startEngineIfSupported()
    }

    func hit() {
        play(intensity: 0.5, sharpness: 0.4, fallback: { light.impactOccurred() })
    }

    func decoy() {
        play(intensity: 1, sharpness: 0.9, fallback: { rigid.impactOccurred() })
    }

    func personalBest() {
        guard isEnabled else { return }
        guard playPattern(events: [
            transient(intensity: 0.7, sharpness: 0.5, at: 0),
            transient(intensity: 1, sharpness: 0.9, at: 0.12)
        ]) else {
            success.notificationOccurred(.success)
            return
        }
    }

    private func startEngineIfSupported() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.resetHandler = { [weak self] in
            Task { @MainActor [weak self] in try? self?.engine?.start() }
        }
        engine?.stoppedHandler = { [weak self] _ in
            Task { @MainActor [weak self] in try? self?.engine?.start() }
        }
        if (try? engine?.start()) == nil {
            engine = nil
        }
    }

    private func play(intensity: Float, sharpness: Float, fallback: () -> Void) {
        guard isEnabled else { return }
        if !playPattern(events: [transient(intensity: intensity, sharpness: sharpness, at: 0)]) {
            fallback()
        }
    }

    private func playPattern(events: [CHHapticEvent]) -> Bool {
        guard let engine else { return false }
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            return false
        }
    }

    private func transient(intensity: Float, sharpness: Float, at time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time
        )
    }
}
