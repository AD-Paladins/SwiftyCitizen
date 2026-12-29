//
//  ManualOverridesListTests.swift
//  SwiftyCitizenTests
//
//  2026-12-29 user-reported fixes: the management list covers every mapped question of the
//  two published banks (spec S5: the 17 mapped questions, no per-version filter), and the
//  edit-sheet prefill never shows the official placeholder text.
//

import Foundation
import SwiftyCitizenCore
import Testing

@testable import SwiftyCitizen

struct ManualOverridesListTests {

    /// The 17 mapped stableIDs enumerated by the resolver (OfficialAnswerResolver S3).
    private static let mappedIDs: Set<String> = [
        "2008-020", "2008-023", "2008-028", "2008-029", "2008-040", "2008-043", "2008-044",
        "2008-046", "2008-047",
        "2025-023", "2025-029", "2025-030", "2025-038", "2025-039", "2025-057", "2025-061",
        "2025-062",
    ]

    @Test func manageableBanksCoverBothPublishedBanks() throws {
        let banks = try ManualOverridesView.manageableBanks()
        // 100 questions (2008) + 128 (2025); the 65/20 bank is excluded on purpose because it
        // reuses 2008 stableIDs and would duplicate rows.
        #expect(banks.count == 228)
    }

    @Test func manageableRowsListAllMappedQuestionsRegardlessOfVersion() throws {
        let rows = OverrideManagement.rows(
            bank: try ManualOverridesView.manageableBanks(),
            data: nil,
            jurisdictionCode: nil,
            overrides: [:]
        )
        #expect(rows.count == 17)
        #expect(Set(rows.map(\.stableID)) == Self.mappedIDs)
        // With no override and no download every row shows the placeholder source.
        #expect(rows.allSatisfy { $0.source == .placeholder && !$0.hasOverride })
    }

    @Test func editPrefillOnlyPrefillsStoredOverride() {
        #expect(
            ManualOverridesView.editPrefill(
                source: .override, effectiveText: "Montgomery", acceptedVariantCount: 1
            ) == "Montgomery"
        )
        // Downloaded effectiveText joins several variants with ", " — never prefilled as one
        // override (JD-A-005/B-003); placeholder text is bank content, never an answer.
        #expect(
            ManualOverridesView.editPrefill(
                source: .downloaded, effectiveText: "Montgomery", acceptedVariantCount: 1
            ) == ""
        )
        #expect(
            ManualOverridesView.editPrefill(
                source: .placeholder, effectiveText: "Answers will vary", acceptedVariantCount: 1
            ) == ""
        )
        // Several accepted variants collapse rule still applies even to a stored override.
        #expect(
            ManualOverridesView.editPrefill(
                source: .override, effectiveText: "Alex Test, Kami Test", acceptedVariantCount: 2
            ) == ""
        )
    }
}