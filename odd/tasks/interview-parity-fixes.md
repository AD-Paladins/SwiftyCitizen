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
  candidato, en serie):
  - Candidate core (MockTestReview correctAnswer on correct rows): shared contract
    change, same as web (landed + re-pinned there); no iOS core test pinned the old
    contract; swift build green. Risk item 3 (contract others consume) — requested
    change, verified by build + web parity. Pass.
  - Candidate UI (setup screen + correct-row comparison + xcstrings): session guard
    parity kept (onDisappear still ends the session; sessionCoordinator inactive
    until Start); localization keys added en/es with minimal diff; xcodebuild green.
    Note: repo has no iOS UI tests for these screens — verification gap documented
    (device/manual pass pending owner). Pass with note.
  - Serial verdict: 2/2 candidates pass; one documented verification gap.
