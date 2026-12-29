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

    // User-reported bug (2026-12-29): "Al editar, siempre aparece el placeholder de texto, no
    // deberia estar asi." The official placeholder text is bank content, not the learner's
    // answer, and must never be prefilled into the edit field.
    @Test func placeholderVariantsNeverPrefill() {
        #expect(
            OfficialAnswerEditSheet.initialPrefill(
                for: ["Answers will vary. [Visit uscis.gov/citizenship/testupdates]"]
            ) == ""
        )
    }
}
