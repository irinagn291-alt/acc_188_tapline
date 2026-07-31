# Tapline — Technical Specification

Revision 2. Supersedes the "Kinetra" draft. That draft could not be built as written: the training
model carried no gameplay parameters, the scoring formula applied the reaction factor twice and
referenced two undefined coefficients, the stability formula could return large negative numbers, the
daily challenge relied on `hashValue` (which is randomised per process launch), and it required the
`Observation` framework on an iOS 16 minimum. All of that is resolved below.

## 1. Store metadata

- **Name:** Tapline
- **Short description:** Sharpen reaction and control
- **Long description:** Tapline is an offline practice range for your hands. Over 160 drills built
  from twenty-four exercise archetypes across seven difficulty steps train reaction speed, tap
  precision, rhythm, tracking and endurance. Every session is scored against the drill's own par, so
  a rank means the same thing everywhere. A five-axis skill profile shows exactly which ability is
  holding you back and what to practise next. No account, no internet, no ads.
- **Keywords:** reaction,reflex,precision,rhythm,tracking,coordination,drills,training,focus,offline
- **Primary category:** Education
- **Secondary category:** Health & Fitness
- **Age rating:** 4+
- **Review note:** the app is a motor-skill trainer with scoring and ranks. If App Review reclassifies
  it under Games, accept the move; nothing in the build depends on the category.

## 2. Product goal

An offline trainer for tap precision, reaction time, rhythm, movement tracking and endurance. The
drill library is generated deterministically from bundled archetypes rather than hand-authored, every
session produces a scored result with a rank relative to that drill's par, and a five-axis skill
profile drives recommendations. No internet, no accounts, no permissions.

## 3. Platform and architecture

- iOS 16.0+, Swift 6.2, SwiftUI.
- Architecture: MVVM, one `ObservableObject` per screen.
- **`Observation` is not used** — it requires iOS 17. `ObservableObject` + `@Published` throughout.
- Rendering: a single `Canvas` inside `TimelineView(.animation)`. All game drawing happens in one
  `Canvas` pass; there is no view-per-target, because hundreds of animated `View`s cannot hold frame
  rate.
- Simulation: `GameEngine` is a `@MainActor final class` stepped at a fixed 120 Hz timestep with an
  accumulator, decoupled from the render callback, so results do not depend on display refresh rate.
- Persistence: **SQLite via the system `libsqlite3` C API, hand-wrapped.** No SPM dependencies.
- Frameworks: SwiftUI, Foundation, SQLite3, Charts, AVFoundation, CoreHaptics, UIKit (for
  `UIImpactFeedbackGenerator` fallback).
- Swift Package Manager dependencies: none.

### 3.1 Engine composition

```
GameEngine        — owns session state, steps the simulation, resolves touches, emits events
MovementSolver    — pure function (MovementType, elapsed, params) -> CGPoint offset
SpawnScheduler    — decides when and where targets appear, driven by a seeded PRNG
ScoreEngine       — pure scoring of hits and misses per section 5.3
RhythmClock       — beat grid, tolerance windows, on-beat evaluation
SessionRecorder   — collects per-event telemetry, produces the SessionResult
DeterministicRNG  — splitmix64, the only randomness source in the app
```

`MovementSolver`, `ScoreEngine` and `DeterministicRNG` are pure and carry the unit-test burden.

### 3.2 The database layer

```
Database   — actor owning one sqlite3 handle, all access serialised
Statement  — prepare / step / finalize wrapper, throws on non-OK result codes
Migrator   — ordered migrations, version tracked in PRAGMA user_version
```

`PRAGMA journal_mode = WAL`, `foreign_keys = ON`, `busy_timeout = 5000` on open. All values bound via
`sqlite3_bind_*`; SQL string interpolation is forbidden. Dates stored as `INTEGER` Unix seconds,
doubles as `REAL`, booleans as `INTEGER` 0/1.

## 4. Domain model

