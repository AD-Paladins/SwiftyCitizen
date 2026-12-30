import Foundation
import Testing
@testable import SwiftyCitizen

/// Pins the dedicated dictation start/stop feedback (voice-session-improvements S3):
/// a visible banner key per state plus a localized announcement text for
/// VoiceOver, beyond the mic icon swap that already exists.
struct DictationCueTests {

    @Test func bannerKeySwitchesWithSessionState() {
        #expect(DictationCue.bannerKey(isActive: true) == "voiceDictationActiveCue")
        #expect(DictationCue.bannerKey(isActive: false) == "voiceDictationStoppedCue")
    }

    @Test func announcementResolvesNonEmptyText() {
        #expect(!DictationCue.announcement(isActive: true).isEmpty)
        #expect(!DictationCue.announcement(isActive: false).isEmpty)
    }
}