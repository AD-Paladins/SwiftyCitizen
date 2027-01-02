# AI Capability Layer — explicación IA on-device del test cívico (MVP cross-platform)

Epic: SwiftyCitizen #100. Una función de producto — «explicar por qué la respuesta es correcta» — con un contrato
IA compartido implementado on-device en las tres plataformas (iOS Foundation Models, Android Gemini Nano, Web
Chrome Prompt API). Sin servidor, sin API keys, sin membresías. Dirección de UI elegida por el owner: bottom sheet.

## Specs

Las specs citan los strings exactos del owner (Log L1–L8).

- **S1 — Un contrato compartido, mismas funciones en las tres plataformas.** «El wrapper serviria para que las
  tres plataformas usen las mismas funciones independientemente del proveedor de AI y plataforma.» Cada plataforma
  implementa el mismo contrato de entrada/salida/detección/degradación contra su API on-device nativa; las
  especificaciones de estado y copy compartido son idénticas entre plataformas (artboard 04-states-matrix).

- **S2 — On-device-only; BYOK fuera del MVP.** «la app no es solo para mi y no puedo darle mi server a todo
  el mundo, asi que aqui no existe qwen4.»
  Inferencia 100% en el dispositivo del usuario: Apple Foundation Models (iOS 26+), ML Kit `genai-prompt` 1.0.0
  (Gemini Nano vía AICore), Chrome Prompt API (Gemini Nano). Sin servidor propio ni API keys. «wappers que usen
  gemini/siri o la membresia de cada usuario» queda como slice futuro explícito (BYOK), fuera de este MVP.

- **S3 — MVP = UNA función: explicación IA de la pregunta, en bottom sheet.** Owner 2027-01-02: «02 - Bottom
  Sheet». Direction B adaptada por plataforma: 02-bottom-sheet (iOS, referencia), 05-android-sheet (Material 3),
  06-web-sheet (almanac 66rem). Una explicación + UN solo follow-up por explicación. Exámenes adaptativos, tutor
  socrático y demás funciones quedan fuera del MVP.

- **S4 — Vocabulario de estados compartido (5 estados).** Available / Preparing (descarga del modelo con
  progreso) / Action needed (iOS: deep link a Settings de Apple Intelligence) / Unavailable (ocultar o mostrar
  una vez, nunca error crudo) / Generation failed (reintento automático una vez, luego estado con «Try again»).
  Hallazgo crítico de los spikes: `isAvailable`/`checkStatus()` NO garantizan que la generación funcione → el
  fallo en runtime es estado degradado de primera clase en los tres adaptadores. El estado nunca se transmite
  solo por color (label + icono). Copy de tranquilización idéntico: «Generated on this device · works offline».

- **S5 — Conversación multi-turno: feature futura oculta.** Owner: «Los modelos son muy pequenios y no creo que
  puedan entablar conversaciones decentes, no creo que sea conveniente que sea un chat a menos que se use
  servicios de la nube» y «Tal vez podria quedar como una feature para futuro. Si se lo desarrolla pero se
  mantiene oculto, no hace ningun mal.» La dirección conversacional (artboard 03) NO se implementa en el MVP;
  si se desarrolla, queda bajo flag oculta y se libera solo con el slice cloud/BYOK.

- **S6 — Evidencia por plataforma (reglas de verificación).** iOS: Foundation Models verificado en macOS y
  simulador iOS 27.2; la primera generación tras boot puede fallar por assets lazy → los tests aceptan retry.
  Android: los AVDs `small28`/`small35` (imágenes google_apis) no tienen AICore y los docs prohíben bootloaders
  desbloqueados → la evidencia runtime requiere dispositivo físico con bootloader bloqueado; en AVD se exercise
  el camino `UNAVAILABLE` end-to-end. Web: los flags por defecto de Playwright apagan el servicio del modelo
  → el e2e necesita launch flags custom (capturar el `--disable-features=` exacto del proceso browser y
  passarlo por `ignoreDefaultArgs`) y DEBE testear el camino degradado; la descarga first-use (~5-6 min) tiene
  UX de progreso.

## Contrato compartido (núcleo técnico)

```
AIExplanationRequest  { question, officialAnswer, testEdition, context? }
AIExplanationResult   { explanation: String, followUp?: String, state: ExplanationState }
ExplanationState      = available | preparing(progress) | actionNeeded(reason) | unavailable(reason) | failed(retryable)

Adapter capability (idéntico en las 3 plataformas):
  detect()      → ExplanationState   // FoundationModels.isAvailable / checkStatus() / LanguageModel.availability()
  explain(req)  → AIExplanationResult // generation-time failure mapea a failed(retryable), nunca throw crudo
  UI contract   → 5 estados del artboard 04; retry automático ×1 en failed; progreso de descarga en preparing
```