```swift
struct TrainingArchetype: Identifiable, Hashable {   // 24 rows, bundled JSON
    let id: String                    // stable slug, e.g. "linear-track"
    let name: String
    let category: TrainingCategory
    let summary: String
    let baseParameters: TrainingParameters
    let scalesWithDifficulty: Bool
}

struct Training: Identifiable, Hashable {            // archetype x difficulty, generated once
    let id: UUID
    let archetypeID: String
    let name: String
    let category: TrainingCategory
    let difficulty: Difficulty
    let parameters: TrainingParameters
    var isFavorite: Bool
    var isUnlocked: Bool
}

struct TrainingParameters: Hashable, Codable {
    var durationSeconds: Int          // 20...180
    var targetCount: Int              // simultaneously alive targets, 1...8
    var targetDiameter: Double        // points, at scale 1.0
    var targetLifetime: Double        // seconds before a target expires; 0 = never
    var spawnIntervalMin: Double
    var spawnIntervalMax: Double
    var movement: MovementType
    var movementSpeed: Double         // points per second
    var movementAmplitude: Double     // points
    var movementPeriod: Double        // seconds per cycle
    var shrinkRatePerSecond: Double   // 0 = constant size
    var decoyRatio: Double            // 0...0.5, fraction of spawns that must NOT be tapped
    var sequenceLength: Int           // 1 = free order, n = must be tapped 1..n in order
    var beatInterval: Double?         // seconds; non-nil enables the rhythm clock
    var beatToleranceSeconds: Double  // half-width of the on-beat window
    var requiresHold: Bool
    var holdDurationSeconds: Double
    var requiresSwipe: Bool
    var swipeDirection: SwipeDirection?
    var parScore: Int                 // the score a competent player reaches; anchors ranks
}

struct SessionResult: Identifiable, Hashable {
    let id: UUID
    let trainingID: UUID
    let startedAt: Date
    var durationSeconds: Double
    var score: Int
    var hits: Int
    var misses: Int
    var decoyHits: Int
    var expiredTargets: Int
    var accuracy: Double              // 0...100
    var averageReactionMs: Double
    var bestReactionMs: Double
    var stability: Double             // 0...100
    var rhythmAccuracy: Double?       // 0...100, nil when the drill has no beat
    var enduranceRatio: Double        // second-half score / first-half score
    var maxCombo: Int
    var rank: Rank
    var experienceEarned: Int
    var wasPersonalBest: Bool
}

struct HitSample: Identifiable, Hashable {          // one row per resolved touch
    let id: UUID
    let sessionID: UUID
    var elapsed: Double
    var reactionMs: Double
    var offsetFromCenter: Double      // 0 = dead centre, 1 = edge of the target
    var beatOffsetMs: Double?
    var kind: HitKind
}

struct PlayerProfile: Hashable {
    var level: Int                    // 1...60
    var experience: Int               // cumulative, never decreases
    var totalSessions: Int
    var totalPlaySeconds: Double
    var bestRank: Rank
    var currentStreakDays: Int
    var longestStreakDays: Int
    var lastPlayedDay: Int?           // day number, see 5.6
}

struct SkillProfile: Hashable {       // derived, never stored raw
    var precision: Double             // 0...100
    var speed: Double
    var rhythm: Double
    var control: Double
    var endurance: Double
    var sampleCount: Int              // sessions behind these numbers
}

struct Achievement: Identifiable, Hashable {
    let id: String                    // stable slug
    let title: String
    let detail: String
    let condition: AchievementCondition
    var unlockedAt: Date?
    var progress: Double              // 0...1, for progress-style rows
}

struct CustomProgram: Identifiable, Hashable {
    let id: UUID
    var name: String
    var trainingIDs: [UUID]           // ordered; stored in a join table with a sort index
    var restBetweenSeconds: Int
    var createdAt: Date
    var lastRunAt: Date?
}

struct Challenge: Identifiable, Hashable {
    let id: UUID
    var kind: ChallengeKind
    var periodKey: Int                // day number or ISO week number
    var trainingIDs: [UUID]
    var requiredRank: Rank
    var completedTrainingIDs: [UUID]
    var isComplete: Bool
    var expiresAt: Date
}

struct AppSettings: Hashable {
    var theme: ThemeID
    var targetScale: Double           // 0.8...1.3, accessibility multiplier
    var speedScale: Double            // 0.7...1.3
    var hapticsEnabled: Bool
    var soundEnabled: Bool
    var countdownSeconds: Int         // 0, 3 or 5
    var showReactionOverlay: Bool
    var reduceMotion: Bool            // mirrors the system setting, overridable
    var leftHandedLayout: Bool
}

enum TrainingCategory: String, CaseIterable {
    case reaction, precision, rhythm, tracking, control, sequence, endurance, mixed
}
enum Difficulty: String, CaseIterable {
    case beginner, easy, normal, advanced, expert, master, impossible
}
enum MovementType: String, CaseIterable {
    case still, linear, circle, sine, zigzag, drift, accelerate, decelerate
    case pendulum, spiral, ellipse, figureEight, teleport, reverse, orbit
}
enum Rank: String, CaseIterable { case d, c, b, a, s, ss, sss }
enum HitKind: String { case hit, miss, decoyHit, expired, wrongOrder, badHold, badSwipe }
enum SwipeDirection: String { case up, down, left, right, any }
enum ThemeID: String, CaseIterable { case midnight, neon, paper }
enum ChallengeKind: String { case daily, weekly }
enum AchievementCondition: Hashable {
    case totalSessions(Int)
    case totalHits(Int)
    case reachLevel(Int)
    case reachRank(Rank, count: Int)
    case comboAtLeast(Int)
    case accuracyAtLeast(Double, minimumHits: Int)
    case reactionUnderMs(Double)
    case stabilityAtLeast(Double)
    case dailyStreak(Int)
    case completeCategory(TrainingCategory, rank: Rank)
    case completeWeeklyChallenges(Int)
    case perfectSession(minimumHits: Int)   // zero misses, zero decoy hits, zero expiries
}
```

