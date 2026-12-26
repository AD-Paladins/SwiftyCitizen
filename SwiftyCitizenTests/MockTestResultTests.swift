//
//  MockTestResultTests.swift
//  SwiftyCitizenTests
//

import Foundation
import SwiftyCitizenCore
import Testing
@testable import SwiftyCitizen

struct MockTestResultTests {

    // MARK: passed — at or above the passing score

    @Test
    func passesWhenCorrectEqualsPassingScore() {
        let result = MockTestResult(asked: 20, correct: 12, passingScore: 12)
        #expect(result.passed == true)
    }

    @Test
    func passesWhenCorrectExceedsPassingScore() {
        let result = MockTestResult(asked: 20, correct: 15, passingScore: 12)
        #expect(result.passed == true)
    }

    // MARK: passed — below the passing score

    @Test
    func failsWhenCorrectIsOneBelowPassingScore() {
        let result = MockTestResult(asked: 20, correct: 11, passingScore: 12)
        #expect(result.passed == false)
    }

    @Test
    func failsWhenNothingAnsweredCorrectly() {
        let result = MockTestResult(asked: 10, correct: 0, passingScore: 6)
        #expect(result.passed == false)
    }

    // MARK: asked reflects deck size, not attempt count

    @Test
    func askedIsTheDeckSizeNotTheAttemptCount() {
        // Skipped questions are excluded from `asked`; only correct answers feed the score.
        let result = MockTestResult(asked: 20, correct: 12, passingScore: 12)
        #expect(result.asked == 20)
        #expect(result.correct == 12)
    }

    // MARK: equatable — lets the view assert on the whole result

    @Test
    func resultIsEquatable() {
        let a = MockTestResult(asked: 20, correct: 12, passingScore: 12)
        let b = MockTestResult(asked: 20, correct: 12, passingScore: 12)
        #expect(a == b)
    }

    // MARK: question-review section (odd/tasks/mock-test-review-window-ios.md)
    //
    // The result view renders `reviewRows` built by `buildMockTestReviewRows` from the same
    // completed `MockTestState` it already shows. These tests pin the data path the section
    // consumes: recorded verdicts are authoritative (J3), every faced question appears in deck
    // order, and building the rows leaves the existing result inputs untouched (S4).

    private func makeQuestion(
        id: String, variants: [String] = ["the Constitution"]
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
            isSixtyFiveTwentyQuestion: false
        )
    }

    @Test
    func reviewRowsUseRecordedVerdictNotRegraded() {
        // The session graded against the resolved effective question (J3/J4): the stored
        // variant is "the Senate", the resolved one "the Congress". The answer was correct at
        // record time, so the row stays correct even though a display-time re-grade against
        // the stored question would disagree.
        let stored = makeQuestion(id: "q1", variants: ["the Senate"])
        let effective = stored.withAcceptedAnswerVariants(["the Congress"])
        var state = MockTestState(
            questions: [stored], maximumQuestionsAsked: 1, passingScore: 1)
        state.record("the Congress", evaluating: effective)
        #expect(state.answers.first?.isCorrect == true)

        let rows = buildMockTestReviewRows(state: state) { _ in stored.acceptedAnswerVariants }

        #expect(rows.count == 1)
        #expect(rows[0].outcome == .correct)
        #expect(rows[0].userResponse == "the Congress")
        #expect(rows[0].correctAnswer == nil)
    }

    @Test
    func reviewSectionCoversEveryFacedQuestionWithoutTouchingResultInputs() {
        var state = MockTestState(
            questions: [
                makeQuestion(id: "q1"),
                makeQuestion(id: "q2"),
                makeQuestion(id: "q3"),
            ],
            maximumQuestionsAsked: 10,
            passingScore: 6
        )
        state.submit("wrong answer")  // q1 incorrect (submit advances)
        _ = state.skip()  // q2 skipped (advances)
        state.submit("the Constitution")  // q3 correct

        let resolvedVariants: [String: [String]] = ["q1": ["New York"]]
        let rows = buildMockTestReviewRows(state: state) { question in
            resolvedVariants[question.stableID] ?? question.acceptedAnswerVariants
        }

        // Every faced question, deck order, recorded verdicts, resolved variants on the
        // incorrect row only (S2/S3).
        #expect(rows.map(\.stableID) == ["q1", "q2", "q3"])
        #expect(rows.map(\.outcome) == [.incorrect, .skipped, .correct])
        #expect(rows[0].userResponse == "wrong answer")
        #expect(rows[0].correctAnswer == ["New York"])
        #expect(rows[1].userResponse == nil)
        #expect(rows[2].userResponse == "the Constitution")
        #expect(rows[2].correctAnswer == nil)

        // S4: building the review rows leaves the existing result inputs unchanged.
        #expect(state.correctCount == 1)
        #expect(state.incorrectCount == 1)
        #expect(state.skippedCount == 1)
        #expect(MockTestResult(asked: 3, correct: 1, passingScore: 6).passed == false)
    }
}
