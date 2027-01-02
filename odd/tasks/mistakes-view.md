# Mistakes view for the Progress hero (iOS)

Feature doc — reemplaza el placeholder `mistakesComingSoon` del héroe de Progress por la
ventana real de revisión de «más falladas». Issue: SwiftyCitizen#96 (sub-issue de #95,
epic SwiftyCitizen-Web#43).

## Specs

- **S1** (issue #96 goal, verbatim): «build the real mistakes window — the list of the user's
  incorrect answers (question, chosen response, correct answer), mirroring the Web mock-test
  review window pattern (Web #42 prior art: `buildMockTestReviewRows` + review list) and the
  iOS `TargetedReviewView` rendering reference.»
  - Realidad de diseño documentada: los intentos de estudio son auto-evaluados
    (`.again`/`.hard`/`.gotIt`) y NO registran respuesta escrita elegida; los errores del mock
    test (con respuesta elegida + respuesta correcta) YA son revisables vía `MockTestResultView`
    (existente, S1-S3+F2). La ventana nueva cubre la revisión persistente de las preguntas más
    falladas: pregunta, tópico, tasa de fallo; tap → revisión dirigida scopeada a esa pregunta.
- **S2** (issue #96 scope, verbatim): «Progress tab hero Mistakes button → real view (no
  placeholder); unit tests for the row model; e2e/UI coverage per repo conventions.»
- **S3** (derivado): el `navigationDestination(item: $mistakesRoute)` de `ProgressTabView` pasa
  de `mistakesComingSoon` a la vista real; se elimina el placeholder y se actualizan los
  comentarios de `HeroRoute`/`mistakesRoute`.

## Tasks

- **T1** (S1): modelo Core `MistakeRow` + builder puro `buildMistakeRows(attempts:questions:version:)`
  (filtrado de falladas/débiles, orden, tasa de fallo) + unit tests en `SwiftyCitizenTests`
  (RED→GREEN). — commit `bc45126` (RED: compile-fail «Cannot find buildMistakeRows» ×8; GREEN: 10/10, 56s)
- **T2** (S1,S2): `MistakesView` (Features/Progress) — lista de filas referenciando
  `MockTestReviewRowCard`/`TargetedReviewView`; tap → revisión dirigida scopeada vía
  `PendingNavigation`. — commit `d882fb3` (compile BUILD SUCCEEDED; `MistakeRow` Hashable para
  `navigationDestination(item:)`; tap usa la entrada directa `weakCards` de TargetedReviewView,
  que gana sobre el scope pendiente)
- **T3** (S2,S3): cablear `ProgressTabView` → `MistakesView`; eliminar `mistakesComingSoon`;
  claves de localización en `Localizable.xcstrings`. — commit `1286178` (+50/-18; xcstrings
  inserción quirúrgica +40/0; compile BUILD SUCCEEDED)
- **T4** (S2): cobertura UI/e2e según convenciones del repo (héroe → vista real; estado vacío).
  **Outcome**: UI test escrito y revertido — `launchAndEnsureHome()` (helper preexistente) falla
  en lanzamientos frescos («Home tab should be present after onboarding»; el onboarding helper
  no llega a Home). Rastreado como issue de infra **#97** (no se tocó el helper: scope creep +
  desenmascararía fallas ajenas). Cobertura real de T4: 10 unit tests del builder (T1, RED→GREEN)
  + compile verificado + eliminación estructural del placeholder (código fuera, key huérfana).
- **T5**: PR + dos rondas de review (inline, política zanjada) + merge + cerrar #96 + board + espejo. — PR

> **Límite de slice**: 422 líneas autoras en 3 commits (T1 `bc45126`, T2, T3) — pasado del
> guideline ~400. T4/T5 se suman encima; se entrega como UN solo PR (una feature coherente;
> dividir ahora sería artificial).

## Log

- **L1** (owner, 2027-01-02, verbatim): «arranca con iOS #96» — contexto: issue #96 de la
  auditoría de navegación (owner confirmó W1+I1; I1 = este placeholder). Prior art: Web
  mock-test review (`buildMockTestReviewRows`), iOS `MockTestReview` (S1-S3+F2 hechos),
  `ProgressAnalytics.weakSpots` (existe, limit 8), `PendingNavigation.weakStableIDs` +
  `TargetedReviewView` (existen).
- **L2** (evidencia, 2027-01-02): T1 GREEN — `xcodebuild test -only-testing
  SwiftyCitizenTests/MistakeReviewTests`: TEST SUCCEEDED, 10/10 tests (56s). RED observado
  antes (compile-fail). Commit `bc45126`. Nota: el proyecto usa grupos sincronizados por
  filesystem (archivos nuevos compilan sin editar pbxproj); Core es SwiftPM (globs).