## 5. Core logic

### 5.1 Deterministic randomness

`DeterministicRNG` is splitmix64 and is the **only** randomness source. Swift's `hashValue` and
`SystemRandomNumberGenerator` must not be used for anything user-visible, because `hashValue` is
seeded per process launch and would change a "daily" challenge on every cold start.

```
next(state):
  state = state + 0x9E3779B97F4A7C15
  z = state
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9
  z = (z ^ (z >> 27)) * 0x94D049BB133111EB
  return z ^ (z >> 31)
```

Session spawn sequences are seeded with `hash(trainingID) ^ UInt64(startedAt)` where `hash` is a
fixed FNV-1a over the UUID string, so a replay of a stored seed reproduces the run exactly.

### 5.2 Library generation

The bundle ships `Resources/Archetypes.json` with 24 archetypes (3 per category). On first launch the
library is generated as `24 x 7 = 168` trainings and written to SQLite once. Generation is a pure
function of the archetype and the difficulty index `d` (`beginner = 0 ... impossible = 6`):

```
sizeScale      = 1.30 - 0.10 * d           // 1.30 ... 0.70
speedScale     = 0.70 + 0.15 * d           // 0.70 ... 1.60
lifetimeScale  = 1.40 - 0.12 * d           // 1.40 ... 0.68
spawnScale     = 1.35 - 0.11 * d           // 1.35 ... 0.69
toleranceScale = 1.40 - 0.13 * d           // rhythm windows tighten
decoyRatio     = min(0.5, base.decoyRatio + 0.03 * d)
targetCount    = base.targetCount + (d >= 4 ? 1 : 0) + (d == 6 ? 1 : 0)
parScore       = round(base.parScore * (1 + 0.18 * d))
```

Archetypes with `scalesWithDifficulty == false` (fixed-form drills such as a metronome test) scale
only `toleranceScale` and `parScore`. Unlocking: `beginner`, `easy` and `normal` are unlocked from the
start; `advanced` unlocks at player level 5, `expert` at 12, `master` at 22, `impossible` at 35.

### 5.3 Scoring

Per resolved hit — the reaction factor is applied exactly once:

```
reactionFactor   = clamp(1.8 - reactionSeconds, 0.5, 1.5)
comboMultiplier  = min(5.0, 1.0 + combo / 20.0)
difficultyFactor = [beginner 0.6, easy 0.8, normal 1.0, advanced 1.3,
                    expert 1.6, master 2.0, impossible 2.5]
precisionFactor  = 1.0 + 0.5 * (1.0 - offsetFromCenter)          // 1.0 ... 1.5
rhythmFactor     = beatInterval == nil ? 1.0
                 : clamp(1.5 - (|beatOffsetSeconds| / beatToleranceSeconds), 0.5, 1.5)

hitPoints = round(100
                  * comboMultiplier
                  * difficultyFactor
                  * reactionFactor
                  * precisionFactor
                  * rhythmFactor)
```

