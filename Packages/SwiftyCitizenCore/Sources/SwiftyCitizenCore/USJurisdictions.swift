import Foundation

/// A selectable US jurisdiction for jurisdiction-dependent civics answers: the 50 states,
/// DC, and the five territories (PR, GU, AS, VI, MP).
public struct USJurisdiction: Hashable, Identifiable, Sendable {
    public let code: String
    public let name: String

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }

    public var id: String { code }
}

/// Static catalog backing the jurisdiction picker (onboarding + settings). Names are proper
/// nouns, not localized copy; the picker label/note live in the String Catalog.
public enum USJurisdictions {
    public static let all: [USJurisdiction] = [
        USJurisdiction(code: "AL", name: "Alabama"),
        USJurisdiction(code: "AK", name: "Alaska"),
        USJurisdiction(code: "AZ", name: "Arizona"),
        USJurisdiction(code: "AR", name: "Arkansas"),
        USJurisdiction(code: "CA", name: "California"),
        USJurisdiction(code: "CO", name: "Colorado"),
        USJurisdiction(code: "CT", name: "Connecticut"),
        USJurisdiction(code: "DE", name: "Delaware"),
        USJurisdiction(code: "DC", name: "District of Columbia"),
        USJurisdiction(code: "FL", name: "Florida"),
        USJurisdiction(code: "GA", name: "Georgia"),
        USJurisdiction(code: "HI", name: "Hawaii"),
        USJurisdiction(code: "ID", name: "Idaho"),
        USJurisdiction(code: "IL", name: "Illinois"),
        USJurisdiction(code: "IN", name: "Indiana"),
        USJurisdiction(code: "IA", name: "Iowa"),
        USJurisdiction(code: "KS", name: "Kansas"),
        USJurisdiction(code: "KY", name: "Kentucky"),
        USJurisdiction(code: "LA", name: "Louisiana"),
        USJurisdiction(code: "ME", name: "Maine"),
        USJurisdiction(code: "MD", name: "Maryland"),
        USJurisdiction(code: "MA", name: "Massachusetts"),
        USJurisdiction(code: "MI", name: "Michigan"),
        USJurisdiction(code: "MN", name: "Minnesota"),
        USJurisdiction(code: "MS", name: "Mississippi"),
        USJurisdiction(code: "MO", name: "Missouri"),
        USJurisdiction(code: "MT", name: "Montana"),
        USJurisdiction(code: "NE", name: "Nebraska"),
        USJurisdiction(code: "NV", name: "Nevada"),
        USJurisdiction(code: "NH", name: "New Hampshire"),
        USJurisdiction(code: "NJ", name: "New Jersey"),
        USJurisdiction(code: "NM", name: "New Mexico"),
        USJurisdiction(code: "NY", name: "New York"),
        USJurisdiction(code: "NC", name: "North Carolina"),
        USJurisdiction(code: "ND", name: "North Dakota"),
        USJurisdiction(code: "OH", name: "Ohio"),
        USJurisdiction(code: "OK", name: "Oklahoma"),
        USJurisdiction(code: "OR", name: "Oregon"),
        USJurisdiction(code: "PA", name: "Pennsylvania"),
        USJurisdiction(code: "RI", name: "Rhode Island"),
        USJurisdiction(code: "SC", name: "South Carolina"),
        USJurisdiction(code: "SD", name: "South Dakota"),
        USJurisdiction(code: "TN", name: "Tennessee"),
        USJurisdiction(code: "TX", name: "Texas"),
        USJurisdiction(code: "UT", name: "Utah"),
        USJurisdiction(code: "VT", name: "Vermont"),
        USJurisdiction(code: "VA", name: "Virginia"),
        USJurisdiction(code: "WA", name: "Washington"),
        USJurisdiction(code: "WV", name: "West Virginia"),
        USJurisdiction(code: "WI", name: "Wisconsin"),
        USJurisdiction(code: "WY", name: "Wyoming"),
        USJurisdiction(code: "PR", name: "Puerto Rico"),
        USJurisdiction(code: "GU", name: "Guam"),
        USJurisdiction(code: "AS", name: "American Samoa"),
        USJurisdiction(code: "VI", name: "U.S. Virgin Islands"),
        USJurisdiction(code: "MP", name: "Northern Mariana Islands"),
    ]

    public static func name(for code: String) -> String? {
        all.first { $0.code == code }?.name
    }
}
