# Move official-answers networking into a standalone SPM package

Move the download/cache layer of `SwiftyCitizen/Core/OfficialAnswers/` out of the app target
into a new local Swift package `Packages/SwiftyCitizenNetworking`, following the
`SwiftyCitizenCore` integration precedent (`docs/plan/domain-package.md`,
`odd/tasks/swiftycitizencore-integration.md`). No behavior change.
Feature branch `feat/networking-package` cut from `main` (repo default, origin/HEAD) — not
from the current `chore/shard-ui-tests` branch, which has diverged from main (40 local
commits, main is not its ancestor). Implementation starts only after the user's go. Close-out (T5) reports what was verified, what failed or stayed pending, and the next step.

## Specs

S1. User request (verbatim): «Entiendo que tenemos un módulo de Networking en la app para
    descargar los datos dinámicos del test, estoy en lo correcto? Si es así, ¿qué te parece
    si Movemos esto del networking a un package aparte? Si no existe un plan ODD para esto,
    empecemos por ahi.»

S2. Current state (verified evidence, 2026-06): the module is `SwiftyCitizen/Core/OfficialAnswers/`,
    6 files, 628 lines:
    - `OfficialAnswersTransport.swift` (31) — `URLSession` transport; Foundation only.
    - `OfficialAnswersService.swift` (116) — fetch/validate/cache; Foundation + Observation.
      Fallback chain: remote → local cache → nil (UI keeps bank placeholder text).
    - `OfficialAnswersData.swift` (40) — data types; Foundation only.
    - `OfficialAnswerResolver.swift` (162) — resolution; Foundation + SwiftyCitizenCore.
    - `ManualAnswerOverride.swift` (187) — Foundation + **SwiftData** + SwiftyCitizenCore.
    - `OfficialAnswerEditSheet.swift` (92) — **SwiftUI**.
    Only `OfficialAnswersService` and `OfficialAnswersTransport` use `URLSession`.

S3. Package boundary:
    - (Derived requirement, not a verbatim user quote.) Moves to
      `Packages/SwiftyCitizenNetworking`: `OfficialAnswersTransport`,
      `OfficialAnswersService`, `OfficialAnswersData`, `OfficialAnswerResolver`.
      Package depends on `SwiftyCitizenCore` (local, same repo) if the resolver needs it.
    - Stays in the app: `OfficialAnswerEditSheet` (SwiftUI) and `ManualAnswerOverride`
      (SwiftData). If the resolver consumes override data, T1 must introduce a package-side
      abstraction (e.g. a protocol or value type) so the package never imports SwiftData.
    - Wiring follows the SwiftyCitizenCore precedent: `XCLocalSwiftPackageReference`
      (`relativePath = "Packages/SwiftyCitizenNetworking"`), `PBXLocalDependency`,
      `PackageDependency`, listed on the app target's `packageDependencies`. Never edit
      `project.pbxproj` by hand beyond that established pattern (synchronized groups pick up
      source files automatically).
    - Moved types become `public`; app files that reference them add
      `import SwiftyCitizenNetworking`.

S4. (Derived requirement, not a verbatim user quote.) No behavior change: same remote URL, same cache file/directory semantics, same fallback
    chain. Existing tests (`OfficialAnswersServiceTests`, `OfficialAnswerResolverTests`,
    `AnswerMatchTests`, `OfficialAnswersDataFileTests`, `ManualAnswerOverrideTests`,
    `OfficialAnswerEditSheetTests`) pass; tests for moved code move to the package or are
    adapted, never weakened. Full `xcodebuild test` suite green.

## Tasks

- T1 (S2, S3): Map exact cross-boundary dependencies (symbols, overrides, SwiftyCitizenCore
  usage); fix the final file list and any needed abstraction. Route: inline. Commit: 4da9cb9
  (plan doc with T1 evidence, L3).
