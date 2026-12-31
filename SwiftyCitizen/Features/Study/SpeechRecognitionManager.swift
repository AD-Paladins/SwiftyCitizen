import AVFoundation
import Combine
import Foundation
import Speech

/// Voice answer dictation (odd/tasks/voice-answer-recognition-ios.md T1; I1-I5).
///
/// Parity with the Web dictation feature (SwiftCitizen-Web
/// apps/web/src/lib/speech-recognition.ts + MicButton.svelte): a mic control
/// starts/stops dictation, the final transcript APPENDS to the answer field
/// (space-separated when non-empty), the field stays editable, and interim text
/// is shown live. This class is deliberately separate from SpeechManager.swift —
/// that one is text-to-speech and owns the `.playback` audio-session category.
///
/// Rules:
/// - en-US by default, on-device recognition when the recognizer supports it (I1).
/// - One session at a time; a stopped session's late callbacks are ignored (S3).
/// - Denied permission, no-speech and engine errors surface a non-blocking note
///   and never crash or block answering (S3).
/// - Nothing is stored: transcripts flow straight into the answer field (S4).

// MARK: - Failure notes (S3)

/// A dictation session ended without a transcript. Every case renders as a
/// non-blocking note under the answer field; none of them block answering.
enum SpeechRecognitionFailure: Equatable {
    /// Nothing was heard — the learner can simply try again.
    case noSpeech
    /// Microphone access is denied (I4).
    case permissionDenied
    /// The recognizer could not be reached (the server-backed fallback, I1).
    case network
    /// Any other engine failure; the payload is the framework's own description
    /// and an empty payload falls back to the generic note.
    case engine(String)
    /// The per-answer recording cap elapsed (S2/D1); the interim transcript was
    /// committed so the partial answer survives (JD-A-001).
    case timeLimitReached

    /// Maps a recognition error onto a failure kind. The Speech framework
    /// reports "no speech heard" as an audio-read failure, network problems on
    /// NSURLErrorDomain; everything else keeps its description so the note stays
    /// actionable (S3).
    static func classify(_ error: Error) -> SpeechRecognitionFailure {
        let nsError = error as NSError
        if nsError.domain == SFSpeechErrorDomain,
            nsError.code == SFSpeechError.Code.audioReadFailed.rawValue
        {
            return .noSpeech
        }
        if nsError.domain == NSURLErrorDomain {
            return .network
        }
        return .engine(nsError.localizedDescription)
    }

    /// The non-blocking note shown under the answer field (S3).
    var message: String {
        switch self {
        case .noSpeech:
            String(localized: "voiceDictationNoSpeech")
        case .permissionDenied:
            String(localized: "voiceDictationPermissionDenied")
        case .network:
            String(localized: "voiceDictationErrorNetwork")
        case .timeLimitReached:
            String(localized: "voiceDictationTimeLimit")
        case .engine(let detail):
            detail.isEmpty ? String(localized: "voiceDictationErrorGeneric") : detail
        }
    }
}

/// Thrown when no recognizer exists for the configured locale (S2).
struct SpeechRecognitionUnavailableError: Error {}

// MARK: - Dictation boundary (I2)

/// The dictation session the manager drives. Unit tests supply a fake so the
/// real recognizer, microphone and audio session are never touched in tests.
@MainActor
protocol SpeechRecognizing: AnyObject {
    /// Live, uncommitted transcript of the current utterance (S1).
    var onInterim: ((String) -> Void)? { get set }
    /// One final transcript per utterance; the owning view appends it (S1).
    var onFinal: ((String) -> Void)? { get set }
    /// A non-fatal failure that ended the session (S3).
    var onFailure: ((SpeechRecognitionFailure) -> Void)? { get set }
    /// The engine ended the session on its own (endpointing, error, ...).
    var onEnd: (() -> Void)? { get set }
    var isRunning: Bool { get }
    func start() throws
    func stop()
}

// MARK: - Manager

/// Owns the dictation lifecycle for one answer field and publishes everything
/// the mic UI needs (I2, I6).
@MainActor
final class SpeechRecognitionManager: ObservableObject {
    /// Locale for recognition; en-US matches SpeechManager's TTS default (S3).
    static let localeIdentifier = "en-US"

    /// Live, uncommitted transcript of the current utterance (S1).
    @Published private(set) var interimTranscript = ""
    /// The last non-blocking failure, if any (S3).
    @Published private(set) var notice: SpeechRecognitionFailure?
    /// True while a dictation session is running.
    @Published private(set) var isDictating = false

    /// Set by the owning view: called once per final transcript so the field can
    /// append it. Dictation never locks the field (S1).
    var onFinalTranscript: ((String) -> Void)?

    /// S2: the mic control is not rendered at all when the platform cannot dictate.
    var isAvailable: Bool { isRecognitionAvailable() }

