import SwiftUI

struct WarmUpScreen: View {
    private static let ringCount = 3
    private static let cycleSeconds: Double = 1.6
    private static let ringWidth: CGFloat = 3

    @Environment(\.themePalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            if let error = environment.bootstrapError {
                failure(error)
            } else {
                warmUp
            }
        }
    }

    private var warmUp: some View {
        VStack(spacing: Theme.spaceM) {
            rings
                .frame(width: 120, height: 120)
            Text("Tapline")
                .font(Theme.titleFont())
                .foregroundStyle(palette.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tapline is warming up")
    }

    @ViewBuilder
    private var rings: some View {
        if reduceMotion {
            Circle()
                .strokeBorder(palette.accent, lineWidth: Self.ringWidth)
        } else {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    drawRings(in: &context, size: size, at: timeline.date)
                }
            }
        }
    }

    private func drawRings(in context: inout GraphicsContext, size: CGSize, at date: Date) {
        let elapsed = date.timeIntervalSinceReferenceDate
        let phase = elapsed.truncatingRemainder(dividingBy: Self.cycleSeconds) / Self.cycleSeconds
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outerRadius = min(size.width, size.height) / 2 - Self.ringWidth
        guard outerRadius > 0 else { return }

        for index in 0 ..< Self.ringCount {
            let stagger = Double(index) / Double(Self.ringCount)
            let progress = (phase + stagger).truncatingRemainder(dividingBy: 1)
            let radius = outerRadius * progress
            guard radius > Self.ringWidth else { continue }
            let box = CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            context.stroke(
                Circle().path(in: box),
                with: .color(palette.accent.opacity(1 - progress)),
                lineWidth: Self.ringWidth
            )
        }
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: Theme.spaceS) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 32, weight: .regular))
                .foregroundStyle(palette.error)
            Text("Tapline could not open its progress store")
                .font(Theme.headlineFont())
                .foregroundStyle(palette.text)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Theme.captionFont())
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(Theme.spaceL)
    }
}
