import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var settingsStore: SettingsStore
    @Environment(\.themePalette) private var palette

    var body: some View {
        Form {
            Section("Theme") {
                Picker("Theme", selection: themeBinding) {
                    ForEach(ThemeID.allCases, id: \.self) { theme in
                        Text(theme.displayName).tag(theme)
                    }
                }
                .accessibilityLabel("Theme")
            }

            Section("Play field") {
                VStack(alignment: .leading) {
                    Text(String(format: "Target scale %.2f", settingsStore.settings.targetScale))
                    Slider(value: targetScaleBinding, in: 0.8...1.3, step: 0.05)
                        .accessibilityLabel("Target scale")
                }
                VStack(alignment: .leading) {
                    Text(String(format: "Speed scale %.2f", settingsStore.settings.speedScale))
                    Slider(value: speedScaleBinding, in: 0.7...1.3, step: 0.05)
                        .accessibilityLabel("Speed scale")
                }
                Picker("Countdown", selection: countdownBinding) {
                    Text("Off").tag(0)
                    Text("3 s").tag(3)
                    Text("5 s").tag(5)
                }
            }

            Section("Feedback") {
                Toggle("Haptics", isOn: hapticsBinding)
                Toggle("Sound", isOn: soundBinding)
                Toggle("Reaction overlay", isOn: overlayBinding)
            }

            Section("Accessibility") {
                Toggle("Reduce motion", isOn: reduceMotionBinding)
                Toggle("Left-handed HUD", isOn: leftHandedBinding)
            }

            Section("Data") {
                NavigationLink("Data & export") { DataView() }
            }

            Section {
                NavigationLink("About") { AboutView() }
            }
        }
        .scrollContentBackground(.hidden)
        .arcadeRootChrome(title: "Settings", subtitle: "Theme, feedback, and data")
        .background(palette.background.ignoresSafeArea())
    }

    private var themeBinding: Binding<ThemeID> {
        Binding(
            get: { settingsStore.settings.theme },
            set: { environment.setTheme($0) }
        )
    }

    private var targetScaleBinding: Binding<Double> {
        Binding(
            get: { settingsStore.settings.targetScale },
            set: { settingsStore.settings.targetScale = $0 }
        )
    }

    private var speedScaleBinding: Binding<Double> {
        Binding(
            get: { settingsStore.settings.speedScale },
            set: { settingsStore.settings.speedScale = $0 }
        )
    }

    private var countdownBinding: Binding<Int> {
        Binding(
            get: { settingsStore.settings.countdownSeconds },
            set: { settingsStore.settings.countdownSeconds = $0 }
        )
    }

    private var hapticsBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.hapticsEnabled },
            set: {
                settingsStore.settings.hapticsEnabled = $0
                environment.haptics.isEnabled = $0
            }
        )
    }

    private var soundBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.soundEnabled },
            set: {
                settingsStore.settings.soundEnabled = $0
                environment.audio.isEnabled = $0
            }
        )
    }

    private var overlayBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.showReactionOverlay },
            set: { settingsStore.settings.showReactionOverlay = $0 }
        )
    }

    private var reduceMotionBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.reduceMotion },
            set: { settingsStore.settings.reduceMotion = $0 }
        )
    }

    private var leftHandedBinding: Binding<Bool> {
        Binding(
            get: { settingsStore.settings.leftHandedLayout },
            set: { settingsStore.settings.leftHandedLayout = $0 }
        )
    }
}
