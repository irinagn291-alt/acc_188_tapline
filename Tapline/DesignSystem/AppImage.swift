import SwiftUI

enum AppImage: String {
    case onboardingPar = "onboarding-par"
    case onboardingSkills = "onboarding-skills"
    case onboardingPrivacy = "onboarding-privacy"
    case practiceBanner = "practice-banner"
    case progressBanner = "progress-banner"
    case emptyHistory = "empty-history"
    case emptyAchievements = "empty-achievements"
    case emptyPrograms = "empty-programs"

    var image: Image { Image(rawValue) }

    static func rank(_ rank: Rank) -> Image {
        switch rank {
        case .d: Image("rank-d")
        case .c: Image("rank-c")
        case .b: Image("rank-b")
        case .a: Image("rank-a")
        case .s: Image("rank-s")
        case .ss: Image("rank-ss")
        case .sss: Image("rank-sss")
        }
    }

    static func category(_ category: TrainingCategory) -> Image {
        switch category {
        case .reaction: Image("category-reaction")
        case .precision: Image("category-precision")
        case .rhythm: Image("category-rhythm")
        case .tracking: Image("category-tracking")
        case .control: Image("category-control")
        case .sequence: Image("category-sequence")
        case .endurance: Image("category-endurance")
        case .mixed: Image("category-mixed")
        }
    }
}
