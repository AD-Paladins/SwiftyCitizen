import Foundation

/// Pure analytics for the Progress tab "Diagnostic Mirror".
///
/// Operates on `[StudyAttemptSnapshot]`, `TestConfiguration`, and plain inputs. No SwiftUI, no
/// SwiftData, no bank loading — this mirrors the existing `StudyProgressMetrics` pattern so every
/// function stays unit-testable in isolation. All time-dependent functions are deterministic via
/// `now` / `calendar` parameters.
///
/// The "Predicted Pass Rate" is explicitly a study-aid heuristic (never an official passing score)
/// — see `passRate`.
public enum ProgressAnalytics {

    /// Three-head mastery row for the Diagnostic Mirror: Graduated / In Review / Needs Care.
    public struct Buckets: Equatable {
        public let graduated: Int
        public let inReview: Int
        public let needsCare: Int

        public init(graduated: Int, inReview: Int, needsCare: Int) {
            self.graduated = graduated
            self.inReview = inReview
            self.needsCare = needsCare
        }
    }

    /// A single point on the weekly accuracy trajectory chart.
    public struct WeekPoint: Equatable {
        public let weekStart: Date
        public let accuracy: Double?
        public let attempts: Int
    }

    /// One weak card to drill, mapped to its topic.
    public struct WeakSpot: Equatable {
        public let stableID: String
        public let topic: String
        public let accuracy: Double?
        public let lastAssessment: SelfAssessment?

        public init(
            stableID: String,
            topic: String,
            accuracy: Double?,
            lastAssessment: SelfAssessment?
        ) {
            self.stableID = stableID
            self.topic = topic
            self.accuracy = accuracy
            self.lastAssessment = lastAssessment
        }
    }

    /// Cards whose latest assessment is `.gotIt` **and** `boxLevel >= 4` — multi-interval mastery,
    /// i.e. ready for oral-exam pace (the design's definition of "graduated").
    public static func graduatedCount(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion
    ) -> Int {
        let versionAttempts = attempts.filter { $0.testVersion == version }
        var graduated = Set<String>()
        for stableID in Set(versionAttempts.map(\.stableID)) {
            guard let latest = latestAttempt(versionAttempts, for: stableID) else { continue }
            if latest.assessment == .gotIt, (latest.boxLevel ?? 0) >= 4 {
                graduated.insert(stableID)
            }
        }
        return graduated.count
    }

    /// Predicted pass rate (`0...1`) — a documented heuristic over coverage + overall accuracy.
    ///
    /// `passRate = 0.6 * coverageMastered + 0.4 * overallAccuracy`, where `coverageMastered` is the
    /// fraction of the bank that has reached graduated mastery and `overallAccuracy` is the fraction
    /// of correct attempts across the version. Bounded to `0...1`. Labeled "predicted" — never an
    /// official passing score. Returns nil only when the bank count is 0.
    public static func passRate(
        attempts: [StudyAttemptSnapshot],
        for configuration: TestConfiguration,
        now: Date = .now
    ) -> Double? {
        let bank = configuration.questionBankCount
        guard bank > 0 else { return nil }

        let versionAttempts = attempts.filter { $0.testVersion == configuration.version }
        let graduated = graduatedCount(attempts: versionAttempts, for: configuration.version)
        let coverageMastered = Double(graduated) / Double(bank)

        let overallAccuracy = ProgressAnalytics.overallAccuracy(attempts: versionAttempts, for: configuration.version) ?? 0

        return clamp(0.6 * coverageMastered + 0.4 * overallAccuracy)
    }

    /// Overall accuracy (`correct` / `total` attempts) for a version — the learner's true accuracy
    /// across every attempt (mock + practice), not a heuristic. nil when there are no attempts.
    ///
    /// Mirrors `accuracyByDomain`'s definition (a mock-test result is the only "correct" signal; a
    /// self-assessment `.gotIt` never is) so the headline number stays consistent with each topic's
    /// row. Extracted from `passRate` so both share one definition.
    public static func overallAccuracy(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion
    ) -> Double? {
        let versionAttempts = attempts.filter { $0.testVersion == version }
        guard !versionAttempts.isEmpty else { return nil }
        let correct = versionAttempts.filter { StudyProgressMetrics.isCorrect($0) }.count
        return Double(correct) / Double(versionAttempts.count)
    }

