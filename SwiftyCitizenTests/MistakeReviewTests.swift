//
//  MistakeReviewTests.swift
//  SwiftyCitizenTests
//

import Foundation
import SwiftyCitizenCore
import Testing
@testable import SwiftyCitizen

// odd/tasks/mistakes-view.md (issue #96, S1): the persistent most-missed review window's
// row model + pure builder. Semantics: a mistake is a graded-incorrect mock attempt
// (wasCorrect == false) or a self-assessed "again" study attempt (assessment == .again);
// snapshots with no outcome signal (unanswered) never count. The builder is pure: no
// storage, no wall clock, no bank loading — callers inject the bank questions.
struct MistakeReviewTests {

    private func snapshot(
        _ stableID: String,
        version: USCISTestVersion = .twoThousandTwentyFive,
        assessment: SelfAssessment? = nil,
        wasCorrect: Bool? = nil,
        daysAgo: Int = 0
    ) -> StudyAttemptSnapshot {
        StudyAttemptSnapshot(
            stableID: stableID,
            testVersion: version,
            assessment: assessment,
            wasCorrect: wasCorrect,
            answeredAt: Date().addingTimeInterval(Double(-daysAgo * 86_400)),
            boxLevel: nil
        )
    }

    private func question(_ stableID: String, topic: String = "Civics") -> QuestionContent {
        QuestionContent(
            stableID: stableID,
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "Question \(stableID)?",
            acceptedAnswerVariants: ["An answer"],
            answerCardinality: .exactly(1),
            topic: topic,
            sourceURL: URL(string: "https://www.uscis.gov")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false
        )
    }

    @Test func againAssessmentsProduceRows() {
        let attempts = [snapshot("q1", assessment: .again)]
        let rows = buildMistakeRows(attempts: attempts, questions: [question("q1")], version: .twoThousandTwentyFive)
        #expect(rows.count == 1)
        #expect(rows.first?.stableID == "q1")
        #expect(rows.first?.mistakeCount == 1)
    }

    @Test func gotItAndHardOnlyCardsAreExcluded() {
        let attempts = [
            snapshot("q1", assessment: .gotIt),
            snapshot("q2", assessment: .hard),
            snapshot("q3", assessment: .gotIt),
            snapshot("q4", assessment: .hard),
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.isEmpty)
    }

    @Test func mockIncorrectProducesRows() {
        let attempts = [
            snapshot("q1", wasCorrect: false),
            snapshot("q2", wasCorrect: true),
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.count == 1)
        #expect(rows.first?.stableID == "q1")
    }

    @Test func unansweredSnapshotsNeverCount() {
        let attempts = [
            snapshot("q1"), // no assessment, no wasCorrect — unanswered
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.isEmpty)
    }

    @Test func failureRateIsMistakesOverTotal() {
        let attempts = [
            snapshot("q1", assessment: .again, daysAgo: 4),
            snapshot("q1", assessment: .gotIt, daysAgo: 3),
            snapshot("q1", assessment: .again, daysAgo: 2),
            snapshot("q1", assessment: .gotIt, daysAgo: 1),
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.count == 1)
        #expect(rows.first?.mistakeCount == 2)
        #expect(rows.first?.failureRate == 0.5)
    }

    @Test func orderingIsMistakeCountThenFailureRateThenStableID() {
        let attempts = [
            snapshot("b1", assessment: .again), // 1 mistake, rate 1.0
            snapshot("a1", assessment: .again), // 1 mistake, rate 1.0 — tie broken by stableID
            snapshot("c1", assessment: .again), // 2 mistakes → first
            snapshot("c1", assessment: .gotIt),
            snapshot("c1", assessment: .again),
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.map(\.stableID) == ["c1", "a1", "b1"])
    }

    @Test func questionTextFallsBackToStableID() {
        let attempts = [snapshot("q1", assessment: .again), snapshot("missing", assessment: .again)]
        let rows = buildMistakeRows(attempts: attempts, questions: [question("q1")], version: .twoThousandTwentyFive)
        let q1 = rows.first { $0.stableID == "q1" }
        let missing = rows.first { $0.stableID == "missing" }
        #expect(q1?.questionText == "Question q1?")
        #expect(missing?.questionText == "missing")
        #expect(q1?.topic == "Civics")
    }

    @Test func otherVersionsAreExcluded() {
        let attempts = [
            snapshot("q1", version: .twoThousandEight, assessment: .again),
            snapshot("q2", version: .twoThousandTwentyFive, assessment: .again),
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.map(\.stableID) == ["q2"])
    }

    @Test func emptyAttemptsYieldNoRows() {
        let rows = buildMistakeRows(attempts: [], questions: [question("q1")], version: .twoThousandTwentyFive)
        #expect(rows.isEmpty)
    }

    @Test func lastAssessmentIsMostRecentAttempt() {
        let attempts = [
            snapshot("q1", assessment: .again, daysAgo: 3),
            snapshot("q1", assessment: .gotIt, daysAgo: 1),
        ]
        let rows = buildMistakeRows(attempts: attempts, questions: [], version: .twoThousandTwentyFive)
        #expect(rows.first?.lastAssessment == .gotIt)
    }
}