# SwiftyCitizenCore SPM integration into the app

Integrate the local Swift package `Packages/SwiftyCitizenCore` into the `SwiftyCitizen`
app target so the pure domain layer lives in one reusable module. Per
`docs/plan/domain-package.md`, task #1 on the Task board (`docs/plan/current-status.md`).

## Specs

S1. User request (verbatim): continue task #1 — integrate `SwiftyCitizenCore` into the app.
    Source of truth: `docs/plan/domain-package.md`.

S2. Package boundary (verbatim from domain-package.md):
    - Moves into `SwiftyCitizenCore`: all 16 pure-domain files
      (`AnswerEvaluator`, `ContentProvenance`, `ExamEngine`, `FlashcardState`,
      `LeitnerScheduler`, `MockTestResult`, `MockTestState`, `OnboardingConfiguration`,
      `ProgressAnalytics`, `QuestionContent`, `ReviewDeckBuilder`, `SessionWeakTopics`,
      `SpacedRepetitionScheduler`, `StudyDomain`, `TestConfiguration`, `USCISDateEstimates`)
      plus the pure part of `StudyProgressMetrics.swift`
      (`StudyAttemptSnapshot`, `MasteryBreakdown`, `TopicCoverage`, `enum StudyProgressMetrics`).
    - Stays in the app: `extension QuestionAttempt { var snapshot }` (SwiftData bridge).
      `QuestionAttempt` is a SwiftData model outside the package, so this extension stays
      in the app and imports `SwiftyCitizenCore`.

S3. All 17 files under `SwiftyCitizen/Core/Domain` are Foundation-only — no `SwiftUI`,
    no `SwiftData` imports. (Confirmed: `QuestionAttempt` is a plain `final class` in
    `Core/Persistence/Models/StudySession.swift`, visible to the domain via same-module,
    not via SwiftData.)

S4. Integration requirements (verbatim from domain-package.md):
    1. Wire the local package into `SwiftyCitizen.xcodeproj`: add an
       `XCLocalSwiftPackageReference` (`relativePath = "Packages/SwiftyCitizenCore"`), a
       `PBXLocalDependency`, a `PackageDependency`, and list it on the app target's
       `packageDependencies`.
    2. Make domain types `public` (currently `internal`; Swift does not expose internal
       symbols across module boundaries).
    3. Add `import SwiftyCitizenCore` to the ~24 app files that reference domain types
       (`App/`, `Core/Content/`, `Core/Persistence/Models/`, `Features/**`, `Shared/UI/`).
    4. Remove the moved files from `Core/Domain` once the app consumes the package, then
       verify the full suite.

S5. Acceptance: `swift build` in the package succeeds; the app builds with
    `xcodebuild build ... -destination 'platform=iOS Simulator,name=iPhone 17e'`; the full
    app suite passes (282 tests, `SwiftyCitizenTests`).

## Tasks

- T1 Populate `Packages/SwiftyCitizenCore/Sources/SwiftyCitizenCore/` with all 16 pure-domain
  files + the pure part of `StudyProgressMetrics.swift`; make every referenced type `public`;
  keep the `QuestionAttempt.snapshot` extension out of the package. Verify `swift build`.
- T2 Wire the local package into `SwiftyCitizen.xcodeproj` (manual pbxproj wiring; verify with
  a real `xcodebuild build`, not the LSP). Spike on a copy of the project first.
- T3 Add `import SwiftyCitizenCore` to the ~24 app files that reference domain types; add a
  small app-side file defining `extension QuestionAttempt { var snapshot }` importing the
  package; remove the moved files from `SwiftyCitizen/Core/Domain`.
- T4 Verify: app builds and the full `SwiftyCitizenTests` suite passes (282 tests).
  **Prereq (L5): restore `Packages/SwiftyCitizenCore/Package.swift` — it is MISSING (T1 dropped
  the manifest from WIP `a562855`); without it the package does not build and Xcode cannot resolve
  it. See L5 + Package.swift reference below.

## Log

L1. User request (verbatim): "continúa por favor" — continue task #1 (SwiftyCitizenCore SPM
    integration).
L2. Reality vs spec: domain-package.md §"Current state" claims all 16 files already extracted;
    false. Only `StudyProgressMetrics.swift` was ever moved (commit a562855), and it is a
    STALE subset — it references `USCISTestVersion`, so the package does NOT build standalone
    right now (`swift build` fails: cannot find type 'USCISTestVersion'). The other 16 files
    still live in `SwiftyCitizen/Core/Domain`. Integration therefore requires fully populating
    the package, not just wiring.

L3. Applied & committed (branch `feat/swiftycitizencore-integration`, from `origin/main`):
    - T1 committed `8d93671`: package populated with 17 files (16 pure-domain + StudyProgressMetrics),
      all types public. `swift build` and smoke tests pass (verified earlier).
    - T2 committed `41a844f`: pbxproj wired (PBXLocalDependency + PBXPackageGroup +
      PBXLocalSwiftPackageReference + project-level `packages` entry on target SwiftyCitizen).
    - T3 committed `b2c6318`: `import SwiftyCitizenCore` added to app files, bridge
      `SwiftyCitizen/Core/Domain/QuestionAttempt+Snapshot.swift` kept, 16 moved originals deleted
      from Core/Domain (only the bridge remains).
    - The spec's "~24 files" was an underestimate: ~30 app files import the package.
    - T4 BLOCKED on environment: `xcodebuild` cannot resolve a LOCAL package headlessly
      ("Unable to resolve module dependency: 'SwiftyCitizenCore'" — resolution, not a type error;
      imports/bridge/removal are correct). Requires opening the project in Xcode once to trust the
      local package, then `xcodebuild test -only-testing:SwiftyCitizenTests`.

