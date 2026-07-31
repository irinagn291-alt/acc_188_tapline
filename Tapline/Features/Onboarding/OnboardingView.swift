import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void

    @Environment(\.themePalette) private var palette
    @State private var isCalibrating = false

    private enum Highlight: String, CaseIterable, Identifiable {
        case par
        case skills
        case privacy

        var id: String { rawValue }

        var illustration: AppImage {
            switch self {
            case .par: .onboardingPar
            case .skills: .onboardingSkills
            case .privacy: .onboardingPrivacy
            }
        }

        var headline: String {
            switch self {
            case .par: "Ranks follow par"
            case .skills: "Five skill axes"
            case .privacy: "Private by design"
            }
        }

        var detail: String {
            switch self {
            case .par:
                "Every drill carries its own par. An S means the same thing on easy and on expert: you beat that drill's own standard."
            case .skills:
                "Precision, speed, rhythm, control and endurance show which ability to work on next."
            case .privacy:
                "No account, no network, no ads. Progress never leaves this device."
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            palette.background.ignoresSafeArea()
            highlightScroll
            footer
        }
        .fullScreenCover(isPresented: $isCalibrating) { calibration }
    }

    private var highlightScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spaceM) {
                Text("Welcome to Tapline")
                    .font(Theme.titleFont())
                    .foregroundStyle(palette.text)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Highlight.allCases) { highlight in
                    card(for: highlight)
                }
            }
            .padding(Theme.spaceM)
            .padding(.bottom, 140)
        }
    }

    private func card(for highlight: Highlight) -> some View {
        HStack(alignment: .top, spacing: Theme.spaceS) {
            highlight.illustration.image
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.spaceXS) {
                Text(highlight.headline)
                    .font(Theme.headlineFont())
                    .foregroundStyle(palette.text)
                Text(highlight.detail)
                    .font(Theme.bodyFont())
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.spaceS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: Theme.cornerMedium))
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        VStack(spacing: Theme.spaceXS) {
            Button("Start calibration") { isCalibrating = true }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
            Button("Skip for now", action: onFinish)
                .font(Theme.captionFont())
                .foregroundStyle(palette.secondaryText)
        }
        .padding(.vertical, Theme.spaceM)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private var calibration: some View {
        NavigationStack {
            CountdownView(training: nil, mode: .calibration)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Skip", action: onFinish)
                    }
                }
        }
        .onDisappear(perform: onFinish)
    }
}
