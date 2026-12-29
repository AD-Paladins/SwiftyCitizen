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
  + unit tests. Route: inline. Commit: 091ed2c (branch feat/official-answers-visibility,
  stacked on feat/networking-package; 4 new tests).
- T2 (S4): Settings "Official answers" section: status row, last-updated date, "Update
  now" button with progress state; localization keys. Route: inline. Commit: 2801d8d
  (+ OfficialAnswersVisibilityUITests, passes on simulator).
- T3 (S5): `ManualAnswerOverride` — delete operation + unit tests. Route: inline. Commit:
  2c8e5a6 (3 new tests; suite 351/351).
- T4 (S5): Override-management screen: list of 17 questions with effective source, edit
  (reuse sheet), delete; Settings entry point. Route: inline. Commit: a1f3f46
  (pure `OverrideManagement.rows` helper test-first, 5 tests; `ManualOverridesView`;
  entry point in `OfficialAnswersSection`; 8 catalog keys state "translated";
  UI test `testManualOverridesScreenIsReachable` passes on simulator).
- T5 (S4, S5): Docs (content-pipeline + dependencies) and plan close. Route: inline.
  Commit: this commit (content-pipeline.md visibility bullet; dependencies.md rows for
  `ManualOverridesView.swift`, `OfficialAnswersSection.swift`, `OverrideManagement.swift`
  and the `SettingsView.swift` subview list).

## Log

L1. User (verbatim): «No veo como hacer que descarguemos las respuestas, donde se
    actualizan y como modificarlas manualmente.» Context: after testing the moved
    networking package on the simulator; the three flows existed but were undiscoverable
    (silent launch-time refresh; in-session-only editing).
L2. User scope decision (verbatim): «Sync + gestion de overrides. Esto debe de ser otro
    plan si las cosas son mas que un par de cambios pequenios.» Assessment: 5 small tasks,
    one plan; splitting rule recorded as S6.
