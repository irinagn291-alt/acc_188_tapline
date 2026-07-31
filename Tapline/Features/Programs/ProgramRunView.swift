import SwiftUI

struct ProgramRunView: View {
    let program: CustomProgram

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @State private var index = 0
    @State private var resting = false
    @State private var restLeft = 0
    @State private var restTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: Theme.spaceM) {
            Text(program.name)
                .font(Theme.titleFont())
                .foregroundStyle(palette.text)
            Text("Step \(min(index + 1, program.trainingIDs.count)) of \(program.trainingIDs.count)")
                .foregroundStyle(palette.secondaryText)

            if resting {
                Text("Rest \(restLeft)s")
                    .font(Theme.hudFont())
                    .foregroundStyle(palette.accent)
                Button("Skip rest") { advance(afterRest: true) }
            } else if let id = program.trainingIDs[safe: index],
                      let training = environment.training(id: id) {
                Text(training.name)
                    .font(Theme.headlineFont())
                NavigationLink("Start drill") {
                    CountdownView(training: training, mode: .scored)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
                Button("Mark complete & continue") {
                    advance()
                }
                .disabled(resting)
            } else {
                Text("Program complete")
                    .foregroundStyle(palette.success)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Run")
        .task {
            var updated = program
            updated.lastRunAt = Date()
            try? await environment.programs.upsert(updated)
        }
        .onDisappear {
            restTask?.cancel()
            restTask = nil
        }
    }

    private func advance(afterRest: Bool = false) {
        restTask?.cancel()
        restTask = nil

        if afterRest {
            resting = false
            restLeft = 0
            index += 1
            return
        }

        guard !resting else { return }

        if index + 1 >= program.trainingIDs.count {
            index = program.trainingIDs.count
            return
        }

        guard program.restBetweenSeconds > 0 else {
            index += 1
            return
        }

        resting = true
        restLeft = program.restBetweenSeconds
        restTask = Task {
            while restLeft > 0 {
                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                } catch {
                    return
                }
                restLeft -= 1
            }
            guard !Task.isCancelled else { return }
            resting = false
            index += 1
            restTask = nil
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
