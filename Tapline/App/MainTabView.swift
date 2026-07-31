import SwiftUI

enum AppTab: String, Hashable, CaseIterable {
    case practice
    case challenges
    case progress
    case programs
    case settings
}

struct MainTabView: View {
    @Environment(\.themePalette) private var palette
    @AppStorage(UserDefaultsKeys.lastOpenedTab) private var lastTabRaw = AppTab.practice.rawValue
    @State private var selectedTab: AppTab = .practice

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                PracticeView()
            }
            .tabItem { Label("Practice", systemImage: "hand.tap") }
            .tag(AppTab.practice)

            NavigationStack {
                ChallengesView()
            }
            .tabItem { Label("Challenges", systemImage: "flag.checkered") }
            .tag(AppTab.challenges)

            NavigationStack {
                ProgressHubView()
            }
            .tabItem { Label("Progress", systemImage: "chart.bar") }
            .tag(AppTab.progress)

            NavigationStack {
                ProgramsView()
            }
            .tabItem { Label("Programs", systemImage: "list.bullet.rectangle") }
            .tag(AppTab.programs)

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Settings", systemImage: "gearshape") }
            .tag(AppTab.settings)
        }
        .tint(palette.primary)
        .onAppear {
            ArcadeChrome.configure(for: palette.id)
            if let tab = AppTab(rawValue: lastTabRaw) {
                selectedTab = tab
            }
        }
        .onChange(of: selectedTab) { newValue in
            lastTabRaw = newValue.rawValue
        }
    }
}
