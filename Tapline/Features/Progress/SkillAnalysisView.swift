import SwiftUI

struct SkillAnalysisView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    private var skill: SkillProfile { environment.skill.profile }
    private var recommendation: SkillProfileCalculator.Axis? { environment.skill.recommendation }
    private var recommended: Training? { environment.skillRecommendedTraining() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spaceM) {
                GlowPanel {
                    VStack(alignment: .leading, spacing: Theme.spaceS) {
                        Text("Radar")
                            .font(Theme.headlineFont())
                            .foregroundStyle(palette.text)
                        if skill.sampleCount < SkillProfileCalculator.minimumSampleCount {
                            Text("Not enough data")
                                .foregroundStyle(palette.secondaryText)
                        } else {
                            SkillRadar(
                                precision: skill.precision,
                                speed: skill.speed,
                                rhythm: skill.rhythm,
                                control: skill.control,
                                endurance: skill.endurance
                            )
                            .frame(height: 240)

                            axisRow("Precision", skill.precision)
                            axisRow("Speed", skill.speed)
                            axisRow("Rhythm", skill.rhythm)
                            axisRow("Control", skill.control)
                            axisRow("Endurance", skill.endurance)
                        }
                    }
                }

                if let recommendation, let recommended {
                    GlowPanel {
                        VStack(alignment: .leading, spacing: Theme.spaceXS) {
                            Text("Recommended")
                                .font(Theme.headlineFont())
                                .foregroundStyle(palette.text)
                            Text("Weakest axis: \(recommendation.displayName)")
                                .font(Theme.bodyFont())
                                .foregroundStyle(palette.secondaryText)
                            NavigationLink {
                                TrainingDetailView(trainingID: recommended.id)
                            } label: {
                                Text(recommended.name)
                                    .font(Theme.headlineFont())
                                    .foregroundStyle(palette.accent)
                            }
                        }
                    }
                }
            }
            .padding(Theme.spaceS)
        }
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("Skill analysis")
        .task { await environment.refreshSkill() }
    }

    private func axisRow(_ title: String, _ value: Double?) -> some View {
        HStack {
            Text(title)
                .font(Theme.bodyFont())
                .foregroundStyle(palette.secondaryText)
            Spacer()
            Text(value.map { String(format: "%.0f", $0) } ?? "No data")
                .font(Theme.numeralFont())
                .foregroundStyle(value == nil ? palette.secondaryText : palette.text)
        }
        .accessibilityElement(children: .combine)
    }
}
