import Charts
import SwiftUI

struct ChartsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var days = 30
    @State private var sessions: [SessionResult] = []

    var body: some View {
        List {
            Picker("Range", selection: $days) {
                Text("7d").tag(7)
                Text("30d").tag(30)
                Text("90d").tag(90)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            chartSection("Score", sessions.map { ($0.startedAt, Double($0.score)) })
            chartSection("Avg reaction", sessions.map { ($0.startedAt, $0.averageReactionMs) })
            chartSection("Accuracy", sessions.map { ($0.startedAt, $0.accuracy) })
            chartSection("Stability", sessions.map { ($0.startedAt, $0.stability) })
        }
        .navigationTitle("Charts")
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .task { await reload() }
        .onChange(of: days) { _ in Task { await reload() } }
    }

    private func chartSection(_ title: String, _ points: [(Date, Double)]) -> some View {
        Section(title) {
            if points.isEmpty {
                Text("No data in this range.")
                    .foregroundStyle(palette.secondaryText)
            } else {
                let last = points.last
                Chart {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        LineMark(
                            x: .value("Day", point.0),
                            y: .value(title, point.1)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(palette.primary)
                        AreaMark(
                            x: .value("Day", point.0),
                            y: .value(title, point.1)
                        )
                        .foregroundStyle(palette.primary.opacity(0.12))
                    }
                    if let last {
                        PointMark(
                            x: .value("Day", last.0),
                            y: .value(title, last.1)
                        )
                        .foregroundStyle(palette.accent)
                        .annotation(position: .top, spacing: 4) {
                            Text(String(format: "%.0f", last.1))
                                .font(Theme.captionFont())
                                .foregroundStyle(palette.accent)
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: GlowTokens.hairline))
                            .foregroundStyle(palette.secondaryText.opacity(0.25))
                        AxisValueLabel()
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: GlowTokens.hairline))
                            .foregroundStyle(palette.secondaryText.opacity(0.2))
                        AxisValueLabel()
                            .font(Theme.captionFont())
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .frame(height: 180)
                .accessibilityLabel("\(title) chart")
            }
        }
    }

    private func reload() async {
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        sessions = (try? await environment.sessions.fetchSince(start)) ?? []
    }
}
