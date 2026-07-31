import SwiftUI

struct FreePracticeView: View {
    @Environment(\.themePalette) private var palette
    @State private var diameter = 64.0
    @State private var speed = 80.0
    @State private var count = 1.0
    @State private var movement: MovementType = .still

    var body: some View {
        Form {
            Section("Parameters") {
                VStack(alignment: .leading) {
                    Text(String(format: "Size %.0f", diameter))
                        .font(Theme.numeralFont())
                    Slider(value: $diameter, in: 36...90)
                }
                VStack(alignment: .leading) {
                    Text(String(format: "Speed %.0f", speed))
                        .font(Theme.numeralFont())
                    Slider(value: $speed, in: 0...160)
                }
                VStack(alignment: .leading) {
                    Text("Targets \(Int(count))")
                        .font(Theme.numeralFont())
                    Slider(value: $count, in: 1...5, step: 1)
                }
                Picker("Movement", selection: $movement) {
                    ForEach(MovementType.allCases, id: \.self) { type in
                        Text(type.displayName).tag(type)
                    }
                }
            }
            Section {
                NavigationLink("Start") {
                    CountdownView(training: makeTraining(), mode: .freePractice)
                }
            } footer: {
                Text("Free practice is unscored and does not write records.")
                    .font(Theme.captionFont())
            }
        }
        .navigationTitle("Free practice")
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
    }

    private func makeTraining() -> Training {
        var params = SyntheticDrills.freePractice()
        params.targetDiameter = diameter
        params.movementSpeed = speed
        params.targetCount = Int(count)
        params.movement = movement
        params.parScore = 0
        return Training(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000002")!,
            archetypeID: "free-practice",
            name: "Free practice",
            category: .mixed,
            difficulty: .normal,
            parameters: params,
            isFavorite: false,
            isUnlocked: true
        )
    }
}
