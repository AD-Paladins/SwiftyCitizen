# Dependencies

File-level dependency map and the layer rules that keep behavior testable. The fastest way to see "who talks to whom" and to spot architecture regressions.

## Layer rules

1. **Pure files import only Foundation** (`AnswerEvaluator`, `FlashcardState`, `ReviewDeckBuilder`, `StudyProgressMetrics`, `ExamEngine`, `MockTestState`, `OnboardingConfiguration`, `TestConfiguration`, `QuestionContent`, `StudyDomain`). They can be unit-tested without SwiftUI/SwiftData.
2. **`@Model` files** (`SavedOnboardingConfiguration`, `StudySession`, `QuestionAttempt`) may read pure types for value bridging and resume logic, but never write business rules.
3. **Views** drive the pure state machines; they hold no scoring/selection logic.
4. **One-directional flow**: content → pure domain → persistence → views. Never let a pure type import a view or a `@Model`.

## File-level map

Arrows mean "depends on / references".

### App shell

```mermaid
flowchart LR
    App --> ContentView
    ContentView --> SavedOnboardingConfiguration
    ContentView --> MainTabView
    MainTabView --> AppTab
    MainTabView --> HomeDashboardView
    MainTabView --> StudyView
    MainTabView --> PracticeView
    MainTabView --> ProgressTabView
```

`SwiftyCitizenApp` owns a `ThemeManager` (`@Observable`, persisted under `appThemeName` in UserDefaults), injects it via `.environment(themeManager)`, and derives the global `.tint` from `themeManager.palette.primary`. Every view reads the palette through `@Environment(ThemeManager.self)`, so changing the theme in Settings re-renders the whole tree immediately. Screens paint `palette.canvas.ignoresSafeArea()` as their background so `surface` cards stay visually elevated in both light and dark mode.

### Views → domain/persistence

```mermaid
flowchart LR
    HomeDashboardView --> StudyProgressMetrics
    HomeDashboardView --> QuestionAttempt
    StudyView --> FlashcardSessionView
    StudyView --> TargetedReviewView
    PracticeView --> MockTestSetupView
    MockTestSetupView --> MockTestSessionView
    MockTestSessionView --> MockTestState
    MockTestSessionView --> QuestionAttempt
    MockTestSessionView --> StudySession
    MockTestResultView --> FlashcardSessionView
    TargetedReviewView --> ReviewDeckBuilder
    TargetedReviewView --> FlashcardSessionView
    FlashcardSessionView --> FlashcardState
    FlashcardSessionView --> StudySession
    FlashcardSessionView --> QuestionAttempt
```

### Content pipeline → domain

```mermaid
flowchart LR
    QuestionBankLoader --> QuestionContent
    QuestionBankLoader --> QuestionContentValidator
    QuestionContentValidator --> TestConfiguration
    OnboardingConfiguration --> TestConfiguration
    TestConfiguration --> USCISTestVersion
```

### Dynamic official answers

```mermaid
flowchart LR
    OfficialAnswersService --> OfficialAnswersData
    OfficialAnswersService --> OfficialAnswersTransport
    OfficialAnswerResolver --> QuestionContent
    OfficialAnswerResolver --> OfficialAnswersData
    FlashcardSessionView --> OfficialAnswerResolver
    MockTestSessionView --> OfficialAnswerResolver
    ContentView --> OfficialAnswersService
    ContentView --> ManualAnswerOverride
    TestConfigurationView --> USJurisdictions
```

`OfficialAnswersService`, `OfficialAnswersData`, `OfficialAnswersTransport` and
`OfficialAnswerResolver` live in the local SPM package `Packages/SwiftyCitizenNetworking`
(depends on `SwiftyCitizenCore` for `QuestionContent`/`USCISTestVersion`). `ManualAnswerOverride`
(SwiftData) and `OfficialAnswerEditSheet` (SwiftUI) stay in the app.

### Pure domain internal

```mermaid
flowchart LR
    FlashcardState --> QuestionContent
    ReviewDeckBuilder --> QuestionContent
    ReviewDeckBuilder --> StudyProgressMetrics
    ExamEngine --> TestConfiguration
    ExamEngine --> MockTestState
    MockTestState --> QuestionContent
    MockTestState --> AnswerEvaluator
    AnswerEvaluator --> QuestionContent
    QuestionAttempt --> FlashcardAttemptRecord
    StudyDomain --> FlashcardState
```

