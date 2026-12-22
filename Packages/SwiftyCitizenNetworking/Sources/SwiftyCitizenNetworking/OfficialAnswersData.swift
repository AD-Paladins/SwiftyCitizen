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

    public init(
        president: String,
        vicePresident: String,
        speakerOfTheHouse: String,
        chiefJustice: String,
        presidentParty: String,
        verifiedAt: Date
    ) {
        self.president = president
        self.vicePresident = vicePresident
        self.speakerOfTheHouse = speakerOfTheHouse
        self.chiefJustice = chiefJustice
        self.presidentParty = presidentParty
        self.verifiedAt = verifiedAt
    }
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

    public init(
        stateName: String,
        capital: String,
        governor: String?,
        senators: [String],
        houseDelegate: String?,
        verifiedAt: Date
    ) {
        self.stateName = stateName
        self.capital = capital
        self.governor = governor
        self.senators = senators
        self.houseDelegate = houseDelegate
        self.verifiedAt = verifiedAt
    }
}

public struct OfficialAnswersData: Codable, Equatable {
    public static let supportedSchemaVersion = 1

    public let schemaVersion: Int
    public let lastUpdated: Date
    public let national: NationalOfficeholders
    public let jurisdictions: [String: JurisdictionAnswers]

    public init(
        schemaVersion: Int,
        lastUpdated: Date,
        national: NationalOfficeholders,
        jurisdictions: [String: JurisdictionAnswers]
    ) {
        self.schemaVersion = schemaVersion
        self.lastUpdated = lastUpdated
        self.national = national
        self.jurisdictions = jurisdictions
    }
}

public enum OfficialAnswersError: Error, Equatable {
    case invalidJSON
    case unsupportedSchema(actual: Int)
}
