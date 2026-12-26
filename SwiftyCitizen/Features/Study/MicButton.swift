import SwiftUI

/// Mic toggle beside a text-answer field (I6, odd/tasks/voice-answer-recognition-ios.md).
///
/// Mirrors `SpeakerButton` (borderless, 40x44 tap target) and the Web `MicButton.svelte`:
/// tap toggles dictation, the accessible label switches between the idle label
/// ("Dictate answer") and "Stop dictation". The owning view does not render the
/// button at all when recognition is unavailable (S2).
struct MicButton: View {
    /// True while a dictation session is running.
    let isActive: Bool
    /// Toggle handler (the owner starts/stops the SpeechRecognitionManager).
    let onToggle: () -> Void

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Button(action: onToggle) {
            Image(systemName: isActive ? "mic.fill" : "mic")
                .font(.subheadline)
                .foregroundStyle(isActive ? palette.danger : palette.primary)
                .frame(width: 40, height: 44)
                .contentShape(Rectangle())
                .accessibilityLabel(
                    isActive
                        ? String(localized: "voiceDictationStop")
                        : String(localized: "voiceDictationStart")
                )
        }
        .buttonStyle(.borderless)
    }
}
