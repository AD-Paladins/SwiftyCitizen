import Foundation

/// Direction 04 (odd/tasks/voice-ui-animations.md T3) — the four states the
/// voice answer surface animates between. Purely derived from the dictation
/// session's published state so the rule stays unit-testable
/// (`SwiftyCitizenTests/VoiceFeedbackStateTests.swift`).
enum VoiceFeedbackState: Equatable {
    /// Calm baseline: the mic rests and the submit stays dimmed until an
    /// answer exists. Every other state returns to this.
    case idle
    /// Dictation runs: the mic ring pulses, the waveform bars wave and the
    /// live interim line types under the question with a caret.
    case listening
    /// The transcript committed: the read-only card shows the answer, the
    /// submit fills and its check draws.
    case committed
    /// The recording cap elapsed (`SpeechRecognitionFailure.timeLimitReached`,
    /// committed by `SpeechRecognitionManager.endForCap`): the committed tail
    /// stays visible and the time-limit notice slides in.
    case capped
}

enum VoiceFeedback {
    /// Derives the feedback state. Precedence: a running session always reads
    /// `listening`; otherwise the cap notice wins (it describes the committed
    /// tail); otherwise any committed answer reads `committed`; anything else
    /// is the `idle` baseline. A non-cap failure note never fabricates a state
    /// — it keeps rendering alongside the surface, as before.
    static func state(
        isDictating: Bool,
        hasCommittedAnswer: Bool,
        notice: SpeechRecognitionFailure?
    ) -> VoiceFeedbackState {
        if isDictating {
            return .listening
        }
        if notice == .timeLimitReached {
            return .capped
        }
        if hasCommittedAnswer {
            return .committed
        }
        return .idle
    }
}
