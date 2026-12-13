//
//  GradedOnlyAccuracyTests.swift
//  SwiftyCitizenTests
//
//  Pins the shared "graded-only" accuracy semantics introduced during the
//  SwiftyCitizenCore integration (PR #30): only mock-test attempts
//  (`wasCorrect != nil`) carry a determinate correctness signal, so
//  flashcard-only history yields nil (rendered as "—"), never a fake 0%.
//  These tests guard the single shared definition in
//  `StudyProgressMetrics.perCardAccuracy` and every surface that delegates to
//  it (ProgressAnalytics weak spots / needs-care, ReviewDeckBuilder low-accuracy
//  scope) so the surfaces cannot drift apart silently.
//

import Foundation
import SwiftyCitizenCore
import Testing

struct GradedOnlyAccuracyTests {

    private let day: TimeInterval = 60 * 60 * 24
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    // MARK: shared definition — StudyProgressMetrics.perCardAccuracy

    @Test
    func perCardAccuracyIsNilForFlashcardOnlyHistory() {
        // Every attempt self-assessed only: no determinate signal → nil, never 0.0.
        let flashcardOnly = [
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now - 2 * day),
            snapshot(id: "a", assessment: .again, wasCorrect: nil, at: now - day),
        ]
        #expect(StudyProgressMetrics.perCardAccuracy(flashcardOnly, lastN: 5) == nil)
        #expect(StudyProgressMetrics.perCardAccuracy([], lastN: 5) == nil)
    }

    @Test
    func perCardAccuracyWindowIgnoresFlashcardAttempts() {
        // One graded wrong + two flashcard "Got it": accuracy is 0/1 = 0.0. Flashcard practice
        // must never dilute a graded number (old all-attempts window would have said 1/3).
        let mixed = [
            snapshot(id: "a", assessment: nil, wasCorrect: false, at: now - 2 * day),
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now - day),
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now),
        ]
        #expect(StudyProgressMetrics.perCardAccuracy(mixed, lastN: 5) == 0.0)

        // The last-N window takes the newest N *graded* attempts only; flashcards never occupy
        // window slots. Newest two graded: wrong, correct → 0.5 (not 1/3 over a graded+flashcard mix).
        let gradedPlusFlashcards = [
            snapshot(id: "a", assessment: nil, wasCorrect: true, at: now - 3 * day),
            snapshot(id: "a", assessment: nil, wasCorrect: false, at: now - 2 * day),
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now - day),
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now),
        ]
        #expect(StudyProgressMetrics.perCardAccuracy(gradedPlusFlashcards, lastN: 2) == 0.5)
    }

    // MARK: coverageByTopic (Accuracy Breakdown per topic)

    @Test
    func coverageByTopicAccuracyIsNilForSelfAssessedOnlyTopic() {
        // A topic whose attempts are all self-assessed has no graded signal: accuracy is nil
        // (rendered as "—"), never a fake 0%.
        let byTopic = StudyProgressMetrics.coverageByTopic(
            attempts: [
                snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now),
                snapshot(id: "a", assessment: .again, wasCorrect: nil, at: now - day),
            ],
            for: .twoThousandTwentyFive,
            topicIndex: ["a": "Government", "b": "Economy"]
        )

        let government = byTopic.first { $0.topic == "Government" }
        #expect(government?.accuracy == nil)
        #expect(government?.due == 1)  // coverage still counts self-assessed attempts
    }

    @Test
    func coverageByTopicAccuracyComputesOnceAnyGradedSignalExists() {
        // Mixed topic: any graded attempt unlocks the number. Current shared semantics count
        // every topic attempt in the denominator (1 graded correct of 2 attempts → 0.5); pinned
        // here so a future redefinition is a visible, deliberate test change.
        let byTopic = StudyProgressMetrics.coverageByTopic(
            attempts: [
                snapshot(id: "a", assessment: nil, wasCorrect: true, at: now),
                snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now - day),
            ],
            for: .twoThousandTwentyFive,
            topicIndex: ["a": "Government"]
        )

        let government = byTopic.first { $0.topic == "Government" }
        #expect(government?.accuracy == 0.5)
    }

    // MARK: ProgressAnalytics delegation

    @Test
    func progressAnalyticsPerCardAccuracyMatchesSharedDefinition() {
        // ProgressAnalytics delegates to the single shared definition; the delegation must not
        // reintroduce a divergent window (e.g. counting flashcard attempts).
        let flashcardOnly = [
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now)
        ]
        #expect(ProgressAnalytics.perCardAccuracy(flashcardOnly, lastN: 5) == nil)

        let mixed = [
            snapshot(id: "a", assessment: nil, wasCorrect: false, at: now - day),
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now),
        ]
        #expect(ProgressAnalytics.perCardAccuracy(mixed, lastN: 5) == 0.0)
    }

    @Test
    func weakSpotsExcludesFlashcardOnlyCardsAndUsesGradedWindow() {
        // "f" has flashcard-only history → no signal, excluded entirely (old semantics would
        // have ranked it at 0.0). "m" has mixed history → graded-only window gives 0.0 and it
        // ranks first. "g" is graded 1/1 → 1.0.
        let questions = [q(id: "f"), q(id: "m"), q(id: "g")]
        let attempts = [
            snapshot(id: "f", assessment: .gotIt, wasCorrect: nil, at: now - 2 * day),
            snapshot(id: "f", assessment: .again, wasCorrect: nil, at: now - day),
            snapshot(id: "m", assessment: nil, wasCorrect: false, at: now - 2 * day),
            snapshot(id: "m", assessment: .gotIt, wasCorrect: nil, at: now - day),
            snapshot(id: "g", assessment: nil, wasCorrect: true, at: now),
        ]

        let spots = ProgressAnalytics.weakSpots(
            attempts: attempts, questions: questions, version: .twoThousandTwentyFive)

        #expect(spots.map(\.stableID) == ["m", "g"])  // "f" excluded: no graded signal
        #expect(spots.first?.accuracy == 0.0)  // graded-only window, undiluted
        #expect(spots.last?.accuracy == 1.0)
    }

    @Test
    func needsCareSkipsHardCardsWithFlashcardOnlyHistory() {
        // New semantics: a `.hard` card with no mock-test history has no accuracy signal and is
        // not flagged (old semantics scored it 0.0 and flagged it). A graded low-accuracy card is
        // still flagged; unseen cards are still flagged.
        let questions = [q(id: "flashHard"), q(id: "gradedLow"), q(id: "unseen")]
        let attempts = [
            // Latest is .hard, history is self-assessed only → NOT flagged now.
            snapshot(
                id: "flashHard", assessment: .again, wasCorrect: nil, boxLevel: 1, at: now - 2 * day
            ),
            snapshot(
                id: "flashHard", assessment: .hard, wasCorrect: nil, boxLevel: 2, at: now - day),
            // Latest is .hard with graded 0/2 → flagged (0.0 <= 0.5).
            snapshot(
                id: "gradedLow", assessment: nil, wasCorrect: false, boxLevel: 2, at: now - 2 * day),
            snapshot(
                id: "gradedLow", assessment: .hard, wasCorrect: false, boxLevel: 2, at: now - day),
            // "unseen" never attempted → flagged as unseen.
        ]

        let count = ProgressAnalytics.needsCareCount(
            questions: questions, versionAttempts: attempts)
        #expect(count == 2)  // gradedLow (low graded accuracy) + unseen
    }

    // MARK: ReviewDeckBuilder

    @Test
    func reviewDeckBuilderPerCardAccuracyMatchesSharedDefinition() {
        let flashcardOnly = [
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now)
        ]
        #expect(ReviewDeckBuilder.perCardAccuracy(flashcardOnly, lastN: 5) == nil)

        let mixed = [
            snapshot(id: "a", assessment: nil, wasCorrect: false, at: now - day),
            snapshot(id: "a", assessment: .gotIt, wasCorrect: nil, at: now),
        ]
        #expect(ReviewDeckBuilder.perCardAccuracy(mixed, lastN: 5) == 0.0)
        // Both surfaces must agree exactly — they delegate to one definition.
        #expect(
            ReviewDeckBuilder.perCardAccuracy(mixed, lastN: 5)
                == StudyProgressMetrics.perCardAccuracy(mixed, lastN: 5))
    }

    @Test
    func lowAccuracyFallbackExcludesSelfAssessedOnlyCards() {
        // "Low accuracy" means measured low, not "never mock-tested": a flashcard-only card with
        // a `.again` self-assessment is excluded (old semantics scored it 0.0 and included it),
        // while a graded 0/1 card is included and a graded 1/1 card is excluded.
        let questions = [q(id: "flashAgain"), q(id: "gradedLow"), q(id: "gradedHigh")]
        let attempts = [
            snapshot(id: "flashAgain", assessment: .again, wasCorrect: nil, at: now - day),
            snapshot(id: "gradedLow", assessment: nil, wasCorrect: false, at: now - day),
            snapshot(id: "gradedHigh", assessment: nil, wasCorrect: true, at: now - day),
        ]

        let deck = ReviewDeckBuilder.build(
            questions: questions, attempts: attempts, scope: .lowAccuracy)
        #expect(deck.map(\.stableID) == ["gradedLow"])
    }

    // MARK: - Helpers

    private func snapshot(
        id: String,
        assessment: SelfAssessment? = nil,
        wasCorrect: Bool? = nil,
        boxLevel: Int? = nil,
        at date: Date,
        version: USCISTestVersion = .twoThousandTwentyFive
    ) -> StudyAttemptSnapshot {
        StudyAttemptSnapshot(
            stableID: id,
            testVersion: version,
            assessment: assessment,
            wasCorrect: wasCorrect,
            answeredAt: date,
            boxLevel: boxLevel
        )
    }

    private func q(id: String) -> QuestionContent {
        QuestionContent(
            stableID: id,
            testVersion: .twoThousandTwentyFive,
            officialQuestion: "What is the question?",
            acceptedAnswerVariants: ["An answer"],
            answerCardinality: .exactly(1),
            topic: "Government",
            sourceURL: URL(string: "https://www.uscis.gov")!,
            sourceRevision: "2025-09-10",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: false,
            isSixtyFiveTwentyQuestion: false
        )
    }
}
