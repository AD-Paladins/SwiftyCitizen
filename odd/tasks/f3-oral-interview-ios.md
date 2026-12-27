# F3 — Oral interview simulation (iOS)

F3 per backlog B5: voice-first sequential Q&A chaining TTS + dictation + graders, the
market's current differentiator. The components exist (TTS reads questions, dictation
captures answers, graders score text, mock-test early stop); this feature chains them the
way the real oral test works.

## Specs

S1 (backlog B5, odd/backlog.md, verbatim): "F3 oral interview simulation: voice-first sequential Q&A chaining TTS + dictation + graders (market differentiator: Citizenry, approvedus, US Citizenship Test Coach, Citizen Pro AI)."

## Tasks

T1 (S1): interview session state in SwiftyCitizenCore: sequential question draw from the
configured bank with the existing mock-test early pass/fail stops; per-answer grading
recorded through the existing graders; review rows reuse the mock-test review builder.
Commit: 4014939 (no new core logic: MockTestState reused directly, L3)
T2 (S1): voice-first InterviewSessionView chaining the existing components (officer voice
reads each question, dictation mic button with typed fallback, progress + early-stop banner,
review at the end). Commit: 4014939
T3 (S1): tests: core interview selection/early-stop cases (Swift Testing); view wiring kept
thin so the state machine carries the logic. Commit: 4014939 (11 new tests)
T4 (S1): docs: architecture flow note + backlog B5 F3 marked done with scope note. Commit:
this docs commit (self-referential).

Slice boundary: commit 4014939 is 666 authored lines — past the ~400 guideline. One
behavior (interview view + its tests + the two localization keys); the tests dominate
(~300 lines) because the view stays thin by design (L3). Kept as one commit so the PR
reviews the behavior whole.

Parent verification: worker RED "cannot find 'InterviewSessionView' in scope" (exit 65);
focused GREEN 11 tests in 2 suites; worker full suite 396/39 (origin/main base, without
the still-open F1 iOS PR #48); parent full-suite rerun logged in the docs commit; parent
added the missing es-419 copy for interviewEarlyStopBanner + interviewEntryAction (worker
left them en-only) via targeted Xcode-format insertion (json.tool valid, +32 lines).

## Log

L1 (user, verbatim): "Dale con todos los F que tenemos pendientes, genera varios PRs. Cuando termines todos, Hazles review del judgement tu mismo pero uno por uno, no en paralelo, arregla todos los comments que tu mismo hayas generado y pushealos."
L2 (design notes, 2026-12-27): parity with the Web slice (SwiftCitizen-Web odd/tasks/f3-oral-interview-web.md): reuse mock-test-state early stops and the mock-test review builder; TTS via AVSpeechSynthesizer if present (verify), otherwise read-aloud is deferred and recorded as a follow-up; dictation via the existing SpeechRecognitionManager.
L3 (implementation, 2026-12-26/27): T1-T4 implemented on feat/f3-oral-interview-ios. T1 decision: MockTestState suffices — no InterviewSession wrapper added (the Web slice also drives MockTestState directly; a forwarding wrapper would be a parallel state machine in all but name). The interview's only new behavior is the early-stop banner trigger (InterviewSessionView.earlyStopReached), pinned in SwiftyCitizenTests/Practice; the core reuse contract is pinned in SwiftyCitizenTests/Domain/InterviewSessionTests.swift. Scope notes: grades/reviews against the STORED bank content (Web L3); no StudySession persistence; entered from the Practice tab (the Home Oral Simulator card stays a placeholder); new en-only localization keys interviewEarlyStopBanner + interviewEntryAction. Flow note: docs/architecture/flow-oral-interview.md. Commits: parent.
## Judgment day (PR #49, 2026-12-27, parent-judged)

Per owner instruction the parent runs the judges directly (jd-judge subagents have been
timing out without reports); no subagent ledger for this PR.

Fixed: JD-P-001 (WARNING) — submitAnswer() called readCurrentQuestion() while the
body's onChange(of: state.currentIndex) handler fires on the same advance, so the
officer voice read the next question twice; the explicit call is removed and the
onChange handler is the single reader (completion path still deactivates the session
coordinator).

Verified: interview suites (InterviewSessionTests + InterviewSessionViewTests) run by
the parent after the fix.
