import SwiftUI

struct GameView: View {
    let training: Training?
    let mode: PlayMode

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette

    @State private var engine: GameEngine?

    var body: some View {
        Group {
            if let engine {
                GameSessionView(engine: engine, training: training, mode: mode)
            } else {
                palette.background.ignoresSafeArea()
                    .overlay(ProgressView().tint(palette.accent))
            }
        }
        .onAppear {
            if engine == nil {
                let created = GameEngine(
                    training: training,
                    mode: mode,
                    settings: environment.settingsStore.settings
                )
                created.start()
                created.attachFrameClock()
                engine = created
            }
        }
    }
}

private struct GameSessionView: View {
    @ObservedObject var engine: GameEngine
    let training: Training?
    let mode: PlayMode

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss

    @State private var dragStart: CGPoint?
    @State private var touchResolved = false
    @State private var showAbandonedAlert = false

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            switch engine.phase {
            case .abandoned(let reason):
                abandonedContent(reason)
            case .finished:
                if let snapshot = engine.snapshot {
                    ResultView(
                        training: training,
                        mode: mode,
                        snapshot: snapshot
                    )
                }
            default:
                playField
            }
        }
        .navigationBarBackButtonHidden(engine.phase == .playing)
        .toolbar {
            if engine.phase == .playing {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Pause") {
                        engine.abandon(reason: AbandonReason.pause)
                        showAbandonedAlert = true
                    }
                }
            }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase != .active, engine.phase == .playing {
                engine.abandon(reason: AbandonReason.backgrounded)
                showAbandonedAlert = true
            }
        }
        .onChange(of: engine.lastEvent) { event in
            guard let event else { return }
            switch event {
            case .hit:
                environment.haptics.hit()
                environment.audio.playHit()
            case .decoy:
                environment.haptics.decoy()
                environment.audio.playDecoy()
            case .finished:
                environment.audio.playFinish()
            default:
                break
            }
        }
        .onDisappear {
            engine.detachFrameClock()
        }
        .alert("Session abandoned", isPresented: $showAbandonedAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Partial sessions are not saved.")
        }
    }

    private var playField: some View {
        GeometryReader { geo in
            let leftHUD = environment.settingsStore.settings.leftHandedLayout

            ZStack {
                TimelineView(.animation) { _ in
                    Canvas { context, size in
                        drawTargets(context: context, size: size)
                    }
                }
                .contentShape(Rectangle())
                .gesture(playGesture)

                hud(leading: leftHUD)
            }
            .onAppear {
                engine.updateFieldSize(geo.size)
            }
            .onChange(of: geo.size) { newSize in
                engine.updateFieldSize(newSize)
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private var playGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard dragStart == nil else { return }
                dragStart = value.startLocation
                touchResolved = engine.resolveTouch(at: value.startLocation)
            }
            .onEnded { value in
                defer {
                    dragStart = nil
                    touchResolved = false
                }
                guard let start = dragStart else { return }
                engine.resolveTouchEnd(
                    from: start,
                    to: value.location,
                    alreadyResolved: touchResolved
                )
            }
    }

    private func hud(leading: Bool) -> some View {
        VStack {
            HStack {
                if leading { Spacer() }
                VStack(alignment: leading ? .trailing : .leading, spacing: 4) {
                    Text(String(format: "%.1f", engine.remainingTime))
                        .font(Theme.hudFont())
                        .foregroundStyle(palette.text)
                    Text("Score \(engine.score)")
                        .font(Theme.hudFont())
                        .foregroundStyle(palette.accent)
                    ComboMeter(combo: engine.combo)
                    if environment.settingsStore.settings.showReactionOverlay,
                       let ms = engine.lastReactionMs {
                        Text(String(format: "%.0f ms", ms))
                            .font(Theme.captionFont())
                            .foregroundStyle(palette.warning)
                    }
                }
                .padding(Theme.spaceS)
                .background(palette.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: Theme.cornerSmall))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.cornerSmall)
                        .strokeBorder(palette.accent.opacity(GlowTokens.panelStrokeOpacity), lineWidth: GlowTokens.hairline)
                }
                if !leading { Spacer() }
            }
            .padding(.horizontal, Theme.spaceS)
            .padding(.top, 8)
            Spacer()
        }
        .allowsHitTesting(false)
    }

    private func drawTargets(context: GraphicsContext, size: CGSize) {
        var context = context
        let elapsed = engine.elapsed
        for target in engine.targets {
            let center = engine.center(of: target)
            let radius = target.radius(at: elapsed)
            let age = elapsed - target.spawnElapsed
            let fade = min(1, max(0, age / GameEngine.fadeInSeconds))
            let color = target.isDecoy ? palette.decoy : palette.target
            let rect = CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            let circle = Path(ellipseIn: rect)
            context.opacity = fade
            if palette.targetGlowRadius > 0, !target.isDecoy {
                let glow = Path(ellipseIn: rect.insetBy(
                    dx: -palette.targetGlowRadius,
                    dy: -palette.targetGlowRadius
                ))
                context.fill(glow, with: .color(color.opacity(palette.targetGlowOpacity)))
            }
            context.fill(circle, with: .color(color))
            if engine.parameters.sequenceLength > 1, !target.isDecoy {
                context.draw(
                    Text("\(target.sequenceIndex)")
                        .font(Theme.hudFont())
                        .foregroundColor(.white),
                    at: center,
                    anchor: .center
                )
            }
        }
        context.opacity = 1
        _ = size
    }

    private func abandonedContent(_ reason: String) -> some View {
        VStack(spacing: Theme.spaceM) {
            Text("Session abandoned")
                .font(Theme.titleFont())
                .foregroundStyle(palette.text)
            Text(reason)
                .font(Theme.bodyFont())
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Text("Partial sessions are not saved.")
                .font(Theme.captionFont())
                .foregroundStyle(palette.secondaryText)
            Button("Back") { dismiss() }
                .buttonStyle(ArcadeButtonStyle())
        }
    }
}

enum AbandonReason {
    static let pause = "You paused the session. Progress from this run was discarded."
    static let backgrounded = "The app left the foreground, so this run was discarded."
}
