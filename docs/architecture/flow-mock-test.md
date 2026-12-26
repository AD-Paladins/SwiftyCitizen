# Flow: Mock Test

Oral-style simulation of the civics test using the selected version's official rules: fixed bank size, max questions, and passing score, with early pass/fail. Answer is typed or selected and evaluated deterministically (speech is Phase 4).

## Quick path

1. Practice tab → Mock test → setup shows version, bank, max questions, passing score.
2. Start → questions one at a time; answer (typed or selected) and record it.
3. Early pass (score reached) or early fail (unreachable) or last question → result.
4. Result shows score, a question review list (every faced question with its verdict, and the
correct answer for incorrect ones), the disclaimer; missed/skipped questions link to targeted
review.

## Details

| Topic | Decision |
| --- | --- |
| Rules source | `TestConfiguration.all` matched by `configuration.selectedTestVersion` (see `uscis-test-rules.md`) |
| Question selection | `selectQuestions(from:maximum:shuffleEnabled:)` — draws the configured maximum from the bank |
| State machine | `MockTestState` — pure struct: question order, answers, pass/fail/active phase |
| Answer evaluation | `AnswerEvaluator` token-set matcher; cardinality 1 vs 2 distinct rules |
| Answer format | Typed free-text, single-select, and multi-select. Selection is used when the question has ≥2 fixed official variants; otherwise text (`answerInputMode` rule, see `mock-test-selection-spec.md`). Multi-select options combine accepted variants with runtime topic-pool distractors (see below). |
| Persistence | `StudySession(mode: .mockTest)` + `QuestionAttempt(wasCorrect, answerText)` |
| Progress display | Always a linear `ProgressView` at the top of the session; no toggle. Identical to flashcard session; reuses `SessionProgressHeader` and the `studyFlashcardHeaderProgress` localization key. The segmented picker (`FlashcardHeaderStyle`) was removed — the session shows only the bar, and the per-session nav-bar counter is gone. `progressFraction` derives from `state.currentIndex + 1 / maximumQuestionsAsked` (1-based), matching `progressText`. |

## State machine

`MockTestState` owns the whole exam simulation and is testable without UI.

```mermaid
flowchart LR
    A[setup: version+rules] --> B[question prompt]
    B --> C[answer (typed or selected)]
    C --> D[record correct/incorrect]
    D --> E{pass or fail reached?}
    E -->|no| B
    E -->|yes| F[result]
```

- Pass: `correctCount >= passingScore` (early stop).
- Fail: `correctCount + (maximumQuestionsAsked - answered) < passingScore` (unreachable, early stop).
- Otherwise run until `currentIndex >= maximumQuestionsAsked`.

### Randomization

`selectQuestions(from:maximum:shuffleEnabled:)` supports controlled randomization. When `shuffleQuestions` is enabled in the user's configuration (via Settings → Test configuration), the question bank is shuffled before the maximum number of questions is drawn. When disabled, questions are presented in bank order. This setting is persisted locally and applies to both mock test and flashcard study modes.

```mermaid
flowchart LR
    A[Question bank] -->|shuffle enabled| B[Shuffled selection]
    A -->|shuffle disabled| C[Bank order selection]
    B --> D[MockTestState]
    C --> D[MockTestState]
```

## Answer evaluation

`AnswerEvaluator.evaluate(_:against:)`:

- Tokenizes the typed answer into a lowercase `Set<String>` (drops `( ) , ;`).
- Cardinality 1: correct if the answer tokens are a subset of an official variant's tokens (lenient on extra/missing filler, strict on keywords).
- Cardinality 2: requires at least two *distinct* variants' tokens to each be a subset of the answer tokens.
- Evaluates deterministically; no AI, no semantic matching.

## Per-answer feedback (session review)

`MockTestSessionView` records each answer with `state.record()` **without** advancing, then shows its verdict inline and waits for a "Next" tap — uniform manual advance for **all** verdicts.

