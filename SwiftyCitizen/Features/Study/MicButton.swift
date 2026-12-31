import SwiftUI

/// Waveform mic toggle (direction 04, odd/tasks/voice-ui-animations.md T3).
///
/// A circular primary button carrying four white waveform bars: while
/// dictation runs the bars wave (staggered scaleY) and a ring pulses outward
/// from the button; at rest it shows the mic glyph. Shared by the flashcard,
/// mock-test and interview sessions.
///
/// Reduced motion snaps both loops off but keeps every state perceivable
/// without motion: listening shows static full-height bars inside a visible
/// static ring, idle keeps the mic glyph. The accessible label still switches
/// between the idle label ("Dictate answer") and "Stop dictation".
struct MicButton: View {
    /// True while a dictation session is running.
    let isActive: Bool
    /// Toggle handler (the owner starts/stops the SpeechRecognitionManager).
    let onToggle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }

    var body: some View {
        Button(action: onToggle) {
            ZStack {
                if isActive {
                    MicRingPulse(reduceMotion: reduceMotion)
                }
                Circle()
                    .fill(palette.primary)
                    .frame(width: 54, height: 54)
                glyph
                    .foregroundStyle(palette.onPrimary)
            }
            .frame(width: 54, height: 54)
            .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(
            isActive
                ? String(localized: "voiceDictationStop")
                : String(localized: "voiceDictationStart")
        )
    }

    /// The mic glyph at rest; the four waveform bars while listening.
    @ViewBuilder
    private var glyph: some View {
        if isActive {
            HStack(spacing: 3) {
                ForEach(0..<4, id: \.self) { index in
                    WaveformBar(delay: Double(index) * 0.12, animates: !reduceMotion)
                }
            }
            .accessibilityHidden(true)
        } else {
            Image(systemName: "mic.fill")
                .font(.subheadline)
                .accessibilityHidden(true)
        }
    }
}

/// One white waveform bar: scaleY 0.5 ↔ 2.2 over a 0.9 s ease-in-out cycle
/// (the design's `wave` keyframes), phase-staggered by `delay`. Reduced motion
/// keeps the bar at full height, static.
private struct WaveformBar: View {
    let delay: Double
    let animates: Bool

    @State private var grown = false

    var body: some View {
        Capsule()
            .fill(Color.white)
            .frame(width: 3, height: 8)
            .scaleEffect(y: animates ? (grown ? 2.2 : 0.5) : 1, anchor: .center)
            .onAppear {
                guard animates else { return }
                withAnimation(
                    .easeInOut(duration: 0.45).repeatForever(autoreverses: true).delay(delay)
                ) {
                    grown = true
                }
            }
    }
}

/// The listening ring: a primary-tinted stroke expanding from the button edge
/// and fading out on a 1.6 s loop (the design's `ring` keyframes). Reduced
/// motion renders a single visible static ring so listening stays perceivable.
private struct MicRingPulse: View {
    let reduceMotion: Bool

    @Environment(ThemeManager.self) private var themeManager
    private var palette: AppPalette { themeManager.palette }
    @State private var pulsing = false

    var body: some View {
        Circle()
            .stroke(palette.primary.opacity(0.45), lineWidth: 3)
            .frame(width: 54, height: 54)
            .scaleEffect(reduceMotion ? 1.2 : (pulsing ? 1.35 : 1.0))
            .opacity(reduceMotion ? 0.35 : (pulsing ? 0 : 0.45))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) {
                    pulsing = true
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
