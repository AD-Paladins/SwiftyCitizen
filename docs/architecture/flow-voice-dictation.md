# Flow: voice dictation (iOS)

Voice answer dictation for the civics-test answer fields. Counterpart of the Web feature
(SwiftCitizen-Web docs/architecture/flow-voice-dictation.md); scope decisions shared
(D1-D7) plus iOS decisions I1-I7 in odd/tasks/voice-answer-recognition-ios.md.

## Surfaces

- Mock test text-mode answer input (MockTestSessionView.swift, `textAnswerInput`): mic control
  beside the TextField. The selection/tile branch is untouched (D4 parity).
- Study/flashcard draft answer (FlashcardSessionView.swift): mic control beside the draft-answer
  field.
- TTS (SpeechManager.swift) is untouched and keeps working everywhere (S2).

## Behavior

- Mic toggles dictation: start creates an AVAudioEngine tap feeding an
  SFSpeechAudioBufferRecognitionRequest (SFSpeechRecognizer, en-US, on-device when
  `supportsOnDeviceRecognition`; I1). Session category `.playAndRecord` while dictating,
  restored to `.playback/.spokenAudio/.duckOthers` on end (I3).
- Interim transcript renders as a live preview line under the field (iOS deviation 3: the field
  is bound to editable @State, so mixing live preview into the binding would fight typing).
- Final transcript APPENDS to the field value, space-separated when non-empty (D3); the field
  stays editable.
- One session at a time: a generation token drops late callbacks from a stopped session.
- Errors (no-speech, permission denied, network, engine) map to SpeechRecognitionFailure and
  surface as a non-blocking note; answering is never blocked (S3).
- Dictation stops on reveal/submit/skip/advance and on view teardown (onDisappear).
- When SFSpeechRecognizer.isAvailable is false the mic is not rendered (S2).

## Permission and privacy

- Microphone permission is requested on first dictation tap via
  AVAudioApplication.requestRecordPermission (deployment target iOS 27.0 — no legacy branch;
  deviation 2). Denied → non-blocking note.
- NSMicrophoneUsageDescription is set via INFOPLIST_KEY_NSMicrophoneUsageDescription in
  project.pbxproj (generated Info.plist; I5).
- Nothing is stored: transcripts live only in the answer field. With on-device recognition
  unsupported, iOS may process audio through Apple's servers (platform behavior; documented
  here per S4 parity with the Web D6 caveat).

## Tests

- SpeechRecognitionManagerTests (SwiftyCitizenTests/Domain): 17 Swift Testing tests over a fake
  SpeechRecognizing + fake permission/availability/audio-session hooks (lifecycle, one-session,
  availability gating, permission-denied note, interim-vs-final, callbacks-after-stop ignored,
  failure mapping, append rule).
- Real-microphone behavior (permission prompt, on-device availability, endpointing) is not
  unit-testable; UI tests stay out of CI by repo convention.
- Suite command: xcodebuild test -scheme SwiftyCitizenTest -only-testing:SwiftyCitizenTests with
  -parallel-testing-enabled NO.

## Known notes

- AVAudioNode.installTap(onBus:bufferSize:format:block:) is deprecated in iOS 27 with no
  importable Swift replacement (deviation 4); one documented deprecation warning remains.
- odd/backlog.md B2 status reconciles at merge time (the backlog lives on the review-window
  branch, not on this one).
