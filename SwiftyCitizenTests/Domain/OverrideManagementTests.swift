//
//  OverrideManagementTests.swift
//  SwiftyCitizenTests
//
//  Row model for the manual-answers management screen (official-answers-visibility, S5):
//  manageable questions + effective-answer source precedence (override > downloaded >
//  placeholder), mirroring OfficialAnswerResolver.apply semantics.

import Foundation
import SwiftyCitizenCore
import SwiftyCitizenNetworking
import Testing

@testable import SwiftyCitizen

struct OverrideManagementTests {

    private static let placeholderVariants = [
        "Answers will vary. Visit uscis.gov/citizenship/testupdates for the official answer.",
    ]

    private func question(
        _ stableID: String,
        _ variants: [String],
        version: USCISTestVersion = .twoThousandTwentyFive
    ) -> QuestionContent {
        QuestionContent(
            stableID: stableID,
            testVersion: version,
            officialQuestion: "Question \(stableID)?",
            acceptedAnswerVariants: variants,
            answerCardinality: .exactly(1),
            topic: "System of Government",
            sourceURL: URL(string: "https://www.uscis.gov/i-809d")!,
            sourceRevision: "test-rev",
            verificationDate: Date(timeIntervalSince1970: 0),
            isJurisdictionDependent: true,
            isSixtyFiveTwentyQuestion: false
        )
    }

    @Test func rowsIncludeOnlyMappedPlaceholderQuestions() {
        let bank = [
            question("2025-038", Self.placeholderVariants),  // mapped, placeholder
            question("2025-001", Self.placeholderVariants),  // unmapped
            question("2025-061", ["Gavin Testson"]),         // mapped, real answer
        ]

        let rows = OverrideManagement.rows(
            bank: bank, data: nil, jurisdictionCode: nil, overrides: [:]
        )

        #expect(rows.map(\.stableID) == ["2025-038"])
    }

    @Test func overrideSourceWinsOverDownloadedAndPlaceholder() {
        let bank = [question("2025-038", Self.placeholderVariants)]
        let data = OfficialAnswersFixtures.sample()

        let rows = OverrideManagement.rows(
            bank: bank,
            data: data,
            jurisdictionCode: "CA",
            overrides: ["2025-038|2025": "My President"]
        )

        #expect(rows.count == 1)
        #expect(rows.first?.source == .override)
        #expect(rows.first?.effectiveText == "My President")
        #expect(rows.first?.hasOverride == true)
    }

    @Test func downloadedSourceWhenNoOverrideExists() {
        let bank = [question("2025-038", Self.placeholderVariants)]
        let data = OfficialAnswersFixtures.sample()

        let rows = OverrideManagement.rows(
            bank: bank, data: data, jurisdictionCode: "CA", overrides: [:]
        )

        #expect(rows.count == 1)
        #expect(rows.first?.source == .downloaded)
        #expect(rows.first?.effectiveText == "Jane Citizen")
        #expect(rows.first?.hasOverride == false)
    }

    @Test func placeholderSourceWithoutJurisdictionEvenWithData() {
        let bank = [question("2025-061", Self.placeholderVariants)]
        let data = OfficialAnswersFixtures.sample()

        let rows = OverrideManagement.rows(
            bank: bank, data: data, jurisdictionCode: nil, overrides: [:]
        )

        #expect(rows.count == 1)
        #expect(rows.first?.source == .placeholder)
        #expect(rows.first?.effectiveText == Self.placeholderVariants.joined(separator: ", "))
    }

    @Test func rowsAreSortedByStableID() {
        let bank = [
            question("2025-061", Self.placeholderVariants),
            question("2025-038", Self.placeholderVariants),
        ]

        let rows = OverrideManagement.rows(
            bank: bank, data: nil, jurisdictionCode: nil, overrides: [:]
        )

        #expect(rows.map(\.stableID) == ["2025-038", "2025-061"])
    }
}