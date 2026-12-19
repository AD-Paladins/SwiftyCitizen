import Foundation

/// Schema v1 snapshot of curated official answers (spec S5). The app downloads this from the
/// repo (raw.githubusercontent), caches it, and resolves placeholder question answers from it.
/// Manual overrides never live here — they are client-side per (stableID, testVersion).
struct NationalOfficeholders: Codable, Equatable {
    let president: String
    let vicePresident: String
    let speakerOfTheHouse: String
    let chiefJustice: String
    let presidentParty: String
    let verifiedAt: Date
}

struct JurisdictionAnswers: Codable, Equatable {
    let stateName: String
    let capital: String
    /// nil when the jurisdiction has no governor under the official rules
    /// (DC); the governor question then keeps its official placeholder text.
    let governor: String?
    let senators: [String]
    /// nil when the jurisdiction has no (voting) House member in the data (e.g. DC in the
    /// curated snapshot); questions then keep their official placeholder text.
    let houseDelegate: String?
    let verifiedAt: Date
}

struct OfficialAnswersData: Codable, Equatable {
    static let supportedSchemaVersion = 1

    let schemaVersion: Int
    let lastUpdated: Date
    let national: NationalOfficeholders
    let jurisdictions: [String: JurisdictionAnswers]
}

enum OfficialAnswersError: Error, Equatable {
    case invalidJSON
    case unsupportedSchema(actual: Int)
}
