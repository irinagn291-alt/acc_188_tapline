import SwiftUI

struct ProgramEditorView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @Environment(\.dismiss) private var dismiss

    @State private var name = "My program"
    @State private var rest = 15
    @State private var selected: [UUID] = []

    var body: some View {
        Form {
            TextField("Name", text: $name)
            Stepper("Rest \(rest)s", value: $rest, in: 0...120, step: 5)
            Section("Drills") {
                ForEach(environment.cachedTrainings.filter(\.isUnlocked).prefix(40)) { training in
                    Button {
                        if let index = selected.firstIndex(of: training.id) {
                            selected.remove(at: index)
                        } else {
                            selected.append(training.id)
                        }
                    } label: {
                        HStack {
                            Text(training.name)
                                .foregroundStyle(palette.text)
                            Spacer()
                            if let index = selected.firstIndex(of: training.id) {
                                Text("#\(index + 1)")
                                    .foregroundStyle(palette.accent)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Editor")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    Task {
                        let program = CustomProgram(
                            id: UUID(),
                            name: name,
                            trainingIDs: selected,
                            restBetweenSeconds: rest,
                            createdAt: Date(),
                            lastRunAt: nil
                        )
                        try? await environment.programs.upsert(program)
                        dismiss()
                    }
                }
                .disabled(selected.isEmpty || name.isEmpty)
            }
        }
    }
}
