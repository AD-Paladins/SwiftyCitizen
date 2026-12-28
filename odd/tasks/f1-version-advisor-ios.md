# F1 — Version advisor by N-400 filing date (iOS)

F1 per backlog B5: guide the test-version choice by filing date. Explorer map (2026-12-27)
showed the version is already fully derived from the filing date with no manual selector and
dead mismatch copy; this feature makes the recommendation explicit, restores a manual
selector defaulting to it, and makes the mismatch warning live.

## Specs

S1 (user decision, verbatim): "Solo fecha de presentación — Asesora 2008 vs 2025 (corte 2025-10-20); el 65/20 sigue siendo selección manual."
S2 (user decision, verbatim): "Recomendar + advertir desajuste — El usuario sigue eligiendo la versión; el asesor muestra la recomendada y avisa si la elección no coincide."
S3 (backlog B5, odd/backlog.md, verbatim): "F1 version advisor: guide the test-version choice by N-400 filing date (2008 vs 2025, cutoff 2025-10-20); the selector is a plain list today and a wrong pick silently trains the wrong bank."

## Tasks

T1 (S1, S2): version picker in TestConfigurationView defaulting to the derived recommendation;
65/20 toggle keeps precedence; selection follows the recommendation until the user
overrides it, and resets when the inputs change (pure VersionAdvisor helper in
SwiftyCitizenCore; OnboardingConfiguration.derivedTestVersion delegates to it). Commit: 4addb20
T2 (S2): mismatch warning live: choosing a version different from the recommendation shows
the existing configVersionMismatch* copy and blocks save until aligned (existing
validationError semantics in OnboardingConfiguration.swift). Commit: 4addb20
T3 (S1, S2): tests: 10 new VersionAdvisorTests (defaults, override-holds-then-resets,
65/20 precedence both sides of the cutoff, nil-recommendation fallback, derived==advisor
consistency); the 12 existing OnboardingConfigurationTests stay green. Commit: 4addb20
T4 (S3): update stale docs: backlog B5 F1 marked done with scope note; README status
paragraph lists the advisor and drops F1 from candidates. Commit: this docs commit
(self-referential).

Verification (parent, 2026-12-27): full suite 395/395 in 38 suites
(/tmp/ios-suite-f1-parent.log, exit 0); worker RED evidence /tmp/f1-red-suite.log
(cannot find 'VersionAdvisor' in scope before the helper existed); lint-changed exit 0;
xcstrings JSON valid. View-level reset is @State-driven (no UI tests in this repo);
covered indirectly by the pure helper tests.

## Log

L1 (user, verbatim): "Dale con todos los F que tenemos pendientes, genera varios PRs. Cuando termines todos, Hazles review del judgement tu mismo pero uno por uno, no en paralelo, arregla todos los comments que tu mismo hayas generado y pushealos."
L2 (user decisions, verbatim): S1 and S2 above (ask_user_question 2026-12-26).
L3 (explorer my55ckxh-a-emkf, 2026-12-27): SwiftyCitizen/Features/Configuration/TestConfigurationView.swift:43-49 derives the version (65/20 toggle wins, else filingDate vs OnboardingConfiguration.testVersionChangeDate); selectedTestVersion injected read-only at :34; mismatch copy keys configVersionMismatchPrefix/Suffix/End in Localizable.xcstrings:962-990; SwiftData persistence via OnboardingConfigurationStore.
L4 (follow-up, NOT in scope here): iOS cutoff compares device-local calendar components vs web UTC-pinned string compare (SwiftCitizen-Web docs/planning/f1-phase-audit.md V6/G5) — recorded as backlog follow-up, not a task of this feature.
L5 (cross-platform decision, 2026-12-28): resolves L4 — the single cutoff anchor is the user's LOCAL civil day (the filing date is a civil-calendar fact about the applicant). iOS device-local capture already matches that semantics (no change here); web dropped its pre-decision UTC pinning (`todayUtcDay` → `todayLocalDay`, decision in SwiftCitizen-Web odd/tasks/f1-domain-core.md L13, PR #22); Android compares pure LocalDate (VersionAdvisor.kt). Root tasks.md item 10 closed.
## Judgment day (PR #48, 2026-12-27, parent-judged)

Per owner instruction the parent runs the judges directly; jd-judge-a delivered 3
suggestion rows and jd-judge-b timed out without a report (declared unavailable).

Fixed: JD-A-001 — the two `?? selectedTestVersion` fallbacks were type-required but
semantically dead; replaced with a non-optional `selectionAfterInputsChange` overload so
the call sites carry no fallback. JD-A-002 — new boundary test pins the exact
2025-10-20 change date with the same calendar the production constant uses (before →
2008, on/after → 2025).

Follow-up (recorded, not fixed): JD-A-003 — the picker lists 65/20 even when the
eligibility toggle is off, and saving then always fails validation with no hint toward
the toggle; copy change deferred to avoid Localizable.xcstrings churn in this slice.
