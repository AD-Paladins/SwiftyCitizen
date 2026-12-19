//
//  OfficialAnswerEditSheetTests.swift
//  SwiftyCitizenTests
//
//  JD-A-005/B-003: the edit-sheet prefill must not collapse several accepted variants into
//  one unmatchable string.

import Foundation
import SwiftyCitizenCore
import Testing

@testable import SwiftyCitizen

struct OfficialAnswerEditSheetTests {

    @Test func singleVariantPrefillsThatVariant() {
        #expect(OfficialAnswerEditSheet.initialPrefill(for: ["Sacramento"]) == "Sacramento")
    }

    @Test func multipleVariantsPrefillEmpty() {
        #expect(OfficialAnswerEditSheet.initialPrefill(for: ["Alex Test", "Kami Test"]) == "")
    }

    @Test func noVariantsPrefillEmpty() {
        #expect(
            OfficialAnswerEditSheet.initialPrefill(for: []) == ""
        )
    }
}
