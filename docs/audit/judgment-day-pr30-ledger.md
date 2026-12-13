# Judgment Day ledger — SwiftyCitizen PR #30 (merged c263d74)

Run type: post-merge Judgment Day over the frozen diff `git diff c263d74^1 c263d74`
(83 files, +876/-356). No PR was open at run time; judge output is review evidence
only and never merge authority. Judges ran one at a time by operator order.
Rounds used: 2 of 2. Terminal judgment: **APPROVED** (no severe survivors after
round-2 scoped re-judgment of JD-A-002 and JD-B-003, both cleared by both judges).

## Round 1 frozen rows and dispositions

| ID | Severity | Disposition |
| --- | --- | --- |
| JD-A-001 | CRITICAL | Refuted: gate ran before merge (run 49071323319 fully green); stale task-log line only |
| JD-A-002 | CRITICAL | Confirmed severe survivor; fixed in round 1 (see below) |
| JD-A-003 | WARNING | Informational: `prefix(lookback)` to `suffix(lookback)` flip, order-dependent (attempts carry no timestamp), untested |
| JD-A-004 | WARNING | Refuted: green builds prove both new app files compile |
| JD-A-005 | WARNING | Half confirmed: `WeakSpotsSection` is dead code (referenced only by its own previews); localization keys do exist in the catalog |
| JD-A-006 | WARNING | Informational: public API leaks internal helpers (spec mandates public types; member level is a judgment call) |
| JD-A-007 | WARNING | Justified deviation: manifest drops `.macOS(.v13)` and the test target because `Packages/SwiftyCitizenCore/Tests/` does not exist |
| JD-A-008 | SUGGESTION | Informational: stale contract doc comments (TopicCoverage, accuracyByDomain) |
| JD-A-009 | SUGGESTION | Informational: unpluralized user-facing strings in `WeakSpotsSection` |
| JD-A-010 | SUGGESTION | Informational: missing trailing newlines in package sources |
| JD-B-001 | BLOCKER | Refuted: same evidence as JD-A-001 |
| JD-B-002 | CRITICAL | Refuted: CI Test job builds `SwiftyCitizenTest` and passed; project-level package wiring covers all targets |
| JD-B-003 | CRITICAL | Confirmed severe survivor; fixed in round 1 (see below) |
| JD-B-004 | WARNING | Informational: doc/code contradiction — per-card doc claims flashcards never dilute accuracy, but topic denominators still divide by all attempts |
| JD-B-005 | WARNING | Informational: same flip as JD-A-003 |
| JD-B-006 | WARNING | Informational: same dead-code finding as JD-A-005, plus duplication of `ProgressTabView`'s inline weak-spots section |
| JD-B-007 | WARNING | Informational: same manifest deviation as JD-A-007 |
| JD-B-008 | WARNING | Informational: same API-surface finding as JD-A-006 |
| JD-B-009 | WARNING | Informational: net-zero new tests for the semantic deltas in round 1 (addressed by the round-1 fix) |
| JD-B-010 | SUGGESTION | Informational: hardcoded English `displayName`s moved into the package as public API, bypassing the string catalog |

## Round 1 fix batch (operator-authorized IDs JD-A-002, JD-B-003)

One `jd-fix-agent` dispatch, edit surfaces `SwiftyCitizenTests/` and
`odd/tasks/swiftycitizencore-integration.md` only:

- New `SwiftyCitizenTests/Domain/GradedOnlyAccuracyTests.swift` (9 tests) pinning the
  graded-only semantics on every cited surface: shared definition, `coverageByTopic`,
  `ProgressAnalytics` delegation, `weakSpots`, `needsCareCount`, and both
  `ReviewDeckBuilder` surfaces.
- Task-log entry L6 records the bundled semantic change per surface.
- Verification: focused 9/9 pass; full suite 288/288 pass (TEST SUCCEEDED).
- Delivered as PR #33 (`fix/jd30-graded-semantics`).

## Round 2 scoped re-judgment

Both judges cleared JD-A-002 and JD-B-003 against the frozen fix diff
(`/tmp/jd30-fix.diff`); Judge B additionally executed the new suite on a simulator
(TEST SUCCEEDED, 9/9) and confirmed `accuracyByDomain` is pinned by the pre-existing
`ProgressAnalyticsTests`. Terminal judgment: APPROVED.

## Pending follow-ups (informational, not scheduled)

1. `WeakSpotsSection.swift` is dead code duplicating `ProgressTabView`'s inline
   weak-spots section — wire it up or delete it.
2. `SessionWeakTopics.isWeak` `suffix(lookback)` flip is untested and order-dependent
   (attempts carry no timestamp); add a regression test or sort by `answeredAt`.
3. Public API leaks internal helpers (`SeededShuffle.state` mutable public, evaluator
   helpers); consider narrowing the surface.
4. Package manifest has no test target and no macOS platform; the spec's "unit-tested in
   isolation" rationale is not met until `Packages/SwiftyCitizenCore/Tests/` exists.
5. Doc/code contradiction on topic-level denominators (self-assessed attempts still
   dilute mixed-topic accuracy).
6. Stale contract doc comments in `StudyProgressMetrics`/`ProgressAnalytics`.
7. Unpluralized strings in `WeakSpotsSection`; hardcoded English `displayName`s as
   public package API.
8. `odd/tasks/swiftycitizencore-integration.md` and this ledger reference
   `docs/plan/domain-package.md`, which does not exist in the repo; the task log is the
   applicable documentation surface until that doc is written.
