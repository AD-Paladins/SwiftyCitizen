import XCTest

/// Pins the official-answers sync surface in Settings (official-answers-visibility, S4):
/// the section title and the "Update now" control must be reachable after onboarding.
/// The status text itself is intentionally not asserted — it depends on network state.
@MainActor
final class OfficialAnswersVisibilityUITests: XCTestCase {

    func testSettingsShowsOfficialAnswersSection() throws {
        let app = XCUIApplication()
        app.launch()
        try AccessibilityAuditTests().completeOnboardingIfNeeded(app)

        let settingsButton = app.buttons["Settings"]
        XCTAssertTrue(
            settingsButton.waitForExistence(timeout: 5),
            "Settings toolbar button should exist on Home"
        )
        settingsButton.tap()

        // The section sits below several other sections in the Settings ScrollView; off-screen
        // SwiftUI content is not always realized in the accessibility tree, so scroll to it.
        let sectionTitle = app.staticTexts["Official answers"]
        if !sectionTitle.waitForExistence(timeout: 2) {
            app.scrollViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(
            sectionTitle.waitForExistence(timeout: 5),
            "Official answers section should be visible in Settings"
        )
        XCTAssertTrue(
            app.buttons["Update now"].exists,
            "Update now button should be visible in the Official answers section"
        )
    }
}