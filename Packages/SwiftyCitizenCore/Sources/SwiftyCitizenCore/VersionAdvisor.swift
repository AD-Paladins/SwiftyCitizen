import Foundation

/// F1 version advisor: the recommendation rules behind the test-version choice and the
/// default/override/reset decision for the manual picker. Pure domain logic: no SwiftUI,
/// no SwiftData.
public enum VersionAdvisor {
    /// The version recommended for the current inputs. The 65/20 eligibility takes precedence
    /// over the filing-date split (before October 20, 2025 → 2008, on/after → 2025). Returns
    /// nil only when there is no filing date and the user is not 65/20 eligible.
    public static func recommendation(
        filingDate: Date?,
        isSixtyFiveTwentyEligible: Bool
    ) -> USCISTestVersion? {
        if isSixtyFiveTwentyEligible {
            return .sixtyFiveTwenty
        }

        guard let filingDate else { return nil }
        return filingDate < OnboardingConfiguration.testVersionChangeDate
            ? .twoThousandEight : .twoThousandTwentyFive
    }

    /// The picker selection to use after the inputs (filing date or 65/20 toggle) change.
    /// A manual override holds only while the inputs stay stable: any input change resets the
    /// selection to the new recommendation. When the new recommendation is nil (no filing date,
    /// not eligible) the current selection is kept so the user never loses their pick.
    public static func selectionAfterInputsChange(
        currentSelection: USCISTestVersion?,
        newRecommendation: USCISTestVersion?
    ) -> USCISTestVersion? {
        newRecommendation ?? currentSelection
    }

    /// Non-optional convenience for views whose picker state is never nil: the
    /// recommendation wins, otherwise the current selection is kept (judgment day #48
    /// JD-A-001: keeps the call sites free of a type-only `??` fallback).
    public static func selectionAfterInputsChange(
        currentSelection: USCISTestVersion,
        newRecommendation: USCISTestVersion?
    ) -> USCISTestVersion {
        newRecommendation ?? currentSelection
    }
}
