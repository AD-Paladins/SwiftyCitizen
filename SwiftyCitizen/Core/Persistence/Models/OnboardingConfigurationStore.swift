import Foundation
import SwiftData
import SwiftyCitizenCore

@Model
final class SavedOnboardingConfiguration {
    var filingDate: Date
    var selectedTestVersionRawValue: String
    var isSixtyFiveTwentyEligible: Bool
    var disclaimerAccepted: Bool
    var shuffleQuestions: Bool?
    var dailyReviewGoal: Int = 15
    /// Additive optional property (dynamic official answers): lightweight migration adds it to
    /// existing stores without a custom migration; pre-existing rows decode to nil.
    var jurisdictionCode: String?

    init(configuration: OnboardingConfiguration) {
        precondition(configuration.isValid, "Only valid onboarding configurations can be persisted")
        self.filingDate = configuration.filingDate!
        self.selectedTestVersionRawValue = configuration.selectedTestVersion!.rawValue
        self.isSixtyFiveTwentyEligible = configuration.isSixtyFiveTwentyEligible
        self.disclaimerAccepted = configuration.disclaimerAccepted
        self.shuffleQuestions = configuration.shuffleQuestions
        self.dailyReviewGoal = configuration.dailyReviewGoal
        self.jurisdictionCode = configuration.jurisdictionCode
    }

    func update(from configuration: OnboardingConfiguration) {
        precondition(configuration.isValid, "Only valid onboarding configurations can be persisted")
        self.filingDate = configuration.filingDate!
        self.selectedTestVersionRawValue = configuration.selectedTestVersion!.rawValue
        self.isSixtyFiveTwentyEligible = configuration.isSixtyFiveTwentyEligible
        self.disclaimerAccepted = configuration.disclaimerAccepted
        self.shuffleQuestions = configuration.shuffleQuestions
        self.dailyReviewGoal = configuration.dailyReviewGoal
        self.jurisdictionCode = configuration.jurisdictionCode
    }

    var configuration: OnboardingConfiguration? {
        guard let selectedTestVersion = USCISTestVersion(rawValue: selectedTestVersionRawValue)
        else {
            return nil
        }

        return OnboardingConfiguration(
            filingDate: filingDate,
            selectedTestVersion: selectedTestVersion,
            isSixtyFiveTwentyEligible: isSixtyFiveTwentyEligible,
            disclaimerAccepted: disclaimerAccepted,
            shuffleQuestions: shuffleQuestions ?? false,
            dailyReviewGoal: dailyReviewGoal,
            jurisdictionCode: jurisdictionCode
        )
    }
}
