import Foundation

public struct StudyAttemptSnapshot: Equatable {
    public let stableID: String
    public let testVersion: USCISTestVersion
    public let assessment: SelfAssessment?
    public let wasCorrect: Bool?
    public let answeredAt: Date
    /// Leitner box this result left the card in (1...`LeitnerScheduler.maxBox`). nil when the
    /// card has no self-assessment history (unanswered). Kept optional so callers that build a
    /// snapshot without box context still compile.
    public let boxLevel: Int?

    /// Backward-compatible initializer for study attempts (correctness lives in `assessment`).
    public init(
        stableID: String,
        testVersion: USCISTestVersion,
        assessment: SelfAssessment?,
        answeredAt: Date,
        boxLevel: Int? = nil
    ) {
        self.stableID = stableID
        self.testVersion = testVersion
        self.assessment = assessment
        self.wasCorrect = nil
        self.answeredAt = answeredAt
        self.boxLevel = boxLevel
    }

    /// Full initializer carrying the mock-test correctness flag.
    public init(
        stableID: String,
        testVersion: USCISTestVersion,
        assessment: SelfAssessment?,
        wasCorrect: Bool?,
        answeredAt: Date,
        boxLevel: Int? = nil
    ) {
        self.stableID = stableID
        self.testVersion = testVersion
        self.assessment = assessment
        self.wasCorrect = wasCorrect
        self.answeredAt = answeredAt
        self.boxLevel = boxLevel
    }
}

public struct MasteryBreakdown: Equatable {
    public let mastered: Int
    public let due: Int
    public let unseen: Int

    public init(mastered: Int, due: Int, unseen: Int) {
        self.mastered = mastered
        self.due = due
        self.unseen = unseen
    }
}

/// Per-topic coverage for a single test version. `accuracy` is nil when the topic has no
/// attempts; otherwise it is the fraction of correct attempts over all attempts on the topic.
public struct TopicCoverage: Equatable {
    public let topic: String
    public let mastered: Int
    public let due: Int
    public let unseen: Int
    public let accuracy: Double?

    public init(topic: String, mastered: Int, due: Int, unseen: Int, accuracy: Double?) {
        self.topic = topic
        self.mastered = mastered
        self.due = due
        self.unseen = unseen
        self.accuracy = accuracy
    }
}

public enum StudyProgressMetrics {
    public static func reviewedToday(
        attempts: [StudyAttemptSnapshot],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        attempts.filter { calendar.isDate($0.answeredAt, inSameDayAs: now) }.count
    }

    /// Distinct questions reviewed today (one count per `stableID`), so re-reviewing the same
    /// question does not inflate the daily-progress ring.
    public static func distinctReviewedToday(
        attempts: [StudyAttemptSnapshot],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        Set(attempts.filter { calendar.isDate($0.answeredAt, inSameDayAs: now) }.map(\.stableID)).count
    }

    public static func coverage(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion
    ) -> Set<String> {
        Set(attempts.filter { $0.testVersion == version }.map(\.stableID))
    }

    /// Scheduler-based DUE count for the active version: unseen cards first (max urgency), then
    /// seen cards most-overdue-first. This is the single app-wide "due" definition, so Home's
    /// "Due next" matches the Study tab's due number. `questions` (the version's bank) is required
    /// to run the scheduler; pass it from the view layer.
    public static func dueCount(
        attempts: [StudyAttemptSnapshot],
        configuration: TestConfiguration,
        questions: [QuestionContent] = []
    ) -> Int {
        guard !questions.isEmpty else { return 0 }
        let versionAttempts = attempts.filter { $0.testVersion == configuration.version }
        return Set(SpacedRepetitionScheduler.dueCards(
            questions: questions,
            attempts: versionAttempts,
            version: configuration.version
        ).map(\.stableID)).count
    }

    public static func coveredCount(
        attempts: [StudyAttemptSnapshot],
        configuration: TestConfiguration
    ) -> Int {
        coverage(attempts: attempts, for: configuration.version).count
    }

    public static func readinessPercentage(
        attempts: [StudyAttemptSnapshot],
        configuration: TestConfiguration
    ) -> Double? {
       let bank = configuration.questionBankCount
        guard bank > 0 else { return nil }
        return Double(coveredCount(attempts: attempts, configuration: configuration)) / Double(bank)
    }

    public static func masteryBreakdown(
        attempts: [StudyAttemptSnapshot],
        configuration: TestConfiguration
    ) -> MasteryBreakdown {
        let versionAttempts = attempts.filter { $0.testVersion == configuration.version }
        let answeredIDs = Set(versionAttempts.map(\.stableID))
        let unseen = max(0, configuration.questionBankCount - answeredIDs.count)

        var mastered = 0
        for stableID in answeredIDs {
            let latest = versionAttempts
                .filter { $0.stableID == stableID }
                .max { $0.answeredAt < $1.answeredAt }
            if latest?.assessment == .gotIt {
                mastered += 1
            }
        }
        let due = answeredIDs.count - mastered
        return MasteryBreakdown(mastered: mastered, due: due, unseen: unseen)
    }

