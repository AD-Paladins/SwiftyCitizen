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
- T2 (S1): owner picks a direction (or asks for variants). Route: human decision.
- T3 (S1, S3): implement the chosen direction in iOS and Android with parity, honoring
  `prefers-reduced-motion` and keeping every state perceivable without motion.
  Route: worker or inline by size at implementation time.
- T4 (S1): verify on simulator/emulator/physical device, including reduced motion.
  Route: inline.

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