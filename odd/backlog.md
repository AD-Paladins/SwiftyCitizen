# Backlog — pending ODD work

Recorded 2026-12-26 from a read-only inventory. Feature docs in `odd/tasks/` are done/closed except the leftovers listed here; this file tracks what remains and what is next.

## B1. Mock test result review window (Web DONE 6186c04; iOS T1+T2 DONE — commits 1aaffb5 + review fix)

Web ODD tracking: SwiftCitizen-Web `odd/tasks/mock-test-review-window.md`, branch `feat/mock-test-review-window` (landed, 6186c04). iOS ODD: `odd/tasks/mock-test-review-window-ios.md` (branch `feat/mock-test-review-window-ios`) — judged plan, not a blind port: pure builder `buildMockTestReviewRows` in `SwiftyCitizenCore/MockTestReview.swift` (web parity semantics) + lightweight review rows in `MockTestResultView` (no embedded `AnswerCard`; recorded verdict authoritative, resolved official-answer variants on incorrect rows).

Remaining follow-ups from B1:

- Progress-tab "Mistakes" placeholder (`ProgressTabView.swift`, `mistakesComingSoon`) was deliberately NOT replaced (J6 scope boundary): a real global mistakes/review window (ReviewDeckBuilder-scoped) is a future slice.
- New catalog keys `mocktestResultQuestionReview` / `mocktestResultSkippedLabel` are English-only per repo rule; add es-419 copy when translations are next refreshed.

Original gap (now closed for the mock-test result): the result view used to show only pass/fail badge, score, passing-score line, and count-only NavigationLinks into targeted review of missed/skipped questions, with no per-question verdicts or responses. `SwiftyCitizen/Features/Practice/MockTestResultView.swift` now renders the question review section (every faced question, deck order, text marks; incorrect rows show the learner's response vs resolved official variants) between the skipped section and the disclaimer; the targeted-review links and all other result content are unchanged.

## B2. Voice / answer recognition (UNPLANNED — needs design first)

- Only TTS exists: `Features/Study/SpeechManager.swift:8` (`AVSpeechSynthesizer`). No `SFSpeechRecognizer`/dictation/mic usage in app sources.
- Documented as Phase 4, unimplemented: `docs/audit/product-value-audit.md:56`, `docs/architecture/flow-mock-test.md:3`, `docs/plan/design-redesign-plan.md:230`, `docs/plan/product-plan.md:267` (unchecked).
- Oral Simulator + Listening Mode are `HomeComingSoonView` placeholders (`Shared/UI/HomeComingSoonView.swift:3`), listening queue mocked (`HomeDashboardView.swift:18`).
- Needs a proper plan before implementation: on-device vs server recognition, privacy/permissions (microphone NSMicrophoneUsageDescription), UX for unsupported locales, and parity with the web `SpeechRecognition` approach.
- Known pre-existing warning: `SpeechManager.swift:40` AVSpeechSynthesizerDelegate isolation (value-rebuild 5.2 verify note).

## B3. Leftovers from closed features

- `value-rebuild.md`: stale duplicated Phase 2/4 sections with unchecked boxes (doc cleanup); 5.4 flashcard resume deferred (YAGNI); 6.1 task 1.7 on-device reflow manual check pending; "merge Progress specs" follow-up design decision (6.2); dangling commit `959faf9` (harmless); Engram mirror pending.
- `progress-hero-redesign.md`: update `docs/plan/progress-ui-spec.md`, `progress-spec.md`, `progress-diagnostic-mirror-design.md` to match Stitch (deferred, "code first").
- `networking-package.md` / `official-answers-visibility.md`: done locally; push/PR of `feat/networking-package` and the visibility branch is a user decision; local `main` stale + unpushed `891d722` (housekeeping).

## B4. Known limitations / follow-ups (not blocking)

- JD-A-002 WARNING (`.iso8601` vs date-only snapshot) fixed in T-slice; ledgers: `docs/audit/judgment-day-dynamic-answers-ledger.md`, `docs/audit/judgment-day-pr30-ledger.md`.
- Accessibility device review (VoiceOver/Dynamic Type on real iPhone) deferred, lowest priority (`docs/plan/current-status.md:28`).
- Mocked content: Civics Fact (`HomeDashboardView.swift:472`).
- es-419 translations DONE for the new keys (7 voiceDictation* + `mocktestReviewWhy`,
  branch `feat/es419-voice-keys`); manual real-mic verification remains human-pending
  (protocol in voice doc L5; no physical device connected to the dev Mac).
- Optional infra: move `Docs lint` off `macos-26` (e.g. `ubuntu-latest`) to dodge
  the arm64 pool cancel defect that cancelled Lint/Docs lint with no logs on #41.

## B5. Competitor-analysis follow-ups (SwiftCitizen-Web docs/research/competitor-analysis.md, 2026-12-26)

- F1 version advisor: DONE (iOS) — advisor now: picker defaults to the filing-date
  recommendation (65/20 still takes precedence) and a live mismatch warning blocks saving
  until the selection is aligned.
- F3 oral interview simulation: iOS DONE on `feat/f3-oral-interview-ios` (commit recorded
  by parent at merge). Voice-first sequential Q&A chaining TTS + dictation + graders
  (market differentiator: Citizenry, approvedus, US Citizenship Test Coach, Citizen Pro AI).
  Scope note: reuses `MockTestState` (no parallel state machine) and the mock-test review
  builder; grades and reviews against the STORED bank content (jurisdiction/override
  resolution stays a mock-test-session concern); no StudySession persistence; entered from
  the Practice tab (the Home "Oral Simulator" card stays a placeholder); new en-only keys
  `interviewEarlyStopBanner` + `interviewEntryAction`. Flow: docs/architecture/flow-oral-interview.md.
- F4 languages: content is EN-only; competitors offer ES and up to 22-33 languages; 65/20
  allows the test in the language of choice.
- F5 answer-update check: banks are static JSON; no periodic check against USCIS "check for
  test updates"; manual overrides only.
- F6 per-question SEO pages: competitors own the long-tail with 128 per-question pages;
  ours are app-shell only.
- F2 parity: explanations in the mock-test review window (web PR #14; this repo's slice in
  odd/tasks/mock-review-explanations-ios.md).
