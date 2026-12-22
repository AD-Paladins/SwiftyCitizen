# Official answers visibility: sync status + manual-override management

Make the official-answers flows discoverable in the app: a Settings surface for download
status/manual refresh, and a management surface for manual overrides. Separate plan from
`networking-package` (closed). Splitting rule from the user: if a surface grows beyond "a
couple of small changes", split it into its own plan (S6).

## Specs

S1. User request (verbatim): «No veo como hacer que descarguemos las respuestas, donde se
    actualizan y como modificarlas manualmente.»
S2. Scope decision (verbatim): «Sync + gestion de overrides. Esto debe de ser otro plan si
    las cosas son mas que un par de cambios pequenios.» Selected option: lo anterior más una
    superficie para ver/editar los overrides manuales guardados (las 17 preguntas, texto
    actual, quitar override).
S3. Current state (verified evidence): `SettingsView` sections: Exam preferences, Study
    set, Appearance, Content info, Danger zone (`SettingsSectionTitle` + `SettingsCard`
    pattern). `OfficialAnswersService` exposes only `current` and `refresh()` — the app
    nowhere displays the snapshot date (`lastUpdated`/`verifiedAt` unused in app code);
    refresh is launch-only and silent. In-session editing exists
    (`OfficialAnswerEditSheet` via `canOverrideAnswer` in Flashcard/MockTest sessions).
    `ManualAnswerOverride` store has upsert/saveEdit/snapshots/map — no delete operation.
S4. Sync visibility: a Settings section showing (a) status — up to date / offline cache /
    unavailable — (b) the snapshot `lastUpdated` date when data exists, (c) an "Update
    now" button triggering `refresh()` with an in-progress state. Requires an additive
    fetch-state exposure on `OfficialAnswersService` (package change, e.g. a
    `FetchOutcome` enum set by `refresh()`). Fallback semantics unchanged (S3 of the
    networking-package plan still holds).
S5. Override management: a surface listing the 17 mapped questions (bank ×
    `OfficialAnswerResolver.fieldByStableID`) with their current effective-answer source
    (override / downloaded / placeholder), editing an existing override (reuse
    `OfficialAnswerEditSheet`), and deleting an override (new store operation + tests).
    Rules unchanged: overrides win only while the question shows a placeholder; real bank
    answers are never overridden. Entry point from the new Settings section.
S6. Constraints: no behavior change to existing flows (in-session edit, conflict dialog,
    refresh chain). Localization keys follow the AGENTS.md convention (feature prefix,
    English-only, `Localizable.xcstrings`). If a surface exceeds "a couple of small
    changes", split it into a separate plan before implementing (user's rule, S2).

## Tasks

- T1 (S4): Package — add fetch-outcome state to `OfficialAnswersService` (additive, public)
  + unit tests. Route: inline. Commit: —
- T2 (S4): Settings "Official answers" section: status row, last-updated date, "Update
  now" button with progress state; localization keys. Route: inline. Commit: —
- T3 (S5): `ManualAnswerOverride` — delete operation + unit tests. Route: inline. Commit: —
- T4 (S5): Override-management screen: list of 17 questions with effective source, edit
  (reuse sheet), delete; Settings entry point. Route: inline. Commit: —
- T5 (S4, S5): Docs (flow + dependencies) and plan close. Route: inline. Commit: —

## Log

L1. User (verbatim): «No veo como hacer que descarguemos las respuestas, donde se
    actualizan y como modificarlas manualmente.» Context: after testing the moved
    networking package on the simulator; the three flows existed but were undiscoverable
    (silent launch-time refresh; in-session-only editing).
L2. User scope decision (verbatim): «Sync + gestion de overrides. Esto debe de ser otro
    plan si las cosas son mas que un par de cambios pequenios.» Assessment: 5 small tasks,
    one plan; splitting rule recorded as S6.