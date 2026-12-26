# Mock test review window (iOS)

iOS counterpart of the Web feature (SwiftCitizen-Web odd/tasks/mock-test-review-window.md, commits 6186c04). Post-mock-test review window listing every faced question with the user's response, correctness marks, and the correct answer for wrong ones.

## Specs

S1 (user verbatim): "al final de un mock test, falta presentar una ventana con la lista de todas las preguntas con sus respectivas respuestas y marcarlas como correctas o incorrectas, en el caso de las incorrectas, lo que pusimos o escojimos y la respuesta correcta."

S2 (parity with Web S2): The list covers all questions the learner faced (answered or skipped), in deck/answer order; unreached tail after early pass/fail excluded. Skipped rows carry no user response.

S3 (parity with Web S3): Incorrect rows show the learner's response and the correct answer — resolved official-answer variants (OfficialAnswerResolver over resolvedBank), consistent with the variants grading used at record time.

S4: Existing result content unchanged (badge, score, passing score, missed/skipped targeted-review sections, disclaimer, Done).

S5: Accessible rendering; marks not conveyed by color alone; unit-tested pure builder plus result-side view tests.

## Plan judgment (analyzed, not a blind port)

J1. Domain: port the Web builder semantics as a NEW pure Swift type in SwiftyCitizenCore (MockTestReview.swift: buildMockTestReviewRows(state:resolveCorrectAnswer:) -> [MockTestReviewRow]) — same decisions as Web: deck order IS answer order; answered-then-skipped keeps the answered row; skipped rows userResponse nil; correctAnswer only on incorrect rows. Rationale: keeps the domain model cross-platform identical (the repo's port discipline) and unit-testable without a simulator view layer. NOT reusing FlashcardSessionView/AnswerCard for the list.

J2. UI: new lightweight rows in MockTestResultView, NOT embedded AnswerCards. AnswerCard (FlashcardSessionView.swift:200-320) is study-flow weight: SpeechManager injection, explanation, SourceBadge, jurisdiction notices — wrong fit for a compact result review. Reuse its visual language instead: verdict seal for correct, comparison block (your answer vs official variants) for incorrect, following comparisonColumn (:314-320) and SessionFeedbackIndicator patterns. Placement: after the skipped section, before the disclaimer (matches Web).

J3. Verdict source: the recorded MockTestAnswer.isCorrect is authoritative (grading happened at record time against the effective question). The UI must NOT re-grade via AnswerEvaluator.presentation — re-grading at display time could disagree with the recorded verdict. The row's outcome comes from the builder only.

J4. Resolution: re-resolve per question from resolvedBank at display time (same pattern as missedQuestions, MockTestSessionView.swift:268-286), because MockTestAnswer stores only questionStableID. The NEW list resolves ALL rows including skipped (fixing the inconsistency where the existing skipped section reads the raw bank, MockTestResultView.swift:110-118) — but skipped rows show no correct answer per S3 parity, so resolution only matters for incorrect rows.

J5. Selection-mode answers: display MockTestAnswer.response verbatim (it is the joined tile texts, MockTestSessionView.answerText :295-303). No tile recomputation.

J6. Scope boundary: do NOT replace the Progress-tab mistakesComingSoon placeholder (ProgressTabView.swift:192-204). That is a future global review window (ReviewDeckBuilder scopes exist for study); out of scope here, noted as follow-up.

J7. Tests: Swift Testing (import Testing) — builder unit tests in SwiftyCitizenTests/Domain/ (correct, incorrect+resolved variants, resolver override, skipped incl. answered-then-skipped precedence, order/exclusion) and result-side tests in SwiftyCitizenTests/MockTestResultTests.swift. CI command per .github/workflows/swift.yml:116-124 (xcodebuild test -scheme SwiftyCitizenTest -only-testing:SwiftyCitizenTests); if no simulator is available locally, report the runner unavailable instead of inventing a pass.

## Tasks

- T1 (S1,S2,S3,J1,J4,J5): MockTestReview.swift in SwiftyCitizenCore + export; wire rows into MockTestSessionView → MockTestResultView via resolvedBank. Commit: pending.
- T2 (S5,J2,J3,J7): Question review section in MockTestResultView (accessible rows, text marks); unit tests (RED first) + result-side tests. Commit: pending.
- T3: Docs — odd/backlog.md B1 status, docs/architecture/flow-mock-test.md result section. Commit: pending.

## Log

L1 (user verbatim): "al final de un mock test, falta presentar una ventana con la lista de todas las preguntas con sus respectivas respuestas y marcarlas como correctas o incorrectas, en el caso de las incorrectas, lo que pusimos o escojimos y la respuesta correcta."

L2 (2026-12-26): User chose "vamos por 1. No solo Port a iOS, analiza y juzga el plan." — analyze and judge the plan, not a blind port. Web side already done (SwiftCitizen-Web 6186c04).

L4 (2026-12-26): Worker completed T1+T2 (my4lhrtw-5-cln9), J1-J7 followed, zero plan deviations. Parent verified independently: full SwiftyCitizenTests suite 367 tests / 36 suites TEST SUCCEEDED (xcodebuild, -parallel-testing-enabled NO — the parallel swift-testing runner crashes pre-existing); all 5 localized keys used by the review UI exist in Localizable.xcstrings. Disposition of the worker's out-of-surface xcstrings edit: APPROVED (2 en-only keys mocktestResultQuestionReview/mocktestResultSkippedLabel, repo convention English-only new keys); dependencies.md MockTestReview.swift row added by parent inline. Worker scratch dirs in $TMPDIR removed.

L3 (2026-12-26): Exploration findings (my4l9p4a-4-qwwz): MockTestResultView rendered inline by MockTestSessionView on state.isComplete (:60-68); resolvedBank/effectiveQuestion available at :206-222; AnswerCard reusable but heavy (SpeechManager, explanation, badges); MockTestAnswer stores only stableID; skipped section reads raw bank (:110-118); tests in SwiftyCitizenTests with Swift Testing; UI tests excluded from CI.