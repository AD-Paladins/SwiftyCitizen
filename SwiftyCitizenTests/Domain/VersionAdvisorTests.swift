//
//  VersionAdvisorTests.swift
//  SwiftyCitizenTests
//
//  F1 version advisor: the recommendation rules and the picker
//  default/override/reset decision extracted into a pure helper.
//

import Foundation
import SwiftyCitizenCore
import Testing

struct VersionAdvisorTests {

    // MARK: - Recommendation (S1)

    @Test
    func recommendationSplitsExactlyAtTheChangeDateBoundary() {
        // Judgment day #48 JD-A-002: pin the exact cutoff with the same calendar the
        // production constant uses, so an off-by-one or timezone shift fails CI.
        let boundary = DateComponents(
            calendar: Calendar(identifier: .gregorian), year: 2025, month: 10, day: 20
        ).date!
        let before = boundary.addingTimeInterval(-1)
        #expect(
            VersionAdvisor.recommendation(filingDate: before, isSixtyFiveTwentyEligible: false)
                == .twoThousandEight)
        #expect(
            VersionAdvisor.recommendation(filingDate: boundary, isSixtyFiveTwentyEligible: false)
                == .twoThousandTwentyFive)
    }

    @Test
    func recommendationIsTwentyTwentyFiveForRecentFiling() {
        let recommendation = VersionAdvisor.recommendation(
            filingDate: recentFiling, isSixtyFiveTwentyEligible: false)
        #expect(recommendation == .twoThousandTwentyFive)
    }

    @Test
    func recommendationIsTwoThousandEightForOldFiling() {
        let recommendation = VersionAdvisor.recommendation(
            filingDate: oldFiling, isSixtyFiveTwentyEligible: false)
        #expect(recommendation == .twoThousandEight)
    }

    @Test
    func sixtyFiveTwentyTakesPrecedenceOverRecentFiling() {
        let recommendation = VersionAdvisor.recommendation(
            filingDate: recentFiling, isSixtyFiveTwentyEligible: true)
        #expect(recommendation == .sixtyFiveTwenty)
    }

    @Test
    func sixtyFiveTwentyTakesPrecedenceOverOldFiling() {
        let recommendation = VersionAdvisor.recommendation(
            filingDate: oldFiling, isSixtyFiveTwentyEligible: true)
        #expect(recommendation == .sixtyFiveTwenty)
    }

    @Test
    func recommendationIsNilWithoutFilingDateAndNotEligible() {
        let recommendation = VersionAdvisor.recommendation(
            filingDate: nil, isSixtyFiveTwentyEligible: false)
        #expect(recommendation == nil)
    }

    // MARK: - Selection default/override/reset (S2)

    @Test
    func selectionDefaultsToTheRecommendation() {
        let selection = VersionAdvisor.selectionAfterInputsChange(
            currentSelection: nil,
            newRecommendation: VersionAdvisor.recommendation(
                filingDate: recentFiling, isSixtyFiveTwentyEligible: false))
        #expect(selection == .twoThousandTwentyFive)
    }

    @Test
    func selectionFollowsTheNewRecommendationWhileUnoverridden() {
        // The user never touched the picker; the filing-date input changed.
        let selection = VersionAdvisor.selectionAfterInputsChange(
            currentSelection: .twoThousandTwentyFive,
            newRecommendation: .twoThousandEight)
        #expect(selection == .twoThousandEight)
    }

    @Test
    func selectionResetsToTheNewRecommendationAfterAnOverride() {
        // The user overrode to 2008 while 2025 was recommended; any input
        // change resets the selection to the new recommendation.
        let selection = VersionAdvisor.selectionAfterInputsChange(
            currentSelection: .twoThousandEight,
            newRecommendation: .twoThousandTwentyFive)
        #expect(selection == .twoThousandTwentyFive)
    }

    @Test
    func selectionKeepsTheCurrentSelectionWhenTheNewRecommendationIsNil() {
        let selection = VersionAdvisor.selectionAfterInputsChange(
            currentSelection: .twoThousandTwentyFive,
            newRecommendation: nil)
        #expect(selection == .twoThousandTwentyFive)
    }

    // MARK: - Single source of truth

    @Test
    func derivedTestVersionMatchesTheAdvisorRecommendation() {
        let config = OnboardingConfiguration(
            filingDate: recentFiling,
            selectedTestVersion: .twoThousandTwentyFive,
            isSixtyFiveTwentyEligible: false,
            disclaimerAccepted: true,
            shuffleQuestions: false
        )
        #expect(
            config.derivedTestVersion
                == VersionAdvisor.recommendation(
                    filingDate: config.filingDate,
                    isSixtyFiveTwentyEligible: config.isSixtyFiveTwentyEligible))
    }

    private var recentFiling: Date {
        Calendar.current.date(byAdding: .day, value: -30, to: Date())!
    }

    private var oldFiling: Date {
        Calendar.current.date(byAdding: .year, value: -10, to: Date())!
    }
}
