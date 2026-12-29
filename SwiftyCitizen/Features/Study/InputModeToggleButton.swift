import SwiftUI
import SwiftyCitizenCore

/// Per-session voice/text input toggle (voice-session-improvements S1 / D4).
/// Offers voice while the session is in text mode and offers text back while in
/// voice mode; the typed answer field hides itself while the mode is voice.
struct InputModeToggleButton: View {
    let mode: SessionInputMode
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            Label(
                String(
                    localized: mode == .text
                        ? "sessionInputModeSwitchToVoice" : "sessionInputModeSwitchToText"
                ),
                systemImage: mode == .text ? "waveform" : "keyboard"
            )
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .tint(mode == .voice ? .accentColor : .gray)
    }
}