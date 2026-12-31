# iOS — interview parity fixes (owner review 2026-10-03)

Parity copy of `SwiftCitizen-Web/odd/tasks/web-interview-fixes.md` (owner findings
verbatim there, Log L1). iOS tasks below; the shared grading criterion (S2) lands
in the shared core and must change in all three repos together.

## Specs

- **S1** — Verify `InterviewSessionView` inline feedback shows the official
  answer(s)/variants, not only the verdict; fix if it only shows the verdict.
- **S2** — Shared grading criterion change (owner decides thresholds first):
  valid short answers must not grade incorrect; grader tests updated here and in
  the other two cores.
- **S3** — Verify the interview has a start/setup screen (mock test has
  `MockTestSetupView`); add one if the interview drops straight into question 1.
- **S4** — Voice mode: iOS has native speech (`MicButton`, `InputModeToggleButton`);
  verify both modes work and are styled per the current design language; no Web
  Speech fallback needed here.
- **S5** — Parity with web S1–S4; nothing from the owner review may be skipped.

## Tasks

- T1 (S1) — verify/fix inline official answer in `InterviewSessionView`.
- T2 (S2) — shared-core grading change + grader tests.
- T3 (S3) — verify/add interview setup screen.
- T4 (S4) — verify voice modes + styling.
- T5 (all) — tests + docs.

## Log

- L1 — Owner: «Abre odd pero tambien me gustaria que armes los odd de ios y android
  de ser necesario. No quiero que se nos pase absolutamente nada ya que debemos
  mantener buena paridad entre plataformas.» Findings verbatim in the web doc.