import Foundation

// Post-mock-test review window (odd/tasks/mock-test-review-window-ios.md, S1-S3):
// derives one row per question the learner actually faced from a completed
// MockTestState — answered questions keep their recorded response and verdict,
// skipped questions carry no user response; questions never reached (early
// pass/fail leaves the deck tail untouched) are excluded (S2).
//
// S3: incorrect rows carry the correct answer — the resolved official-answer
// variants when the caller supplies them (the session grades against the
// effective question: downloaded/override variants), otherwise the stored bank
// variants. The builder is pure: no storage, no wall clock.
//
// F2 (odd/tasks/mock-review-explanations-ios.md, S1): incorrect rows also carry the
// question's bank-attached explanation (question.explanation); correct and skipped
// rows carry nil. Still pure — the bank loader attaches explanations at load time.
//
// Port of the Web semantics (SwiftCitizen-Web
// packages/core/src/mock-test-review.ts); deck order IS answer order, so
// filtering the deck to the faced questions preserves the order the learner
// met them in.

/// Review-list verdict per faced question (S2/S5: the UI marks these with text
/// labels, never color alone).
public enum MockTestReviewOutcome: Equatable {
    case correct
    case incorrect
    case skipped
}

/// One review-list row. `userResponse` is nil for skipped questions;
/// `correctAnswer` (accepted answer variants) is present on correct and incorrect
/// rows (owner review 2026-10-03, parity with web S1: «es mejor mostrar todo»);
public struct MockTestReviewRow: Equatable, Identifiable {
    public let stableID: String
    public let questionText: String
    public let outcome: MockTestReviewOutcome
    /// The response the learner gave; nil for skipped questions.
    public let userResponse: String?
    /// The correct answer (accepted answer variants); nil on correct/skipped rows.
    public let correctAnswer: [String]?
    /// F2 (S1): the question's bank-attached explanation; incorrect rows only,
    /// nil when the question carries none.
    public let explanation: String?

    public init(
        stableID: String,
        questionText: String,
        outcome: MockTestReviewOutcome,
        userResponse: String?,
        correctAnswer: [String]?,
        explanation: String? = nil
    ) {
        self.stableID = stableID
        self.questionText = questionText
        self.outcome = outcome
        self.userResponse = userResponse
        self.correctAnswer = correctAnswer
        self.explanation = explanation
    }

    public var id: String { stableID }
}

/// Maps a `MockTestState` to review rows for every question the learner faced
/// (answered or skipped), in the order they were faced.
///
/// `resolveCorrectAnswer` optionally supplies the effective accepted-answer
/// variants per question (the session resolved one for grading); when omitted
/// or not consulted, the stored bank variants are used. The resolver is
/// consulted for incorrect rows only — correct and skipped rows never carry a
/// correct answer (S3).
///
/// A question answered AND then skipped (skip is offered only after an
/// incorrect review) keeps its answered row — the learner did respond. The
/// verdict comes from the recorded `MockTestAnswer.isCorrect` (authoritative,
/// graded at record time); the builder never re-grades (J3).
public func buildMockTestReviewRows(
    state: MockTestState,
    resolveCorrectAnswer: ((QuestionContent) -> [String])? = nil
) -> [MockTestReviewRow] {
    var answerByID: [String: MockTestAnswer] = [:]
    for answer in state.answers {
        answerByID[answer.questionStableID] = answer
    }
    let skippedByID = Set(state.skippedIDs)

    var rows: [MockTestReviewRow] = []
    rows.reserveCapacity(state.questions.count)
    // Deck order IS answer order: answers and skips advance currentIndex
    // monotonically, so filtering the deck to the faced questions preserves the
    // order the learner met them in — and excludes questions never reached.
    for question in state.questions {
        if let answer = answerByID[question.stableID] {
            rows.append(
                MockTestReviewRow(
                    stableID: question.stableID,
                    questionText: question.officialQuestion,
                    outcome: answer.isCorrect ? .correct : .incorrect,
                    userResponse: answer.response,
                    correctAnswer: resolveCorrectAnswer?(question) ?? question.acceptedAnswerVariants,
                    explanation: answer.isCorrect ? nil : question.explanation
                ))
        } else if skippedByID.contains(question.stableID) {
            rows.append(
                MockTestReviewRow(
                    stableID: question.stableID,
                    questionText: question.officialQuestion,
                    outcome: .skipped,
                    userResponse: nil,
                    correctAnswer: nil,
                    explanation: nil
                ))
        }
    }
    return rows
}
