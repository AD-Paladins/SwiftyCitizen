import Foundation
import Testing
@testable import SwiftyCitizen

/// Pins the direction-04 voice feedback state machine
/// (odd/tasks/voice-ui-animations.md T3): a running session always reads
/// `listening`; otherwise the recording-cap notice reads `capped` (it describes
/// the committed tail); otherwise any committed answer reads `committed`; and
/// anything else reads the `idle` baseline. A non-cap failure note never
/// fabricates a state — it keeps rendering alongside, as before.
struct VoiceFeedbackStateTests {

    @Test func idleIsTheBaseline() {
        #expect(
            VoiceFeedback.state(
                isDictating: false, hasCommittedAnswer: false, notice: nil) == .idle)
    }

    @Test func listeningWinsOverCommittedAnswerAndCapNotice() {
        #expect(
            VoiceFeedback.state(
                isDictating: true, hasCommittedAnswer: true, notice: nil) == .listening)
        #expect(
            VoiceFeedback.state(
                isDictating: true, hasCommittedAnswer: true, notice: .timeLimitReached)
                == .listening)
    }

    @Test func capNoticeWinsOverCommittedAnswer() {
        #expect(
            VoiceFeedback.state(
                isDictating: false, hasCommittedAnswer: true, notice: .timeLimitReached) == .capped)
        #expect(
            VoiceFeedback.state(
                isDictating: false, hasCommittedAnswer: false, notice: .timeLimitReached)
                == .capped)
    }

    @Test func committedAnswerWinsOverIdle() {
        #expect(
            VoiceFeedback.state(
                isDictating: false, hasCommittedAnswer: true, notice: nil) == .committed)
    }

    @Test func nonCapFailureNoteNeverChangesState() {
        #expect(
            VoiceFeedback.state(isDictating: false, hasCommittedAnswer: false, notice: .noSpeech)
                == .idle)
        #expect(
            VoiceFeedback.state(isDictating: false, hasCommittedAnswer: false, notice: .network)
                == .idle)
        #expect(
            VoiceFeedback.state(
                isDictating: false, hasCommittedAnswer: false, notice: .engine("boom"))
                == .idle)
        #expect(
            VoiceFeedback.state(
                isDictating: false, hasCommittedAnswer: true, notice: .permissionDenied)
                == .committed)
    }
}
