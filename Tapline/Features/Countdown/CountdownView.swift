import SwiftUI

enum PlayMode: Hashable {
    case scored
    case warmup
    case freePractice
    case calibration
}

struct CountdownView: View {
    let training: Training?
    let mode: PlayMode
    var transitionNamespace: Namespace.ID?

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var remaining = 3
    @State private var finished = false

    private var configuredSeconds: Int {
        environment.settingsStore.settings.countdownSeconds
    }

    var body: some View {
        Group {
            if finished || configuredSeconds == 0 {
                GameView(training: training, mode: mode)
            } else {
                ZStack {
                    palette.background.ignoresSafeArea()
                    VStack(spacing: Theme.spaceM) {
                        if let training {
                            AppImage.category(training.category)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 64, height: 64)
                                .accessibilityHidden(true)
                                .modifier(OptionalMatched(id: "drill-art", namespace: transitionNamespace))
                        }
                        Text(training?.name ?? modeTitle)
                            .font(Theme.headlineFont())
                            .foregroundStyle(palette.text)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                            .modifier(OptionalMatched(id: "drill-start", namespace: transitionNamespace))
                        Text("\(remaining)")
                            .font(.system(size: 72, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(palette.accent)
                            .contentTransition(.numericText())
                        Text("Hold the phone comfortably. Tap cleanly.")
                            .font(Theme.captionFont())
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .task { await runCountdown() }
            }
        }
        .navigationBarBackButtonHidden(finished || configuredSeconds == 0)
    }

    private var modeTitle: String {
        switch mode {
        case .scored: "Drill"
        case .warmup: "Warm-up"
        case .freePractice: "Free practice"
        case .calibration: "Calibration"
        }
    }

    private func runCountdown() async {
        remaining = configuredSeconds == 5 ? 5 : 3
        while remaining > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if remaining <= 1 {
                finished = true
                return
            }
            remaining -= 1
        }
    }
}

private struct OptionalMatched: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: id, in: namespace)
        } else {
            content
        }
    }
}
