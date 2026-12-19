# Judgment Day ledger — dynamic-official-answers

Date: 2026-12-19. Target: committed range `origin/main..HEAD` on `feat/dynamic-official-answers` (12 commits, 30 changed paths, ~3247 authored lines; full 4R scale). Reference frozen candidate tree: `c349729af9f82ef70021c23afc473a941eb162ab`.

Judges: `jd-judge-a` (mxtq79ix-4-78sj) and `jd-judge-b` (mxtqtses-6-cry2, relaunched after the first instance stalled on an unbounded bash call). Blind, read-only, no builds/tests per user constraint. Skill resolution: paths-injected (`skills/xcode27-accessibility/SKILL.md` to both judges).

## Frozen rows (initial discovery)

No BLOCKER or CRITICAL rows from either judge. Corroborations noted; all rows are informational (WARNING/SUGGESTION) and never schedule fixes inside the JD flow.

| ID | Judge | Severity | Location | Claim (condensed) | Disposition |
| --- | --- | --- | --- | --- | --- |
| JD-A-001 / JD-B-001 | A, B | WARNING | `SwiftyCitizen/App/ContentView.swift:56` | Conflict dialog looks up `"officialAnswersConflictMessage %@"`; catalog defines the key without `%@` → raw key shown to the learner. | Fixed by parent as ordinary work (use existing key with `String(format:)`). |
| JD-A-002 | A | WARNING | `SwiftyCitizen/Core/OfficialAnswers/OfficialAnswersService.swift:74` | `.iso8601` requires RFC 3339; production snapshot is date-only → remote decode fails, feature inert in prod while tests (full timestamps) stay green. Externally corroborated (Apple docs: RFC 3339; swift.org forum + Oliver Dew: date-only fails). | Fixed by parent as ordinary work (custom decoding accepting RFC 3339 + date-only). |
| JD-A-003 / JD-B-002 | A, B | WARNING | `SwiftyCitizen/App/ContentView.swift:37` | Conflict prompt driven by `onChange(of: promptID)`; does not fire for a conflict present at first render (service loads cache synchronously) nor for a second conflict sharing the promptID → prompt silently never offered. | Fixed in `1a1b2b3`; see §Follow-ups. |
| JD-A-004 | A | SUGGESTION | `SwiftyCitizen/Core/OfficialAnswers/OfficialAnswerResolver.swift:117` | Stored override applies unconditionally; a stale override would shadow a future non-placeholder bank answer. | Fixed in `1a1b2b3`; see §Follow-ups. |
| JD-A-005 / JD-B-003 | A, B | SUGGESTION | `SwiftyCitizen/Core/OfficialAnswers/OfficialAnswerEditSheet.swift:18` | Edit sheet prefills comma-joined variants and saves as one variant; multi-variant (two-senators) grading degrades if the learner saves the prefill unedited. | Fixed in `1a1b2b3`; see §Follow-ups. |
| JD-B-004 | B | SUGGESTION | `SwiftyCitizen/Core/OfficialAnswers/ManualAnswerOverride.swift:95` | `upsert` uses `try? fetch`: a throwing fetch inserts a duplicate row; `snapshots()` collapses duplicates in unspecified order → nondeterministic override text. | Fixed in `1a1b2b3`; see §Follow-ups. |

## Rounds

Correction rounds used: 0 (no severe rows survived discovery). The two parent fixes above are ordinary ODD work outside the JD flow and do not consume a JD round.

## Final verification

Per user constraint no tests or builds were run. Structural verification: both fixes read back in place; catalog key `officialAnswersConflictMessage` confirmed to contain `%@` in its en value; production snapshot confirmed date-only (`lastUpdated`/`verifiedAt` = `2026-12-18`); decoder now accepts both formats with a corrupted-data error otherwise.

## Post-JD verification (2026-12-19)

After the user lifted the no-tests/no-builds constraint (PC freed), the full suite ran on the final branch state: **327 tests in 31 suites, all passed** (`xcodebuild test … -only-testing:SwiftyCitizenTests`, iPhone 18 Pro simulator). This includes the 39 feature tests that had never been compiled/run under the earlier constraint (one compile error from the JD-A-002 fix was caught and fixed: missing `try` on `singleValueContainer()`). Minimal launch re-verified: app installs, launches, and renders Home with intact data.

