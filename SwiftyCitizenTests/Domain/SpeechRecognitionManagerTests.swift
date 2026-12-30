//
//  SpeechRecognitionManagerTests.swift
//  SwiftyCitizenTests
//
//  Voice answer dictation (odd/tasks/voice-answer-recognition-ios.md T2; S1, S2, S3, S5).
//
//  Every test drives SpeechRecognitionManager through a fake SpeechRecognizing
//  session and fake permission/availability/audio-session hooks (I2, I7): the
//  real SFSpeechRecognizer, microphone and AVAudioSession are never touched here.
//

import Foundation
import Speech
import Testing
@testable import SwiftyCitizen

@MainActor
struct SpeechRecognitionManagerTests {

    // MARK: - Fakes

    /// In-memory dictation session standing in for SFSpeechRecognizer (I2).
    @MainActor
    final class FakeSession: SpeechRecognizing {
        var onInterim: ((String) -> Void)?
        var onFinal: ((String) -> Void)?
        var onFailure: ((SpeechRecognitionFailure) -> Void)?
        var onEnd: (() -> Void)?
        private(set) var isRunning = false
        private(set) var startCount = 0
        private(set) var stopCount = 0
        var startError: Error?

        func start() throws {
            if let startError { throw startError }
            startCount += 1
            isRunning = true
        }

        func stop() {
            stopCount += 1
            isRunning = false
        }

        func emitInterim(_ text: String) { onInterim?(text) }
        func emitFinal(_ text: String) { onFinal?(text) }
        func emitFailure(_ failure: SpeechRecognitionFailure) { onFailure?(failure) }
        func emitEnd() { onEnd?() }
    }

    /// Wires the manager to fakes and records every observable effect.
    @MainActor
    final class Harness {
        final class Flags {
            var available = true
            var permissionGranted = true
            var sessionError: Error?
            var audioSessionTransitions: [Bool] = []
        }

        let session = FakeSession()
        let flags = Flags()
        let manager: SpeechRecognitionManager
        var deliveredTranscripts: [String] = []

        init() {
            // Capture the fakes directly: `self` is not fully initialized until the
            // manager exists, so the hooks must not capture it.
            let session = self.session
            let flags = self.flags
            manager = SpeechRecognitionManager(
                makeSession: {
                    if let error = flags.sessionError { throw error }
                    return session
                },
                isRecognitionAvailable: { flags.available },
                requestMicrophonePermission: { completion in
                    completion(flags.permissionGranted)
                },
                setAudioSessionForDictation: { dictating in
                    flags.audioSessionTransitions.append(dictating)
                }
            )
            manager.onFinalTranscript = { [weak self] transcript in
                self?.deliveredTranscripts.append(transcript)
            }
        }
    }

    // MARK: - Lifecycle (S1, S3)

    @Test
    func startRequestsPermissionThenBeginsDictation() {
        let harness = Harness()
        harness.manager.start()

        #expect(harness.session.startCount == 1)
        #expect(harness.manager.isDictating)
        #expect(harness.flags.audioSessionTransitions == [true])
        #expect(harness.manager.notice == nil)
    }

    @Test
    func toggleStopsDictationWhenAlreadyRunning() {
        let harness = Harness()
        harness.manager.toggle()
        harness.manager.toggle()

        #expect(harness.manager.isDictating == false)
        #expect(harness.session.startCount == 1)
        #expect(harness.session.stopCount == 1)
    }

    @Test
    func recordingCapCommitsInterimAndShowsTimeLimitNote() async throws {
        let harness = Harness()
        harness.manager.start(expectedAnswerText: "")
        harness.session.emitInterim("partial answer")
        // Cap for an empty expected answer is the 3 s floor.
        try await Task.sleep(nanoseconds: 3_600_000_000)
        #expect(harness.deliveredTranscripts == ["partial answer"])
        #expect(harness.manager.notice == .timeLimitReached)
        #expect(harness.manager.isDictating == false)
    }

