import Foundation
import SwiftyCitizenCore
import SwiftyCitizenNetworking

/// Row model for the manual-answers management screen (official-answers-visibility, S5):
/// the manageable questions of the loaded bank with the source of their current effective
/// answer. Pure (Foundation + domain + networking only); the view just renders rows.
enum OverrideManagement {

    enum Source: Equatable {
        /// A stored manual override is in effect.
        case override
        /// The downloaded snapshot resolves the question.
        case downloaded
        /// Neither applies: the official placeholder text is in effect.
        case placeholder
    }

    struct Row: Identifiable, Equatable {
        let stableID: String
        let questionText: String
        let source: Source
        let effectiveText: String
        let hasOverride: Bool
        var id: String { stableID }
    }

    /// Deterministic rows sorted by stableID: only questions the resolver maps AND that
    /// still show the official placeholder are manageable. Precedence mirrors
    /// `OfficialAnswerResolver.apply`: override wins over downloaded, which wins over
    /// placeholder.
    static func rows(
        bank: [QuestionContent],
        data: OfficialAnswersData?,
        jurisdictionCode: String?,
        overrides: [String: String]
    ) -> [Row] {
        bank
            .filter {
                OfficialAnswerResolver.fieldByStableID[$0.stableID] != nil
                    && OfficialAnswerResolver.isPlaceholder($0.acceptedAnswerVariants)
            }
            .sorted { $0.stableID < $1.stableID }
            .map { question in
                let key = OfficialAnswerResolver.overrideKey(
                    stableID: question.stableID,
                    testVersionRawValue: question.testVersion.rawValue
                )
                let stored = overrides[key]?.trimmingCharacters(in: .whitespacesAndNewlines)
                if let stored, !stored.isEmpty {
                    return Row(
                        stableID: question.stableID,
                        questionText: question.officialQuestion,
                        source: .override,
                        effectiveText: stored,
                        hasOverride: true
                    )
                }
                if let downloaded = OfficialAnswerResolver.downloadedVariants(
                    for: question.stableID,
                    testVersion: question.testVersion,
                    jurisdictionCode: jurisdictionCode,
                    data: data
                ) {
                    return Row(
                        stableID: question.stableID,
                        questionText: question.officialQuestion,
                        source: .downloaded,
                        effectiveText: downloaded.joined(separator: ", "),
                        hasOverride: false
                    )
                }
                return Row(
                    stableID: question.stableID,
                    questionText: question.officialQuestion,
                    source: .placeholder,
                    effectiveText: question.acceptedAnswerVariants.joined(separator: ", "),
                    hasOverride: false
                )
            }
    }
}
