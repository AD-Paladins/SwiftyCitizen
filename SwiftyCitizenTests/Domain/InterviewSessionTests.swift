//
//  InterviewSessionTests.swift
//  SwiftyCitizenTests
//
//  F3 oral interview (odd/tasks/f3-oral-interview-ios.md, T1/T3; S1).
//
//  The interview session state is the REUSED MockTestState — no parallel state
//  machine (parity with SwiftCitizen-Web odd/tasks/f3-oral-interview-web.md L2).
//  These tests pin the interview contract through the public interfaces the
//  interview view drives: sequential question draw (selectQuestions), per-answer
//  grading through the existing graders (MockTestState.record/submit +
//  AnswerEvaluator), the mock-test early pass/fail stops, and review rows via
//  the mock-test review builder (stored official-answer variants, web L3 scope
//  note: jurisdiction/override resolution stays a mock-test-session concern).
//

import Foundation
import SwiftyCitizenCore
import Testing

struct InterviewSessionTests {

    private func makeQuestion(id: String) -> QuestionContent {
        QuestionContent(
            stableID: id,
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "Question \(id)?",
            acceptedAnswerVariants: ["answer \(id)"],
            answerCardinality: .exactly(1),
            topic: "Government",
            sourceURL: URL(string: "https://www.uscis.gov/citizenship")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false
        )
    }

    private var bank: [QuestionContent] { (1...5).map { makeQuestion(id: "\($0)") } }

    // MARK: - Sequential question draw (T1)

    /// Shuffle disabled: the interview draws the bank order prefix, exactly the
    /// configured maximum, and asks them sequentially in that order.
    @Test
    func sequentialDrawFollowsBankOrderAndMaximum() {
        let questions = selectQuestions(from: bank, maximum: 3, shuffleEnabled: false)

        #expect(questions.map(\.stableID) == ["1", "2", "3"])

        var state = MockTestState(
            questions: questions,
            maximumQuestionsAsked: 3,
            passingScore: 3
        )
        #expect(state.currentQuestion?.stableID == "1")
        _ = state.submit("answer 1", answeredAt: Date())
        #expect(state.currentQuestion?.stableID == "2")
        _ = state.submit("answer 2", answeredAt: Date())
        #expect(state.currentQuestion?.stableID == "3")
    }

    /// The draw never exceeds the configured maximum even when the bank is larger.
    @Test
    func sequentialDrawRespectsConfiguredMaximum() {
        let questions = selectQuestions(from: bank, maximum: 2, shuffleEnabled: false)

        #expect(questions.count == 2)
    }

    // MARK: - Early pass/fail stops (T1, reused MockTestState semantics)

    /// Early pass: reaching the passing score completes the session before the
    /// last question; the session then refuses further answers.
    @Test
    func earlyPassStopsBeforeLastQuestion() {
        var state = MockTestState(
            questions: bank,
            maximumQuestionsAsked: 5,
            passingScore: 2
        )
        _ = state.submit("answer 1", answeredAt: Date())
        let phase = state.submit("answer 2", answeredAt: Date())

        #expect(phase == .complete(.passed))
        #expect(state.isComplete)
        // A completed session records nothing more.
        #expect(state.record("answer 3", answeredAt: Date()) == nil)
        #expect(state.answers.count == 2)
    }

    /// Fail boundary: the outcome turns failed only when the score is truly
    /// unreachable — with max 5 / passing 3, two wrong answers still leave 3
    /// possible (0 + 3 ≥ 3 → active); the third makes it 0 + 2 < 3 → failed.
    @Test
    func earlyFailTriggersOnlyWhenScoreUnreachable() {
        var state = MockTestState(
            questions: bank,
            maximumQuestionsAsked: 5,
            passingScore: 3
        )
        for _ in 0..<2 {
            let phase = state.submit("wrong", answeredAt: Date())
            #expect(phase == .active)
        }
        let phase = state.submit("wrong", answeredAt: Date())
        #expect(phase == .complete(.failed))
        #expect(state.record("wrong", answeredAt: Date()) == nil)
    }

    /// A pass decided on the very last question is complete but NOT early; the
    /// interview still asked every question.
    @Test
    func lastQuestionPassIsCompleteButNotEarly() {
        var state = MockTestState(
            questions: bank,
            maximumQuestionsAsked: 5,
            passingScore: 1
        )
        for _ in 0..<4 {
            _ = state.submit("wrong", answeredAt: Date())
        }
        #expect(!state.isComplete)
        let phase = state.submit("answer 5", answeredAt: Date())

        #expect(phase == .complete(.passed))
        // currentIndex reached the maximum: no early stop.
        #expect(state.currentIndex == state.maximumQuestionsAsked)
    }

    // MARK: - Per-answer grading through the existing graders (T1)

    /// The interview grades through the existing evaluator: a lenient answer is
    /// accepted and flagged partial, exactly like the mock test.
    @Test
    func gradingUsesExistingEvaluator() {
        var state = MockTestState(
            questions: [
                QuestionContent(
                    stableID: "1",
                    testVersion: .twoThousandTwentyFive,
                    officialQuestion: "What is the supreme law of the land?",
                    acceptedAnswerVariants: ["the Constitution"],
                    answerCardinality: .exactly(1),
                    topic: "Government",
                    sourceURL: URL(string: "https://www.uscis.gov/citizenship")!,
                    sourceRevision: "2025-09-10",
                    verificationDate: Date(timeIntervalSince1970: 0),
                    isJurisdictionDependent: false,
                    isSixtyFiveTwentyQuestion: false
                )
            ],
            maximumQuestionsAsked: 3,
            passingScore: 1
        )

        let recorded = state.record("Constitution", answeredAt: Date())

        #expect(recorded?.isCorrect == true)
        #expect(recorded?.matchType == .partial)
        #expect(state.correctCount == 1)
    }

    // MARK: - Review rows via the mock-test review builder (T1)

    /// Review rows reuse buildMockTestReviewRows: only faced questions appear
    /// (the unreached tail after an early stop is excluded), and incorrect rows
    /// carry the STORED official variants (web L3 scope note — the interview
    /// does not resolve jurisdiction/override variants).
    @Test
    func reviewRowsReuseMockTestBuilderWithStoredVariants() {
        var state = MockTestState(
            questions: bank,
            maximumQuestionsAsked: 5,
            passingScore: 2
        )
        _ = state.submit("answer 1", answeredAt: Date())
        _ = state.submit("wrong", answeredAt: Date())
        let phase = state.submit("answer 3", answeredAt: Date())
        #expect(phase == .complete(.passed))

        let rows = buildMockTestReviewRows(state: state)

        // Early pass after 3 answers: questions 4 and 5 were never faced.
        #expect(rows.map(\.stableID) == ["1", "2", "3"])
        #expect(rows[0].outcome == .correct)
        #expect(rows[1].outcome == .incorrect)
        #expect(rows[1].correctAnswer == ["answer 2"])
        #expect(rows[2].outcome == .correct)
    }
}
