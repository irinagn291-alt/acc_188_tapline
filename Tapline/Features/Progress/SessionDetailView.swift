import Charts
import SwiftUI

struct SessionDetailView: View {
    let sessionID: UUID

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var session: SessionResult?
    @State private var samples: [HitSample] = []

    var body: some View {
        List {
            if let session {
                Section("Summary") {
                    labeled("Score", "\(session.score)")
                    labeled("Rank", session.rank.displayName)
                    labeled("Accuracy", String(format: "%.0f%%", session.accuracy))
                    labeled("Avg reaction", String(format: "%.0f ms", session.averageReactionMs))
                    labeled("Stability", String(format: "%.0f", session.stability))
                    labeled("Max combo", "\(session.maxCombo)")
                }
                if !hitSamples.isEmpty {
                    Section("Reaction over time") {
                        Chart(hitSamples) { sample in
                            PointMark(
                                x: .value("Time", sample.elapsed),
                                y: .value("Reaction", sample.reactionMs)
                            )
                            .foregroundStyle(palette.primary)
                        }
                        .chartXAxis {
                            AxisMarks { _ in
                                AxisGridLine().foregroundStyle(palette.secondaryText.opacity(0.2))
                                AxisValueLabel().foregroundStyle(palette.secondaryText)
                            }
                        }
                        .chartYAxis {
                            AxisMarks(position: .leading) { _ in
                                AxisGridLine().foregroundStyle(palette.secondaryText.opacity(0.2))
                                AxisValueLabel()
                                    .font(Theme.captionFont())
                                    .foregroundStyle(palette.secondaryText)
                            }
                        }
                        .frame(height: 180)
                        .accessibilityLabel("Reaction scatter chart")
                    }
                }
            } else {
                Text("Session not found")
                    .foregroundStyle(palette.secondaryText)
            }
        }
        .navigationTitle("Session")
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .task {
            session = try? await environment.sessions.fetch(id: sessionID)
            samples = (try? await environment.sessions.fetchSamples(sessionID: sessionID)) ?? []
        }
    }

    private var hitSamples: [HitSample] {
        samples.filter { $0.kind == .hit }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .font(Theme.numeralFont())
                .foregroundStyle(palette.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}
