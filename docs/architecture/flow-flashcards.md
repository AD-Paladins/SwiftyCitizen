# Flow: Flashcards

The flashcard flow is the base study loop: one official question at a time, the learner writes their own answer, reveal the official answer, compare side by side, self-assess, advance. It is also the rendering host for targeted-review decks and for missed questions from the mock-test result.

## Quick path

1. Study tab → Flashcards (or Targeted review, or a missed-questions link).
2. Question shows + `Your answer` input; the learner types a reply.
3. `Reveal answer` → official answers appear next to the learner's own answer (side by side, no automated verdict).
4. Self-assess:
   - `Again` → re-presents the same question for a fresh attempt (does not advance; records a box-1 miss so the Leitner scheduler, review decks, and Progress buckets see it).
   - `Hard` / `Got it` → marks the card and advances.
5. Last question → `SessionSummaryView` (per-assessment counts, weak topics + one next action) → done.

## Details

| Topic | Decision |
| --- | --- |
| Entry points | `FlashcardSessionView` is pushed from `StudyView` (mode `.flashcards`), from `TargetedReviewView` (mode `.targetedReview`, custom deck, optional resume), and from `MockTestResultView` (missed question deck) |
| State machine | `FlashcardState` — pure struct: `currentIndex`, `isRevealed`, `currentAnswer`, `attempts`, `boxes` (stableID → Leitner box) |
| Persistence | `StudySession(mode:)` + `QuestionAttempt(assessment:, answerText:, boxLevel:)` per answer |
| Version source | `configuration.selectedTestVersion` → `QuestionBankLoader` |
| Bookmark toggle | `FlashcardSessionHeader` shows a bookmark button (right of the box/flame) only while a question is on screen; toggling adds/removes a `Bookmark` scoped to the active test version. The query lives in `FlashcardSessionView` (`@Query` + version filter); the pure builder never touches SwiftData |
| Close UX | Ending the session uses an `.alert` (not a confirmation dialog) |
| Session summary | `SessionSummaryView` renders per-assessment counts plus, only when the session produced weak cards, a "Weak topics" section and one next action. Weakness is computed by `SessionWeakTopics` from `state.attempts` + `state.questions` (map stableID → topic; a card is weak on a `.again` miss or a per-card `.gotIt` success rate ≤ 0.5, the same threshold Progress uses). The action is a `NavigationLink` to `TargetedReviewView(configuration:weakCards:)` opened straight at the `.lowAccuracy` set — reused across both flashcard origins (Study + mock-test) without the cross-stack `PendingNavigation` dance |

## State machine

`FlashcardState` drives the whole session and is testable without UI.

```mermaid
flowchart LR
    A[Question] --> B{Revealed?}
    B -->|no| C[Reveal answer]
    C --> D[self-assess]
    D --> E{More questions?}
    E -->|yes| A
    E -->|no| F[Session summary]
```

- `reveal()` sets `isRevealed`; no auto-advance.
- `recordAnswer(_:)` stores the learner's typed reply (trimmed; blank becomes nil) in `currentAnswer`. The view calls it on `Reveal`, before `reveal()`.
  - `assess(_ assessment:)` branches on the choice: `.again` re-presents (resets `isRevealed`/`currentAnswer`, advances nothing, records a box-1 miss — an attempt with assessment `.again` and `boxLevel 1` — and drops the card to box 1); `.hard`/`.gotIt` record the attempt with the captured `answerText`, advance `currentIndex`, reset `isRevealed`/`currentAnswer`, and move the card's Leitner box forward via `LeitnerScheduler.nextBox(after:currentBox:)`. The final confirmation is what marks the card.
- Box progression is the Leitner retention scheduler (see `LeitnerScheduler`): each question tracks its current box in `FlashcardState.boxes`; `.again` resets it to 1, `.hard`/`.gotIt` advance it one step per the scheduler's intervals. The UI surfaces `state.currentBox` as "Leitner box N".
- `seek(to:)` and `restore(attempts:)` support resuming an interrupted session; `seek` clears any in-progress answer. `restore` rebuilds both `attempts` and `boxes` from each record's `boxLevel` (later attempts for the same card override earlier ones, so the last box wins).
- Questions are selected with order preserved from the bank unless `shuffleQuestions` is enabled in settings, in which case they are shuffled via `selectQuestions(from:maximum:shuffleEnabled:)`.

### Resume

