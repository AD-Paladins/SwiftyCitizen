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

    func testManualOverridesScreenIsReachable() throws {
        let app = XCUIApplication()
        app.launch()
        try AccessibilityAuditTests().completeOnboardingIfNeeded(app)

        app.buttons["Settings"].tap()

        // The entry may sit below the fold; scroll once if needed.
        let entryButtons = app.buttons["Your manual answers"]
        let entryTexts = app.staticTexts["Your manual answers"]
        var entry: XCUIElement = entryButtons.exists ? entryButtons : entryTexts.firstMatch
        if !entry.exists {
            app.scrollViews.firstMatch.swipeUp()
            entry = entryButtons.exists ? entryButtons : entryTexts.firstMatch
        }
        XCTAssertTrue(entry.exists, "Overrides entry should be visible in Settings")
        entry.tap()

        let title = app.navigationBars["Your manual answers"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Manual overrides screen should open")

        // The configured bank always yields manageable rows; at least one source label
        // (override / downloaded / placeholder) must render.
        let anySource = app.staticTexts.matching(
            NSPredicate(
                format: "label == 'Official placeholder' OR label == 'Your answer'"
                    + " OR label == 'Downloaded'"
            )
        ).firstMatch
        XCTAssertTrue(anySource.waitForExistence(timeout: 5), "A source label should render")
    }
}