    private let makeSession: () throws -> SpeechRecognizing
    private let isRecognitionAvailable: () -> Bool
    private let requestMicrophonePermission: (@escaping @MainActor (Bool) -> Void) -> Void
    private let setAudioSessionForDictation: (Bool) -> Void
    private var session: SpeechRecognizing?
    /// Bumped whenever a session ends so its late callbacks are dropped (S3).
    private var generation = 0

    init(
        makeSession: @escaping () throws -> SpeechRecognizing,
        isRecognitionAvailable: @escaping () -> Bool,
        requestMicrophonePermission: @escaping (@escaping @MainActor (Bool) -> Void) -> Void,
        setAudioSessionForDictation: @escaping (Bool) -> Void
    ) {
        self.makeSession = makeSession
        self.isRecognitionAvailable = isRecognitionAvailable
        self.requestMicrophonePermission = requestMicrophonePermission
        self.setAudioSessionForDictation = setAudioSessionForDictation
    }

    /// Production wiring: SFSpeechRecognizer (I1), the microphone permission
    /// prompt (I4) and the dictation audio-session switch (I3).
    convenience init() {
        self.init(
            makeSession: { try SFSpeechDictationSession() },
            isRecognitionAvailable: {
                let recognizer = SFSpeechRecognizer(
                    locale: Locale(identifier: SpeechRecognitionManager.localeIdentifier))
                return recognizer?.isAvailable ?? false
            },
            requestMicrophonePermission: { completion in
                AVAudioApplication.requestRecordPermission { granted in
                    Task { @MainActor in completion(granted) }
                }
            },
            setAudioSessionForDictation: { dictating in
                SpeechRecognitionManager.configureAudioSession(forDictation: dictating)
            }
        )
    }

    /// S1/D3 insertion rule: the final transcript APPENDS to the current field
    /// value, space-separated when non-empty; a blank transcript changes nothing.
    static func appendTranscript(current: String, transcript: String) -> String {
        let added = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !added.isEmpty else { return current }
        let base = current.trimmingCharacters(in: .whitespaces)
        return base.isEmpty ? added : base + " " + added
    }

    /// Mic-button action: stop while dictating, otherwise start (S1).
    /// `expectedAnswerText` enables the per-answer recording cap (S2 / D1);
    /// without it the session runs until the learner stops it (previous behaviour).
    func toggle(expectedAnswerText: String? = nil) {
        if isDictating {
            stop()
        } else {
            start(expectedAnswerText: expectedAnswerText)
        }
    }

    /// Starts dictation. No-op when recognition is unavailable (S2) or a session
    /// is already running (S3, one at a time). The microphone permission is
    /// requested here — on the first tap that needs it (I4).
    func start(expectedAnswerText: String? = nil) {
        guard isRecognitionAvailable(), session == nil else { return }
        let requestGeneration = generation
        requestMicrophonePermission { [weak self] granted in
            guard let self, self.generation == requestGeneration,
                self.session == nil
            else { return }
            guard granted else {
                // Non-blocking note; the learner can keep typing (I4, S3).
                self.notice = .permissionDenied
                return
            }
            self.begin(expectedAnswerText: expectedAnswerText)
        }
    }

    /// Stops the running session (view teardown, answer submit, reveal — S3).
    func stop() {
        guard session != nil else { return }
        endSession()
    }

