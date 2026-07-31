import SwiftUI

struct ProgressHubView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    private var skill: SkillProfile { environment.skill.profile }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spaceM) {
                ArcadeBanner(
                    image: .progressBanner,
                    caption: "Level, skills, and session history",
                    height: 160
                )

                levelArc

                GlowPanel {
                    VStack(alignment: .leading, spacing: Theme.spaceS) {
                        Text("Skills")
                            .font(Theme.headlineFont())
                            .foregroundStyle(palette.text)
                        if skill.sampleCount < SkillProfileCalculator.minimumSampleCount {
                            Text("Not enough data — play at least ^[\(SkillProfileCalculator.minimumSampleCount) session](inflect: true).")
                                .font(Theme.bodyFont())
                                .foregroundStyle(palette.secondaryText)
                        } else {
                            SkillRadar(
                                precision: skill.precision,
                                speed: skill.speed,
                                rhythm: skill.rhythm,
                                control: skill.control,
                                endurance: skill.endurance
                            )
                            .frame(height: 220)
                        }
                        NavigationLink("Skill analysis") { SkillAnalysisView() }
                            .font(Theme.bodyFont())
                            .foregroundStyle(palette.accent)
                    }
                }

                GlowPanel {
                    VStack(alignment: .leading, spacing: Theme.spaceXS) {
                        Text("Activity")
                            .font(Theme.headlineFont())
                            .foregroundStyle(palette.text)
                        labeled("Sessions", "\(environment.playerProfile.totalSessions)")
                        labeled("Play time", String(format: "%.0f min", environment.playerProfile.totalPlaySeconds / 60))
                        labeled(
                            "Streak",
                            "\(environment.playerProfile.currentStreakDays) days (best \(environment.playerProfile.longestStreakDays))"
                        )
                        labeled("Recent loaded", "\(environment.skill.loadedSessionCount)")
                    }
                }

                GlowPanel {
                    VStack(alignment: .leading, spacing: Theme.spaceXS) {
                        Text("Explore")
                            .font(Theme.headlineFont())
                            .foregroundStyle(palette.text)
                        NavigationLink("History") { HistoryView() }
                        NavigationLink("Charts") { ChartsView() }
                        NavigationLink("Achievements") { AchievementsView() }
                    }
                }
            }
            .padding(Theme.spaceS)
        }
        .background {
            GlowTokens.atmosphere(for: palette).ignoresSafeArea()
        }
        .arcadeRootChrome(title: "Progress", subtitle: "Level, skills, and history")
        .task { await environment.refreshSkill() }
    }

    private var levelArc: some View {
        let progress = levelProgress(
            experience: environment.playerProfile.experience,
            level: environment.playerProfile.level
        )
        return GlowPanel {
            HStack(spacing: Theme.spaceM) {
                ZStack {
                    Circle()
                        .stroke(palette.secondaryText.opacity(0.25), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(palette.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 2) {
                        Text("\(environment.playerProfile.level)")
                            .font(Theme.hudFont())
                            .foregroundStyle(palette.text)
                        Text("LVL")
                            .font(Theme.captionFont())
                            .foregroundStyle(palette.secondaryText)
                    }
                }
                .frame(width: 96, height: 96)
                .accessibilityLabel("Level \(environment.playerProfile.level)")

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(environment.playerProfile.experience) XP")
                        .font(Theme.numeralFont())
                        .foregroundStyle(palette.text)
                    Text(String(format: "%.0f%% to next level", progress * 100))
                        .font(Theme.captionFont())
                        .foregroundStyle(palette.secondaryText)
                    RankPlate(rank: environment.playerProfile.bestRank, size: 56)
                        .scaleEffect(0.85)
                        .frame(height: 64, alignment: .leading)
                }
                Spacer()
            }
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(Theme.bodyFont())
                .foregroundStyle(palette.secondaryText)
            Spacer()
            Text(value)
                .font(Theme.numeralFont())
                .foregroundStyle(palette.text)
        }
        .accessibilityElement(children: .combine)
    }

    private func levelProgress(experience: Int, level: Int) -> Double {
        let floorXP = ScoreEngine.cumulativeXP(level: level)
        let next = ScoreEngine.cumulativeXP(level: min(60, level + 1))
        let span = max(1, next - floorXP)
        return Double(experience - floorXP) / Double(span)
    }
}
