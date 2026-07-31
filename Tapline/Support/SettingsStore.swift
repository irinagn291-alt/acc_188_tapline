import Foundation
import Combine

@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings {
        didSet { persist() }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.settings = Self.load(from: defaults)
    }

    private func persist() {
        let s = settings
        defaults.set(s.theme.rawValue, forKey: UserDefaultsKeys.theme)
        defaults.set(s.targetScale, forKey: UserDefaultsKeys.targetScale)
        defaults.set(s.speedScale, forKey: UserDefaultsKeys.speedScale)
        defaults.set(s.hapticsEnabled, forKey: UserDefaultsKeys.hapticsEnabled)
        defaults.set(s.soundEnabled, forKey: UserDefaultsKeys.soundEnabled)
        defaults.set(s.countdownSeconds, forKey: UserDefaultsKeys.countdownSeconds)
        defaults.set(s.showReactionOverlay, forKey: UserDefaultsKeys.showReactionOverlay)
        defaults.set(s.reduceMotion, forKey: UserDefaultsKeys.reduceMotion)
        defaults.set(s.leftHandedLayout, forKey: UserDefaultsKeys.leftHandedLayout)
    }

    private static func load(from defaults: UserDefaults) -> AppSettings {
        var s = AppSettings.default
        if let raw = defaults.string(forKey: UserDefaultsKeys.theme),
           let theme = ThemeID(rawValue: raw) {
            s.theme = theme
        }
        if defaults.object(forKey: UserDefaultsKeys.targetScale) != nil {
            s.targetScale = defaults.double(forKey: UserDefaultsKeys.targetScale)
        }
        if defaults.object(forKey: UserDefaultsKeys.speedScale) != nil {
            s.speedScale = defaults.double(forKey: UserDefaultsKeys.speedScale)
        }
        if defaults.object(forKey: UserDefaultsKeys.hapticsEnabled) != nil {
            s.hapticsEnabled = defaults.bool(forKey: UserDefaultsKeys.hapticsEnabled)
        }
        if defaults.object(forKey: UserDefaultsKeys.soundEnabled) != nil {
            s.soundEnabled = defaults.bool(forKey: UserDefaultsKeys.soundEnabled)
        }
        if defaults.object(forKey: UserDefaultsKeys.countdownSeconds) != nil {
            s.countdownSeconds = defaults.integer(forKey: UserDefaultsKeys.countdownSeconds)
        }
        if defaults.object(forKey: UserDefaultsKeys.showReactionOverlay) != nil {
            s.showReactionOverlay = defaults.bool(forKey: UserDefaultsKeys.showReactionOverlay)
        }
        if defaults.object(forKey: UserDefaultsKeys.reduceMotion) != nil {
            s.reduceMotion = defaults.bool(forKey: UserDefaultsKeys.reduceMotion)
        }
        if defaults.object(forKey: UserDefaultsKeys.leftHandedLayout) != nil {
            s.leftHandedLayout = defaults.bool(forKey: UserDefaultsKeys.leftHandedLayout)
        }
        return s
    }
}