`resumeFlashcardState(deckStableIDs:currentIndex:attempts:deckQuestions:)` rebuilds a `FlashcardState` from the persisted deck order (`session.deckStableIDs`) and answered attempts (`session.attempts.compactMap { $0.flashcardAttemptRecord }`), then seeks to the saved `session.currentIndex`. The reconstruction is pure; the `@Model` only exposes its persisted deck, index, attempts, and each attempt's `boxLevel`, which restores the Leitner boxes. `FlashcardSessionView` starts from a resumed state when a resume session is passed in; otherwise it builds a fresh state and creates a new `StudySession`.

## Data flow

```mermaid
flowchart TD
    A[StudySession.attempts] --> B[QuestionAttempt]
    B --> C[save via modelContext]
    C --> D[StudyProgressMetrics]
    D --> E[Home dashboard Today / Due next]
```

## Official answers and manual overrides

- Placeholder official answers (`"Answers will vary. [...]"`) are resolved at display time by `OfficialAnswerResolver.apply(to:jurisdictionCode:data:overrides:)`: jurisdiction answers from `OfficialAnswersService` (remote JSON → cache → nil; never fabricated), then the learner's manual override, then the placeholder.
- The learner can edit the official answer from the reveal UI via `OfficialAnswerEditSheet`. The edit is stored as a `ManualAnswerOverride` keyed by (stableID, testVersion) through `ManualAnswerOverrideStore.saveEdit`; when the typed text equals the current downloaded value no override is stored, so the download shows through again.
- A failed save surfaces an alert (`officialAnswersSaveFailed`) instead of being silently discarded.
- When newly downloaded data differs from a previously kept override, `ContentView` presents an overwrite/keep-mine conflict (`officialAnswersConflictMessage` shows the question text and both answers); cancelling defers that conflict until the next launch (`OfficialAnswersConflictDeferral`).

## Gotchas

- The relationship `StudySession.attempts` is an unordered to-many; resume and metrics never assume attempt order (tests use dictionary/set lookups, not indices).
- Self-assessment is learner-reported and never presented as a passing score; "Got it" rate is labeled as a rate, not accuracy.
- `Again` re-presents without advancing and records a box-1 miss (an attempt with assessment `.again`, which never counts toward "Got it"), so a card that was never confirmed stays `Due` (see `ReviewDeckBuilder`) until the learner confirms `Hard`/`Got it`.
- `QuestionAttempt` uses a `rawValue` string for `SelfAssessment`; unknown values decode to nil and are skipped by metrics.
- Exiting without answers deletes the session; exiting after answers marks it ended (`endedAt`).
- The session marks itself active in `SessionActivityCoordinator` on appear and inactive on disappear (and self-dismisses if the coordinator flips off), so switching tabs mid-session prompts to end first.
- A bookmark is scoped to the active test version: the same question bookmarked under 2025 and 2008 are two rows, so the Bookmarked scope reflects the version in `configuration.selectedTestVersion`.
- When rendering a missed-questions deck (`.targetedReview` from `MockTestResultView`), the official answer is shown and the learner's own answer is compared against it via `AnswerEvaluator.presentation(for:against:)`, which color-codes the verdict (green correct, amber partial, red wrong) and shows wrong answers side-by-side with the official answer (see `flow-targeted-review.md`).
- In a live flashcard session the learner writes their answer before reveal; `AnswerCard(grading:false)` shows "Your answer" and the "Official answer" side by side with no verdict color, preserving the self-assessment-only principle (no automated grading in flashcards). The view picks the source per question: a seeded `userAnswers` entry (missed-question review) wins, otherwise `state.currentAnswer`.

## Checklist

- [ ] Flashcard deck loads from the selected version's bank.
- [ ] Reveal does not auto-advance.
- [ ] Each assessment persists one `QuestionAttempt` on the session.
- [x] The learner can type their own answer before reveal; it is captured in `FlashcardState.currentAnswer`, stored in `QuestionAttempt.answerText`, and shown side by side with the official answer (no verdict).
- [x] `Again` re-presents the same question for a fresh attempt without advancing, and records a box-1 miss (assessment `.again`); only `Hard`/`Got it` mark the card and advance.
- [ ] Interrupted sessions resume to the saved position.
- [x] Summary shows per-assessment counts, plus a "Weak topics" section and one next action (the low-accuracy queue) only when the session produced weak cards.
- [ ] Dashboard Today/Due figures change after assessment.
- [x] Missed-question review renders the learner's own wrong answer next to the official answer, color-coded by verdict.
- [x] Placeholder official answers resolve by jurisdiction and can be manually overridden; a failed save alerts the learner.
