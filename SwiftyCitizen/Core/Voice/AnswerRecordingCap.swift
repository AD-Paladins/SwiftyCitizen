import Foundation

/// Per-answer recording cap (voice-session-improvements S2 / D1): no native dictation
/// time limit exists, so a small deterministic algorithm scales the listening window
/// with the expected answer text length and clamps it to 3...15 seconds. Typical
/// answers (up to ~30 characters) close at or below 5 s; long ones at most 15 s.
enum AnswerRecordingCap {
    static let minimumSeconds = 3
    static let maximumSeconds = 15

    /// Seconds a dictation session may run for an expected answer of `text`.
    static func seconds(forAnswerText text: String) -> Int {
        let scaled = minimumSeconds + Int(ceil(Double(text.count) / 15.0))
        return min(maximumSeconds, max(minimumSeconds, scaled))
    }

    /// The expected answer text a cap should scale from: the longest accepted
    /// variant of the question being answered.
    static func expectedText(for variants: [String]) -> String {
        variants.max(by: { $0.count < $1.count }) ?? ""
    }
}