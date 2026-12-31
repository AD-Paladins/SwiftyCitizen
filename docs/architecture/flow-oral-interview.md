# Flow: Oral Interview (iOS)

Voice-first oral interview simulation (odd/tasks/f3-oral-interview-ios.md, S1 / backlog B5):
the officer voice reads each question (TTS), the learner answers by dictation with a typed
fallback, existing graders score every answer, and the mock-test early pass/fail stops decide
when the interview ends. Counterpart of the Web slice (SwiftCitizen-Web
odd/tasks/f3-oral-interview-web.md); parity decisions shared (feature doc L2–L3).

## Quick path

1. Practice tab → Oral Simulator card → interview starts directly (no setup screen).
2. The officer voice (SpeechManager) reads each question aloud as it appears; a speaker control
   on the question card replays or stops it.
3. Answer by dictation (mic button, SpeechRecognitionManager) or by typing — the final transcript
   appends to the field and the field stays editable (same contract as the mock test).
4. Submit → the answer is graded through the existing graders and the next question is read.
5. Early pass (score reached) or early fail (unreachable) or last question → interview ends:
   an early-stop banner marks interviews decided before the last question, then the result
   screen reuses `MockTestResultView` (score, badge, missed-question targeted review, question
   review rows, disclaimer).

## Details

| Topic | Decision |
| --- | --- |
| Entry | `PracticeView` → `PracticeRoute.interview` → `InterviewSessionView`. The Home "Oral Simulator" card stays a placeholder (`HomeComingSoonView`) — replacing it is a separate slice. |
| Session state | The REUSED `MockTestState` — no parallel state machine (Web L2). Sequential draw via `selectQuestions(from:maximum:shuffleEnabled:)` with the configured maximum and the learner's shuffle setting. |
| Grading | `MockTestState.submit` → `AnswerEvaluator` (existing graders). The interview grades against the STORED bank content: jurisdiction/override resolution stays a mock-test-session concern (Web L3 scope note). |
| Early stop | Mock-test semantics unchanged: pass when `correctCount >= passingScore`, fail when unreachable, before the last question. |
| Officer voice | `SpeechManager` (AVSpeechSynthesizer, en-US). Reads each question on appear and on advance; a completed interview never speaks a question the learner will not be asked (`readCurrentQuestion` guards on `.active`). |
| Dictation | `SpeechRecognitionManager` + `MicButton` — identical rules to the mock test (append contract, one session at a time, non-blocking failure notes, mic hidden when unavailable). Stops on submit and on teardown. |
| Progress | Linear `ProgressView` + `SessionProgressHeader`, same as the mock test and flashcards. |
| Early-stop banner | `InterviewSessionView.earlyStopReached(state:)` — complete AND `currentIndex < maximumQuestionsAsked`; the banner (`interviewEarlyStopBanner`) renders above the result screen. |
| Review | `buildMockTestReviewRows(state:)` with the DEFAULT resolver — incorrect rows carry the STORED official variants; the unreached tail after an early stop is excluded. Rendered by the reused `MockTestResultView`. |
| Persistence | None: no `StudySession`/`QuestionAttempt` rows (Web parity). Interview practice therefore does not feed progress analytics — a deliberate scope boundary, follow-up candidate. |
| Localization | New keys `interviewEarlyStopBanner` and `interviewEntryAction` are English-only per repo rule; the entry card reuses `oralSimTitle`/`oralSimSubtitle`. |

## Data flow

```mermaid
flowchart TD
    A[bank JSON] --> B[selectQuestions draws maximum]
    B --> C[MockTestState]
    C --> D[SpeechManager reads question]
    C --> E[SpeechRecognitionManager dictation / typed answer]
    E --> F[submit grades via AnswerEvaluator]
    F --> G{pass/fail reached or last question?}
    G -->|no| D
    G -->|yes| H[buildMockTestReviewRows stored variants]
    H --> I[MockTestResultView + early-stop banner]
```

## Gotchas

- The interview is deliberately thinner than the mock-test session: no per-answer inline
  review card, no official-answer reveal, no skip, no selection tiles, no persistence. It
  chains the components the way the real oral test works; the mock test keeps the full
  study-tool surface.
- `state.currentIndex` advances on submit even when the phase completes on that answer;
  `readCurrentQuestion` must guard on `state.phase == .active`, otherwise the completed
  interview would speak the first unreached question.
- Review rows are built with no `resolveCorrectAnswer` closure on purpose (Web L3): passing
  the mock test's `resolvedBank` resolver here would silently change interview verdicts'
  displayed answers without changing grading.
