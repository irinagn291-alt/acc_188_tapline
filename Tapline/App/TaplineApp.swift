import SwiftUI

@main
struct TaplineApp: App {
    @StateObject private var environment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            AppFlowView()
                .environmentObject(environment)
                .environmentObject(environment.settingsStore)
                .environmentObject(environment.themeManager)
                .environmentObject(environment.haptics)
        }
    }
}
