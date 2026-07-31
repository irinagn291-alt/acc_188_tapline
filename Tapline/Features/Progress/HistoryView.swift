import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var sessions: [SessionResult] = []
    @State private var categoryFilter: TrainingCategory?

    var body: some View {
        List {
            Section {
                Picker("Category", selection: $categoryFilter) {
                    Text("All").tag(Optional<TrainingCategory>.none)
                    ForEach(TrainingCategory.allCases, id: \.self) { cat in
                        Text(cat.displayName).tag(Optional(cat))
                    }
                }
            }
            if filtered.isEmpty {
                EmptyListPlaceholder(
                    image: .emptyHistory,
                    title: "No sessions yet",
                    message: "Finish a drill to see your history here."
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(filtered) { session in
                    NavigationLink {
                        SessionDetailView(sessionID: session.id)
                    } label: {
                        HStack {
                            AppImage.rank(session.rank)
                                .resizable()
                                .frame(width: 36, height: 36)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(environment.training(id: session.trainingID)?.name ?? "Drill")
                                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(Theme.captionFont())
                                    .foregroundStyle(palette.secondaryText)
                            }
                            Spacer()
                            Text("\(session.score)")
                                .font(Theme.hudFont())
                                .foregroundStyle(palette.accent)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(environment.training(id: session.trainingID)?.name ?? "Drill"), rank \(session.rank.displayName), score \(session.score)")
                    }
                }
            }
        }
        .navigationTitle("History")
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .task { sessions = (try? await environment.sessions.fetchRecent(limit: 200)) ?? [] }
    }

    private var filtered: [SessionResult] {
        guard let categoryFilter else { return sessions }
        return sessions.filter { environment.training(id: $0.trainingID)?.category == categoryFilter }
    }
}
