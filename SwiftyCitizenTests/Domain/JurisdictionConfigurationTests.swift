//
//  JurisdictionConfigurationTests.swift
//  SwiftyCitizenTests
//
//  T1 jurisdiction model: additive optional `jurisdictionCode` on OnboardingConfiguration
//  and SavedOnboardingConfiguration, the 55-entry picker list, and the lightweight-migration
//  round trip for the added property.

import Foundation
import SwiftData
import SwiftyCitizenCore
import Testing

@testable import SwiftyCitizen

struct JurisdictionConfigurationTests {

    // On/after the 2025-10-20 version-change date so a 2025 selection is valid.
    private let recentFiling = Date(timeIntervalSince1970: 1_762_000_000)

    // MARK: - Picker list

    @Test func jurisdictionListCoversFiftyStatesPlusFiveTerritoriesAndDC() {
        // 50 states + DC + PR/GU/AS/VI/MP = 56 (spec S5/T1).
        #expect(USJurisdictions.all.count == 56)
        let codes = USJurisdictions.all.map(\.code)
        #expect(Set(codes).count == codes.count)  // unique
        for required in ["DC", "PR", "GU", "AS", "VI", "MP"] {
            #expect(codes.contains(required))
        }
        // Spot-check well-known states.
        #expect(USJurisdictions.name(for: "CA") == "California")
        #expect(USJurisdictions.name(for: "TX") == "Texas")
        #expect(USJurisdictions.name(for: "ZZ") == nil)
    }

    // MARK: - OnboardingConfiguration (additive, optional)

    @Test func jurisdictionCodeDefaultsToNilAndKeepsExistingBehavior() {
        let config = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false
        )
        #expect(config.jurisdictionCode == nil)
        #expect(config.isValid)
    }

    @Test func jurisdictionCodeRoundTripsThroughCodable() throws {
        let config = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false,
            jurisdictionCode: "CA"
        )
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(OnboardingConfiguration.self, from: data)
        #expect(decoded == config)
        #expect(decoded.jurisdictionCode == "CA")
    }

    @Test func missingJurisdictionKeyDecodesToNil() throws {
        // Payloads encoded before this change have no jurisdictionCode key at all.
        let legacy = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false
        )
        let payload =
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(legacy)) as! [String: Any]
        // Prove the key is genuinely optional: drop it, then re-decode.
        var stripped = payload
        stripped.removeValue(forKey: "jurisdictionCode")
        let data = try JSONSerialization.data(withJSONObject: stripped)
        let decoded = try JSONDecoder().decode(OnboardingConfiguration.self, from: data)
        #expect(decoded.jurisdictionCode == nil)
        #expect(decoded.isValid)
    }

    // MARK: - SavedOnboardingConfiguration (SwiftData)

    @Test func savedConfigurationRoundTripsJurisdictionCode() throws {
        let container = try ModelContainer(
            for: Schema([SavedOnboardingConfiguration.self]),
            configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
        )
        let context = ModelContext(container)

        let withJurisdiction = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false,
            jurisdictionCode: "PR"
        )
        let withoutJurisdiction = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false
        )
        context.insert(SavedOnboardingConfiguration(configuration: withJurisdiction))
        context.insert(SavedOnboardingConfiguration(configuration: withoutJurisdiction))
        try context.save()

        let stored = try context.fetch(FetchDescriptor<SavedOnboardingConfiguration>())
        #expect(stored.count == 2)
        let jurisdictions = Set(stored.compactMap(\.jurisdictionCode))
        #expect(jurisdictions == ["PR"])

        // update(from:) keeps the field in sync on edits.
        let edited = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false,
            jurisdictionCode: "VI"
        )
        let row = stored.first { $0.jurisdictionCode == "PR" }
        row?.update(from: edited)
        try context.save()
        #expect(row?.configuration?.jurisdictionCode == "VI")
    }

    @Test func persistentStoreReopensWithJurisdictionCodeIntact() throws {
        // Lightweight-migration guard for the added optional property: persist on disk,
        // release the container, reopen the same URL, and confirm the value survives.
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("jurisdiction-migration-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: url) }
        let schema = Schema([SavedOnboardingConfiguration.self])

        do {
            let config = ModelConfiguration("JurisdictionMigration", schema: schema, url: url)
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(container)
            let onboarding = OnboardingConfiguration(
                filingDate: recentFiling,
                selectedTestVersion: .twoThousandTwentyFive,
                isSixtyFiveTwentyEligible: false,
                disclaimerAccepted: true,
                shuffleQuestions: false,
                jurisdictionCode: "GU"
            )
            context.insert(SavedOnboardingConfiguration(configuration: onboarding))
            try context.save()
        }

        let reopenConfig = ModelConfiguration("JurisdictionMigration", schema: schema, url: url)
        let reopenContainer = try ModelContainer(for: schema, configurations: [reopenConfig])
        let stored = try ModelContext(reopenContainer).fetch(
            FetchDescriptor<SavedOnboardingConfiguration>())
        #expect(stored.count == 1)
        #expect(stored.first?.jurisdictionCode == "GU")
        #expect(stored.first?.configuration?.jurisdictionCode == "GU")
    }
}