    /// Whether an attempt counts as correct for every accuracy surface. Only a mock-test result
    /// (`wasCorrect == true`) is accuracy; a self-assessment `.gotIt` never is. Self-assessment
    /// stays labeled as such elsewhere (e.g. the "Got it" rate), never presented as accuracy.
    public static func isCorrect(_ attempt: StudyAttemptSnapshot) -> Bool {
        attempt.wasCorrect == true
    }

    /// Correct / last-N accuracy for a single card, or nil when the card has no determinate
    /// correctness signal in its history (every attempt is self-assessed only).
    ///
    /// The single app-wide per-card accuracy definition: only mock-test attempts (`wasCorrect`
    /// non-nil) enter the window, so flashcard practice never dilutes or fakes an accuracy number.
    /// Shared by `ProgressAnalytics` (weak spots, needs-care) and `ReviewDeckBuilder` (manual
    /// "Low accuracy" scope) so the two surfaces can never drift apart.
    public static func perCardAccuracy(_ attempts: [StudyAttemptSnapshot], lastN: Int) -> Double? {
        let graded = attempts.filter { $0.wasCorrect != nil }
        let ordered = graded.sorted { $0.answeredAt > $1.answeredAt }.prefix(lastN)
        guard !ordered.isEmpty else { return nil }
        let correct = ordered.filter { isCorrect($0) }.count
        return Double(correct) / Double(ordered.count)
    }

    /// Per-topic coverage + accuracy for a single test version.
    ///
    /// `topicIndex` maps every stableID of the *version* to its topic and is resolved once by
    /// the content layer; keeping it as an injected parameter keeps this function pure,
    /// SwiftData-free, and unit-testable (no bank loading in the domain layer). Topics are
    /// emitted in first-appearance order so callers get deterministic output.
    public static func coverageByTopic(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion,
        topicIndex: [String: String]
    ) -> [TopicCoverage] {
        // Total question count per topic comes from the content-layer index. Iterating in
        // first-appearance order keeps the output ordering deterministic below.
        var totalByTopic: [String: Int] = [:]
        for topic in topicIndex.values {
            totalByTopic[topic, default: 0] += 1
        }

        let versionAttempts = attempts.filter { $0.testVersion == version }
        let mapped = versionAttempts.compactMap { attempt -> (StudyAttemptSnapshot, String)? in
            guard let topic = topicIndex[attempt.stableID] else { return nil }
            return (attempt, topic)
        }
        let grouped = Dictionary(grouping: mapped, by: { $0.1 })

        return totalByTopic.keys.map { topic in
            let attemptsInTopic = grouped[topic] ?? []
            let attemptedIDs = Set(attemptsInTopic.map(\.0.stableID))
            let unseen = max(0, (totalByTopic[topic] ?? 0) - attemptedIDs.count)

            // Accuracy is mock-test-only: a topic whose attempts are all self-assessed has no
            // determinate signal and reports nil (rendered as "—"), never a fake 0%.
            let correctAttempts = attemptsInTopic.filter { isCorrect($0.0) }.count
            let hasGradedSignal = attemptsInTopic.contains { $0.0.wasCorrect != nil }
            let accuracy: Double? = {
                guard !attemptsInTopic.isEmpty, hasGradedSignal else { return nil }
                return Double(correctAttempts) / Double(attemptsInTopic.count)
            }()

            var mastered = 0
            for stableID in attemptedIDs {
                let latest = attemptsInTopic
                    .filter { $0.0.stableID == stableID }
                    .max { $0.0.answeredAt < $1.0.answeredAt }
                if let latest, isCorrect(latest.0) { mastered += 1 }
            }
            let due = attemptedIDs.count - mastered

            return TopicCoverage(
                topic: topic,
                mastered: mastered,
                due: due,
                unseen: unseen,
                accuracy: accuracy
            )
        }
    }

    public static func gotItRate(
        attempts: [StudyAttemptSnapshot],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Double? {
        let today = attempts.filter { calendar.isDate($0.answeredAt, inSameDayAs: now) }
        let selfAssessed = today.filter { $0.assessment != nil }
        guard selfAssessed.count > 0 else { return nil }
        let gotIt = selfAssessed.filter { $0.assessment == .gotIt }.count
        return Double(gotIt) / Double(selfAssessed.count)
    }

    public static func streak(
        attempts: [StudyAttemptSnapshot],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let activeDays = Set(attempts.map { calendar.startOfDay(for: $0.answeredAt) })
        guard !activeDays.isEmpty else { return 0 }

        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        guard (activeDays.contains(today) || activeDays.contains(yesterday)) else { return 0 }
        let start = activeDays.contains(today) ? today : yesterday

        var streak = 1
        var day = start
        while let previous = calendar.date(byAdding: .day, value: -1, to: day),
              activeDays.contains(previous) {
            streak += 1
            day = previous
        }
        return streak
    }
}