Penalties, all multiplied by `difficultyFactor`:

```
miss (tap on empty space)        -20
decoy hit                        -40   and combo = 0
target expired untapped          -15   and combo = 0
wrong order in a sequence drill  -30   and combo = 0
failed hold or swipe             -10   and combo = 0
```

`combo` increments on every clean hit and resets to zero on any penalty.

```
sessionScore = max(0, sum(hitPoints) - sum(penalties))
```

### 5.4 Session metrics

```
accuracy   = hits + misses + decoyHits + expired == 0 ? 0
           : hits / (hits + misses + decoyHits + expired) * 100

averageReactionMs = sum(reactionMs of hits) / hits          // 0 when hits == 0

intervals  = time gaps between consecutive hits
mean       = average(intervals)
sigma      = population standard deviation(intervals)
cv         = mean > 0 ? sigma / mean : 1.0                  // unitless
stability  = clamp(round(100 * (1 - min(1.0, cv))), 0, 100)

rhythmAccuracy = beatInterval == nil ? nil
               : clamp(100 * (1 - average(|beatOffset| / beatTolerance)), 0, 100)

firstHalf  = points scored in [0, duration/2)
secondHalf = points scored in [duration/2, duration]
enduranceRatio = firstHalf > 0 ? secondHalf / firstHalf : 0
```

Stability is now a bounded, unit-free number — the previous `100 - sigma(intervals)` returned deeply
negative values whenever intervals were measured in milliseconds.

### 5.5 Rank, experience and level

Ranks are relative to the drill's own par, so an S on an easy drill and an S on an expert drill both
mean "clearly above par for this drill".

```
ratio = parScore > 0 ? sessionScore / parScore : 0

ratio >= 1.60 -> SSS
ratio >= 1.35 -> SS
ratio >= 1.15 -> S
ratio >= 0.95 -> A
ratio >= 0.75 -> B
ratio >= 0.50 -> C
otherwise     -> D
```

```
rankBonus = [d 1.00, c 1.05, b 1.10, a 1.20, s 1.35, ss 1.50, sss 1.70]
experienceEarned = max(1, round(sessionScore / 20 * rankBonus))

xpToAdvance(level)   = round(500 * pow(level, 1.5) / 50) * 50        // level 1->2 costs 500
cumulativeXP(level)  = sum of xpToAdvance(1 ... level - 1)
```

Level is the largest `n <= 60` with `cumulativeXP(n) <= experience`. A personal best is recorded when
`sessionScore` exceeds the previous best for that exact training id.

### 5.6 Challenges

```
dayNumber  = Int(floor(startOfToday.timeIntervalSince1970 / 86400))    // UTC-anchored, local start
weekNumber = ISO 8601 year * 100 + ISO week of year
```

Daily: `seed = splitmix64(UInt64(bitPattern: Int64(dayNumber)) ^ 0x5DEECE66D)`, then
`index = Int(seed % UInt64(unlockedTrainings.count))`. The required rank is B. Weekly: seven distinct
unlocked trainings drawn from the same seeded generator with `weekNumber` as input, one per day, each
requiring rank C; completion order does not matter. Both are stored so the challenge survives library
growth, and both expire at the end of their period.

Streaks: `currentStreakDays` increments when `dayNumber == lastPlayedDay + 1`, holds when equal, and
resets to 1 otherwise.

### 5.7 Skill profile and recommendations

Computed from the most recent 20 sessions (`sampleCount < 5` renders "not enough data"):

```
precision = average(accuracy)
speed     = clamp(100 * (450 - averageReactionMs) / 300, 0, 100)      // 450 ms -> 0, 150 ms -> 100
rhythm    = average(rhythmAccuracy) over sessions that have one; nil-safe
control   = average(stability)
endurance = clamp(100 * min(1.2, enduranceRatio) / 1.2, 0, 100)
```

The recommendation is the lowest axis, mapped to a category: precision → `precision`,
speed → `reaction`, rhythm → `rhythm`, control → `tracking`, endurance → `endurance`. Ties break
toward the axis with the fewest sessions played.

