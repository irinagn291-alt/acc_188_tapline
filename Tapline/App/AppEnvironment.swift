import Foundation
import Combine

@MainActor
final class AppEnvironment: ObservableObject {
    let database: SQLiteStore
    let trainings: TrainingRepository
    let profile: PlayerProfileRepository
    let sessions: SessionRepository
    let achievements: AchievementRepository
    let challenges: ChallengeRepository
    let programs: ProgramRepository
    let settingsStore: SettingsStore
    let themeManager: ThemeManager
    let haptics: HapticsService
    let audio: SoundService

    @Published private(set) var isReady = false
    @Published private(set) var bootstrapError: String?
    @Published private(set) var cachedTrainings: [Training] = []
    @Published var playerProfile: PlayerProfile = .fresh
    @Published private(set) var cachedAchievements: [Achievement] = []
    @Published private(set) var dailyChallenge: Challenge?
    @Published private(set) var weeklyChallenge: Challenge?
    @Published private(set) var skill: SkillSnapshot = .empty

    static func live(settingsStore: SettingsStore? = nil) -> AppEnvironment {
        do {
            return AppEnvironment(
                database: try SQLiteStore(path: try SQLiteStore.applicationSupportPath()),
                settingsStore: settingsStore
            )
        } catch let openError {
            do {
                return AppEnvironment(
                    database: try SQLiteStore(inMemory: true),
                    settingsStore: settingsStore,
                    bootstrapError: openError.localizedDescription
                )
            } catch {
                preconditionFailure("Unable to open any SQLite database: \(openError)")
            }
        }
    }

    init(
        database: SQLiteStore,
        settingsStore: SettingsStore? = nil,
        bootstrapError: String? = nil
    ) {
        let db = database
        self.bootstrapError = bootstrapError
        self.database = db
        self.trainings = TrainingRepository(database: db)
        self.profile = PlayerProfileRepository(database: db)
        self.sessions = SessionRepository(database: db)
        self.achievements = AchievementRepository(database: db)
        self.challenges = ChallengeRepository(database: db)
        self.programs = ProgramRepository(database: db)
        let store = settingsStore ?? SettingsStore()
        self.settingsStore = store
        self.themeManager = ThemeManager(themeID: store.settings.theme)
        self.haptics = HapticsService()
        self.audio = SoundService()
        haptics.isEnabled = store.settings.hapticsEnabled
        audio.isEnabled = store.settings.soundEnabled
    }

    func progression() -> ProgressionService {
        ProgressionService(environment: self)
    }

    func bootstrap() async {
        do {
            try await Migrator.migrate(database)
            let archetypes = try LibraryGenerator.loadBundledArchetypes()
            playerProfile = try await profile.fetch()
            _ = try await trainings.generateLibraryIfNeeded(
                archetypes: archetypes,
                playerLevel: playerProfile.level
            )
            try await trainings.refreshUnlocks(playerLevel: playerProfile.level)
            try await achievements.seedIfNeeded(AchievementCatalog.loadBundled())
            cachedTrainings = try await trainings.fetchAll()
            #if DEBUG
            try await MockDataSeeder.seedIfNeeded(environment: self)
            #endif
            try await sessions.pruneHitSamples(keepingRecentSessions: 200)
            UserDefaults.standard.set(1, forKey: UserDefaultsKeys.libraryGenerationVersion)
            cachedTrainings = try await trainings.fetchAll()
            cachedAchievements = (try? await achievements.fetchAll()) ?? []
            playerProfile = (try? await profile.fetch()) ?? playerProfile
            themeManager.apply(settingsStore.settings.theme)
            audio.isEnabled = settingsStore.settings.soundEnabled
            haptics.isEnabled = settingsStore.settings.hapticsEnabled
            await progression().ensureChallenges()
            await reloadChallenges()
            isReady = true
        } catch {
            bootstrapError = error.localizedDescription
        }
    }

    func reloadTrainings() async {
        cachedTrainings = (try? await trainings.fetchAll()) ?? cachedTrainings
        playerProfile = (try? await profile.fetch()) ?? playerProfile
        cachedAchievements = (try? await achievements.fetchAll()) ?? cachedAchievements
    }

    func reloadChallenges() async {
        dailyChallenge = try? await challenges.fetch(kind: .daily, periodKey: DayNumber.current())
        weeklyChallenge = try? await challenges.fetch(kind: .weekly, periodKey: DayNumber.weekNumber())
    }

    func recommendedTraining() -> Training? {
        let unlocked = cachedTrainings.filter(\.isUnlocked)
        guard !unlocked.isEmpty else { return nil }
        return unlocked.first(where: { $0.difficulty == .normal && $0.category == .reaction })
            ?? unlocked.first(where: { $0.difficulty == .normal })
            ?? unlocked.first
    }

    func refreshSkill() async {
        let recent = (try? await sessions.fetchRecent(limit: SkillSnapshot.sampleWindow)) ?? []
        var counts: [TrainingCategory: Int] = [:]
        for session in recent {
            if let training = training(id: session.trainingID) {
                counts[training.category, default: 0] += 1
            }
        }
        let profile = SkillProfileCalculator.profile(from: recent)
        skill = SkillSnapshot(
            profile: profile,
            sessionsByCategory: counts,
            recommendation: SkillProfileCalculator.recommendation(
                profile: profile,
                sessionsByCategory: counts
            ),
            loadedSessionCount: recent.count
        )
    }

    func skillRecommendedTraining() -> Training? {
        guard let axis = skill.recommendation else { return recommendedTraining() }
        return cachedTrainings.first {
            $0.isUnlocked && $0.category == axis.category && $0.difficulty == .normal
        } ?? cachedTrainings.first { $0.isUnlocked && $0.category == axis.category }
    }

    func dailyChallengeTraining(dayNumber: Int = DayNumber.current()) -> Training? {
        if let stored = dailyChallenge?.trainingIDs.first {
            return training(id: stored)
        }
        let unlocked = cachedTrainings.filter(\.isUnlocked)
        guard let id = ChallengeResolver.dailyTrainingID(
            dayNumber: dayNumber,
            unlockedTrainingIDs: unlocked.map(\.id)
        ) else { return nil }
        return unlocked.first(where: { $0.id == id })
    }

    func training(id: UUID) -> Training? {
        cachedTrainings.first(where: { $0.id == id })
    }

    func setTheme(_ id: ThemeID) {
        settingsStore.settings.theme = id
        themeManager.apply(id)
    }

    func databaseFileSize() -> Int64 {
        database.fileSize()
    }

    func resetProgress() async throws {
        try await profile.resetProgress()
        UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.didSeedMockData)
        playerProfile = .fresh
        try await profile.save(playerProfile)
        try await achievements.upsert(
            AchievementCatalog.loadBundled().map {
                Achievement(
                    id: $0.id,
                    title: $0.title,
                    detail: $0.detail,
                    condition: $0.condition,
                    unlockedAt: nil,
                    progress: 0
                )
            }
        )
        try await trainings.refreshUnlocks(playerLevel: 1)
        await reloadTrainings()
        await refreshSkill()
        await progression().ensureChallenges()
        await reloadChallenges()
    }

    func regenerateLibrary() async throws {
        try await trainings.clearLibrary()
        let archetypes = try LibraryGenerator.loadBundledArchetypes()
        _ = try await trainings.generateLibraryIfNeeded(
            archetypes: archetypes,
            playerLevel: playerProfile.level
        )
        await reloadTrainings()
        await refreshSkill()
        await progression().ensureChallenges()
        await reloadChallenges()
    }
}
