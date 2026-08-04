import SwiftUI

struct AboutView: View {
    @Environment(\.themePalette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spaceM) {
                Text("Tapline")
                    .font(Theme.titleFont())
                Text("Motor-skill trainer. Local progress stays on this device.")
                    .foregroundStyle(palette.secondaryText)

                Link("Contact Us", destination: URL(string: "https://tap-lin-vkape.pro/contact-us")!)

                group("Hit forgiveness") {
                    Text("Touches resolve against the topmost target within 1.15× its radius. Offset from centre is distance ÷ radius, clamped to 1.")
                }
                group("Scoring") {
                    Text("Hit points use combo, difficulty, reaction, precision and rhythm factors. Reaction factor is applied once. Session score is max(0, hits − penalties).")
                }
                group("Ranks") {
                    Text("Ranks compare your score to the drill’s own par (C at 0.50×, B 0.75×, A 0.95×, S 1.15×, SS 1.35×, SSS 1.60×).")
                }
                group("Privacy") {
                    Text("Everything stays on this device. Settings → Data can export CSV or erase progress.")
                }

                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    .font(Theme.captionFont())
                    .foregroundStyle(palette.secondaryText)
            }
            .padding(Theme.spaceM)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("About")
    }

    private func group(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Theme.headlineFont())
            content()
                .font(Theme.bodyFont())
                .foregroundStyle(palette.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}
