import Foundation

enum PlainLanguage {
    static func describe(_ parameters: TrainingParameters) -> [String] {
        var lines: [String] = []
        lines.append("\(parameters.durationSeconds)s session")
        lines.append("\(parameters.targetCount) target\(parameters.targetCount == 1 ? "" : "s") on screen")
        lines.append(String(format: "Target size ≈ %.0f pt", parameters.targetDiameter))
        if parameters.targetLifetime > 0 {
            lines.append(String(format: "Targets expire in %.1fs", parameters.targetLifetime))
        } else {
            lines.append("Targets do not expire")
        }
        if parameters.movement != .still {
            lines.append("Movement: \(parameters.movement.displayName)")
        }
        if parameters.decoyRatio > 0 {
            lines.append(String(format: "%.0f%% decoys — do not tap them", parameters.decoyRatio * 100))
        }
        if parameters.sequenceLength > 1 {
            lines.append("Tap in order 1…\(parameters.sequenceLength)")
        }
        if let beat = parameters.beatInterval {
            lines.append(String(format: "Rhythm every %.2fs (±%.2fs)", beat, parameters.beatToleranceSeconds))
        }
        if parameters.requiresHold {
            lines.append(String(format: "Hold for %.2fs", parameters.holdDurationSeconds))
        }
        if parameters.requiresSwipe {
            let dir = parameters.swipeDirection?.displayName ?? SwipeDirection.any.displayName
            lines.append("Swipe required (\(dir))")
        }
        lines.append("Par score \(parameters.parScore)")
        return lines
    }

    static func exerciseTitle(from training: Training) -> String {
        let suffix = " · \(training.difficulty.displayName)"
        if training.name.hasSuffix(suffix) {
            return String(training.name.dropLast(suffix.count))
        }
        return training.name
    }
}
