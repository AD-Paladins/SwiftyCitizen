//
//  MockTestReviewTests.swift
//  SwiftyCitizenTests
//
//  Unit tests for the pure post-mock-test review builder
//  (buildMockTestReviewRows), the iOS port of the Web review-window semantics
//  (SwiftCitizen-Web packages/core/src/mock-test-review.ts).
//

import Foundation
import SwiftyCitizenCore
import Testing
@testable import SwiftyCitizen

struct MockTestReviewTests {

    private func makeQuestion(
        id: String,
        variants: [String] = ["the Constitution"],
        explanation: String? = nil
    ) -> QuestionContent {
        QuestionContent(
            stableID: id,
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "Question \(id)?",
            acceptedAnswerVariants: variants,
            answerCardinality: .exactly(1),
            topic: "Government",
            sourceURL: URL(string: "https://www.uscis.gov/citizenship")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false,
            explanation: explanation
        )
    }

    @Test
    func explanationSurfacesOnIncorrectRowsOnly() {
        var state = makeState(questions: [
            makeQuestion(id: "q1", explanation: "The supreme law of the land is the Constitution."),
            makeQuestion(id: "q2"),
            makeQuestion(id: "q3"),
        ])
        state.record("wrong answer")
        state.advance()
        state.record("the Constitution")
        state.advance()
        _ = state.skip()

        let rows = buildMockTestReviewRows(state: state)

        #expect(rows.count == 3)
        #expect(rows[0].explanation == "The supreme law of the land is the Constitution.")
        #expect(rows[1].explanation == nil)
        #expect(rows[2].explanation == nil)
    }

    private func makeState(
        questions: [QuestionContent],
        maximumQuestionsAsked: Int = 10,
        passingScore: Int = 6
    ) -> MockTestState {
        MockTestState(
            questions: questions,
            maximumQuestionsAsked: maximumQuestionsAsked,
            passingScore: passingScore
        )
    }

    // MARK: correct rows

    @Test
    func correctRowKeepsRecordedResponseWithoutCorrectAnswer() {
        var state = makeState(questions: [makeQuestion(id: "q1")], passingScore: 1)
        state.submit("the Constitution")

        let rows = buildMockTestReviewRows(state: state)

        #expect(rows.count == 1)
        #expect(rows[0].stableID == "q1")
        #expect(rows[0].questionText == "Question q1?")
        #expect(rows[0].outcome == .correct)
        #expect(rows[0].userResponse == "the Constitution")
        #expect(rows[0].correctAnswer == nil)
    }

    // MARK: incorrect rows

    @Test
    func incorrectRowCarriesResponseAndResolvedCorrectAnswer() {
        var state = makeState(
            questions: [makeQuestion(id: "q1", variants: ["Answers will vary. [NY]"])],
            passingScore: 6
        )
        state.submit("my typed answer")

        // The resolver supplies the effective variants the session graded against
        // (downloaded/override official answers), not the stored placeholders.
        let rows = buildMockTestReviewRows(state: state) { question in
            question.stableID == "q1" ? ["New York"] : question.acceptedAnswerVariants
        }

        #expect(rows.count == 1)
        #expect(rows[0].outcome == .incorrect)
        #expect(rows[0].userResponse == "my typed answer")
        #expect(rows[0].correctAnswer == ["New York"])
    }

    @Test
    func incorrectRowFallsBackToStoredVariantsWithoutResolver() {
        var state = makeState(
            questions: [makeQuestion(id: "q1", variants: ["the Senate", "the House"])],
            passingScore: 6
        )
        state.submit("the Supreme Court")

        let rows = buildMockTestReviewRows(state: state)

        #expect(rows[0].outcome == .incorrect)
        #expect(rows[0].correctAnswer == ["the Senate", "the House"])
    }

    @Test
    func resolverIsConsultedPerQuestionForIncorrectRowsOnly() {
        var state = makeState(
            questions: [
                makeQuestion(id: "q1"),
                makeQuestion(id: "q2", variants: ["George Washington"]),
            ],
            passingScore: 6
        )
        state.submit("the Constitution")  // q1 correct (submit advances)
        state.submit("Abraham Lincoln")  // q2 incorrect

        var consulted: [String] = []
        let rows = buildMockTestReviewRows(state: state) { question in
            consulted.append(question.stableID)
            return question.stableID == "q2"
                ? ["George Washington"]
                : ["resolved-\(question.stableID)"]
        }

        #expect(consulted == ["q2"])  // only the incorrect row consults the resolver
        #expect(rows[0].outcome == .correct)
        #expect(rows[0].correctAnswer == nil)
        #expect(rows[1].outcome == .incorrect)
        #expect(rows[1].correctAnswer == ["George Washington"])
    }

    // MARK: skipped rows

    @Test
    func skippedRowCarriesNoResponseAndNoCorrectAnswer() {
        var state = makeState(
            questions: [makeQuestion(id: "q1"), makeQuestion(id: "q2")], passingScore: 6)
        _ = state.skip()

        let rows = buildMockTestReviewRows(state: state) { _ in ["resolved"] }

        #expect(rows.count == 1)
        #expect(rows[0].stableID == "q1")
        #expect(rows[0].outcome == .skipped)
        #expect(rows[0].userResponse == nil)
        #expect(rows[0].correctAnswer == nil)
    }

    @Test
    func answeredThenSkippedKeepsTheAnsweredRow() {
        // Skip is offered only after an incorrect review; the learner did respond,
        // so the answered row wins over the skip.
        var state = makeState(
            questions: [makeQuestion(id: "q1"), makeQuestion(id: "q2")], passingScore: 6)
        state.record("wrong answer")
        _ = state.skip()

        let rows = buildMockTestReviewRows(state: state)

        #expect(rows.count == 1)
        #expect(rows[0].stableID == "q1")
        #expect(rows[0].outcome == .incorrect)
        #expect(rows[0].userResponse == "wrong answer")
    }

    // MARK: order and exclusion

    @Test
    func rowsFollowDeckOrder() {
        var state = makeState(
            questions: [
                makeQuestion(id: "q1"),
                makeQuestion(id: "q2"),
                makeQuestion(id: "q3"),
            ],
            passingScore: 6
        )
        _ = state.skip()  // q1 skipped (advances)
        state.submit("the Constitution")  // q2 correct (advances)
        _ = state.skip()  // q3 skipped

        let rows = buildMockTestReviewRows(state: state)

        #expect(rows.map(\.stableID) == ["q1", "q2", "q3"])
        #expect(rows.map(\.outcome) == [.skipped, .correct, .skipped])
    }

    @Test
    func unreachedTailAfterEarlyPassIsExcluded() {
        var state = makeState(
            questions: [
                makeQuestion(id: "q1"),
                makeQuestion(id: "q2"),
                makeQuestion(id: "q3"),
                makeQuestion(id: "q4"),
            ],
            maximumQuestionsAsked: 4,
            passingScore: 2
        )
        state.submit("the Constitution")  // q1 correct (submit advances)
        state.submit("the Constitution")  // q2 correct → early pass, q3/q4 never faced

        #expect(state.isComplete)
        let rows = buildMockTestReviewRows(state: state)

        #expect(rows.map(\.stableID) == ["q1", "q2"])
    }

    @Test
    func unansweredDeckProducesNoRows() {
        let state = makeState(questions: [makeQuestion(id: "q1")], passingScore: 6)

        let rows = buildMockTestReviewRows(state: state)

        #expect(rows.isEmpty)
    }
}