## Tasks

- **T1** (S1–S6): feature doc + docs PR — route: docs PR en SwiftyCitizen — commit: _pendiente_
- **T2** (S1–S4): implementación iOS — adapter Foundation Models + capability detection + sheet — issue #103 — route: PR SwiftyCitizen — commit: _pendiente_
- **T3** (S1–S4): implementación Android — adapter `genai-prompt` + `checkStatus()` + sheet Material — issue android #49 — route: PR SwiftyCitizen-android — commit: _pendiente_
- **T4** (S1–S4): implementación Web — adapter Prompt API + detección + sheet almanac — issue web #47 — route: PR SwiftyCitizen-Web — commit: _pendiente_
- **T5** (S6): evidencia continua + updates de issues a lo largo de la implementación — route: issue comments — commit: n/a

## Log

- **L1** (2027-01-01, request original del owner): «Desde tu punto de vista, lo que se ha trabajado y las
  tendencias de hoy en dia, cual crees que sea un buen proyecto a desarrollar contigo? Sabiendo que estas al
  nivel de Sonnet 5 pero tenemos tokens ilimitados.» → propuesta #1 (tutor/explicación IA); owner eligió la
  variante on-device/BYOK: «El wrapper serviria para que las tres plataformas usen las mismas funciones
  independientemente del proveedor de AI y plataforma.» Descartó #2 (competir con pipelines de dev-tools) y
  aclaró #3 (herramienta local de documentos).
- **L2** (2027-01-01): «Vamos creando este MVP. Por supuesto, empezamos con el epic, todos los tasks por
  plataforma y sub tasks (as needed).» → epic #100 + sub-issues por plataforma creados.
- **L3** (2027-01-01, corrección del owner): «Aqui le falto al skill determinar que como es un MVP seguro
  necesitamos bocetos de como quedarian los disenios. Ya una vez usaste canvas para esto, asi que creo que
  podriamos agregarle eso al skill y a esta planificacion.» → skill odd-github-issues v1.7 (paso de bocetos).
- **L4** (2027-01-01, corrección del owner): «Si hay involucradas mas de una plataforma, en SPIKES y Designs
  deberian estar separados los subtasks de cada una como hicimos ahora.» → skill v1.8 (padre/hijo por
  plataforma); #101/#102 reestructurados con 3 hijos cada uno.
- **L5** (2027-01-02): «Empieza con todos los SPIKES uno por uno, haz sus reportes, tipico sus reviews fixes,
  rdd, pr, merge, etc., y lo mismo para designs donde seguro vamos a necesitar varias alternativas de disenio.»
  → spikes ejecutados y cerrados (#104/#50/#48, go/no-go en #101); bocetos entregados (#102).
- **L6** (2027-01-02, corrección del owner): «no veo que hayas actualizado los check… Es algo mas que se nos
  escapa en el skill. Si hay checks, tenemos que revisarlos.» → skill v1.9 (checklists living state); checks de
  #104/#50/#48 corregidos y verificados.
- **L7** (2027-01-02, decisión del owner): «02 - Bottom Sheet, Los modelos son muy pequenios y no creo que
  puedan entablar conversaciones decentes, no creo que sea conveniente que sea un chat a menos que se use
  servicios de la nube.» → Dirección B adoptada; adaptaciones 05/06 entregadas; owner confirmó que «Se ve
  bastante bien la tabla de estados…» (04-states-matrix).
- **L8** (2027-01-02, decisión del owner): «Tal vez podria quedar como una feature para futuro. Si se lo
  desarrolla pero se mantiene oculto, no hace ningun mal.» → dirección conversacional = feature futura oculta
  (S5), fuera del MVP.

## GitHub

- Epic: SwiftyCitizen #100 (Cross, type:feature, Feature nativo, Project V2 #3).
- Spike: #101 (padre, CLOSED Done) → hijos #104 (iOS, CLOSED), android #50 (CLOSED), web #48 (CLOSED).
- Diseño: #102 (padre, CLOSED Done) → hijos #105 (iOS, CLOSED), android #51 (CLOSED), web #49 (CLOSED).
- Implementación (pendiente): #103 (iOS), android #49, web #47.
- Design: `design/ai-explanation/` (6 artboards + manifest; system.md re-sincronizado 2027-01-02).
- Feature doc: este archivo (`odd/tasks/ai-capability-layer.md`).