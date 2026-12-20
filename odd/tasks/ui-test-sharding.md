# UI test sharding (parallel shards)

Plan only (documentation slice): run UI tests in parallel shards. Implementation lands later on its own branch `chore/shard-ui-tests`, after the split lane exists (`chore/split-unit-ui-tests`).

## Specs

- S1 (user, verbatim): «Se pueden dividir los UI Tests para que se ejecuten en "shards" o partes en paralelo?» Answer: yes, with two complementary mechanisms.
  - Native Xcode: `-parallel-testing-enabled YES` plus `-parallel-testing-worker-count N` (exact N runners on one host) or `-maximum-parallel-testing-workers N` (cap). The man page states that with parallel testing enabled and multiple destination specifiers, Xcode distributes test classes among the destinations instead of running the whole suite on each. The scheme already marks both test targets `parallelizable = "YES"`.
  - CI matrix sharding: N parallel jobs, each given a disjoint `-only-testing:` subset (per test class or method) and its own simulator. Deterministic groups, isolates flaky tests, scales across GitHub-hosted runners instead of one overloaded machine.
- S2 (user, verbatim, scope constraint — not traceable to a task): «Vamos solo a hacer la documentacion de los planes con ODD. Tenemos para hacer dos planes diferentes para diferentes branches» — this document is the plan for the second of the two branches; no implementation in this slice.
- S3 (decision): sharding is only worth it once the UI lane holds more than the single template test. The plan therefore sequences after real UI tests exist; shard groups are defined by test class, and each shard must be independent (fresh simulator state, no shared UserDefaults/SwiftData writes across shards).
- S4 (gate, from audit): T1–T3 stay paused until the UI lane holds at least two real test classes beyond the Xcode template `testExample`. The `chore/shard-ui-tests` branch is planned only once that gate holds; scheduling it right after the split lane would contradict S3.

## Tasks

- T1 (S1): record the native-parallel invocation in AGENTS.md for local runs (`-parallel-testing-enabled YES -parallel-testing-worker-count N`), with the caveat that workers on one host share CPU/RAM and each needs its own simulator. Route: inline, branch `chore/shard-ui-tests`.
- T2 (S1,S3): CI matrix job over UI-test classes: a shard list in the workflow (or a small script) maps classes to `-only-testing:` arguments; jobs run in parallel, each on its own simulator. Route: inline, same branch.
- T3 (S3): pin shard independence: UI tests must not mutate state shared across simulators; document the DemoSeeder `FILL_USER_DATA` usage per shard. Route: inline, same branch.
- T4 (S3,S4): verification and closure — once the S4 gate holds, run each shard in isolation and repeatedly to confirm green and flake-free, then close by reporting per-shard results and the shard-to-class mapping.

## Log

- L1 (user, verbatim): «Siguiente tarea: Vamos solo a hacer la documentacion de los planes con ODD. Tenemos para hacer dos planes diferentes para diferentes branches: Se pueden dividir los Unit Tests y los UI Tests? Se pueden dividir los UI Tests para que se ejecuten en "shards" o partes en paralelo?»
- L2 (parent, exploration): `xcodebuild` man page confirms `-parallel-testing-enabled`, `-parallel-testing-worker-count`, `-maximum-parallel-testing-workers`, and class-distribution across multiple destinations. Current UI target holds only the template `testExample`, so sharding pays off once real UI tests land.
- L3 (user, after sequential ODD audit): «dejalo. Haz los cambios que necesitan los docs» — audit findings applied: S2 marked as scope constraint, new S4 gate (≥2 real UI test classes before T1–T3), T4 verification/closure added.
