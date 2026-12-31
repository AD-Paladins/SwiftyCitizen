import Foundation
import SwiftyCitizenCore
import Testing
@testable import SwiftyCitizen

/// Pins the per-session voice/text input mode (voice-session-improvements S1 / D4):
/// the mode lives in the session state, defaults to text (current behavior preserved)
/// and toggles back and forth per session.
struct SessionInputModeTests {

    @Test func flashcardStateDefaultsToTextInputMode() {
        var state = FlashcardState(questions: [makeQuestion()])
        #expect(state.inputMode == .text)
        state.toggleInputMode()
        #expect(state.inputMode == .voice)
        state.toggleInputMode()
        #expect(state.inputMode == .text)
    }

    @Test func mockTestStateDefaultsToTextInputMode() {
        var state = MockTestState(
            questions: [makeQuestion()], maximumQuestionsAsked: 1, passingScore: 1)
        #expect(state.inputMode == .text)
        state.toggleInputMode()
        #expect(state.inputMode == .voice)
        state.toggleInputMode()
        #expect(state.inputMode == .text)
    }

    @Test func inputModeSurvivesAnswerRecordingWithoutResetting() {
        var state = MockTestState(
            questions: [makeQuestion()], maximumQuestionsAsked: 1, passingScore: 1)
        state.toggleInputMode()
        state.record("a government")
        #expect(state.inputMode == .voice)
    }

    @Test func submitGateCountsLiveInterimTranscriptInVoiceMode() {
        var state = FlashcardState(questions: [makeQuestion()])
        state.toggleInputMode()
        #expect(state.canSubmitAnswer(interimTranscript: "") == false)
        #expect(state.canSubmitAnswer(interimTranscript: "   ") == false)
        #expect(state.canSubmitAnswer(interimTranscript: "a constitutional") == true)
        state.recordAnswer("a constitutional republic")
        #expect(state.canSubmitAnswer(interimTranscript: "") == true)
    }

    @Test func submitGateFollowsTypedFieldAndIgnoresInterimInTextMode() {
        var state = FlashcardState(questions: [makeQuestion()])
        #expect(state.canSubmitAnswer(interimTranscript: "stray interim") == false)
        state.recordAnswer("alpha")
        #expect(state.canSubmitAnswer(interimTranscript: "") == true)
    }

    private func makeQuestion() -> QuestionContent {
        QuestionContent(
            stableID: "2025-001",
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "What is the form of government of the United States?",
            acceptedAnswerVariants: ["a constitutional republic"],
            answerCardinality: .exactly(1),
            topic: "Principles of American Government",
            sourceURL: URL(string: "https://www.uscis.gov/citizenship")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false
        )
    }
}