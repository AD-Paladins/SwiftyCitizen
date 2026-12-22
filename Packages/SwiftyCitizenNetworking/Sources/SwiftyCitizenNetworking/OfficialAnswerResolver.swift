import Foundation
import SwiftyCitizenCore

/// A schema-v1 field a placeholder question can resolve from (spec S5/T2).
public enum OfficialAnswerField {
    case president
    case vicePresident
    case speakerOfTheHouse
    case chiefJustice
    case presidentParty
    case governor
    case capital
    case senators
    case houseDelegate
}

/// Maps the 17 placeholder question entries (spec S3) to schema-v1 fields and builds the
/// effective `QuestionContent` used for display and evaluation.
///
/// Rules:
/// - Only questions whose current variants are official placeholders are ever replaced;
///   real bank content is never touched.
/// - A field resolves only when its value exists and is non-empty (empty/nil values — e.g.
///   DC's governor or a null house delegate — keep the placeholder, which is the correct
///   official guidance for those residents).
/// - A manual override for (stableID, testVersion) wins over downloaded data, but only while
///   the question still shows a placeholder; real bank content is never overridden.
/// - With no jurisdiction and no override, the bank is returned unchanged (spec T2 fallback).
public enum OfficialAnswerResolver {
    /// The 17 entries enumerated from the banks (spec S3). Note: 2008-039 ("How many justices
    /// are on the Supreme Court?") carries placeholder text but has no schema-v1 field and is
    /// not part of the spec's set, so it intentionally stays a placeholder.
    public static let fieldByStableID: [String: OfficialAnswerField] = [
        "2008-020": .senators,
        "2025-023": .senators,
        "2008-023": .houseDelegate,
        "2025-029": .houseDelegate,
        "2008-028": .president,
        "2025-038": .president,
        "2008-029": .vicePresident,
        "2025-039": .vicePresident,
        "2008-040": .chiefJustice,
        "2025-057": .chiefJustice,
        "2008-043": .governor,
        "2025-061": .governor,
        "2008-044": .capital,
        "2025-062": .capital,
        "2008-046": .presidentParty,
        "2008-047": .speakerOfTheHouse,
        "2025-030": .speakerOfTheHouse,
    ]

    /// Storage key shared by the override store and resolution: "stableID|testVersionRawValue".
    public static func overrideKey(stableID: String, testVersionRawValue: String) -> String {
        "\(stableID)|\(testVersionRawValue)"
    }

    /// True when the question still shows the official placeholder answer (same detection the
    /// `answerInputMode` logic uses).
    public static func isPlaceholder(_ variants: [String]) -> Bool {
        variants.contains { variant in
            let lower = variant.lowercased()
            return lower.contains("answers will vary") || lower.contains("testupdates")
        }
    }

    /// The variants a downloaded snapshot would contribute for one question, or nil when the
    /// question has no mapping, the snapshot/jurisdiction is missing, or the field is empty.
    public static func downloadedVariants(
        for stableID: String,
        testVersion: USCISTestVersion,
        jurisdictionCode: String?,
        data: OfficialAnswersData?
    ) -> [String]? {
        guard let field = fieldByStableID[stableID], let data else { return nil }
        // Resolution is anchored on the configured jurisdiction: without a jurisdiction the
        // snapshot knows about, nothing resolves and the bank stays exactly as published
        // (spec T2 fallback; national fields included).
        guard let code = jurisdictionCode,
            let jurisdiction = data.jurisdictions[code]
        else { return nil }

        switch field {
        case .president:
            return nonEmpty([data.national.president])
        case .vicePresident:
            return nonEmpty([data.national.vicePresident])
        case .speakerOfTheHouse:
            return nonEmpty([data.national.speakerOfTheHouse])
        case .chiefJustice:
            return nonEmpty([data.national.chiefJustice])
        case .presidentParty:
            return nonEmpty([data.national.presidentParty])
        case .governor:
            return nonEmpty([jurisdiction.governor])
        case .capital:
            return nonEmpty([jurisdiction.capital])
        case .senators:
            return nonEmptyList(jurisdiction.senators)
        case .houseDelegate:
            guard let delegate = jurisdiction.houseDelegate else { return nil }
            return nonEmpty([delegate])
        }
    }

    /// Builds the effective question list: manual overrides first, then downloaded resolution
    /// for placeholder questions. Returns the input unchanged when neither applies.
    public static func apply(
        to questions: [QuestionContent],
        jurisdictionCode: String?,
        data: OfficialAnswersData?,
        overrides: [String: String] = [:]
    ) -> [QuestionContent] {
        questions.map { question in
            // A real (non-placeholder) bank answer always wins: a stale manual override must
            // never shadow content the bank later published (JD-A-004).
            guard isPlaceholder(question.acceptedAnswerVariants) else { return question }

            let key = overrideKey(
                stableID: question.stableID,
                testVersionRawValue: question.testVersion.rawValue
            )
            if let text = overrides[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
                !text.isEmpty
            {
                return question.withAcceptedAnswerVariants([text])
            }

            guard
                let resolved = downloadedVariants(
                    for: question.stableID,
                    testVersion: question.testVersion,
                    jurisdictionCode: jurisdictionCode,
                    data: data
                )
            else {
                return question
            }
            return question.withAcceptedAnswerVariants(resolved)
        }
    }

    /// True when the UI may offer a manual override for this question: it is one of the 17
    /// mapped entries and still shows the official placeholder.
    public static func canOverrideAnswer(_ question: QuestionContent) -> Bool {
        fieldByStableID[question.stableID] != nil && isPlaceholder(question.acceptedAnswerVariants)
    }

    private static func nonEmpty(_ values: [String?]) -> [String]? {
        let trimmed = values.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard let first = trimmed.first, !first.isEmpty else { return nil }
        return [first]
    }

    private static func nonEmptyList(_ values: [String]) -> [String]? {
        let trimmed =
            values
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return trimmed.isEmpty ? nil : trimmed
    }
}
