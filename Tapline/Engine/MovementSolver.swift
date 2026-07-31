import CoreGraphics
import Foundation

enum MovementSolver {
    static func offset(
        type: MovementType,
        elapsed: Double,
        speed: Double,
        amplitude: Double,
        period: Double
    ) -> CGPoint {
        let t = max(0, elapsed)
        let amp = max(0, amplitude)
        let per = max(0.001, period)
        let spd = max(0, speed)
        let omega = 2 * Double.pi / per

        switch type {
        case .still:
            return .zero

        case .linear:
            let travel = spd * t
            let span = max(amp * 2, 1)
            let x = travel.truncatingRemainder(dividingBy: span)
            return CGPoint(x: x - amp, y: 0)

        case .circle, .orbit:
            return CGPoint(x: amp * cos(omega * t), y: amp * sin(omega * t))

        case .sine:
            return CGPoint(x: wrapped(spd * t * 0.15, amplitude: amp), y: amp * sin(omega * t))

        case .zigzag:
            let phase = (t / per).truncatingRemainder(dividingBy: 1)
            let tri = phase < 0.5 ? (phase * 4 - 1) : (3 - phase * 4)
            return CGPoint(x: amp * tri, y: wrapped(spd * t * 0.1, amplitude: amp))

        case .drift:
            return CGPoint(
                x: amp * 0.35 * sin(omega * 0.37 * t),
                y: amp * 0.35 * cos(omega * 0.53 * t)
            )

        case .accelerate:
            let dist = 0.5 * spd * t * t
            let span = max(amp * 2, 1)
            let x = dist.truncatingRemainder(dividingBy: span)
            return CGPoint(x: x - amp, y: 0)

        case .decelerate:
            let ease = 1 - exp(-t)
            return CGPoint(x: amp * ease * cos(omega * t), y: amp * 0.25 * sin(omega * t))

        case .pendulum:
            return CGPoint(x: amp * sin(omega * t), y: 0)

        case .spiral:
            let growth = min(1, t / max(per, 0.001))
            let r = amp * growth
            return CGPoint(x: r * cos(omega * t), y: r * sin(omega * t))

        case .ellipse:
            return CGPoint(x: amp * cos(omega * t), y: amp * 0.55 * sin(omega * t))

        case .figureEight:
            let a = omega * t
            let denom = 1 + sin(a) * sin(a)
            return CGPoint(x: amp * cos(a) / denom, y: amp * sin(a) * cos(a) / denom)

        case .teleport:
            let slot = floor(t / per)
            let angle = slot * 2.399_963
            return CGPoint(x: amp * cos(angle), y: amp * sin(angle))

        case .reverse:
            let cycle = (t / per).truncatingRemainder(dividingBy: 1)
            let x = cycle < 0.5 ? (-amp + 4 * amp * cycle) : (3 * amp - 4 * amp * cycle)
            return CGPoint(x: x, y: 0)
        }
    }

    private static func wrapped(_ travel: Double, amplitude: Double) -> Double {
        let span = max(amplitude * 2, 1)
        let cycle = travel.truncatingRemainder(dividingBy: span * 2)
        return cycle <= span ? cycle - amplitude : (span * 2 - cycle) - amplitude
    }

    static func effectiveType(_ type: MovementType, reduceMotion: Bool) -> MovementType {
        guard reduceMotion else { return type }
        switch type {
        case .teleport, .spiral, .figureEight: return .still
        default: return type
        }
    }
}
