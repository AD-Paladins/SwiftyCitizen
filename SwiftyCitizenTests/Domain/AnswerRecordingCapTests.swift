import Foundation
import Testing

@testable import SwiftyCitizen

/// Pins the per-answer recording cap (voice-session-improvements S2 / D1):
/// `clamp(3, 15, 3 + ceil(len / 15))` on the expected answer text length, so
/// typical answers close at or below 5 s and long ones at most 15 s.
struct AnswerRecordingCapTests {

    @Test func clampBounds() {
        #expect(AnswerRecordingCap.seconds(forAnswerText: "") == 3)
        #expect(AnswerRecordingCap.seconds(forAnswerText: "Montgomery") == 4)
        #expect(AnswerRecordingCap.seconds(forAnswerText: String(repeating: "a", count: 30)) == 5)
        #expect(AnswerRecordingCap.seconds(forAnswerText: String(repeating: "a", count: 31)) == 6)
        #expect(AnswerRecordingCap.seconds(forAnswerText: String(repeating: "a", count: 90)) == 9)
        #expect(AnswerRecordingCap.seconds(forAnswerText: String(repeating: "a", count: 180)) == 15)
        #expect(AnswerRecordingCap.seconds(forAnswerText: String(repeating: "a", count: 400)) == 15)
    }

    @Test func typicalAnswersStayUnderFiveSeconds() {
        for length in [0, 5, 10, 20, 30] {
            #expect(
                AnswerRecordingCap.seconds(forAnswerText: String(repeating: "a", count: length)) <= 5
            )
        }
    }

    @Test func monotonicNonDecreasingInTextLength() {
        var previous = 0
        for length in stride(from: 0, through: 400, by: 7) {
            let seconds = AnswerRecordingCap.seconds(
                forAnswerText: String(repeating: "a", count: length))
            #expect(seconds >= previous)
            previous = seconds
        }
    }

    /// Minimal in-memory dictation session so the cap wiring is exercised
    /// without a recognizer, microphone or audio session.
    @MainActor
    final class FakeDictationSession: SpeechRecognizing {
        var onInterim: ((String) -> Void)?
        var onFinal: ((String) -> Void)?
        var onFailure: ((SpeechRecognitionFailure) -> Void)?
        var onEnd: (() -> Void)?
        private(set) var isRunning = false
        private(set) var stopCount = 0

        func start() throws { isRunning = true }
        func stop() { isRunning = false; stopCount += 1 }
    }

    @MainActor
    private func makeManager(session: FakeDictationSession) -> SpeechRecognitionManager {
        SpeechRecognitionManager(
            makeSession: { session },
            isRecognitionAvailable: { true },
            requestMicrophonePermission: { $0(true) },
            setAudioSessionForDictation: { _ in }
        )
    }

    @Test @MainActor func managerStopsTheSessionWhenTheCapElapses() async throws {
        let session = FakeDictationSession()
        let manager = makeManager(session: session)
        manager.start(expectedAnswerText: "")
        #expect(manager.isDictating)
        try await Task.sleep(for: .seconds(3.6))
        #expect(session.stopCount == 1)
        #expect(!manager.isDictating)
    }

    @Test @MainActor func managerWithoutExpectedTextNeverAutoStops() async throws {
        let session = FakeDictationSession()
        let manager = makeManager(session: session)
        manager.start()
        #expect(manager.isDictating)
        try await Task.sleep(for: .seconds(3.6))
        #expect(session.stopCount == 0)
        #expect(manager.isDictating)
        manager.stop()
        #expect(!manager.isDictating)
    }
}