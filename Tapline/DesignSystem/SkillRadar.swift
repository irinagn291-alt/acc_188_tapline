import SwiftUI

struct SkillRadar: View {
    let precision: Double?
    let speed: Double?
    let rhythm: Double?
    let control: Double?
    let endurance: Double?

    @Environment(\.themePalette) private var palette

    private var axes: [(String, Double)] {
        [
            ("Precision", precision ?? 0),
            ("Speed", speed ?? 0),
            ("Rhythm", rhythm ?? 0),
            ("Control", control ?? 0),
            ("Endurance", endurance ?? 0)
        ]
    }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) * 0.38
            let count = axes.count
            guard count > 0 else { return }

            for ring in 1...GlowTokens.radarRings {
                let r = radius * CGFloat(ring) / CGFloat(GlowTokens.radarRings)
                var ringPath = Path()
                for i in 0..<count {
                    let point = polar(center: center, radius: r, index: i, count: count)
                    if i == 0 { ringPath.move(to: point) } else { ringPath.addLine(to: point) }
                }
                ringPath.closeSubpath()
                context.stroke(ringPath, with: .color(palette.secondaryText.opacity(0.35)), lineWidth: GlowTokens.hairline)
            }

            for i in 0..<count {
                var spoke = Path()
                spoke.move(to: center)
                spoke.addLine(to: polar(center: center, radius: radius, index: i, count: count))
                context.stroke(spoke, with: .color(palette.secondaryText.opacity(0.25)), lineWidth: GlowTokens.hairline)
            }

            var fill = Path()
            for i in 0..<count {
                let value = max(0, min(100, axes[i].1)) / 100
                let point = polar(center: center, radius: radius * value, index: i, count: count)
                if i == 0 { fill.move(to: point) } else { fill.addLine(to: point) }
            }
            fill.closeSubpath()
            context.fill(fill, with: .color(palette.primary.opacity(0.35)))
            context.stroke(fill, with: .color(palette.accent), lineWidth: 2)

            for i in 0..<count {
                let value = max(0, min(100, axes[i].1)) / 100
                let point = polar(center: center, radius: radius * value, index: i, count: count)
                let dot = Path(ellipseIn: CGRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6))
                context.fill(dot, with: .color(palette.accent))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        axes.map { "\($0.0) \(Int($0.1.rounded()))" }.joined(separator: ", ")
    }

    private func polar(center: CGPoint, radius: CGFloat, index: Int, count: Int) -> CGPoint {
        let angle = -Double.pi / 2 + (Double.pi * 2 * Double(index) / Double(count))
        return CGPoint(
            x: center.x + CGFloat(cos(angle)) * radius,
            y: center.y + CGFloat(sin(angle)) * radius
        )
    }
}
