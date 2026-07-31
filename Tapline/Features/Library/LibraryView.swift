import SwiftUI

struct LibraryView: View {
    var initialCategory: TrainingCategory?

    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.themePalette) private var palette
    @StateObject private var viewModel = LibraryViewModel()

    var body: some View {
        Group {
            if viewModel.groups.isEmpty {
                EmptyListPlaceholder(
                    image: .emptyPrograms,
                    title: "No drills match",
                    message: "Try another category or clear search.",
                    actionTitle: "Clear filters",
                    action: {
                        viewModel.category = nil
                        viewModel.difficulty = nil
                        viewModel.searchText = ""
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: Theme.spaceS) {
                        ForEach(viewModel.groups) { group in
                            exerciseCard(group)
                        }
                    }
                    .padding(Theme.spaceS)
                }
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "Search drills")
        .background(palette.background)
        .arcadeRootChrome(title: "Library", subtitle: "Drills grouped by exercise") {
            filterHeader
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Sort", selection: $viewModel.sort) {
                        ForEach(LibrarySort.allCases, id: \.self) { sort in
                            Text(sort.title).tag(sort)
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .accessibilityLabel("Sort")
            }
        }
        .background(palette.background.ignoresSafeArea())
        .background {
            NavigationLink(
                destination: Group {
                    if let id = viewModel.pendingDetailID {
                        TrainingDetailView(trainingID: id)
                    }
                },
                isActive: Binding(
                    get: { viewModel.pendingDetailID != nil },
                    set: { if !$0 { viewModel.pendingDetailID = nil } }
                )
            ) {
                EmptyView()
            }
            .hidden()
        }
        .task {
            if let initialCategory {
                viewModel.category = initialCategory
            }
            viewModel.reload(using: environment)
        }
        .onAppear { viewModel.reload(using: environment) }
    }

    private func exerciseCard(_ group: LibraryExerciseGroup) -> some View {
        GlowPanel {
            VStack(alignment: .leading, spacing: Theme.spaceXS) {
                HStack(spacing: Theme.spaceS) {
                    AppImage.category(group.category)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title)
                            .font(Theme.headlineFont())
                            .foregroundStyle(palette.text)
                        Text(group.category.displayName)
                            .font(Theme.captionFont())
                            .foregroundStyle(palette.secondaryText)
                    }
                    Spacer()
                    if group.hasFavorite {
                        Image(systemName: "star.fill")
                            .foregroundStyle(palette.warning)
                            .accessibilityLabel("Favorite")
                    }
                }

                DifficultyRail(
                    items: group.railItems,
                    selected: viewModel.selectedDifficulty[group.id]
                ) { item in
                    viewModel.selectedDifficulty[group.id] = item.difficulty
                    if item.isUnlocked {
                        viewModel.pendingDetailID = item.trainingID
                    }
                }
            }
        }
    }

    private var filterHeader: some View {
        VStack(alignment: .leading, spacing: Theme.spaceXS) {
            chipRow {
                chip("All", selected: viewModel.category == nil) { viewModel.category = nil }
                ForEach(TrainingCategory.allCases, id: \.self) { category in
                    chip(category.displayName, selected: viewModel.category == category) {
                        viewModel.category = viewModel.category == category ? nil : category
                    }
                }
            }
            chipRow {
                chip("Any difficulty", selected: viewModel.difficulty == nil, muted: true) {
                    viewModel.difficulty = nil
                }
                ForEach(Difficulty.allCases, id: \.self) { difficulty in
                    chip(difficulty.displayName, selected: viewModel.difficulty == difficulty, muted: true) {
                        viewModel.difficulty = viewModel.difficulty == difficulty ? nil : difficulty
                    }
                }
            }
        }
        .padding(.horizontal, Theme.spaceS)
        .padding(.vertical, Theme.spaceXS)
        .background(palette.background.opacity(0.96))
    }

    private func chipRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.spaceXS) {
                content()
            }
            .padding(.vertical, 2)
            .padding(.trailing, 36)
        }
        .overlay(alignment: .trailing) {
            LinearGradient(
                colors: [palette.background.opacity(0), palette.background.opacity(0.96)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 28)
            .allowsHitTesting(false)
        }
    }

    private func chip(_ title: String, selected: Bool, muted: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.captionFont())
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    selected ? palette.primary.opacity(muted ? 0.25 : 0.35) : palette.surface,
                    in: Capsule()
                )
                .foregroundStyle(selected ? palette.accent : palette.secondaryText)
                .overlay {
                    if muted {
                        Capsule().strokeBorder(palette.secondaryText.opacity(0.35), lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

struct LibraryExerciseGroup: Identifiable {
    let id: String
    let title: String
    let category: TrainingCategory
    let railItems: [DifficultyRailItem]
    let hasFavorite: Bool
    let sortName: String
    let sortPar: Int
    let sortDifficulty: Difficulty
}

enum LibrarySort: String, CaseIterable {
    case name
    case par
    case difficulty

    var title: String {
        switch self {
        case .name: "Name"
        case .par: "Par"
        case .difficulty: "Difficulty"
        }
    }
}

@MainActor
final class LibraryViewModel: ObservableObject {
    @Published var searchText = ""
    @Published var category: TrainingCategory?
    @Published var difficulty: Difficulty?
    @Published var sort: LibrarySort = .name
    @Published private(set) var trainings: [Training] = []
    @Published var selectedDifficulty: [String: Difficulty] = [:]
    @Published var pendingDetailID: UUID?
    @Published private(set) var completedIDs: Set<UUID> = []

    var groups: [LibraryExerciseGroup] {
        let allByArchetype = Dictionary(grouping: trainings, by: \.archetypeID)
        var matchingArchetypes = Set(trainings.map(\.archetypeID))

        if let category {
            matchingArchetypes = Set(trainings.filter { $0.category == category }.map(\.archetypeID))
        }
        if let difficulty {
            let ids = trainings.filter { $0.difficulty == difficulty }.map(\.archetypeID)
            matchingArchetypes = matchingArchetypes.intersection(ids)
        }
        if !searchText.isEmpty {
            let q = searchText.lowercased()
            let ids = trainings.filter {
                $0.name.lowercased().contains(q)
                    || $0.archetypeID.lowercased().contains(q)
                    || PlainLanguage.exerciseTitle(from: $0).lowercased().contains(q)
            }.map(\.archetypeID)
            matchingArchetypes = matchingArchetypes.intersection(ids)
        }

        var built: [LibraryExerciseGroup] = matchingArchetypes.compactMap { archetypeID in
            guard let variants = allByArchetype[archetypeID], let first = variants.first else { return nil }
            let sorted = variants.sorted { $0.difficulty < $1.difficulty }
            let rail = Difficulty.allCases.compactMap { diff -> DifficultyRailItem? in
                guard let training = sorted.first(where: { $0.difficulty == diff }) else { return nil }
                return DifficultyRailItem(
                    difficulty: diff,
                    trainingID: training.id,
                    isUnlocked: training.isUnlocked,
                    isCompleted: completedIDs.contains(training.id),
                    unlockLevel: Difficulty.unlockLevel(for: diff)
                )
            }
            return LibraryExerciseGroup(
                id: archetypeID,
                title: PlainLanguage.exerciseTitle(from: first),
                category: first.category,
                railItems: rail,
                hasFavorite: sorted.contains(where: \.isFavorite),
                sortName: PlainLanguage.exerciseTitle(from: first),
                sortPar: sorted.map(\.parameters.parScore).min() ?? 0,
                sortDifficulty: sorted.first(where: \.isUnlocked)?.difficulty ?? first.difficulty
            )
        }

        switch sort {
        case .name: built.sort { $0.sortName < $1.sortName }
        case .par: built.sort { $0.sortPar < $1.sortPar }
        case .difficulty: built.sort { $0.sortDifficulty < $1.sortDifficulty }
        }
        return built
    }

    func reload(using environment: AppEnvironment) {
        trainings = environment.cachedTrainings
        Task {
            let recent = (try? await environment.sessions.fetchRecent(limit: 400)) ?? []
            completedIDs = Set(recent.map(\.trainingID))
        }
    }
}