- T2 (S3): Create `Packages/SwiftyCitizenNetworking` (Package.swift), move the files, make
  types public. Route: inline. Commit: shares one atomic commit with T3 (T2 alone breaks the
  build until T3 wires the package and adds imports).
- T3 (S3): Wire the package into `SwiftyCitizen.xcodeproj` per the SwiftyCitizenCore pattern;
  add `import SwiftyCitizenNetworking` where needed. Route: inline. Commit: with T2 (atomic).
- T4 (S4): Move/adapt tests; run build + full test suite. Route: inline. Commit: 11d27ad
  (test imports + public data inits; suite 344/344 green).
- T5 (S3, S4): Update `docs/architecture/dependencies.md` (file-level table) and any
  affected doc; delete `Core/OfficialAnswers` remnants. Route: inline. Commit: held by the
  docs+plan commit closing this feature (remnants: none — only ManualAnswerOverride and
  OfficialAnswerEditSheet remain in Core/OfficialAnswers, intentionally).

## Log

L1. User (verbatim): «Entiendo que tenemos un módulo de Networking en la app para descargar
    los datos dinámicos del test, estoy en lo correcto? Si es así, ¿qué te parece si Movemos
    esto del networking a un package aparte? Si no existe un plan ODD para esto, empecemos
    por ahi.»
L2. Audit (sequential odd-plan-audit): apto con cambios; fixes aplicados (commit T2+T3
    atómico, cierre previsto, S3/S4 marcados derivados, base branch fijada). User: «GO!»
L3. T1 done — dependency map: no SwiftData abstraction needed (resolver takes overrides as
    `[String: String]`; `ManualAnswerOverride` stays in app and only uses
    `OfficialAnswerResolver.overrideKey`). Move: Transport, Service, Data, Resolver (needs
    SwiftyCitizenCore: `USCISTestVersion`, `QuestionContent` — both already public).
    App files needing `import SwiftyCitizenNetworking`: ContentView.swift, SwiftyCitizenApp.swift,
    MockTestSessionView.swift, FlashcardSessionView.swift, ManualAnswerOverride.swift.
    Tests: adapt in place in SwiftyCitizenTests (add import; OfficialAnswerEditSheet.swift does
    NOT reference moved symbols; OfficialAnswersDataFileTests keeps its repo-root #filePath
    resolution). Wiring pattern confirmed in project.pbxproj: XCLocalSwiftPackageReference +
    XCSwiftPackageProductDependency + PBXBuildFile in PBXFrameworksBuildPhase.
L4. Base-branch incident: local `main` was stale (1 unpushed commit, origin/main 35 ahead
    incl. PR #36). Re-cut `feat/networking-package` from origin/main; OfficialAnswers files
    verified identical between bases, so T1 mapping stayed valid. Unpushed `891d722`
    (three-rights cardinality) left on `main`/`fix/three-rights-cardinality`, not dragged in.
L5. T2+T3 done — commit 8b0cb43 (atomic slice: move + package + wiring + imports; app build
    green). Lesson: public structs need explicit `public init` — Swift's memberwise init stays
    internal, breaking test-target construction (first suite run failed in
    OfficialAnswersServiceTests fixtures); fixed by adding public inits to
    NationalOfficeholders/JurisdictionAnswers/OfficialAnswersData.
L6. T4 done — test imports added to 4 Domain test files; public data inits added (L5 lesson);
    full suite green: 344 tests / 34 suites, exit 0 (commit 11d27ad).
    T5 done — dependencies.md (mermaid note + 4 table rows) and content-pipeline.md (path)
    updated; AGENTS.md needs no change (references data file, not source paths).
L7. Close: all tasks T1–T5 done. Verified: app build exit 0; test build exit 0; full suite
    344/344 passed. No behavior change (S4). Failed/pending: none. Next step (user decision):
    push/PR of feat/networking-package; local `main` is stale vs origin/main and carries the
    unpushed 891d722 — separate housekeeping decision.