# Mock-test review explanations (iOS)

Parity with the Web ODD `mock-review-explanations-web.md`: surface the bundled per-question
explanations inside the post-mock-test review window (competitor-analysis F2).

## Specs

- **S1**: `MockTestReviewRow` carries `explanation: String?`. `buildMockTestReviewRows`
  exposes `question.explanation` on incorrect rows and nil on correct/skipped rows. The
  builder stays pure (no loader call: `QuestionBankLoader.swift:132` attaches explanations
  at load time).
- **S2**: The review row card renders the explanation under the official variants on
  incorrect rows only (`if case .incorrect`), as plain text with a `book.closed` icon and
  the localized label `mocktestReviewWhy` ("Why"); hidden entirely when the question
  carries none; never color alone.
- **S3**: Web parity: identical semantics and field in `packages/core/src/mock-test-review.ts`
  and `MockTestResult.svelte` (Web PR #14).

## Tasks

- T1 (S1): core row field + builder + unit test (`explanationSurfacesOnIncorrectRowsOnly`).
  Commit: `7796eb6`.
- T2 (S2): row-card `explanationBlock` + `mocktestReviewWhy` key in `Localizable.xcstrings`
  (en only; es-419 pending like the voice keys). Commit: `7796eb6` (same slice as T1).

## Log

- **L1** (2026-12-26, user): «haz lo que puedas» after the competitor analysis; F2 selected.
  Branch cut from `origin/main` at `18b9165` (post-#41 merge) so the review-window builder
  exists; local `main` untouched (stale + unpushed `891d722` housekeeping noted in backlog).
- **L2** (2026-12-26): full suite green on `7796eb6`: 385 tests in 37 suites passed
  (`/tmp/ios-suite-f2.log`); `scripts/lint-changed.sh` exit 0. Swift-compat note: the
  row card's explanation block uses a single concrete expression (explicit `let` +
  `return` + opacity/accessibilityHidden) because `if let`-without-else inside a
  computed `var: some View` fails opaque-type inference in this toolchain.