### 5.8 Adaptive difficulty suggestion

After each session, looking at the last three results for that archetype at the current difficulty:
two or more at rank S or better suggests stepping up; two or more at rank D suggests stepping down.
The suggestion appears on the result screen as a single tappable row. Difficulty is never changed
automatically.

### 5.9 Achievements

Thirty-six achievements, evaluated after each session inside the same transaction that writes the
result. Each is one `AchievementCondition` case, so evaluation is a single exhaustive `switch` with no
free-text rules. The bundled set covers: session counts (10 / 50 / 200 / 1000), total hits
(1 000 / 10 000 / 100 000), levels (5 / 12 / 22 / 35 / 60), ranks (first S, ten S, first SSS, ten
SSS), combos (25 / 50 / 100), accuracy (95 % over 50 hits, 100 % over 30 hits), reaction
(under 250 ms, under 200 ms, under 170 ms), stability (90, 96), streaks (3 / 7 / 30 days), one
per-category clear at rank A or better, and four weekly challenges completed. Progress-style rows
store a 0...1 fraction so the list shows how far along the user is.

### 5.10 Gameplay resolution rules

- A touch resolves against the topmost target whose centre is within `radius * 1.15` of the touch
  point (a small forgiveness margin, disclosed in About). No hit within that radius is a `miss`.
- `offsetFromCenter` is the touch distance divided by the radius, clamped to 1.
- Reaction time is measured from the moment a target became tappable, not from its spawn animation
  start.
- A paused session (backgrounding, incoming call, control-centre pull) is abandoned, not resumed;
  partial sessions are discarded rather than recorded, and the user is told why.
- `reduceMotion` replaces `teleport`, `spiral` and `figureEight` movement with `still` and disables
  background parallax, without changing par scores.
- `leftHandedLayout` mirrors the HUD, never the play field.

## 6. Screens

| Screen | Contents | Navigates to |
| --- | --- | --- |
| SplashView | Wordmark, open database, generate library on first launch | MainTabView or OnboardingView |
| OnboardingView | 3 pages: how ranks relate to par, the five skills, privacy. Ends in a 30-second calibration drill that seeds the skill profile | MainTabView |
| MainTabView | Tabs: Practice, Challenges, Progress, Programs, Settings | — |
| PracticeView | Recommended drill card, daily challenge card, resume-last row, category grid, warm-up and free-practice entries | Library, Warmup, FreePractice, TrainingDetail |
| LibraryView | Search, category filter, difficulty filter, locked-state badges, sort by par or personal best | TrainingDetail |
| TrainingDetailView | Description, parameters in plain language, par score, personal best, rank history sparkline, favourite toggle, start | Countdown |
| CountdownView | 3 / 5 / 0 second countdown, orientation and grip hint | GameView |
| GameView | Full-screen `Canvas` play field, HUD with time, score, combo, optional reaction overlay, pause | ResultView |
| ResultView | Score, rank badge, par comparison bar, every metric from 5.4, XP gained and level bar, personal-best flag, unlocked achievements, difficulty suggestion, retry and next | Practice, GameView |
| WarmupView | Fixed 60-second mixed drill, unscored, no rank | GameView |
| FreePracticeView | Manual sliders for size, speed, movement, target count, no scoring and no records | GameView |
| CustomTrainingView | Build a one-off drill from full parameters, optionally save as a program step | GameView |
| ChallengesView | Daily card with countdown to expiry, weekly grid of seven slots, streak strip | TrainingDetail |
| ProgressView | Skill radar, level and XP, session count, play time, rank distribution | History, Charts, SkillAnalysis, Achievements |
| HistoryView | Reverse-chronological sessions with rank badges, filter by category and difficulty | SessionDetail |
| SessionDetailView | All metrics, reaction scatter over time, combo timeline | — |
| ChartsView | Score, average reaction, accuracy and stability over 7 / 30 / 90 days | — |
| SkillAnalysisView | Per-axis breakdown with the sessions behind each number, recommendation, weakest-category shortcut | TrainingDetail |
| AchievementsView | Locked and unlocked with progress rings | — |
| ProgramsView | Custom programs and favourites | ProgramEditor, ProgramRun |
| ProgramEditorView | Reorder drills, rest interval, name | ProgramsView |
| ProgramRunView | Sequential runner with rest timer and cumulative summary | ResultView |
| SettingsView | Theme, target scale, speed scale, countdown, haptics, sound, reduce motion, left-handed, reaction overlay, data | Themes, Data, About |
| ThemesView | Three themes with live preview of the play field | SettingsView |
| DataView | Export sessions to CSV, reset progress with typed confirmation, regenerate library, database size | SettingsView |
| AboutView | Version, hit-forgiveness disclosure, formula explanations, privacy statement | SettingsView |

