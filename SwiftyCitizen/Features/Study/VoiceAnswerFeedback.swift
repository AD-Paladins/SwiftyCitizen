import SwiftUI

/// Direction 04 (odd/tasks/voice-ui-animations.md T3) — the animated pieces of
/// the voice answer surface: the live caret transcript line, the committed
/// read-only transcript card and the cap notice that slides in when the
/// recording cap commits the tail (`SpeechRecognitionManager.endForCap`).
///
/// Every piece honors `prefers-reduced-motion` by snapping to the composed end
/// state (no loops, no transitions), and every state stays perceivable without
/// motion: the caret rests visible, the card keeps its success border and the
/// notice keeps its warning color.
///
/// Tokens follow `design/system.md` via the palette: surface cards (radius 12,
/// padding 12), SF Pro Rounded through `CivicText`, warning-colored notice.

/// Live interim transcript line: a surface card with the "Listening: " prefix,
/// the interim text and a blinking caret (the design's `transcript` + `caret`).
/// VoiceOver reads it as a polite live region (the design's `aria-live="polite"`).
struct InterimTranscriptLine: View {
    /// The interim text as published by the dictation session.
    let text: String
    /// The caret blinks only while dictation actually runs.
    let showsCaret: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    /// VoiceOver label / announcement: the prefix key plus the interim text (S1).
    private static func listeningLabel(for text: String) -> String {
        String(localized: "voiceDictationListeningPrefix") + text
    }

    var body: some View {
        HStack(alignment: .top, spacing: Space.xs.value) {
            Text(Self.listeningLabel(for: text))
                .font(CivicText.bodyMD.font)
                .foregroundStyle(palette.dimmed)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsCaret {
                CaretBlink(reduceMotion: reduceMotion, color: palette.primary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.listeningLabel(for: text))
        .accessibilityAddTraits(.isStaticText)
        // The design's aria-live="polite": iOS has no live-region API (the SDK
        // exposes none), so each interim update posts an
        // AccessibilityNotification.Announcement — the app's established
        // dictation-cue mechanism (DictationCue). VoiceOver reads the latest
        // update; the visible card keeps its label for swipe reading.
        .onChange(of: text) { _, newText in
            guard !newText.isEmpty else { return }
            AccessibilityNotification.Announcement(Self.listeningLabel(for: newText)).post()
        }
        .transition(.opacity)
    }
}

/// The caret: a 2x14 primary bar blinking on a 1 s cycle (the design's `blink`
/// keyframes). Reduced motion keeps it static and visible.
private struct CaretBlink: View {
    let reduceMotion: Bool
    let color: Color

    @State private var dimmed = false

    var body: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(color)
            .frame(width: 2, height: 14)
            .opacity(reduceMotion ? 1 : (dimmed ? 0 : 1))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                    dimmed = true
                }
            }
            .accessibilityHidden(true)
    }
}

/// Committed read-only transcript card: the surface card with the success
/// border from the design's committed frame, captioned "Your answer".
/// VoiceOver reads caption + text together.
struct CommittedTranscriptCard: View {
    /// The committed answer text.
    let text: String

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    /// VoiceOver label: the "Your answer" caption key plus the text.
    private var combinedLabel: String {
        "\(String(localized: "studyFlashcardYourAnswer")): \(text)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs.value) {
            Text("studyFlashcardYourAnswer")
                .font(CivicText.labelSM.font.weight(.semibold))
                .foregroundStyle(palette.dimmed)
            Text(text)
                .font(CivicText.bodyMD.font)
                .foregroundStyle(palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(palette.success, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(combinedLabel)
        .accessibilityAddTraits(.isStaticText)
        .transition(.opacity)
    }
}

/// Cap notice: the time-limit warning sliding in from above (the design's
/// `notice`), shown when the recording cap committed the partial answer.
struct CapNotice: View {
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        HStack(spacing: Space.xs.value) {
            Image(systemName: "clock.fill")
                .font(CivicText.labelMD.font)
                .accessibilityHidden(true)
            Text(SpeechRecognitionFailure.timeLimitReached.message)
                .font(CivicText.labelMD.font.weight(.semibold))
                .foregroundStyle(palette.warning)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