    private func begin(expectedAnswerText: String? = nil) {
        generation += 1
        let sessionGeneration = generation
        // I3: the mic-capable category must be active before audio capture starts.
        setAudioSessionForDictation(true)
        do {
            let newSession = try makeSession()
            newSession.onInterim = { [weak self] text in
                guard let self, self.generation == sessionGeneration else { return }
                self.interimTranscript = text
            }
            newSession.onFinal = { [weak self] text in
                guard let self, self.generation == sessionGeneration else { return }
                self.interimTranscript = ""
                self.onFinalTranscript?(text)
            }
            newSession.onFailure = { [weak self] failure in
                guard let self, self.generation == sessionGeneration else { return }
                self.notice = failure
                self.endSession()
            }
            newSession.onEnd = { [weak self] in
                guard let self, self.generation == sessionGeneration else { return }
                self.endSession()
            }
            try newSession.start()
            session = newSession
            isDictating = true
            // A note from an earlier failed session is stale once listening resumes (S3).
            notice = nil
            // S2 / D1: schedule the per-answer recording cap; endSession() bumps the
            // generation so a stale schedule can never stop a later session.
            if let expectedAnswerText {
                let cap = AnswerRecordingCap.seconds(forAnswerText: expectedAnswerText)
                let scheduledGeneration = generation
                DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(cap)) { [weak self] in
                    guard let self, self.generation == scheduledGeneration else { return }
                    // In-flow boundary: commit the partial answer and say so
                    // (JD-A-001); stop() stays CANCEL-by-design for teardown.
                    self.endForCap()
                }
            }
        } catch {
            // Non-fatal (S3): the note replaces the mic with plain typing.
            notice = SpeechRecognitionFailure.classify(error)
            endSession()
        }
    }

    /// Clears the last non-blocking note (S3). The owning view calls this when a
    /// card advances, so a note from the previous card cannot leak into the next
    /// card's feedback surface (JD-B-001): a stale `.timeLimitReached` would
    /// otherwise make `VoiceFeedback.state` read `.capped` next to a disabled
    /// submit button with no committed answer — a false "answer committed"
    /// affordance. Without an explicit clear the note survives until the next
    /// `begin()` (S3), which is only safe while the same card stays on screen.
    func clearNotice() {
        notice = nil
    }

    /// Ends the session at the recording cap (S2/D1). Unlike `stop()` — CANCEL by
    /// design for teardown paths — the cap is an in-flow boundary: it commits any
    /// interim transcript so the learner's partial answer survives, then shows a
    /// non-blocking note instead of failing silently (JD-A-001).
    func endForCap() {
        guard isDictating else { return }
        if !interimTranscript.isEmpty {
            onFinalTranscript?(interimTranscript)
        }
        notice = .timeLimitReached
        endSession()
    }

    private func endSession() {
        generation += 1
        session?.stop()
        session = nil
        isDictating = false
        interimTranscript = ""
        setAudioSessionForDictation(false)
    }

    /// I3: `.playAndRecord` while dictating, SpeechManager's `.playback`
    /// (`.spokenAudio` + `.duckOthers`) restored afterwards. Every failure is
    /// swallowed — audio-session trouble never blocks answering.
    private static func configureAudioSession(forDictation dictating: Bool) {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            if dictating {
                // I3 options; .allowBluetoothHFP is the iOS 27 rename of .allowBluetooth.
                try audioSession.setCategory(
                    .playAndRecord, mode: .default,
                    options: [.defaultToSpeaker, .allowBluetoothHFP])
            } else {
                try audioSession.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            }
            try audioSession.setActive(true)
        } catch {
            // Non-fatal by contract (I3, S3).
        }
    }
}

// MARK: - SFSpeechRecognizer session (I1)

/// Live-microphone dictation session backed by `SFSpeechRecognizer`: en-US by
/// default, on-device recognition whenever the recognizer supports it and the
/// platform's server-backed fallback otherwise.
@MainActor
final class SFSpeechDictationSession: SpeechRecognizing {
    var onInterim: ((String) -> Void)?
    var onFinal: ((String) -> Void)?
    var onFailure: ((SpeechRecognitionFailure) -> Void)?
    var onEnd: (() -> Void)?
    private(set) var isRunning = false

    private let recognizer: SFSpeechRecognizer
    private let request = SFSpeechAudioBufferRecognitionRequest()
    private let engine = AVAudioEngine()
    private var task: SFSpeechRecognitionTask?
    private var isTapped = false

    init() throws {
        guard
            let recognizer = SFSpeechRecognizer(
                locale: Locale(identifier: SpeechRecognitionManager.localeIdentifier)),
            recognizer.isAvailable
        else {
            throw SpeechRecognitionUnavailableError()
        }
        self.recognizer = recognizer
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        // I1: prefer on-device recognition; the platform falls back to the
        // server-backed path when the on-device model cannot serve the request.
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
    }

    func start() throws {
        guard !isRunning else { return }
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        let request = self.request
        // iOS 27 deprecated this tap API but ships no Swift-visible replacement
        // (the throwing variant is NS_REFINED_FOR_SWIFT and not importable), so the
        // supported-in-practice spelling stays. The block is non-Sendable, so it
        // only touches the captured request.
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        isTapped = true
        do {
            try engine.start()
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self, self.isRunning else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString.trimmingCharacters(
                            in: .whitespacesAndNewlines)
                        if result.isFinal {
                            if !text.isEmpty { self.onFinal?(text) }
                            self.finish()
                        } else if !text.isEmpty {
                            self.onInterim?(text)
                        }
                    }
                    if let error {
                        self.onFailure?(SpeechRecognitionFailure.classify(error))
                        self.finish()
                    }
                }
            }
            isRunning = true
        } catch {
            teardown()
            throw error
        }
    }

    /// Stops capture immediately: the engine's in-flight final result is
    /// discarded because `isRunning` is already false when it arrives, so an
    /// explicit Stop behaves as CANCEL, not flush. This is deliberate — a late
    /// final transcript must never append into the NEXT question's field (the
    /// same invariant as the web dictation fix, AD-Paladins/SwiftyCitizen-Web#10).
    /// All call sites (submit/advance/skip/onDisappear) are teardown paths.
    func stop() {
        guard isRunning else { return }
        task?.finish()
        teardown()
    }

    private func finish() {
        guard isRunning else { return }
        teardown()
        onEnd?()
    }

    private func teardown() {
        isRunning = false
        if isTapped {
            engine.inputNode.removeTap(onBus: 0)
            isTapped = false
        }
        engine.stop()
        request.endAudio()
        task = nil
    }
}
