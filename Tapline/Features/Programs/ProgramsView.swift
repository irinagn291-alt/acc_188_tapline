import SwiftUI

struct ProgramsView: View {
    @Environment(\.themePalette) private var palette
    @EnvironmentObject private var environment: AppEnvironment
    @State private var programs: [CustomProgram] = []
    @State private var showEditor = false

    private var favorites: [Training] {
        environment.cachedTrainings.filter(\.isFavorite)
    }

    var body: some View {
        List {
            Section("Custom programs") {
                if programs.isEmpty {
                    EmptyListPlaceholder(
                        image: .emptyPrograms,
                        title: "No programs yet",
                        message: "Build an ordered sequence of drills with rest intervals.",
                        actionTitle: "New program",
                        action: { showEditor = true }
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(programs) { program in
                        NavigationLink {
                            ProgramRunView(program: program)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(program.name)
                                Text("\(program.trainingIDs.count) drills · \(program.restBetweenSeconds)s rest")
                                    .font(Theme.captionFont())
                                    .foregroundStyle(palette.secondaryText)
                            }
                        }
                        .accessibilityHint("Runs this program")
                    }
                    .onDelete { indexSet in
                        Task {
                            for index in indexSet {
                                try? await environment.programs.delete(id: programs[index].id)
                            }
                            await reload()
                        }
                    }
                }
                Button("New program") { showEditor = true }
            }

            Section("Favorites") {
                if favorites.isEmpty {
                    Text("Star drills from the library to pin them here.")
                        .foregroundStyle(palette.secondaryText)
                } else {
                    ForEach(favorites) { training in
                        NavigationLink {
                            TrainingDetailView(trainingID: training.id)
                        } label: {
                            Text(training.name)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .arcadeRootChrome(title: "Programs", subtitle: "Custom runs and favorites")
        .background(palette.background.ignoresSafeArea())
        .sheet(isPresented: $showEditor, onDismiss: { Task { await reload() } }) {
            NavigationStack {
                ProgramEditorView()
            }
            .environmentObject(environment)
            .environment(\.themePalette, palette)
        }
        .task { await reload() }
    }

    private func reload() async {
        programs = (try? await environment.programs.fetchAll()) ?? []
    }
}
