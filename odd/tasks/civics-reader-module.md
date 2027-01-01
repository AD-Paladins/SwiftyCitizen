# Civics reader module — iOS

Feature doc for the traditional reader module on iOS (SwiftUI, canonical platform).
Shared cross-platform plan and the owner's verbatim request:
`SwiftCitizen-Web/odd/tasks/civics-reader-module-plan.md` (commit `1cdd3a1`).

## Specs

- **S1** — A browsing screen lists every question of the bank with its official
  answer in per-item show/hide (disclosure), grouped by topic.
- **S2** — A global show/hide-all control (toolbar button) toggles every visible
  answer.
- **S3** — Entry point from Study or Settings — NOT the tab bar (MainTabView's
  four tabs are occupied and the session-switch guard owns tab navigation; plan
  §iOS/Android).
- **S4** — Accessibility: disclosure semantics announced (VoiceOver), Dynamic
  Type respected, AA contrast; interface chrome translated (es-419), question/
  answer text stays English.
- **S5** — Read-only mode: no scheduler, no Leitner, no progress persistence in
  v1; show/hide state is session-only.

## Tasks

- T1 (S1–S5) — reader screen + entry point + tests. [done — commit `306f69b`,
  PR #77; `QuestionReaderView` + `QuestionReaderExpansion` + entry from
  Settings + 4 xcstrings keys (en/es-419) + `QuestionReaderExpansionTests`
  (3 tests, TEST SUCCEEDED) + `xcodebuild` BUILD SUCCEEDED]

## Log

- L1 — Owner: «Hay algo que ninguna de las plataformas tiene… un modulo que
  presente todas las preguntas con sus respuestas (show/hide) una por una y un
  boton de show/hide all…» (verbatim completo en el plan compartido) y, para este
  repo: «Ese mismo modulo debe hacerse en ios y android» (2026-10-03). Doc creado
  por decisión del owner antes de la implementación; este repo bloquea push
  directo a main (GH013), así que llega vía PR.
## GitHub

- Parent issue: AD-Paladins/SwiftyCitizen#64 (iOS - Reader module).
- Sub-issues (specs S1–S5): #67–#71.
- Cross-repo parents: web AD-Paladins/SwiftyCitizen-Web#24 (#32–#36);
  Android AD-Paladins/SwiftyCitizen-android#37 (#39–#43).