    /// Change in predicted pass rate between the previous ISO week and the current one (`now`'s
    /// week). Returns nil when attempts do not span both weeks (can't form a delta).
    public static func passRateWeeklyDelta(
        attempts: [StudyAttemptSnapshot],
        for configuration: TestConfiguration,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Double? {
        let iso = isoCalendar()
        let currentStart = weekStart(for: now)
        let priorStart = iso.date(byAdding: .day, value: -7, to: currentStart)!
        let currentEnd = iso.date(byAdding: .day, value: 7, to: currentStart)!

        let thisWeekAttempts = attempts.filter { $0.answeredAt >= currentStart && $0.answeredAt < currentEnd }
        let priorWeekAttempts = attempts.filter { $0.answeredAt >= priorStart && $0.answeredAt < currentStart }
        guard !thisWeekAttempts.isEmpty, !priorWeekAttempts.isEmpty else { return nil }

        let thisWeek = passRate(attempts: thisWeekAttempts, for: configuration, now: now)
        let priorWeek = passRate(attempts: priorWeekAttempts, for: configuration, now: now)
        guard let thisWeek, let priorWeek else { return nil }
        return clamp(thisWeek - priorWeek)
    }

    /// Mastery buckets for the three-head row.
    ///
    /// - `graduated`: distinct cards whose latest assessment is `.gotIt` and `boxLevel >= 4`.
    /// - `inReview`: scheduler-due distinct cards that are seen (already attempted) and NOT
    ///   graduated (`seen-due − graduated`, min 0). Truly-unseen cards are never absorbed here.
    /// - `needsCare`: distinct bank questions that are unseen (never attempted) OR whose latest
    ///   state is `.again` / low accuracy — so the "unseen or low accuracy" label is true.
    ///
    /// The scheduler needs the question bank to compute due cards, so `questions` is optional and
    /// defaults to `[]`. Without it, `inReview` cannot run the scheduler (0) and `needsCare` cannot
    /// detect unseen cards; pass the version's bank in for both.
    public static func buckets(
        attempts: [StudyAttemptSnapshot],
        for configuration: TestConfiguration,
        questions: [QuestionContent] = []
    ) -> Buckets {
        let versionAttempts = attempts.filter { $0.testVersion == configuration.version }
        let graduated = graduatedCount(attempts: versionAttempts, for: configuration.version)

        let attemptedIDs = Set(versionAttempts.map(\.stableID))
        let dueIDs: Set<String> = questions.isEmpty
            ? []
            : Set(SpacedRepetitionScheduler.dueCards(
                questions: questions,
                attempts: versionAttempts,
                version: configuration.version
            ).map(\.stableID))
        // In Review is actually-due AND seen; unseen cards never get absorbed into it.
        let unseenIDs = Set(questions.map(\.stableID)).subtracting(attemptedIDs)
        let inReview = max(0, dueIDs.subtracting(unseenIDs).count - graduated)

        return Buckets(
            graduated: graduated,
            inReview: inReview,
            needsCare: needsCareCount(questions: questions, versionAttempts: versionAttempts)
        )
    }

    /// Whether coverage meets the version's passing fraction. True only when the bank is non-empty
    /// and `readinessPercentage` (covered / bank) is at or above `TestConfiguration.passingPercentage`.
    public static func standardMet(
        attempts: [StudyAttemptSnapshot],
        for configuration: TestConfiguration
    ) -> Bool {
        guard configuration.questionBankCount > 0,
              let readiness = StudyProgressMetrics.readinessPercentage(attempts: attempts, configuration: configuration),
              let passing = configuration.passingPercentage else {
            return false
        }
        return readiness >= passing
    }

    /// Per-topic accuracy for a single version, in first-appearance order.
    ///
    /// Every topic present in `topicIndex` is emitted (matching `coverageByTopic`); topics with no
    /// attempts report `accuracy == nil` and `count == 0`. Accuracy is correct / total per topic.
    public static func accuracyByDomain(
        attempts: [StudyAttemptSnapshot],
        topicIndex: [String: String],
        for version: USCISTestVersion
    ) -> [(topic: String, accuracy: Double?, count: Int)] {
        let versionAttempts = attempts.filter { $0.testVersion == version }

        // Unique topics in first-appearance order across the version's attempts — deterministic.
        // `Dictionary.values` iteration order is unspecified in Swift, so deriving order from the
        // (deterministic) attempts sequence keeps output stable regardless of topicIndex layout.
        // A topic can map from several stableIDs.
        var order: [String] = []
        var seen = Set<String>()
        for attempt in versionAttempts {
            guard let topic = topicIndex[attempt.stableID], seen.insert(topic).inserted else { continue }
            order.append(topic)
        }

        return order.map { topic in
            let attemptsInTopic = versionAttempts.filter { topicIndex[$0.stableID] == topic }
            // Mock-test-only accuracy: a topic with only self-assessed attempts has no
            // determinate signal and reports nil (rendered as "—"), never a fake 0%.
            let correct = attemptsInTopic.filter { StudyProgressMetrics.isCorrect($0) }.count
            let hasGradedSignal = attemptsInTopic.contains { $0.wasCorrect != nil }
            let accuracy: Double? = {
                guard !attemptsInTopic.isEmpty, hasGradedSignal else { return nil }
                return Double(correct) / Double(attemptsInTopic.count)
            }()
            // "N of M" counts distinct questions seen, never attempt count, so it can never exceed M.
            let distinctSeen = Set(attemptsInTopic.map(\.stableID)).count
            return (topic, accuracy, distinctSeen)
        }
    }

    /// The lowest-accuracy attempted cards for a version, mapped to their topic.
    ///
    /// Per-card accuracy is correct / last-N mock-test attempts (default 5). Cards with no
    /// mock-test history have no determinate correctness signal and are excluded; the rest sort
    /// ascending by accuracy and take up to `limit`.
    public static func weakSpots(
        attempts: [StudyAttemptSnapshot],
        questions: [QuestionContent],
        version: USCISTestVersion,
        limit: Int = 8
    ) -> [WeakSpot] {
        let versionAttempts = attempts.filter { $0.testVersion == version }
        let topicByID = Dictionary(questions.map { ($0.stableID, $0.topic) }, uniquingKeysWith: { first, _ in first })

        var spots: [WeakSpot] = []
        for (stableID, cardAttempts) in Dictionary(grouping: versionAttempts, by: \.stableID) {
            guard let accuracy = perCardAccuracy(cardAttempts, lastN: 5) else { continue }
            let latest = cardAttempts.max { $0.answeredAt < $1.answeredAt }
            spots.append(
                WeakSpot(
                    stableID: stableID,
                    topic: topicByID[stableID] ?? "",
                    accuracy: accuracy,
                    lastAssessment: latest?.assessment
                )
            )
        }

        spots.sort { left, right in
            if let a = left.accuracy, let b = right.accuracy {
                return a != b ? a < b : left.stableID < right.stableID
            }
            return left.stableID < right.stableID
        }
        return Array(spots.prefix(limit))
    }

    /// Weekly accuracy over the last `weeks` ISO weeks (oldest first). Accuracy is correct / total
    /// per week and nil when the week has no attempts. Scoped to `version` — other-version attempts
    /// do not bleed into the trajectory after a config change.
    public static func accuracyByWeek(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion,
        weeks: Int = 4,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [WeekPoint] {
        let iso = isoCalendar()
        let isoStart = weekStart(for: now)
        let versionAttempts = attempts.filter { $0.testVersion == version }

        var points: [WeekPoint] = []
        for offset in (0..<weeks).reversed() {
            let weekStart = iso.date(byAdding: .day, value: -7 * offset, to: isoStart)!
            let weekEnd = iso.date(byAdding: .day, value: 7, to: weekStart)!
            let inWeek = versionAttempts.filter { $0.answeredAt >= weekStart && $0.answeredAt < weekEnd }
            let correct = inWeek.filter { StudyProgressMetrics.isCorrect($0) }.count
            let accuracy = inWeek.isEmpty ? nil : Double(correct) / Double(inWeek.count)
            points.append(WeekPoint(weekStart: weekStart, accuracy: accuracy, attempts: inWeek.count))
        }
        return points
    }

    /// Direction of overall accuracy between two consecutive windows — prior (`windowDays` before
    /// `recentStart`) versus recent (`recentStart`..`now`). Used by the Accuracy Breakdown header to
    /// say whether the learner is improving.
    public enum AccuracyTrend: Equatable {
        case rising, flat, falling, unknown
    }

    /// Overall accuracy trend between two consecutive windows (prior vs recent). `.unknown` when
    /// either window has no attempts (can't form a delta). A small deadband keeps sub-3% swings
    /// reading as flat rather than chattering — revisit if accuracy bands become a shared constant.
    public static func accuracyTrend(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion,
        windowDays: Int = 14,
        now: Date = .now
    ) -> AccuracyTrend {
        let versionAttempts = attempts.filter { $0.testVersion == version }
        let day = 86_400
        let recentStart = now.addingTimeInterval(-Double(windowDays) * Double(day))
        let priorStart = now.addingTimeInterval(-Double(2 * windowDays) * Double(day))
        let recent = versionAttempts.filter { $0.answeredAt >= recentStart && $0.answeredAt <= now }
        let prior = versionAttempts.filter { $0.answeredAt >= priorStart && $0.answeredAt < recentStart }
        guard !recent.isEmpty, !prior.isEmpty else { return .unknown }
        let delta = (overallAccuracy(attempts: recent, for: version) ?? 0)
            - (overallAccuracy(attempts: prior, for: version) ?? 0)
        if delta > 0.03 { return .rising }
        if delta < -0.03 { return .falling }
        return .flat
    }

    /// Fraction of distinct attempted cards that are mastered (latest `.gotIt`) **and** whose latest
    /// attempt is more than `horizonDays` before `now`. nil when there are no attempted cards.
    /// Scoped to `version` — other-version attempts are excluded.
    public static func retentionStability(
        attempts: [StudyAttemptSnapshot],
        for version: USCISTestVersion,
        horizonDays: Int = 5,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Double? {
        let cutoff = calendar.date(byAdding: .day, value: -horizonDays, to: now)!
        let versionAttempts = attempts.filter { $0.testVersion == version }
        var attemptedIDs = Set<String>()
        var masteredOld = 0

        for stableID in Set(versionAttempts.map(\.stableID)) {
            guard let latest = latestAttempt(versionAttempts, for: stableID) else { continue }
            attemptedIDs.insert(stableID)
            if latest.assessment == .gotIt, latest.answeredAt < cutoff {
                masteredOld += 1
            }
        }
        guard !attemptedIDs.isEmpty else { return nil }
        return Double(masteredOld) / Double(attemptedIDs.count)
    }

    /// Short (<=2 sentence) conditional heuristic over retention, weekly trend, and pass rate.
    public static func recommendation(
        attempts: [StudyAttemptSnapshot],
        for configuration: TestConfiguration
    ) -> String {
        let pass = passRate(attempts: attempts, for: configuration)
        let retention = retentionStability(attempts: attempts, for: configuration.version)
        let trend = passRateWeeklyDelta(attempts: attempts, for: configuration)

        if pass == nil {
            return "Keep answering questions to build a predicted pass rate — not enough history yet."
        }

        var sentences: [String] = []
        if let retention {
            sentences.append(
                retention >= 0.5
                    ? "Retention is steady, so your learned cards are sticking."
                    : "Retention is thin, so review older cards before they fade."
            )
        }
        if let trend {
            sentences.append(
                trend > 0
                    ? "Your predicted pass rate is climbing week over week."
                    : trend < 0
                        ? "Your predicted pass rate dipped last week — focus on the cards due today."
                        : "Your predicted pass rate is flat — a targeted drill will move it."
            )
        }
        if sentences.isEmpty {
            return "Predicted pass rate is in — keep practicing to push it higher."
        }
        return sentences.joined(separator: " ")
    }

    // MARK: - Helpers

    /// Latest attempt for a card (max `answeredAt`), or nil when the card has none.
    public static func latestAttempt(
        _ attempts: [StudyAttemptSnapshot],
        for stableID: String
    ) -> StudyAttemptSnapshot? {
        attempts.filter { $0.stableID == stableID }.max { $0.answeredAt < $1.answeredAt }
    }

    /// Correct / last-N accuracy for a card, or nil when the card has no determinate correctness
    /// signal (no mock-test attempts). Delegates to the single shared definition in
    /// `StudyProgressMetrics.perCardAccuracy` so weak spots, needs-care, and the manual
    /// "Low accuracy" review scope can never drift apart.
    public static func perCardAccuracy(_ attempts: [StudyAttemptSnapshot], lastN: Int) -> Double? {
        StudyProgressMetrics.perCardAccuracy(attempts, lastN: lastN)
    }

    /// Distinct bank questions that are unseen (never attempted) or whose latest state is `.again` /
   /// low accuracy (below `lowAccuracyThreshold`, not mastered). `questions` supplies the bank so
   /// truly-unseen cards are counted, matching the bucket label.
    public static func needsCareCount(
        questions: [QuestionContent],
        versionAttempts: [StudyAttemptSnapshot]
    ) -> Int {
        let attemptedIDs = Set(versionAttempts.map(\.stableID))
        var needsCare = Set<String>()

        // Unseen: in the bank but never attempted.
        for card in questions {
            if !attemptedIDs.contains(card.stableID) {
                needsCare.insert(card.stableID)     // truly unseen — the label promises this
            }
        }

        for stableID in attemptedIDs {
            guard let latest = latestAttempt(versionAttempts, for: stableID) else { continue }

            if latest.boxLevel == nil {
                needsCare.insert(stableID)          // attempted but never graded into a box
                continue
            }
            if latest.assessment == .again {
                needsCare.insert(stableID)          // re-failed on the last attempt
                continue
            }
            if latest.assessment == .gotIt {
                continue                            // mastered-ish — not needs-care
            }

            // Latest is `.hard` or a wrong mock-test result: flag when the card's mock-test
            // accuracy is low. A card with no mock-test history has no accuracy signal (nil) and
            // is not flagged here — the scheduler's Due scope still surfaces it on its interval.
            let cardAccuracy = perCardAccuracy(
                versionAttempts.filter { $0.stableID == stableID },
                lastN: 5
            )
            if let cardAccuracy, cardAccuracy <= lowAccuracyThreshold {
                needsCare.insert(stableID)
            }
        }
        return needsCare.count
    }

    /// ISO-8601 week start (Monday) for `date`. Per the design spec, weeks are ISO regardless of the
    /// passed calendar's locale; the `calendar` parameter is retained for signature compatibility.
    public static func isoCalendar() -> Calendar {
        Calendar(identifier: .iso8601)
    }

    public static func weekStart(for date: Date) -> Date {
        let iso = isoCalendar()
        let startOfDay = iso.startOfDay(for: date)
        // `.weekday`: Sunday = 1 ... Saturday = 7 (Monday = 2), independent of locale.
        let weekday = iso.dateComponents([.weekday], from: startOfDay).weekday ?? 2
        let daysSinceMonday = (weekday - 2 + 7) % 7
        return iso.date(byAdding: .day, value: -daysSinceMonday, to: startOfDay)!
    }

    public static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    // ponytail: magic low-accuracy threshold; the design leaves "low accuracy" undefined. Revisit
    // if the UI accuracy bands (High / Needs review / Mastered) become a shared domain constant.
    public static let lowAccuracyThreshold = 0.5
}
