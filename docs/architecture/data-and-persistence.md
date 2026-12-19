# Data and Persistence

SwiftData stores learner state only. Official content lives in bundled JSON and is referenced by stable IDs. This document covers the schema, the model types, the session/attempt lifecycle, and migration policy.

## Schema

Defined in `SwiftyCitizenApp.swift`:

```mermaid
erDiagram
    SavedOnboardingConfiguration ||--o| OnboardingConfiguration : "value bridge"
    StudySession ||--o{ QuestionAttempt : attempts
```

| Model | Role |
| --- | --- |
| `SavedOnboardingConfiguration` | The single persisted learner configuration (one row); value bridge to `OnboardingConfiguration` |
| `StudySession` | One study flow run; mode, version, started/ended, deck order, position |
| `QuestionAttempt` | One answered question inside a session |
| `Bookmark` | One "review later" marker for a question, scoped by test version; independent of sessions |
| `ManualAnswerOverride` | One learner-edited answer per (question stableID, test version), with the overwrite/keep-mine conflict policy |

## Models

### SavedOnboardingConfiguration

- Raw-value strings for enums; `configuration` property decodes to a value type.
- `init` and `update(from:)` use `precondition(configuration.isValid)` — invalid configs cannot persist.
- `ContentView` reads `savedConfigurations.first` to pick Welcome vs MainTab.
- `shuffleQuestions` is stored as a nullable column so stores created before it existed migrate cleanly; `.configuration` defaults a missing value to `false`. The shuffle flag flows from here into the `shuffleEnabled:` argument of `selectQuestions(...)` / `makeState(...)` for flashcards and mock tests.
- `jurisdictionCode` is an optional `String?` (the picker uses a `""` sentinel ↔ nil) so stores created before it migrate cleanly; it selects the jurisdiction used to resolve dynamic official answers (see `content-pipeline.md`).
- `dailyReviewGoal` is the user-configurable daily review target (distinct questions reviewed today), default `15`. It drives the hero ring's goal via `HomeDashboardView.goal` and is edited in `TestConfigurationView` with per-version preset pills; a value outside the active version's presets falls back to `15` through the view's `effectiveDailyGoal`. Optional/defaulted so stores created before it migrate cleanly.

### StudySession

| Property | Type | Notes |
| --- | --- | --- |
| `modeRawValue` / `testVersionRawValue` | String | Enum raw values |
| `endedAt?` | Date | `nil` → session in progress |
| `attempts` | [QuestionAttempt] | Unordered relationship; never assume order |
| `deckStableIDs` | [String] | Question IDs in deck order, for resume. Optional/defaulted (`[]`) so existing stores migrate cleanly. |
| `currentIndex` | Int | Defaulted to `0` |

- `mode`/`testVersion` decode to enums; nil-safe.
- `flashcardAttemptRecord` projects a pure `FlashcardAttemptRecord` (or nil when assessment/version are missing) for the resume path.
- The persisted deck (`deckStableIDs`) and `currentIndex` are the only inputs `resumeFlashcardState` needs to rebuild a `FlashcardState`; the reconstruction logic lives in the pure domain layer, not here.

### QuestionAttempt

| Property | Type | Notes |
| --- | --- | --- |
| `questionStableID` | String | References bank content |
| `testVersionRawValue` | String | Version scope for metrics |
| `assessmentRawValue` | String | `""` for mock-test results → decodes nil |
| `answerText` / `wasCorrect` | String? / Bool? | `wasCorrect` is mock-test only; `answerText` is set by mock-test correctness and, since the flashcard own-answer slice, by flashcards too (nil when the learner did not type a reply) |
| `boxLevel` | Int | Leitner box this result left the card in (1...`LeitnerScheduler.maxBox`); defaults to `1`. Restored into `FlashcardAttemptRecord.boxLevel` on resume so the retention scheduler survives across sessions. Optional/defaulted per migration policy. |
| `answeredAt` | Date | Drives "Today" buckets and latest-assessment picks |

### Bookmark

| Property | Type | Notes |
| --- | --- | --- |
| `questionStableID` | String | References bank content (a `QuestionContent.stableID`) |
| `testVersionRawValue` | String | Version scope; the active-version filter lives in the view, not here |

- Independent of `StudySession` — a global learner preference for which questions to revisit. No relationship back to a session.
- One row per (question, version) pair; toggling reuses the existing row or inserts a new one.
- Registered in `SwiftyCitizenApp.swift`'s shared `Schema`; every preview that lists `StudySession`/`QuestionAttempt` also lists `Bookmark`.

### ManualAnswerOverride

- One row per (stableID, testVersion): learner-edited answer text plus `keptDownloadedText` (the downloaded value the learner chose to keep when the overwrite/keep-mine prompt appeared).
- Overrides win over downloaded data; the conflict prompt re-arms on refresh while the learner's choice is pending (cancel leaves it pending).
- Registered in `SwiftyCitizenApp.swift`'s shared `Schema`.

## Session lifecycle

1. View creates `StudySession(mode:testVersion:)`, inserts into `modelContext`.
2. Each answer appends a `QuestionAttempt` and saves.
3. On completion, `endedAt = .now` and save (keeps `currentIndex`).
4. Exiting before any answer deletes the session.
5. Resume reads the stored session and rebuilds state.

## Metrics

`StudyProgressMetrics` (pure, SwiftData-free) consumes `QuestionAttempt.snapshot`:

- `reviewedToday` — answered today.
- `distinctReviewedToday` — distinct question IDs answered today (re-review does not inflate); drives the hero ring's daily goal.
- `coverage` — distinct question IDs per version.
- `dueCount` — scheduler-based (unseen cards first, then most-overdue) via `SpacedRepetitionScheduler.dueCards`; the single app-wide "due".
- `gotItRate` — *self-assessed* attempts only; mock-test attempts (nil assessment) excluded.

## Migration policy

- New attributes on `@Model` types must be **optional or defaulted** so existing on-disk stores migrate in place.
- Storing a new enabled non-defaulted predicate like `currentIndex` previously (= default 0) is the required pattern; a mandatory non-defaulted attribute on an existing store fails with `NSCocoaErrorDomain (134110)`.
- Enum columns stay raw strings; unknown raw values decode to nil rather than crashing.
- Property and relationship **drops** (e.g. the removed `StudySession.startedAt`, `Bookmark.createdAt`, and `QuestionAttempt.session`) also migrate automatically via lightweight migration. The migration policy is unchanged: automatic lightweight migration only, no `VersionedSchema`/`MigrationPlan`, matching the inferred-schema-versioning design and the 5.3 `studyLanguageRawValue` removal.

## Checklist

- [ ] Learner state is the only thing in SwiftData; content stays in bundled JSON.
- [ ] Every new model attribute is optional or defaulted.
- [ ] Attempt order is never relied on; metrics/resume use ID or date lookups.
- [ ] Invalid configurations cannot be persisted.