## 7. Design

Three fully specified themes replace the previous seven unspecified ones.

**Midnight** (default)

```
primary #3A86FF   background #121212   surface #1E1E1E   text #FFFFFF
secondaryText #B0B0B0   accent #00E5FF   success #4CAF50   warning #FFC107   error #F44336
target #3A86FF   decoy #F44336   targetGlow 6 pt at 40 % opacity
```

**Neon**

```
primary #FF2E97   background #08060F   surface #150F24   text #F5F0FF
secondaryText #9A8CB8   accent #00FFC6   success #00FFC6   warning #FFD166   error #FF3860
target #00FFC6   decoy #FF2E97   targetGlow 12 pt at 60 % opacity
```

**Paper** (high contrast, low motion)

```
primary #1F2933   background #FAF9F6   surface #FFFFFF   text #101720
secondaryText #5A6472   accent #0B7285   success #2B8A3E   warning #B26A00   error #C92A2A
target #1F2933   decoy #C92A2A   targetGlow 0
```

Shared: corners 10 / 16 / 24, spacing 8 / 16 / 24 / 40, title 24 bold, headline 18 semibold,
body 16 regular, caption 12 medium, HUD numbers monospaced. Transitions 0.25 s ease-out; targets fade
in over 0.12 s and the target is tappable only after the fade completes. Rank badges use a fixed
seven-step ramp shared by every theme. Haptics: light impact on hit, rigid on decoy hit, success
pattern on a personal best, all through CoreHaptics with a `UIImpactFeedbackGenerator` fallback on
devices without a haptic engine. Sounds are short bundled AIFF clips (hit, decoy, beat tick,
countdown, finish) mixed with `.ambient` audio session category so the user's music keeps playing.

## 8. Storage layout

- SQLite at `Application Support/tapline.sqlite`. Tables: `training`, `session_result`, `hit_sample`,
  `achievement`, `custom_program`, `program_step`, `challenge`, `player_profile`. Indices on
  `session_result(training_id, started_at)`, `session_result(started_at)`,
  `hit_sample(session_id)`, `training(category, difficulty)`.
- `UserDefaults`: theme, target scale, speed scale, haptics, sound, countdown, reaction overlay,
  reduce motion, left-handed layout, onboarding completed, last opened tab, library generation
  version.
- Bundle: `Resources/Archetypes.json` (24 archetypes), `Resources/Achievements.json` (36
  definitions), `Resources/Themes.json` (3 palettes), `Resources/Sounds/*.aiff`.
- `Documents/Exports/sessions-<ISO8601>.csv`.
- `hit_sample` rows are pruned to the most recent 200 sessions on launch; aggregate metrics stay on
  `session_result` forever.

## 9. Delivery phases

1. **Foundation** — `Database` actor, `Statement`, `Migrator`, schema v1, value models,
   `DeterministicRNG`, library generation from archetypes, theme system, tabs, navigation.
2. **Shell** — practice home, library with filters, training detail, settings, countdown, onboarding
   calibration drill.
3. **Engine** — `GameEngine` with the fixed timestep, `MovementSolver` for all fifteen movement
   types, `SpawnScheduler`, `RhythmClock`, `ScoreEngine`, `Canvas` renderer, HUD, result screen.
   Frame-rate and determinism verified here before anything else is built on top.
4. **Progression** — session persistence, ranks, XP and levels, personal bests, history, charts,
   skill radar, recommendations, adaptive suggestion, challenges, streaks, achievements.
5. **Depth and polish** — custom programs and runner, free practice, warm-up, all three themes,
   sounds, haptics, animations, VoiceOver for every non-gameplay screen, Dynamic Type to XXL, CSV
   export, reset, 120 Hz performance pass with eight simultaneous moving targets.

