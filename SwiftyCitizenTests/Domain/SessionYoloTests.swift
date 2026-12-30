import Foundation
import SwiftyCitizenCore
import Testing
@testable import SwiftyCitizen

/// Pins the yolo session flow (voice-session-improvements S4 with D2/D3/D5):
/// flashcards skip reveal and self-assessment, auto-grade the recorded answer
/// against the accepted variants and advance regardless of the result; the
/// mock test advances straight through `submit` with no per-question review.
struct SessionYoloTests {

    @Test func yoloCorrectAnswerAdvancesBoxAndCard() {
        var state = FlashcardState(questions: [makeQuestion(id: "a")])
        state.recordAnswer("a constitutional republic")
        state.submitYoloAnswer()
        #expect(state.currentIndex == 1)
        // The answered card's box lives in the attempt record; currentBox reads the
        // (now nil) current question after the deck ends.
        #expect(state.attempts.first?.boxLevel == 2)
        #expect(state.isRevealed == false)
        #expect(state.attempts.count == 1)
        #expect(state.attempts.first?.assessment == .gotIt)
    }

    @Test func yoloIncorrectAnswerResetsBoxButStillAdvances() {
        var state = FlashcardState(questions: [makeQuestion(id: "a")])
        state.recordAnswer("wrong answer")
        state.submitYoloAnswer()
        #expect(state.currentIndex == 1)
        #expect(state.currentBox == 1)
        #expect(state.attempts.count == 1)
        #expect(state.attempts.first?.assessment == .again)
    }

    @Test func yoloSubmissionIsIdempotentAfterCompletion() {
        var state = FlashcardState(questions: [makeQuestion(id: "a")])
        state.recordAnswer("a constitutional republic")
        state.submitYoloAnswer()
        state.submitYoloAnswer()
        #expect(state.attempts.count == 1)
        #expect(state.isComplete)
    }

    @Test func mockTestSubmitAdvancesWithoutReviewState() {
        var state = MockTestState(
            questions: [makeQuestion(id: "a"), makeQuestion(id: "b")],
            maximumQuestionsAsked: 2,
            passingScore: 2
        )
        state.submit("a constitutional republic")
        #expect(state.currentIndex == 1)
        #expect(state.answers.count == 1)
    }

    @Test func yoloGradesAgainstEffectiveQuestionOverride() {
        var state = FlashcardState(questions: [makeQuestion(id: "a")])
        let effective = QuestionContent(
            stableID: "a",
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "Question a?",
            acceptedAnswerVariants: ["a constitutional republic", "republic"],
            answerCardinality: .exactly(1),
            topic: "Government",
            sourceURL: URL(string: "https://www.uscis.gov/citizenship")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false
        )
        state.recordAnswer("republic")
        state.submitYoloAnswer(effective: effective)
        #expect(state.attempts.first?.assessment == .gotIt)
        #expect(state.attempts.first?.boxLevel == 2)
    }

    private func makeQuestion(id: String) -> QuestionContent {
        QuestionContent(
            stableID: id,
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "Question \(id)?",
            acceptedAnswerVariants: ["a constitutional republic"],
            answerCardinality: .exactly(1),
            topic: "Government",
            sourceURL: URL(string: "https://www.uscis.gov/citizenship")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false
        )
    }
}