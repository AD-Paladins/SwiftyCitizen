import Foundation

/// Per-session answer input mode (voice-session-improvements S1 / D4).
/// `.text` preserves the current behavior (typed field plus dictation mic);
/// `.voice` hides the typed field until the learner switches back.
/// The session default is `.text` so existing flows keep working unchanged.
public enum SessionInputMode: Equatable, Sendable {
    case text
    case voice
}