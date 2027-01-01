

- L3 — T2-core (S1 parity) implemented: SwiftyCitizenCore MockTestReview now
  populates correctAnswer on correct and incorrect rows (same contract change as
  web L6; skipped rows stay nil). No core test pins the old contract. swift build
  green. Lands via feat/interview-parity branch + PR (GH013).
- L4 — T3 (S3 parity) implemented: InterviewSessionView gains a setup screen
  (`interviewSetupView`, new localized keys interviewSetupTitle/Summary/Start in
  en/es); `onAppear` no longer begins the session — `beginInterview()` runs on the
  Start button and sets `started`. xcodebuild Debug BUILD SUCCEEDED.
- L5 — T1 (S1 parity, UI) implemented: MockTestResultView correct rows now render the
  comparison block (learner response + official answers) with an outcome-aware icon
  (checkmark/success on correct, xmark/danger on incorrect); explanation stays
  incorrect-only. S4 VERIFIED: InterviewSessionView wires InputModeToggleButton +
  MicButton (both input modes present natively). xcodebuild BUILD SUCCEEDED.
- L6 — RDD serial inline del diff iOS (provider review caído; pase inline por
  candidato, en serie): core candidate pass (shared contract, no test pinned old
  contract, swift build green); UI candidate pass with note (no iOS UI tests for
  these screens — device/manual pass pending owner). Serial verdict: pass with note.

## GitHub

- S1 (core correctAnswer) + S3 (setup screen) landed via PR AD-Paladins/SwiftyCitizen#62.
- Grader parity (owner T2): PR AD-Paladins/SwiftyCitizen#63.