## Follow-ups (post-JD, fixed in `1a1b2b3`)

User asked to work the parked follow-ups (2026-12-19). All four fixed inline with tests; suite 332/332 green; lint gate clean.

- **A-003/B-002**: `ContentView` now derives dialog presentation from state (`isPresented` binding over `presentableConflict`) instead of `onChange(of: promptID)`, so a conflict present at first render presents, resolving one surfaces the next, and cancel defers the conflict (in-memory `dismissedConflictIDs`) until the next launch.
- **A-004**: `OfficialAnswerResolver.apply` gates on `isPlaceholder` before applying overrides — a real (non-placeholder) bank answer always wins over a stale manual override. Pinned by `staleOverrideDoesNotShadowRealBankAnswer`.
- **A-005/B-003**: `OfficialAnswerEditSheet.initialPrefill` prefills only a single accepted variant; with several, the field starts empty and the accepted list renders read-only (new catalog key `officialAnswersEditVariantsNote`). Pinned by `OfficialAnswerEditSheetTests`.
- **B-004**: `ManualAnswerOverrideStore.upsert` is now `throws` (callers skip the write when the uniqueness fetch fails instead of risking a duplicate row); `snapshots` sorts deterministically so legacy duplicates resolve to the lexicographically last answer text. Pinned by `snapshotsResolveLegacyDuplicatesDeterministically`.

## Judgment Day round 2 (2026-12-19, diff at `1b58c28`)

Two blind judges (`jd-judge-a`, `jd-judge-b`) reviewed the 33-file PR diff: **JUDGMENT: APPROVED**, 0 severe rows, 10 informational rows. Per the user's request all 10 were worked as ordinary follow-ups (T9-T18), most important first. The r2 comment is posted on PR #36.

| ID | Resolution | Commit |
| --- | --- | --- |
| JD-A-001 / JD-B-003 | Silent catch on override save replaced with a learner-visible alert (`officialAnswersSaveFailed`) in both session views. | `49ed3a0` |
| JD-A-002 / JD-B-001 | Conflict dialog shows the official question text plus the saved and downloaded answers instead of the raw stableID. | `e23fb32` |
| JD-A-003 | Updater ships the Northern Mariana Islands nonvoting delegate. | `28c5d09` |
| JD-B-002 | Store and views share one deterministic override map (`ManualAnswerOverrideStore.map(from:)`). | `83073e6` |
| JD-A-004 | Saving text equal to the downloaded value no longer creates an override (spurious future prompts). | `49ed3a0` |
| JD-A-005 | Delegate seats picked by latest term (max start/end), like the senator path. | `5c2ebe6` |
| JD-A-006 | Conflict deferral rule extracted (`OfficialAnswersConflictDeferral`) and pinned by tests. | `2cf06b8` |
| JD-B-004 | `parse_national` parses all list items and warns on disagreement, keeping USCIS's editorial primary. | `e49a745` |
| JD-B-005 | Weekly workflow resolves open-vs-closed PRs deterministically; a closed PR can no longer stall it. | `973182e` |
| JD-B-006 | `flow-flashcards.md` and `flow-mock-test.md` document the official-answer interactions. | `dcd96fd` |

Deviation recorded for JD-B-004: a "most complete variant" heuristic was tested and rejected because it would store birth-name strings and mark common answers wrong (e.g. "Mike Johnson"); the editorial primary is kept and variant disagreements surface in the updater log instead.

Verification: full local suite 344 tests in 34 suites, all green (counts match the `@Test` inventory, none skipped); CI green on `dcd96fd` and `42554aa` (Build, Lint, Docs lint, Test); updater re-run against live sources idempotent after T14/T16.

## Terminal judgment

**JUDGMENT: APPROVED** (rounds 1 and 2) — no severe rows survived either round; round-1 follow-ups fixed in `1a1b2b3`; round-2 informational rows worked as T9-T18 above.
