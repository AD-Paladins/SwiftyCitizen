import Foundation

/// Schema v1 snapshot of curated official answers (spec S5). The app downloads this from the
/// repo (raw.githubusercontent), caches it, and resolves placeholder question answers from it.
/// Manual overrides never live here — they are client-side per (stableID, testVersion).
public struct NationalOfficeholders: Codable, Equatable {
    public let president: String
    public let vicePresident: String
    public let speakerOfTheHouse: String
    public let chiefJustice: String
    public let presidentParty: String
    public let verifiedAt: Date
}

public struct JurisdictionAnswers: Codable, Equatable {
    public let stateName: String
    public let capital: String
    /// nil when the jurisdiction has no governor under the official rules
    /// (DC); the governor question then keeps its official placeholder text.
    public let governor: String?
    public let senators: [String]
    /// nil when the jurisdiction has no (voting) House member in the data (e.g. DC in the
    /// curated snapshot); questions then keep their official placeholder text.
    public let houseDelegate: String?
    public let verifiedAt: Date
}

public struct OfficialAnswersData: Codable, Equatable {
    public static let supportedSchemaVersion = 1

    public let schemaVersion: Int
    public let lastUpdated: Date
    public let national: NationalOfficeholders
    public let jurisdictions: [String: JurisdictionAnswers]
}

public enum OfficialAnswersError: Error, Equatable {
    case invalidJSON
    case unsupportedSchema(actual: Int)
}