## 10. Testing

Pure-function tests, Given/When/Then, are mandatory for: every `MovementType` (bounded position,
continuity at cycle boundaries, no NaN at `elapsed == 0`); `ScoreEngine` (reaction factor applied
once, clamping at both ends of every factor, combo multiplier capped at 5, session score never
negative); stability with identical intervals returning 100 and with a single hit returning 0;
accuracy with zero events returning 0; rank boundaries at exactly 0.50, 0.75, 0.95, 1.15, 1.35 and
1.60; XP curve monotonicity and the level-60 cap; and `DeterministicRNG` reproducing a known
sequence from a fixed seed.

Two determinism tests are required and non-negotiable: the daily challenge resolves to the same
training across separate process launches for a fixed `dayNumber`, and replaying a stored session
seed reproduces an identical spawn sequence. These guard the exact bug the previous draft would have
shipped.

Library generation is tested for producing 168 rows with monotonic difficulty scaling (size
decreasing, speed increasing, par increasing) and for being idempotent across relaunches.

## 11. Permissions and privacy

No runtime permissions are requested. The app does not use the network, location, camera,
microphone, photo library, contacts, or notifications, and contains no advertising or analytics SDK.
The audio session is `.ambient`, non-mixing-hostile, and requires no authorisation.

`PrivacyInfo.xcprivacy` is still required and declares:
`NSPrivacyAccessedAPICategoryUserDefaults` (reason `CA92.1`),
`NSPrivacyAccessedAPICategoryFileTimestamp` (reason `C617.1`),
`NSPrivacyAccessedAPICategoryDiskSpace` (reason `E174.1`),
with `NSPrivacyTracking = false` and no collected data types.

The drill library, results, hit samples, achievements, programs, challenges and settings are stored
only on the device and can be erased from Settings → Data.

## 12. Visual assets

Mandatory deliverable, and the largest set of the four apps. The build is not complete while
`AppIcon.appiconset` is empty or while any screen listed below falls back to an SF Symbol placeholder.

### App icon

Three 1024x1024 PNG variants, no transparency, no rounded corners.

| File | Appearance | Content |
| --- | --- | --- |
| `icon-light.png` | default | Concentric target with a motion trail, `#3A86FF` on a light neutral ground |
| `icon-dark.png` | luminosity / dark | Same mark in Neon accents `#00FFC6` and `#FF2E97` on `#08060F` |
| `icon-tinted.png` | luminosity / tinted | Grayscale mark, no background fill |

Alpha must be flattened before submission.

### Illustrations, rank badges and category tiles

PNG, single-scale image sets (a `Contents.json` entry with no `scale` key), transparent background.
Illustrations 1024 px on the long edge, badges and tiles 512 px. Artwork is drawn to read correctly
on all three themes from section 7, so no asset may rely on a single background colour.

| Asset | Used by |
| --- | --- |
| `onboarding-par` | Onboarding page 1 — ranks are relative to each drill's par |
| `onboarding-skills` | Onboarding page 2 — the five skill axes |
| `onboarding-privacy` | Onboarding page 3 — no permissions, no network |
| `empty-history` | HistoryView, no sessions yet |
| `empty-achievements` | AchievementsView, nothing unlocked |
| `empty-programs` | ProgramsView, no custom programs |
| `rank-d` … `rank-sss` | Result, history, standings — seven badges, one per `Rank` case |
| `category-reaction`, `category-precision`, `category-rhythm`, `category-tracking`, `category-control`, `category-sequence`, `category-endurance`, `category-mixed` | Practice category grid and library filters, one tile per `TrainingCategory` case |

The seven rank badges form one progression: shared silhouette and frame, escalating detail and
brightness from D to SSS, using the fixed seven-step ramp that section 7 already requires. The eight
category tiles likewise share framing and differ only in the interior motif. Both sets map from their
enum through an exhaustive `switch` in `DesignSystem/AppImage.swift`, so adding a `Rank` or
`TrainingCategory` case cannot compile without artwork. `AccentColor.colorset` is filled with
`#3A86FF`. `actool` warnings about assets are treated as build errors.