    @Test
    func stopEndsSessionAndRestoresAudioSession() {
        let harness = Harness()
        harness.manager.start()
        harness.manager.stop()

        #expect(harness.session.stopCount == 1)
        #expect(harness.manager.isDictating == false)
        #expect(harness.manager.interimTranscript == "")
        #expect(harness.flags.audioSessionTransitions == [true, false])
    }

    @Test
    func stopWithoutDictationIsNoOp() {
        let harness = Harness()
        harness.manager.stop()

        #expect(harness.session.stopCount == 0)
        #expect(harness.flags.audioSessionTransitions.isEmpty)
    }

    @Test
    func secondStartDoesNotOpenAnotherSession() {
        // S3: one dictation session at a time.
        let harness = Harness()
        harness.manager.start()
        harness.manager.start()

        #expect(harness.session.startCount == 1)
        #expect(harness.flags.audioSessionTransitions == [true])
    }

    // MARK: - Availability gating (S2)

    @Test
    func startIsNoOpWhenRecognitionIsUnavailable() {
        let harness = Harness()
        harness.flags.available = false

        harness.manager.start()

        #expect(harness.manager.isAvailable == false)
        #expect(harness.session.startCount == 0)
        #expect(harness.manager.isDictating == false)
        #expect(harness.flags.audioSessionTransitions.isEmpty)
    }

    // MARK: - Permission (I4, S3)

    @Test
    func deniedPermissionSurfacesNonBlockingNoteAndNeverStarts() {
        let harness = Harness()
        harness.flags.permissionGranted = false

        harness.manager.start()

        #expect(harness.manager.notice == .permissionDenied)
        #expect(harness.session.startCount == 0)
        #expect(harness.manager.isDictating == false)
        #expect(harness.flags.audioSessionTransitions.isEmpty)
    }

    // MARK: - Interim vs final (S1)

    @Test
    func interimTranscriptIsPublishedLiveAndClearedWhenFinalArrives() {
        let harness = Harness()
        harness.manager.start()

        harness.session.emitInterim("naturalization")
        #expect(harness.manager.interimTranscript == "naturalization")
        #expect(harness.deliveredTranscripts.isEmpty)

        harness.session.emitFinal("naturalization test")
        #expect(harness.manager.interimTranscript == "")
        #expect(harness.deliveredTranscripts == ["naturalization test"])
    }

    @Test
    func callbacksAfterStopAreIgnored() {
        // The manager invalidates the previous session so a late transcript from a
        // stopped session can never append to a field the learner already moved on from.
        let harness = Harness()
        harness.manager.start()
        harness.session.emitInterim("stale")
        harness.manager.stop()

        harness.session.emitInterim("late interim")
        harness.session.emitFinal("late final")
        harness.session.emitFailure(.noSpeech)

        #expect(harness.manager.interimTranscript == "")
        #expect(harness.deliveredTranscripts.isEmpty)
        #expect(harness.manager.notice == nil)
    }

    // MARK: - Errors (S3)

    @Test
    func engineEndStopsDictationWithoutANote() {
        // The engine ends a session on its own once the utterance is final.
        let harness = Harness()
        harness.manager.start()

        harness.session.emitEnd()

        #expect(harness.manager.isDictating == false)
        #expect(harness.session.stopCount == 1)
        #expect(harness.manager.notice == nil)
        #expect(harness.flags.audioSessionTransitions == [true, false])
    }

    @Test
    func sessionFailureSurfacesNoticeAndEndsDictation() {
        let harness = Harness()
        harness.manager.start()

        harness.session.emitFailure(.noSpeech)

        #expect(harness.manager.notice == .noSpeech)
        #expect(harness.manager.isDictating == false)
        #expect(harness.session.stopCount == 1)
        #expect(harness.flags.audioSessionTransitions == [true, false])
    }

    @Test
    func sessionStartFailureSurfacesNoticeWithoutBlockingAnswering() {
        let harness = Harness()
        harness.flags.sessionError = NSError(
            domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "engine down"])

        harness.manager.start()

