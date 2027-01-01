- L3 — T2-core (S1 parity) implemented: SwiftyCitizenCore MockTestReview now
  populates correctAnswer on correct and incorrect rows (same contract change as
  web L6; skipped rows stay nil). No core test pins the old contract. swift build
  green. Lands via feat/interview-parity branch + PR (GH013).
- L4 — T3 (S3 parity) implemented: InterviewSessionView gains a setup screen
  (`interviewSetupView`, new localized keys interviewSetupTitle/Summary/Start in
  en/es); `onAppear` no longer begins the session — `beginInterview()` runs on the
  Start button and sets `started`. xcodebuild Debug BUILD SUCCEEDED.