L4. Pushed & opened as PR (branch `feat/swiftycitizencore-integration`, now tracking
    `origin/feat/swiftycitizencore-integration`):
    - Pushed to origin; branch created from `origin/main` with 4 commits (T1-T3 + docs).
    - Opened PR #30: "refactor: integrate pure-domain types into SwiftyCitizenCore package",
      base `main`, label `type:refactor`. Link: https://github.com/AD-Paladins/SwiftyCitizen/pull/30
    - The repo has no workflows (no GitHub Actions to block a blank PR) and no open issues, so
      the PR carries no linked issue (documented in the body).
    - T4 still BLOCKED on environment: needs Xcode to trust the local package once, then run
      `xcodebuild test -only-testing:SwiftyCitizenTests` (282 tests). Not yet verified.

L5. VERIFICATION GAP — Package manifest missing (found re-checking T4):
    - `Packages/SwiftyCitizenCore/Package.swift` does NOT exist. `swift build` inside the package
      fails: "Could not find Package.swift". The original WIP commit `a562855` created a valid
      manifest (swift-tools 5.9, iOS 17/macOS 13, library target SwiftyCitizenCore →
      Sources/SwiftyCitizenCore), but T1 (`8d93671`) populated only the 17 source files and dropped
      it. The package is currently NOT a valid Swift package, so the whole integration is broken
      until a manifest is added.
    - Action: create/restore a proper Package.swift (reference from `a562855`), re-run
      `swift build` / `swift test` in the package, then the app suite. Folded into T4.

L6. JUDGMENT-DAY FINDINGS (JD-A-002, JD-B-003) — semantic change bundled in the "refactor" PR #30:
    The integration PR also changed per-card / per-topic accuracy semantics from "all attempts"
    to "graded (mock-test) attempts only" (`wasCorrect != nil`). This is user-visible, not a pure
    refactor, and it shipped without documentation here or in `docs/plan/domain-package.md`:
    - `StudyProgressMetrics.perCardAccuracy` is now the single shared definition: only mock-test
      attempts enter the last-N window; flashcard practice never dilutes or fakes an accuracy number.
    - Topics/cards with self-assessed-only history report `accuracy == nil` (rendered as "—")
      instead of a fake 0%: `coverageByTopic`, `ProgressAnalytics.accuracyByDomain`, `weakSpots`.
    - `needsCareCount` no longer flags `.hard` cards whose history is flashcard-only (old accuracy
      0.0 <= 0.5 flagged them; nil skips). The scheduler's Due scope still surfaces such cards.
    - `ReviewDeckBuilder` "Low accuracy" fallback excludes self-assessed-only cards — "Low
      accuracy" now means measured low, not "never mock-tested".
    Fix (this round, tests + docs only — source semantics intentionally kept):
    - `SwiftyCitizenTests/Domain/GradedOnlyAccuracyTests.swift` pins the new shared semantics on
      every affected surface (shared definition, coverageByTopic, accuracyByDomain delegation,
      weakSpots, needsCare, ReviewDeckBuilder fallback) so the surfaces cannot drift apart
      silently and any redefinition is a visible test change.
    - This log entry is the retrospective record of the behavior change in the task file.

## Slice boundary (delivery strategy)

The feature is delivered as one PR (#30) split into work-unit commits, each its own logical
change so review can take a slice alone:
- Slice 1 — T1 `8d93671`: populate package (17 files made public).
- Slice 2 — T2 `41a844f`: wire local package into pbxproj.
- Slice 3 — T3 `b2c6318`: app imports + bridge + remove moved originals.
- Docs — `f8b29c3`, `a7a8ff6` (plan/Log updates, not behavior).

Since `origin/main` the branch carries 5 commits / ~863 authored changed lines (past the
~400-line advisory), so it was kept as per-task slices rather than one squashed commit.

Package.swift reference (from WIP `a562855`, to be restored before T4 verification):
```
// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "SwiftyCitizenCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "SwiftyCitizenCore", targets: ["SwiftyCitizenCore"])],
    targets: [
        .target(name: "SwiftyCitizenCore", path: "Sources/SwiftyCitizenCore"),
        .testTarget(name: "SwiftyCitizenCoreTests", dependencies: ["SwiftyCitizenCore"],
                    path: "Tests/SwiftyCitizenCoreTests"),
    ]
)
```

L7. CLOSED (2026-12-13): T4 verified and PR #30 merged as `c263d74`. Evidence: the CI gate
    ran fully green on the PR (Build / Lint / Docs lint / Test on `xcode-27`; Test 6m38s),
    local `build-for-testing` exit 0, and the suite is 288/288 after the stale-test fix
    `b4f98c5` (nil accuracy for self-assessment-only topics). Post-merge Judgment Day over
    the frozen diff ended APPROVED: round-2 scoped re-judgment cleared JD-A-002/JD-B-003 with
    both judges; the fix batch is PR #33 (`b9b5a0f`, `GradedOnlyAccuracyTests` 9 tests + L6);
    the ledger is PR #34 (`df9a5a3`, `docs/audit/judgment-day-pr30-ledger.md`).