        #expect(harness.manager.notice == .engine("engine down"))
        #expect(harness.manager.isDictating == false)
        #expect(harness.flags.audioSessionTransitions == [true, false])
    }

    @Test
    func startingANewSessionClearsThePreviousNote() {
        let harness = Harness()
        harness.manager.start()
        harness.session.emitFailure(.noSpeech)
        #expect(harness.manager.notice == .noSpeech)

        harness.manager.start()

        #expect(harness.manager.notice == nil)
        #expect(harness.manager.isDictating)
    }

    // MARK: - Stale note lifecycle across cards (JD-B-001)

    @Test
    func clearNoticeRemovesStaleCapNoticeSoAFreshCardDoesNotReadCapped() {
        let harness = Harness()
        harness.manager.start(expectedAnswerText: "")
        // The recording cap fired on the previous card (endForCap): the interim
        // was committed and the note published, exactly as in the study loop.
        harness.session.emitInterim("partial answer")
        harness.manager.endForCap()
        #expect(harness.manager.notice == .timeLimitReached)
        #expect(harness.deliveredTranscripts == ["partial answer"])

        // With the stale note, a fresh card with no committed answer derives
        // `capped` — the false "answer committed" affordance next to a disabled
        // submit button (JD-B-001).
        let staleState = VoiceFeedback.state(
            isDictating: harness.manager.isDictating,
            hasCommittedAnswer: false,
            notice: harness.manager.notice)
        #expect(staleState == .capped)

        // The view clears the note when the card advances (persistAttempt).
        harness.manager.clearNotice()

        #expect(harness.manager.notice == nil)
        let freshState = VoiceFeedback.state(
            isDictating: harness.manager.isDictating,
            hasCommittedAnswer: false,
            notice: harness.manager.notice)
        #expect(freshState == .idle)
    }

    @Test
    func clearNoticeIsSafeWithoutANote() {
        let harness = Harness()
        harness.manager.clearNotice()
        #expect(harness.manager.notice == nil)
        #expect(harness.manager.isDictating == false)
    }

    // MARK: - Append rule (S1, D3)

    @Test
    func appendTranscriptSeparatesNonEmptyFieldWithSpace() {
        let append = SpeechRecognitionManager.appendTranscript(current:transcript:)

        #expect(append("I lived", "here") == "I lived here")
        #expect(append("   ", "here") == "here")
        #expect(append("", "here") == "here")
        #expect(append("I lived ", "here") == "I lived here")
    }

    @Test
    func appendTranscriptLeavesFieldUnchangedForBlankTranscript() {
        let append = SpeechRecognitionManager.appendTranscript(current:transcript:)

        #expect(append("kept", "") == "kept")
        #expect(append("kept", "   ") == "kept")
        #expect(append("", "  ") == "")
    }

    // MARK: - Error mapping (S3)

    @Test
    func classifyMapsNoSpeechNetworkAndEngineErrors() {
        let noSpeech = NSError(
            domain: SFSpeechErrorDomain, code: SFSpeechError.Code.audioReadFailed.rawValue)
        #expect(SpeechRecognitionFailure.classify(noSpeech) == .noSpeech)

        // -1009 = NSURLErrorNotConnectedToInternet (the enum itself is not visible
        // to the test target under MemberImportVisibility; the domain is).
        let network = NSError(domain: NSURLErrorDomain, code: -1009)
        #expect(SpeechRecognitionFailure.classify(network) == .network)

        let engine = NSError(
            domain: "com.example.engine", code: 7,
            userInfo: [NSLocalizedDescriptionKey: "recognition unavailable"])
        #expect(SpeechRecognitionFailure.classify(engine) == .engine("recognition unavailable"))
    }

    @Test
    func failureKindsCarryDistinctNonEmptyNotes() {
        let notes = [
            SpeechRecognitionFailure.noSpeech, .permissionDenied, .network,
            .engine(""), .engine("detail"),
        ].map(\.message)

        #expect(notes.allSatisfy { !$0.isEmpty })
        #expect(Set(notes).count == notes.count)
    }
}
