# Voice UI animations (round 2)

Redesign of the voice/dictation feedback surface (listening state, transcript reveal,
transitions, artwork) explored as directions before implementing. Parity target: iOS and
Android ports share the design language; iOS is the canonical reference.

## Specs

S1 (verbatim owner request, 2026-12-29):
«gracias. Acabo de probar Android y se ve bien pero con respecto a animaciones, podriamos
invertir algo de tiempo en BUENAS animaciones para la parte del voice over, le falta
bastante, tal vez nuevas imagenes hechas por ti, transiciones o imagenes en movimiento.
Hay que explorar bastante ahi.»

S2 (verbatim owner spec of the shipped patch, context for this work):
«La idea actual es la siguiente: Si se activa el modo captura de voz, esta bien ocultar el
campo de texto, lo que falta es un label no editable que muestre lo que decimos y que el
boton de continuar se active porque ya tenemos una respuesta. Si cambiamos a modo texto, el
boton deberia cambiar sus condiciones de habilitarse o deshabilitarse (interaccion y
colores) con lo que este en el campo de texto.»

S3 (sequencing constraint, verbatim): «Dejalo para despues, necesito que te concentres
primero en los fixes y una vez terminemos, nos centramos 100% en la exploracion de
alternativas.»

## Tasks

- T1 (S1, S3): explore the voice feedback surface and write three clearly different
  directions under `design/voice-listening-feedback/` plus the design-system sync.
  Route: inline (design). Commit: design manifest lives in the index repo; ODD doc here.
- T2 (S1): owner picks a direction (or asks for variants). DONE: direction 04 approved
  (see L5). Route: human decision.
- T3 (S1, S3): implement direction 04 in iOS: waveform mic with ring pulse, caret live
  transcript, submit fill + check draw, cap notice slide; `prefers-reduced-motion`
  snapping and VoiceOver labels. Route: worker or inline by size at implementation time.
- T5 (S1): implement direction 04 in Android. Tracked in
  `SwiftyCitizen-android/odd/tasks/voice-ui-animations.md`.
- T6 (S1): Web voice-mode parity (session toggle, committed-transcript label, submit
  gating) plus direction 04 motion. Tracked in
  `SwiftCitizen-Web/odd/tasks/voice-ui-animations.md`.
- T4 (S1): cross-repo verification on simulator/emulator/browser, including reduced
  motion and parity screenshots. Route: inline.

## Log

L1 (2026-12-29, verbatim): «gracias. Acabo de probar Android y se ve bien pero con
respecto a animaciones, podriamos invertir algo de tiempo en BUENAS animaciones para la
parte del voice over, le falta bastante, tal vez nuevas imagenes hechas por ti,
transiciones o imagenes en movimiento. Hay que explorar bastante ahi.»