- **All verdicts** (correct-exact, rejected, lenient-accepted): show their inline indicator ("Correct" / "Incorrect" / "Accepted: ...") and wait for a "Next" tap to advance.
- **Wrong answers** (`MockTestAnswer.needsOfficialAnswerReveal`, i.e. `!isCorrect`): below the indicator, an expandable "Show official answer" disclosure reveals the accepted variants via `AcceptedAnswerCard`. The learner keeps the question open; advancing still requires a "Next" tap.

The verdict is rendered by `SessionFeedbackIndicator` (inline on the question card) using palette tints: green `success` for "Correct", red `danger` for "Incorrect", amber `warning` for "Accepted". The feedback indicator sits **below** the question card so VoiceOver announces it after the question content. The "Record answer" button is disabled while a review is pending (`review != nil`) so a verdict can't be replaced before the learner taps "Next". Feedback indicators always render; there is no runtime flag to suppress them.

## Data flow

```mermaid
flowchart TD
    A[bank JSON] --> B[ExamEngine picks]
    B --> C[MockTestState record]
    B --> D[distractorOptions for current question]
    C --> E[QuestionAttempt wasCorrect+answerText]
    D --> F[selection tiles = accepted + distractors, shuffled]
    E --> G[StudySession attempts]
    G --> H[governs result and missed deck]
    H --> I[FlashcardSessionView for missed]
```

### Session review state

`MockTestSessionView` holds `review: MockTestAnswer?`, which drives both the inline indicator and the "Next" button. Because advance is uniform, every verdict shows "Next" once recorded; when passing score is reached mid-session, `state.isComplete` becomes true and the "Next" button relabels to "See results".

## Question review (result view)

After completion, `MockTestResultView` lists every question the learner **faced** — answered or
skipped, in deck order; the unreached tail after an early pass/fail is excluded (`odd/tasks/mock-test-review-window-ios.md`, S1–S3).

- **Builder**: `buildMockTestReviewRows(state:resolveCorrectAnswer:)` in `SwiftyCitizenCore` (`MockTestReview.swift`) — pure, Foundation-only, port of the Web semantics (`SwiftCitizen-Web packages/core/src/mock-test-review.ts`). Deck order IS answer order; a question answered AND then skipped keeps its answered row (skip is offered only after an incorrect review); skipped rows carry no user response; `correctAnswer` is present on incorrect rows only.
- **Verdict source**: the recorded `MockTestAnswer.isCorrect` is authoritative (graded at record time against the effective question). The result view never re-grades via `AnswerEvaluator` (J3).
- **Resolution**: `MockTestSessionView` builds the rows with `resolvedBank` content per `stableID` (same pattern as `missedQuestions`), falling back to stored variants — so incorrect rows show the resolved official-answer variants grading used (J4).
- **Rendering**: lightweight `MockTestReviewRowCard` rows (NOT embedded `AnswerCard`, J2) after the skipped section, before the disclaimer: verdict seal for correct, comparison block (your answer vs official variants) for incorrect, `SessionFeedbackIndicator`-style mark. Marks are text labels, never color alone (S5). Selection-mode answers display `MockTestAnswer.response` verbatim (J5).
- The existing result content is unchanged: badge, score, passing score, missed/skipped targeted-review links, disclaimer, Done (S4).

## Official answers and manual overrides

- The evaluated bank is resolved before play: `MockTestSessionView` builds `resolvedBank` with `OfficialAnswerResolver.apply(to:jurisdictionCode:data:overrides:)`, so placeholder answers (`"Answers will vary. [...]"`) are replaced by jurisdiction answers from `OfficialAnswersService` (remote JSON → cache → nil; never fabricated) and by any manual override.
- The learner can edit the official answer from the session via `OfficialAnswerEditSheet`; edits persist as `ManualAnswerOverride` rows through `ManualAnswerOverrideStore.saveEdit` (no override is stored when the typed text equals the downloaded value) and a failed save alerts the learner (`officialAnswersSaveFailed`).

