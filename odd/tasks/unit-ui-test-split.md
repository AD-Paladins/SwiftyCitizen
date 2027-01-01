# Unit / UI test split

Plan only (documentation slice): separate the unit-test and UI-test lanes so each can run, fail, and be retried independently. Implementation lands later on its own branch `chore/split-unit-ui-tests`.

## Specs

- S1 (user, verbatim): «Se pueden dividir los Unit Tests y los UI Tests?» Answer: yes, and the repo already has the two targets separate. `SwiftyCitizenTests` is the hosted unit-test target (344 tests, Swift Testing); `SwiftyCitizenUITests` is the XCUITest target (two test classes, nine tests: `AccessibilityAuditTests` with 4 accessibility tests, plus `SwiftyCitizenUITests` holding the template `testExample` plus launch-performance, accessibility-audit and two screenshot tests). The shared scheme `SwiftyCitizenTest` runs both (`parallelizable = "YES"` on both TestableReferences), while CI (`swift.yml`) runs only `-only-testing:SwiftyCitizenTests`. The split is therefore mostly a CI/command-lane change, not a target surgery.
- S2 (user, verbatim, scope constraint — not traceable to a task): «Vamos solo a hacer la documentacion de los planes con ODD. Tenemos para hacer dos planes diferentes para diferentes branches» — this document is the plan for the first of the two branches; no implementation in this slice.
- S3 (decision): the UI lane needs the `FILL_USER_DATA` compile flag (DemoSeeder) to reach post-onboarding screens; the unit lane does not. The two lanes must not share a simulator or a job, because UI tests boot and drive the app while unit tests run hosted in-process.

## Tasks

- T1 (S1,S3): document the two lane commands in AGENTS.md: unit = `xcodebuild test … -only-testing:SwiftyCitizenTests`, UI = `xcodebuild test … -only-testing:SwiftyCitizenUITests` (plus the `FILL_USER_DATA` flag note). Route: inline, branch `chore/split-unit-ui-tests`.
- T2 (S1,S3): split the CI test job into two parallel jobs (unit, UI), each with its own booted simulator; UI job builds with `-enableCodeCoverage NO` and the seeder flag where required. Route: inline, same branch. Note: this touches CI (delivery/environment), so the implementation carries delivery-risk review.
- T3 (S1): keep `SwiftyCitizenTest` scheme running both targets for local Xcode use; CI stops using it for the split lanes. Route: inline, same branch.
- T4 (S1,S3): verification and closure — run each lane locally (`-only-testing:SwiftyCitizenTests` and `-only-testing:SwiftyCitizenUITests` with `FILL_USER_DATA`) and confirm both split CI jobs run green; close by reporting both job results and the two lane commands.

## Log

- L1 (user, verbatim): «Siguiente tarea: Vamos solo a hacer la documentacion de los planes con ODD. Tenemos para hacer dos planes diferentes para diferentes branches: Se pueden dividir los Unit Tests y los UI Tests? Se pueden dividir los UI Tests para que se ejecuten en "shards" o partes en paralelo?»
- L2 (parent, exploration): `SwiftyCitizenUITests` target exists and is wired in `SwiftyCitizenTest.xcscheme` (BlueprintIdentifier DD3E1E1230530ABB0088F895, `parallelizable = "YES"`); its only test is the Xcode template `testExample` with `continueAfterFailure = true`. CI `swift.yml` invokes `-only-testing:SwiftyCitizenTests` on a single simulator. Local `main` carries an unpushed commit `891d722` (2025-065 cardinality) not present on origin; untouched by this plan.
- L3 (user, after sequential ODD audit): «dejalo. Haz los cambios que necesitan los docs» — audit findings applied: S2 marked as scope constraint, T2 delivery-risk note, T4 verification/closure added.
- L4 (parent, audit pass 2 corrections, user-authorized «haz las correcciones, commit y push»): S1 updated — the UI lane is no longer "one template test": two classes / nine tests (`AccessibilityAuditTests` landed in `0ca022a`/`b1274d6`). L2's "891d722 not present on origin" is superseded: it is absent from `origin/main` but pushed on `origin/fix/three-rights-cardinality`. L2 kept verbatim as history.
