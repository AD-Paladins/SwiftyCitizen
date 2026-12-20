//
//  OfficialAnswersDataFileTests.swift
//  SwiftyCitizenTests
//
//  Pins the shipped curated snapshot (data/official-answers.json) against the
//  app's real decoder: the file in the repo must be consumable by the app as
//  shipped, with the schema's null rules (DC has no governor) intact.
//

import Foundation
import SwiftyCitizenCore
import SwiftyCitizenNetworking
import Testing

@testable import SwiftyCitizen

struct OfficialAnswersDataFileTests {
    /// Repo-root `data/official-answers.json`, resolved from this file's
    /// compile-time path so the test reads the real curated snapshot.
    static var shippedSnapshotURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // .../SwiftyCitizenTests/Domain
            .deletingLastPathComponent()  // .../SwiftyCitizenTests
            .deletingLastPathComponent()  // repo root
            .appendingPathComponent("data/official-answers.json")
    }

    static var shippedSnapshot: OfficialAnswersData {
        get throws {
            let data = try Data(contentsOf: shippedSnapshotURL)
            return try OfficialAnswersService.decodeSnapshot(data)
        }
    }

    @Test func shippedSnapshotDecodesWithAppDecoder() throws {
        let snapshot = try Self.shippedSnapshot
        #expect(snapshot.schemaVersion == OfficialAnswersData.supportedSchemaVersion)
        #expect(snapshot.jurisdictions.count == 56)
        #expect(!snapshot.national.president.isEmpty)
        #expect(!snapshot.national.vicePresident.isEmpty)
        #expect(!snapshot.national.speakerOfTheHouse.isEmpty)
        #expect(!snapshot.national.chiefJustice.isEmpty)
        #expect(!snapshot.national.presidentParty.isEmpty)
    }

    @Test func dcHasNoGovernorAndKeepsPlaceholder() throws {
        let snapshot = try Self.shippedSnapshot
        let dc = snapshot.jurisdictions["DC"]
        #expect(dc != nil)
        #expect(dc?.governor == nil)
        // The governor question must keep the official placeholder for DC.
        #expect(
            OfficialAnswerResolver.downloadedVariants(
                for: "2008-043",
                testVersion: .twoThousandEight,
                jurisdictionCode: "DC",
                data: snapshot
            ) == nil
        )
    }

    @Test func territoryDelegateShipsResolved() throws {
        let snapshot = try Self.shippedSnapshot
        let pr = snapshot.jurisdictions["PR"]
        #expect(pr != nil)
        #expect(pr?.houseDelegate != nil && !(pr?.houseDelegate ?? "").isEmpty)
        #expect(pr?.governor != nil)
        // JD-A-003: MP elects a nonvoting delegate and must ship one; AS has none.
        let mp = snapshot.jurisdictions["MP"]
        #expect(mp != nil)
        #expect(mp?.houseDelegate != nil && !(mp?.houseDelegate ?? "").isEmpty)
        #expect(snapshot.jurisdictions["AS"]?.houseDelegate == nil)
    }
}
