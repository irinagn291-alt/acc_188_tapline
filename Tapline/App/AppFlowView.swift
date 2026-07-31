import SwiftUI

struct AppFlowView: View {
    private static let warmUpSeconds: Double = 0.7

    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var themeManager: ThemeManager
    @AppStorage(UserDefaultsKeys.onboardingCompleted) private var onboardingCompleted = false
    @State private var isWarmedUp = false

    var body: some View {
        destination
            .environment(\.themePalette, themeManager.palette)
            .preferredColorScheme(themeManager.palette.id == .paper ? .light : .dark)
            .task {
                await environment.bootstrap()
                try? await Task.sleep(for: .seconds(Self.warmUpSeconds))
                isWarmedUp = true
            }
    }

    @ViewBuilder
    private var destination: some View {
        if !isWarmedUp || environment.bootstrapError != nil {
            WarmUpScreen()
        } else if onboardingCompleted {
            MainTabView()
        } else {
            OnboardingView { onboardingCompleted = true }
        }
    }
}