L3. T1–T3 done (091ed2c, 2801d8d, T3 commit). Key discovery (T2): hand-added String
    Catalog entries with state "new" are EXCLUDED from the compiled catalog — the UI showed
    raw keys until states were flipped to "translated" (the catalog's existing convention
    for en values). Related to the deferred xcstrings-order item. Runtime evidence: the
    section fetched live (status .fresh, real snapshot date) on the simulator.
    Slice note: branch is stacked on feat/networking-package (PR #37); this feature's own
    slice starts at 091ed2c and will ship as a PR based on feat/networking-package.
L4. T4 done (a1f3f46): pure helper `OverrideManagement.rows` (Core/OfficialAnswers)
    test-first — RED (missing type) then GREEN 5/5 (mapped-placeholder filter, override >
    downloaded > placeholder precedence mirroring `OfficialAnswerResolver.apply`, sorted
    stableIDs); `ManualOverridesView` renders rows with source labels, edit via
    `OfficialAnswerEditSheet` (save rule mirrors the in-session pattern incl. downloaded-text
    pass so a matching edit removes the override), delete via `ManualAnswerOverrideStore.delete`;
    entry point `NavigationLink` in `OfficialAnswersSection` (now takes `configuration`);
    8 catalog keys inserted with state "translated" (T2 lesson applied). Verification:
    suite 356/356 green; UI test `testManualOverridesScreenIsReachable` passes on simulator
    (Settings → "Your manual answers" → screen title + a source label render).
L5. T5 done (this commit): content-pipeline.md gains the visibility bullet under *Dynamic
    official answers*; dependencies.md gains rows for `ManualOverridesView.swift`,
    `OfficialAnswersSection.swift`, `OverrideManagement.swift` and the `OfficialAnswersSection`
    entry in the `SettingsView.swift` subview list. Close-out: verified — 356/356 unit tests,
    2/2 visibility UI tests, build-for-testing green, app-level flows unchanged (resolver and
    grading untouched, S6). Failed/pending: none. Next step: push the branch and open the PR
    based on feat/networking-package (user decision under ordinary repository policy).L6. User QA findings (2026-12-29, verbatim): «No muestra la lista completa de
    preguntas editables, solo pude ver una de todas las que deberian estar» y
    «Al editar, siempre aparece el placeholder de texto, no deberia estar asi.»
    Diagnóstico: la lista filtraba por el banco configurado (un banco derivado
    65/20 mapea un solo stableID; la configuración 2025+toggle 65/20 del usuario
    mostró 1 fila) y el sheet de edición prellenaba el texto placeholder oficial
    del banco como si fuera respuesta del aprendiz. Decisión del usuario:
    «Las 17 mapeadas, sin filtrar por versión». Fix: ManualOverridesView lista los
    dos bancos publicados (17 filas), el delete usa la versión propia de la
    pregunta; OfficialAnswerEditSheet nunca prellena variantes placeholder y la
    pantalla de gestión pasa el override guardado como prefill explícito (el texto
    descargado une variantes y nunca se prellena, JD-A-005/B-003). Tests RED→GREEN
    (ManualOverridesListTests + OfficialAnswerEditSheetTests), suite completa verde,
    Home verificado en simulator. Commit companion (misma rama): 11 SF Symbols
    inexistentes reemplazados y AppIcon portado del branding F5 de Android
    (scripts/generate-app-icon.py).
- **L7** (Judgment Day de los fixes iOS, 2026-12-29): JD inline del parent (usuario: «tu mismo y de uno en uno») sobre bf7e2a8 + e37a756. JD-A (correctitud/regresión): 0 filas severas; la edición desde gestión no duplica filas porque ManualAnswerOverrideStore.upsert reemplaza la fila por (stableID, testVersionRawValue) y delete es no-op si la clave no existe; los stableIDs no colisionan entre los bancos 2008/2025 (65/20 excluido por reusar IDs de 2008) y delete keyeado por la versión propia de la pregunta queda pinneado por ManualOverridesListTests. JD-B (resiliencia/legibilidad/riesgo): 0 filas severas; SUGGESTION informativo: manageableBanks() recarga los dos bancos (228 preguntas) en cada evaluación del body de SwiftUI (cacheable en @State onAppear); el try? traga errores del loader (patrón preexistente en el archivo); newline final ausente en el test nuevo. Símbolos e ícono verificados: nombres SF Symbols válidos contra la lista de disponibilidad; PNGs universal/dark sin alpha y tinted con alpha; Home y SpringBoard capturados en simulator. Sin filas severas → 0 rondas de fix; verificación final sobre este árbol: suite completa verde.
- **L8** (native review iOS: proveedor no disponible, 2026-12-29): assess sobre el rango committed marcó nativeRisk high (process_boundary en scripts/generate-app-icon.py) → reviewDue true, review obligatoria sin preguntar. gentle_review_run creó la lineage review-6162169b31e6358f (tier high, 341 líneas cambiadas, correction budget 171) y el capture group se bloqueó en provider-unavailable: el reviewer Bonsai/Bonsai-27B en 192.168.50.122:8081 respondió ECONNREFUSED (proveedor ausente, confirmado previamente por el owner; misma causa documentada en el repo Android). Un STATUS fresh reofrece los mismos tres slots collect (review-risk / review-readability / review-reliability), pero relanzar la captura contra un proveedor caído sería un retry prohibido (automatic_retry: false) y la regla del harness reporta el verificador no disponible como no disponible, nunca lo reintenta. Outside view de este candidato entonces: JD inline del parent (L7, JUDGMENT: APPROVED) más el pase inline de risk/reliability/readability que ya cubre el JD. La lineage queda en state reviewing, sin acknowledgement ni burn de autoridad, y sin entregar nada: commit/push/PR siguen siendo decisión humana bajo la política ordinaria del repo.
- **L9** (review inline por lentes del candidato iOS, 2026-12-29): directive del owner: «rdd solo lo puedes ejecutar tu mismo, no hay Bonsai ni otro sllm» → el review RDD de este candidato lo ejecuta el orchestrator inline, un lente a la vez, sobre el árbol congelado de la lineage review-6162169b31e6358f (tier high). review-risk: APPROVED — scripts/generate-app-icon.py solo escribe assets del repo con PIL, sin red ni secretos; delete es no-op-safe en el store; el ícono verificado visualmente en SpringBoard. review-readability: APPROVED — el init nuevo de OfficialAnswerEditSheet es aditivo (default preservado para los demás callers); manageableBanks/editPrefill son aditivos y documentan la decisión cross-banco. review-reliability: APPROVED con 1 SUGGESTION informativo — el delete keyeado por la versión propia de la pregunta está implementado y el delete del store queda pinneado por ManualAnswerOverrideTests, pero el wiring de la vista no queda pinneado por un test unitario nuevo (regla observable: borrar un override 2008 con configuración 2025). Sin filas severas en los tres lentes; 0 rondas de corrección. La lineage nativa queda reviewing/sin burn porque su capture exige un proveedor inexistente; este pase inline es el outside view sanctionado por el owner.
- **L10** (slice fixes iOS merged, 2026-12-29): PR #53 merged por admin a pedido del usuario («admin merge y listo») con merge commit 8966ebe (2026-12-29T20:01:09Z) desde la rama fix/overrides-prefill-symbols-icons: 6 commits (bf7e2a8 lista 17 filas + prefill sin placeholder, e37a756 11 SF Symbols + ícono, d286923/6bdeca6/e3607d8 docs del JD y del disposition native, 999c996 resolución de conflicto), slice de 229 líneas escritas. El conflicto con main era el ícono F5 en add/add: main ya traía el port de PR #51 (e737b9c) con el mismo branding; la resolución conserva el set de main (AppIcon.png + dark + tinted) y quita el AppIcon-universal.png y scripts/generate-app-icon.py duplicados. Verificación previa al merge: RED→GREEN del prefill, ManualOverridesListTests, suite completa verde, capturas Home + SpringBoard. Review: JD inline del parent APPROVED (L7) + lentes inline risk/readability/reliability APPROVED (L9); RDD native registrado unavailable (L8). El run de CI 52601338837 seguía queued al momento del merge: el usuario decidió mergear sin esperar CI; su conclusión queda no observada. Slice cerrado; push/PR/merge autorizados por el usuario 2026-12-29.
