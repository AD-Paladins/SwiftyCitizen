import Foundation

// Persistent most-missed review window (odd/tasks/mistakes-view.md, issue #96, S1):
// one row per question the learner has actually missed, built from the same
// StudyAttemptSnapshot stream the Progress analytics use. Semantics: a mistake is a
// graded-incorrect mock attempt (wasCorrect == false) or a self-assessed "again"
// study attempt (assessment == .again); snapshots with no outcome signal (unanswered)
// never count. This is deliberately explicit rather than reusing
// StudyProgressMetrics.isCorrect: that predicate is mock-only (wasCorrect == true) by
// design so flashcard practice never dilutes accuracy numbers
// (StudyProgressMetrics.swift:169-172), while this window must cover BOTH surfaces.
//
// The builder is pure: no storage, no wall clock, no bank loading — callers inject the
// bank questions for text/topic, mirroring buildMockTestReviewRows (MockTestReview.swift).

/// One row of the most-missed review list. Hashable so the mistakes view can use rows
/// as `navigationDestination(item:)` bindings (odd/tasks/mistakes-view.md, T2).
public struct MistakeRow: Equatable, Identifiable, Hashable {
    public let stableID: String
    /// Bank question text; falls back to the raw stableID when the bank lacks the card.
    public let questionText: String
    public let topic: String
    /// Fraction of the card's answered attempts (this version) that were mistakes, 0...1.
    public let failureRate: Double
    /// How many of the card's answered attempts were mistakes.
    public let mistakeCount: Int
    /// The most recent answered attempt's self-assessment, if any (mirrors WeakSpot).
    public let lastAssessment: SelfAssessment?

    public var id: String { stableID }

    public init(
        stableID: String,
        questionText: String,
        topic: String,
        failureRate: Double,
        mistakeCount: Int,
        lastAssessment: SelfAssessment?
    ) {
        self.stableID = stableID
        self.questionText = questionText
        self.topic = topic
        self.failureRate = failureRate
        self.mistakeCount = mistakeCount
        self.lastAssessment = lastAssessment
    }
}

/// Builds the most-missed rows for one test version: every card with at least one
/// mistake, ordered by mistake count (desc), then failure rate (desc), then stableID
/// (asc) so the output is deterministic. Returns an empty array when nothing was missed.
public func buildMistakeRows(
    attempts: [StudyAttemptSnapshot],
    questions: [QuestionContent],
    version: USCISTestVersion
) -> [MistakeRow] {
    let versionAttempts = attempts.filter { $0.testVersion == version }
    let questionByID = Dictionary(questions.map { ($0.stableID, $0) }, uniquingKeysWith: { first, _ in first })

    var rows: [MistakeRow] = []
    for (stableID, cardAttempts) in Dictionary(grouping: versionAttempts, by: \.stableID) {
        // Only attempts carrying an outcome signal count; unanswered snapshots are noise.
        let answered = cardAttempts.filter { $0.wasCorrect != nil || $0.assessment != nil }
        let mistakes = answered.filter { $0.wasCorrect == false || $0.assessment == .again }
        guard !mistakes.isEmpty else { continue }
        let latest = answered.max { $0.answeredAt < $1.answeredAt }
        let question = questionByID[stableID]
        rows.append(
            MistakeRow(
                stableID: stableID,
                questionText: question?.officialQuestion ?? stableID,
                topic: question?.topic ?? "",
                failureRate: Double(mistakes.count) / Double(answered.count),
                mistakeCount: mistakes.count,
                lastAssessment: latest?.assessment
            )
        )
    }
    rows.sort { left, right in
        if left.mistakeCount != right.mistakeCount { return left.mistakeCount > right.mistakeCount }
        if left.failureRate != right.failureRate { return left.failureRate > right.failureRate }
        return left.stableID < right.stableID
    }
    return rows
}