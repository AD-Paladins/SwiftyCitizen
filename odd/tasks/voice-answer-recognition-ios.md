# Voice answer recognition — iOS (dictation)

iOS counterpart of the Web voice dictation feature (SwiftCitizen-Web odd/tasks/voice-answer-recognition-web.md). Same scope decisions D1-D7 apply; iOS-specific decisions below. Backlog: odd/backlog.md B2.

## Scope (parity with Web D1-D7)

Answer dictation only: study/flashcard draft answer + mock test text-mode answer. Oral Sim / Listening stay placeholders. Selection mode (tiles) excluded. Append-with-space insertion rule. Non-fatal errors. en-US default.

## iOS decisions (parent, 2026-12-26)

I1. Recognition engine: `SFSpeechRecognizer` (Speech framework) with on-device recognition when available (`supportsOnDeviceRecognition`), locale en-US; fall back to server-backed recognition when on-device is unsupported, per platform behavior.
I2. New `SpeechRecognitionManager` (Features/Study, sibling of SpeechManager.swift) — separate class, NOT folded into SpeechManager (TTS stays untouched; audio-session categories differ). Testable via a small `SpeechRecognizing` protocol so unit tests use a fake, never the real recognizer.
I3. Audio session: while dictating, switch AVAudioSession to `.playAndRecord` (mode `.default`, options `[.defaultToSpeaker, .allowBluetooth]`); restore `.playback/.spokenAudio/.duckOthers` (SpeechManager's category) when dictation ends. Non-fatal on failure.
I4. Permission: request microphone permission on first dictation tap (`AVAudioApplication.requestRecordPermission` on iOS 17+, else `AVAudioSession.requestRecordPermission`); denied → non-blocking note, no crash.
I5. Info.plist: project uses GENERATE_INFOPLIST_FILE=YES with INFOPLIST_KEY_* build settings (project.pbxproj:393+). Add `INFOPLIST_KEY_NSMicrophoneUsageDescription` (en copy: why the app needs the mic) to the app-target build settings. Editing project.pbxproj is authorized for THIS key only.
I6. UI: MicButton-style control next to both text-answer TextFields: MockTestSessionView.swift:104 (mock test text mode) and FlashcardSessionView.swift:780 (draft answer). Accessible label switches idle/active; hidden/disabled when `SFSpeechRecognizer.isAvailable` is false.
I7. Tests: Swift Testing unit tests for the manager with a fake recognizer (start/stop, interim vs final, append rule, error mapping, availability gating). UI tests stay out of CI (repo convention). Suite command per CI: xcodebuild test -scheme SwiftyCitizenTest -only-testing:SwiftyCitizenTests with -parallel-testing-enabled NO.

## Specs

S1: Mic button in both text-answer surfaces starts/stops dictation; final transcript appends to the field (space-separated when non-empty); field stays editable; interim text shows live.

S2: When recognition is unavailable (SFSpeechRecognizer.isAvailable false), no mic button; existing flows and TTS unaffected.

S3: en-US default; one session at a time; denied permission, no-speech, and engine errors surface a non-blocking note and never crash or block answering.

S4: Microphone usage description present (I5); docs state on-device vs server recognition behavior and that nothing is stored.

S5: Unit tests (RED first) with fake recognizer cover lifecycle, interim/final, append rule, error mapping, availability gating; full suite green; typecheck/build clean.

## Tasks

- T1 (S1,S2,S3,S4,I1-I6): SpeechRecognitionManager + SpeechRecognizing protocol + MicButton UI in both surfaces + Info.plist key. Route: worker (my4mzsng-7-e9d1). DONE. Commit: ac285bb.
- T2 (S5): unit tests (RED first) + full-suite verification. DONE — 17 tests (RED observed: cannot find types in scope), full suite 373/373 TEST SUCCEEDED, swift-format lint 0 warnings on touched lines, NSMicrophoneUsageDescription verified in the built Info.plist. Commit: ac285bb.
- T3 (S4): docs — docs/architecture/flow-voice-dictation.md (iOS section) written; odd/backlog.md B2 reconciles at merge time (backlog lives on the review-window branch). Commit: ac285bb. Review-fix correction: the earlier claim of "dependencies.md rows for the new files" was wrong — that table tracks core/networking files, not app feature files (SpeechManager.swift, the TTS sibling, is also absent); the flow doc is the architecture record for this feature.

## Log

L1 (user verbatim): "Una vez termines, continua con la parte de reconocimiento de voz web y luego en ios. El RDD solo puedes ejecutarlo tu mismo, no hay mas modelos disponibles."

L3 (2026-12-26): Worker completed T1+T2 with 6 reported deviations, all accepted: .allowBluetoothHFP (spec's .allowBluetooth deprecated since iOS 8); no legacy permission branch (deployment target iOS 27.0); interim as preview line under the field instead of inside the binding (would fight editable @State); one documented installTap deprecation warning (iOS 27, no importable replacement, verified by probe compile); NSURLErrorDomain used in tests (NSURLError enum not visible under MemberImportVisibility); T3 docs left to parent. Parent verified independently: full suite green (see job log).

L4 (2026-12-26): PR #41 review findings dispositioned: (1) SFSpeechDictationSession.stop() doc corrected — it cancels, it does not flush; flushing deliberately rejected because a late final transcript leaking into the next question is the exact defect the Web fix (a984773) removed. (2) T3's dependencies.md claim corrected (rows not applicable; table tracks core/networking files). (3) Follow-ups recorded, not fixed: stop() during a pending permission prompt is a no-op (dictation still starts when the grant returns — minor race, no data loss); interim Text lacks .accessibilityLiveRegion(.polite) for VoiceOver (spec requires visual-only live interim); isAvailable constructs an SFSpeechRecognizer per body evaluation (nit). Manual real-mic verification remains human-pending (simulator only).

L2 (2026-12-26): Exploration: SpeechManager.swift is TTS-only (AVSpeechSynthesizer, .playback/.spokenAudio/.duckOthers session); answer TextFields at MockTestSessionView.swift:104 and FlashcardSessionView.swift:780; Info.plist generated from INFOPLIST_KEY_* settings (no plist file, no mic key yet); tests Swift Testing in SwiftyCitizenTests; UI tests excluded from CI. Web decisions D1-D7 govern scope parity.
L5 (2026-12-26): es-419 translations added for the 8 en-only keys (7 voiceDictation* +
mocktestReviewWhy), state "translated". Manual real-mic verification remains human-pending:
no physical device is connected to the dev Mac (devicectl lists only the simulated iPhone 18
Pro). Protocol for the human run: (1) happy path — practice → mock session → "Dictate answer"
→ grant mic → interim line under the field with "Escuchando: " prefix → speak → final
transcript lands in the field; stop mid-dictation and confirm no transcript leaks into the
next question (stop() cancels, it does not flush). (2) Permission denied — mic off in
Settings → tap dictate → non-blocking voiceDictationPermissionDenied note, no crash.
(3) No speech — silence → voiceDictationNoSpeech, field unchanged. (4) Error paths —
airplane mode mid-dictation → voiceDictationErrorNetwork. (5) Device language es-419 → all
8 strings render in Spanish. (6) VoiceOver pass: interim line is visual-only by spec; note
observed behavior (known follow-up: no .accessibilityLiveRegion on interim).
