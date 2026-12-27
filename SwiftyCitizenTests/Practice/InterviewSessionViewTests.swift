//
//  InterviewSessionViewTests.swift
//  SwiftyCitizenTests
//
//  F3 oral interview (odd/tasks/f3-oral-interview-ios.md, T3; S1).
//
//  The interview session state machine is the REUSED MockTestState (no parallel
//  state machine); its selection/grading/early-stop contract is pinned in
//  Domain/InterviewSessionTests.swift. The only interview-specific behavior the
//  view adds is the early-stop banner trigger, kept as a pure static so the
//  wiring stays thin and testable (same pattern as StudyView.dueCount).
//

import Foundation
import SwiftyCitizenCore
import Testing
@testable import SwiftyCitizen

struct InterviewSessionViewTests {

    private func makeQuestion(id: String) -> QuestionContent {
        QuestionContent(
            stableID: id,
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
    }

    /// Early pass decided before the last question → the banner shows.
    @Test
    func earlyStopBannerTriggersOnEarlyPass() {
        var state = MockTestState(
            questions: (1...5).map { makeQuestion(id: "\($0)") },
            maximumQuestionsAsked: 10,
            passingScore: 3
        )
        for _ in 0..<3 {
            _ = state.submit("the Constitution", answeredAt: Date())
        }

        #expect(state.isComplete)
        #expect(state.phase == .complete(.passed))
        #expect(InterviewSessionView.earlyStopReached(state: state))
    }

    /// Early fail (score unreachable) before the last question → the banner shows.
    @Test
    func earlyStopBannerTriggersOnEarlyFail() {
        var state = MockTestState(
            questions: (1...10).map { makeQuestion(id: "\($0)") },
            maximumQuestionsAsked: 10,
            passingScore: 6
        )
        for _ in 0..<5 {
            _ = state.submit("wrong answer", answeredAt: Date())
        }

        #expect(state.isComplete)
        #expect(state.phase == .complete(.failed))
        #expect(InterviewSessionView.earlyStopReached(state: state))
    }

    /// Running to the last question means the outcome was NOT decided early →
    /// no banner even though the interview is complete.
    @Test
    func earlyStopBannerHiddenWhenLastQuestionReached() {
        var state = MockTestState(
            questions: (1...2).map { makeQuestion(id: "\($0)") },
            maximumQuestionsAsked: 2,
            passingScore: 1
        )
        _ = state.submit("wrong answer", answeredAt: Date())
        _ = state.submit("the Constitution", answeredAt: Date())

        #expect(state.isComplete)
        #expect(state.phase == .complete(.passed))
        #expect(!InterviewSessionView.earlyStopReached(state: state))
    }

    /// While the interview is still active there is nothing to banner.
    @Test
    func earlyStopBannerHiddenWhileActive() {
        var state = MockTestState(
            questions: (1...10).map { makeQuestion(id: "\($0)") },
            maximumQuestionsAsked: 10,
            passingScore: 6
        )
        _ = state.submit("the Constitution", answeredAt: Date())

        #expect(!state.isComplete)
        #expect(!InterviewSessionView.earlyStopReached(state: state))
    }
}