## Full dependency table

| File | Imports / uses | Depends on |
| --- | --- | --- |
| `AnswerEvaluator.swift` | Foundation | `QuestionContent`, `AnswerCardinality` |
| `AppTab.swift` | SwiftUI | — |
| `AppTheme.swift` | SwiftUI, Observation | `SelfAssessment` (assessment tint), `ThemeManager` (`@Observable`), `AppThemeName`, `AppPalette` |
| `AppearanceSection.swift` | SwiftUI | `ThemeManager`, `AppThemeName`, `ThemePaletteRow`, `SettingsCard`, `SettingsKeyValueRow` |
| `Components.swift` | SwiftUI | `OnboardingConfiguration`, `TestConfiguration` (summary), `AppPalette` |
| `ConfigPreferencesSection.swift` | SwiftUI | `OnboardingConfiguration`, `TestConfigurationView`, `SettingsCard`, `SettingsKeyValueRow` |
| `ContentView.swift` | SwiftUI, SwiftData | `MainTabView`, `SavedOnboardingConfiguration`, `TestConfigurationView` |
| `ExamEngine.swift` | Foundation | `TestConfiguration`, `MockTestState`, `QuestionContent` |
| `FlashcardSessionView.swift` | SwiftUI, SwiftData | `FlashcardState`, `StudySession`, `QuestionAttempt`, `QuestionBankLoader`, `SessionSummaryView` |
| `FlashcardState.swift` | Foundation | `QuestionContent`, `SelfAssessment` |
| `HomeDashboardView.swift` | SwiftUI, SwiftData | `StudyProgressMetrics`, `QuestionAttempt`, `ConfigurationSummaryView`, `AppTab` |
| `LatestMockTestHero.swift` | SwiftUI | `MockTestResult`, `ThemeManager`, `AppPalette`, `CivicText`, `Space` |
| `MainTabView.swift` | SwiftUI | `AppTab`, `HomeDashboardView`, `StudyView`, `PracticeView`, `ProgressTabView` |
| `MockTestResultView.swift` | SwiftUI | `MockTestState`, `MockTestReviewRow`, `FlashcardSessionView`, `OnboardingConfiguration` |
| `MockTestReview.swift` | Foundation | `MockTestState`, `QuestionContent` |
| `MockTestSessionView.swift` | SwiftUI, SwiftData | `MockTestState`, `ExamEngine`, `QuestionBankLoader`, `StudySession`, `QuestionAttempt` |
| `MockTestSetupView.swift` | SwiftUI | `ConfigurationSummaryView`, `MockTestSessionView`, `QuestionBankLoader` |
| `MockTestState.swift` | Foundation | `QuestionContent`, `AnswerEvaluator` |
| `USJurisdictions.swift` | Foundation | — |
| `Packages/SwiftyCitizenNetworking/…/OfficialAnswersData.swift` | Foundation | — |
| `Packages/SwiftyCitizenNetworking/…/OfficialAnswersTransport.swift` | Foundation | — |
| `Packages/SwiftyCitizenNetworking/…/OfficialAnswersService.swift` | Foundation, Observation | `OfficialAnswersData`, `OfficialAnswersTransport` |
| `Packages/SwiftyCitizenNetworking/…/OfficialAnswerResolver.swift` | Foundation, SwiftyCitizenCore | `QuestionContent`, `OfficialAnswersData` |
| `ManualAnswerOverride.swift` | Foundation, SwiftData | — |
| `ManualOverridesView.swift` | SwiftUI, SwiftData | `ManualAnswerOverride`, `OverrideManagement`, `OfficialAnswerEditSheet`, `OfficialAnswersService`, `QuestionBankLoader` |
| `OfficialAnswerEditSheet.swift` | SwiftUI | `ManualAnswerOverride` |
| `OfficialAnswersSection.swift` | SwiftUI | `OfficialAnswersService`, `ManualOverridesView`, `OnboardingConfiguration` |
| `OnboardingConfiguration.swift` | Foundation | `TestConfiguration` |
| `OnboardingConfigurationStore.swift` | Foundation, SwiftData | `OnboardingConfiguration` |
| `OverrideManagement.swift` | Foundation, SwiftyCitizenCore, SwiftyCitizenNetworking | `QuestionContent`, `OfficialAnswersData`, `OfficialAnswerResolver` |
| `PracticeView.swift` | SwiftUI, SwiftData | `MockTestSetupView`, `StudyEntryPointView` |
| `ProgressTabView.swift` | SwiftUI | `OnboardingConfiguration`, `AppTab`, `ThemeManager`, `AppPalette`, `PendingNavigation`, `StudySession`, `StudyAttemptSnapshot`, `MockTestResult`, `LatestMockTestHero`, `ProgressAnalytics`, `StudyProgressMetrics`, `QuestionContent`, `QuestionBankLoader`, `EmptyStateView` |
| `QuestionBankLoader.swift` | Foundation | `QuestionContent`, `QuestionContentValidator`, `TestConfiguration` |
| `QuestionContent.swift` | Foundation | `TestConfiguration` (via validator) |
| `ReviewDeckBuilder.swift` | Foundation | `QuestionContent`, `StudyAttemptSnapshot`, `SelfAssessment` |
| `SessionSummaryView.swift` | SwiftUI | `SelfAssessment`, `AppPalette` |
| `SettingsReset.swift` | Foundation, SwiftData | `QuestionAttempt`, `ModelContext` |
| `SettingsRow.swift` | SwiftUI | `ThemeManager`, `AppPalette`, `CivicText`, `Space` |
| `SettingsView.swift` | SwiftUI, SwiftData | `OnboardingConfiguration`, `SavedOnboardingConfiguration`, `ThemeManager`, `resetSpacedRepetition`, section subviews (`ConfigPreferencesSection`, `StudySetSummarySection`, `AppearanceSection`, `OfficialAnswersSection`), `SettingsSectionTitle`, `SettingsResetCard` |
| `StudyDomain.swift` | Foundation | `FlashcardState`, `FlashcardAttemptRecord`, `QuestionContent`, `SelfAssessment` |
| `StudyProgressMetrics.swift` | Foundation | `QuestionAttempt`, `TestConfiguration`, `SelfAssessment` |
| `StudySession.swift` | Foundation, SwiftData | `StudyMode`, `SelfAssessment`, `FlashcardAttemptRecord` |
| `StudySetSummarySection.swift` | SwiftUI | `OnboardingConfiguration`, `TestConfiguration`, `SettingsCard`, `SettingsKeyValueRow` |
| `StudyView.swift` | SwiftUI | `FlashcardSessionView`, `TargetedReviewView`, `QuestionBankLoader` |
| `SwiftyCitizenApp.swift` | SwiftUI, SwiftData | `ContentView`, `Item`, `SavedOnboardingConfiguration`, `StudySession`, `QuestionAttempt`, `AppThemeName`, `AppPalette` |
| `TargetedReviewView.swift` | SwiftUI, SwiftData | `ReviewDeckBuilder`, `StudySession`, `FlashcardSessionView` |
| `TestConfiguration.swift` | Foundation | — |
| `TestConfigurationView.swift` | SwiftUI, SwiftData | `OnboardingConfiguration`, `SavedOnboardingConfiguration`, `ConfigurationSummaryView` |

## Anti-patterns to avoid

- A pure type importing SwiftUI or SwiftData (breaks unit tests).
- `FlashcardSessionView` accumulating exam-scoring logic (belongs to `ExamEngine`/`MockTestState`).
- Views reading raw `deckStableIDsRaw` instead of `StudySession.deckStableIDs`.
- Screens constructing `TestConfiguration` literals; use `TestConfiguration.all` / `OnboardingConfiguration.testConfiguration`.

## Checklist

- [ ] New domain logic lands in a pure file with `import Foundation` only.
- [ ] New screens push every decision into a pure state machine.
- [ ] The dependency table above is updated when a new file or arrow appears.
- [ ] No numeric constants (bank size, passing score) are hardcoded in a view.