## Gotchas

- Mock-test attempts set `assessmentRawValue` to empty (`""`); `QuestionAttempt.assessment` decodes nil, so mock results never pollute the self-assessment "Got it" rate.
- The result view's `NavigationLink` reuses `FlashcardSessionView` in `.targetedReview` mode with the missed deck.
- Only correct/incorrect counts persist; the typed string is kept in `answerText` for later re-review.
- The missed-questions review currently passes only the `QuestionContent` deck, so the learner's own wrong answer is not shown next to the official one. Surfacing `answerText` (or the chosen options) alongside the official answer in the review is a planned enhancement. (The result-view question review section now shows the response vs official variants inline, but the targeted-review flow itself is unchanged.)
- The result view's skipped-questions *section* still reads the raw bank (`MockTestResultView.skippedQuestions`), while the new question review rows resolve through `resolvedBank`; skipped review rows show no correct answer anyway (S3 parity), so resolution only matters for incorrect rows (J4).
- The Progress-tab "Mistakes" placeholder is deliberately NOT replaced by this feature — a global review window is a separate future slice (J6, `odd/backlog.md` B1).
- Answer mode is Manual only (no auto/manual toggle exists). `MockTestSetupView` no longer shows a misleading "Mode: Manual" row; the "How you answer" section explains the typed/speak model directly. The "Start mock test" action renders as a floating primary button in a bottom `.safeAreaInset`, so it reads unambiguously as a button rather than a list row.
- Answer input mode is content-driven: `QuestionContent.answerInputMode` returns `.selection` when a question has ≥2 fixed official variants (none containing "answers will vary"/"testupdates"), otherwise `.text`. The jurisdiction flag alone does not decide the mode, so a jurisdiction-flagged question with fixed answers (e.g. `2008-036`) still uses tiles.
- Multi-select distractors are generated at runtime by `QuestionContent.distractorOptions(for:from:)` from other official variants in the same topic (capped at four, filtered to exclude own variants and "answers will vary"/"testupdates"), shuffled deterministically per question via a seeded shuffle. Distractors trace to official content only; scoring is unchanged — a selected distractor scores wrong through `AnswerEvaluator`.
- Advance is uniform: every verdict waits for a "Next" tap. There is no 0.8s auto-advance and no stored `Task`, so the view can dismiss safely between answers without racing a stale advance.
- `MockTestState.advance()` only stops when the phase is `.complete`; during active play it increments `currentIndex`. The view records each answer with `state.record()` (no advance) and advances on "Next", so the guard must not match `.active` — matching `.active` there traps the session on the same question.

## Checklist

- [ ] Setup shows active version, bank size, max questions, passing score.
- [ ] Question count respects the selected version's maximum.
- [ ] Early pass/fail terminates before asking every question when allowed.
- [ ] Typed answers are evaluated against official variants deterministically.
- [ ] Result shows score, pass/fail, and the study-aid disclaimer.
- [ ] Missed questions open targeted review over that deck.
- [ ] Targeted review of missed questions shows the learner's own answer next to the official one.
- [ ] Mock-test results do not change the dashboard "Got it" rate.
- [ ] Per-answer feedback indicator shows for all verdicts inline on the question card; every verdict waits for a "Next" tap (uniform manual advance).
- [x] Wrong answers expose an expandable "Show official answer" disclosure that reveals the accepted variants before advancing.
- [x] Mock test session shows a single linear progress bar at the top (no toggle); the segmented picker and nav-bar counter were removed, matching the flashcard session.
- [x] Evaluated answers resolve placeholders by jurisdiction and honor manual overrides; a failed override save alerts the learner.
- [x] Result lists every faced question (answered or skipped) in deck order; the unreached tail after early pass/fail is excluded.
- [x] Incorrect review rows show the learner's response and the resolved official-answer variants; correct/skipped rows carry no correct answer.
- [x] Review verdicts come from the recorded answer, never re-graded at display time; marks render as text, not color alone.