L2 (2026-12-29, verbatim patch spec, shipped as PR #33/#57/#34 before this doc):
«Vamos haciendo un parche de esto para luego hacer las cosas bien en un segundo round.
Justo lo que te decia de explorar nuevas alternativas. La idea actual es la siguiente: Si
se activa el modo captura de voz, esta bien ocultar el campo de texto, lo que falta es un
label no editable que muestre lo que decimos y que el boton de continuar se active porque
ya tenemos una respuesta. Si cambiamos a modo texto, el boton deberia cambiar sus
condiciones de habilitarse o deshabilitarse (interaccion y colores) con lo que este en el
campo de texto. Se entiende lo que digo?»

L3 (2026-12-29): round 2 exploration. Design system synced from SwiftyCitizen token
files (`Shared/Theme/AppTheme.swift`, `CivicText.swift`, `Space.swift`; the tool scanner's
`FolderSizeVisualizer` CSS reported as a source is out of scope). Directions written:
`design/voice-listening-feedback/01-live-waveform.html`,
`02-breathing-orb.html`, `03-choreographed-storyboard.html` + `design.json`. T1 done;
T2 awaits owner choice.

L4 (2026-12-29, verbatim owner decision): «Me encanta el Direction 01 y la forma del
Direction 03. Descartemos el 02 y demos prioridad a alternativas unificando las
animaciones del 01 dentro del 03. Que te parece?» Resolved: 02 removed from disk and
manifest; `04-waveform-storyboard.html` written as the unified direction (01's live
mechanics inside 03's illustrated keyframe format, synced via one state machine). T2
awaits owner validation of 04 before T3 implementation.

L5 (2026-12-29, verbatim owner approval and plan request): «Se ve super genial la
version unified! te amo! hahaha. Aprovado. Hay que hacer el plan para ios, android y web
(que se esta quedando atras).» Resolved: T2 done with direction 04; implementation split
per repo into T3 (iOS, this doc), T5 (Android) and T6 (Web), verified together in T4.

L6 (2026-12-30): T3 implemented on `feat/voice-ui-animations` (base fixed first: merge
`2482eec` origin/main + `0122bcf` patch #57). Commits `cc82718` (VoiceFeedbackState
precedence listening > cap-notice > committed > idle, 5 tests), `8311314` (waveform mic
with ring pulse and reduced-motion snapping), `ddc2d9d` (committed card, caret interim
line, cap notice slide in both modes, opt-in check draw). Focused tests 28/28, build
green; full suite gate running (job-62). Deviations recorded: interim updates use
AccessibilityNotification announcements (no live-region API in UIKit/SwiftUI); mock-test
and interview inherit the shared waveform mic but not the four-state surface (Practice
outside surfaces).

L8 (2026-12-30): Judgment Day over PR #58 closed. Discovery: JD-A rows A-001 (caret
laid out at the card's right margin instead of trailing the text), A-002 (announcement
flood per interim update under VoiceOver), A-003 (commit check leaking into the typed
flow) all WARNING, A-004 SUGGESTION (cap with zero speech draws the check on the dimmed
button and the notice claims a committed tail); JD-B row B-001 CRITICAL (cap notice
survives card advance, stale .capped affordance on fresh cards), B-002/B-003 WARNING
corroborating A-003/A-002. Fix round 1 of 2: `clearNotice()` wired at `persistAttempt`
(commit `56abb6f`, 2 focused tests reproducing the frozen scenario). Scoped re-judgment:
JD-B-001 verified. Final verification: full suite 436 tests / 46 suites TEST SUCCEEDED.
JUDGMENT: APPROVED. WARNING/SUGGESTION rows stay informational backlog, no fixes
scheduled.

L7 (2026-12-30): slice boundary recorded — the branch is 637 authored lines in 11
commits against origin/main, past the ~400-line guideline. The excess is mostly
already-reviewed content pulled in by the base merges (origin/main sync + patch #57);
the delivery shape is decided at publish time: open the PR only after the owner merges
#33/#57/#34, so the PR diff carries only the new direction-04 code; if it still
overshoots, split into chained PRs (state machine + mic first, surface wiring second).L9 (2026-12-31, cierre de cadena): PR #57 (submit gate + interim commit antes de stop() cancel-by-design, 68 líneas) revisado inline de dos lentes seriales sin filas severas (jueces JD externos no disponibles: saldo del gateway Radius en $0.00; disposición del owner: review inline documentada); fix cosmético propio `5549c5f`: el doc comment de `inputMode` había quedado anclado a `canSubmitAnswer` tras la inserción — restaurado sobre su declaración. Mergeado (merge commit vía gh). PR #58 (direction-04, JD APPROVED en L8 con suite 436 tests) sincronizado con main tras el merge de #57: el diff del PR carry solo los commits de direction-04 + docs (slice boundary de L7 vigente: 668 líneas autoradas; forma de entrega registrada en L7). Dos fixes de gates en el camino: `swift-format` clean de las líneas cambiadas (saltos de línea finales + 2 líneas largas en VoiceFeedbackStateTests) y salto de línea final en `docs/architecture/flow-oral-interview.md` (markdownlint MD047, archivo arrastrado por merges de base). CI final: Build 1m40s, Test 6m49s, Lint, Docs lint y Package independence en pass — las dos cancelaciones previas del Build a 15m02s sin steps fueron el pool xcode-27 sin runner disponible (infra), refutadas por el tercer intento en verde. MERGED (merge commit vía gh).
