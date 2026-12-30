import SwiftUI

/// Dedicated dictation start/stop feedback (voice-session-improvements S3): a
/// visible banner while listening plus VoiceOver announcements on both
/// transitions, beyond the mic icon swap that already exists (MicButton).
enum DictationCue {
    static func bannerKey(isActive: Bool) -> String {
        isActive ? "voiceDictationActiveCue" : "voiceDictationStoppedCue"
    }

    static func announcement(isActive: Bool) -> String {
        Bundle.main.localizedString(forKey: bannerKey(isActive: isActive), value: nil, table: nil)
    }
}

/// Visible cue banner: shown while dictation runs (start cue) and briefly after
/// it stops (stop cue), so the learner sees both transitions.
struct DictationCueBanner: View {
    let isActive: Bool
    let showsStoppedFlash: Bool

    var body: some View {
        if isActive || showsStoppedFlash {
            HStack(spacing: 6) {
                Image(systemName: isActive ? "waveform" : "checkmark.circle.fill")
                Text(DictationCue.announcement(isActive: isActive))
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                (isActive ? Color.accentColor : Color.green).opacity(0.18),
                in: Capsule()
            )
            .foregroundStyle(isActive ? Color.accentColor : Color.green)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(DictationCue.announcement(isActive: isActive))
        }
    }
}