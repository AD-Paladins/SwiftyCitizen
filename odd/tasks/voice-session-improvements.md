# Voice & session improvements (iOS)

Voice-mode answer input hygiene, a per-answer recording time cap, explicit dictation start/stop feedback,
and a two-mode session flow (continue-button vs "yolo" auto-advance). Android parity lives in the
`SwiftyCitizen-android` repo doc `odd/tasks/android-voice-parity-repair.md`.

## Specs

- **S1**: «Si estamos en el modo voz, no deberia haber opcion de escribir la respuesta.»
- **S2**: «Cada respuesta no deberia tomar mas de 5 segundos, Si no existe algo nativo, podriamos hacer un pequenio algoritmo que se encargue de setear un tiempo entre 3 y 15 segundos dependiendo de la cantidad de texto que tenga la respuesta.»
- **S3**: «Luego de la pregunta, deberiamos tener algo que haga mas evidente que la grabacion ha iniciado y lo mismo cuando haya terminado.»
- **S4**: «Deben haber dos modos: Uno que maneje el mismo boton de continuar (que siga lo que ya tenemos) y otro modo donde se hacen las preguntas, se responden y no hay segunda oportunidad, directo a la siguiente (yolo).»

Owner decisions (2026-12-29, via structured question):

- **D1** (S2): timeout = `clamp(3, 15, f(largo del texto esperado))`; typical answers close at ~3–5 s, long ones up to 15 s. The «no más de 5 segundos» goal holds for typical answers; no hard 5 s cap.
- **D2** (S4): the yolo mode applies to **both** practice surfaces (flashcards and mock test); no second chance, straight to the next question.
- **D3** (S4): owner 2026-12-29, verbatim: «Ojo, anota que el modo YOLO es opcional, no algo por default» → yolo is opt-in (the user selects it); the default mode remains the continue-button flow.
- **D4** (S1): owner 2026-12-29, via structured question: «Modo voz» becomes an **explicit per-session voice/text input toggle**; while in voice mode the typed-answer field is hidden until the learner switches back. Default mode stays text (current behavior preserved).

## Tasks

- **T1** (S1): hide the typed-answer input while voice mode is active, on every session surface that offers both. Route: inline. Commit: TBD.
- **T2** (S2): per-answer recording cap algorithm (D1) wired into the dictation lifecycle, with unit tests pinning the clamp and the typical-case bound. Route: inline. Commit: `8be63c1` (feat/voice-session-improvements).
- **T3** (S3): explicit dictation start/stop feedback (visual + accessibility), verified on simulator. Route: inline. Commit: TBD.
- **T4** (S4): two-mode session toggle (continue-button mode preserved as-is and kept as the default; yolo mode is opt-in per D3, skips second chances and advances directly) on flashcards and mock test, with flow tests. Route: inline. Commit: TBD.
- **T5**: docs (architecture flow docs + manual) and ODD close with Log evidence. Route: inline. Commit: TBD.

## Log

- **L1** (2026-12-29, user request verbatim): «iOS: Funciona, pero hay varios puntos de mejora: - Si estamos en el modo voz, no deberia haber opcion de escribir la respuesta. - Cada respuesta no deberia tomar mas de 5 segundos, Si no existe algo nativo, podriamos hacer un pequenio algoritmo que se encargue de setear un tiempo entre 3 y 15 segundos dependiendo de la cantidad de texto que tenga la respuesta. - Luego de la pregunta, deberiamos tener algo que haga mas evidente que la grabacion ha iniciado y lo mismo cuando haya terminado. - Deben haber dos modos: Uno que maneje el mismo boton de continuar (que siga lo que ya tenemos) y otro modo donde se hacen las preguntas, se responden y no hay segunda oportunidad, directo a la siguiente (yolo).» Plus owner decisions D1 (3–15 s por texto, típico ≤5 s) y D2 (yolo en flashcards + mock test), y «Esto sera mejor trabajarlo con uno o mas ODD.»
- **L2** (2026-12-29, owner correction verbatim): «Ojo, anota que el modo YOLO es opcional, no algo por default» → registrado como D3: el modo yolo es opt-in; el default sigue siendo el flujo con botón de continuar. T4 sigue abierto con esta restricción incorporada.
- **L4** (2026-12-29, owner decision verbatim via structured question): toggle voz/texto explícito por sesión; en modo voz el campo de texto se oculta hasta volver a texto; default = texto (comportamiento actual conservado) → registrado como D4. T1 queda abierto con esta definición.
- **L3** (2026-12-29, evidencia del explorer my959acg-4-52qr, read-only): mapa de hooks con path:line. T1: el TextField convive con el mic en FlashcardSessionView.swift:798 (answerInput :788-812), MockTestSessionView.swift:261 (textAnswerInput :253-267) e InterviewSessionView.swift:161; el grep de un flag/setting de «modo voz» da 0 coincidencias → el modo voz NO existe como estado explícito; la decisión D4 (owner) define si se crea un toggle voz/texto, se oculta mientras graba, o se vuelve voice-only. T2: hook en el protocolo SpeechRecognizing (SpeechRecognitionManager.swift:77-90) y begin()/endSession() (:170-243); stop() de SFSpeechDictationSession (:344) es CANCEL-by-design, el cap agenda un stop propio. T3: hoy solo hay swap de icono (MicButton.swift:22-31) y transcript interim; no existe cue de start/stop dedicado. T4: la única segunda oportunidad del mock test es skipButton/review (MockTestSessionView.swift:101-102 def :505-528, skipQuestion :466-480); flashcards no tienen retry (reveal + self-assessment :733-741); interview avanza directo (:287-299).
- **L5** (2026-12-29, evidencia T2 test-first): RED job-15 (exit 65, `cannot find 'AnswerRecordingCap' in scope`); implementación: `SwiftyCitizen/Core/Voice/AnswerRecordingCap.swift` (clamp 3–15, `3 + ceil(len/15)`), scheduling en `SpeechRecognitionManager.begin()` con guard de generación (endSession() lo invalida), wiring de texto esperado (variante aceptada más larga; mock test con fallback a `resolvedBank`) en FlashcardSessionView, MockTestSessionView e InterviewSessionView. Dos defectos del propio test corregidos antes del GREEN: tests async `@MainActor` (aislamiento de actor) y timing (30 chars → cap 5 s; el wait de 3.6 s exige texto corto → `""` = cap 3 s). GREEN job-20: 5/5 `AnswerRecordingCapTests` SUCCEEDED; suite completa job-22: 416 tests / 42 suites SUCCEEDED exit 0. Commit `8be63c1` (153 líneas autoradas).