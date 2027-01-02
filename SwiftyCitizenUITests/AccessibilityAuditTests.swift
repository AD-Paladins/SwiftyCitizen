import XCTest

@MainActor
final class AccessibilityAuditTests: XCTestCase {

    /// Completes onboarding once so UI tests can reach the main tab bar. Public so other test
    /// classes in this bundle (e.g. screenshot capture) can reuse the exact flow.
    public func completeOnboardingIfNeeded(_ app: XCUIApplication) throws {
        let welcome = app.staticTexts["Welcome to SwiftyCitizen"]
        guard welcome.waitForExistence(timeout: 5) else { return }

        app.buttons["Set up your test"].tap()

        // The disclaimer switch label must match Localizable.xcstrings `configDisclaimerToggle`
        // exactly; a stale label made the tap miss, leaving `disclaimerAccepted` false so the
        // Save button stayed disabled (`.disabled(!isValid)`, TestConfigurationView:378) and
        // onboarding never completed (issue #97).
        let disclaimerLabel =
            "I understand this is an unofficial study aid, not legal or immigration advice"
        let disclaimer = app.switches[disclaimerLabel]
        XCTAssertTrue(
            disclaimer.waitForExistence(timeout: 3),
            "Disclaimer switch should be present in the configuration form"
        )
        if !disclaimer.isSelected {
            disclaimer.tap()
        }

        app.buttons["Save"].waitForExistence(timeout: 3)
        app.buttons["Save"].tap()
        // Wait for the tab bar so callers don't race the config-sheet dismiss animation
        // (issue #97: the old helper returned immediately and the caller's exists-check raced).
        XCTAssertTrue(
            app.tabBars.buttons["Home"].waitForExistence(timeout: 5),
            "Home tab should appear after completing onboarding"
        )
    }

    private func launchAndEnsureHome() throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        try completeOnboardingIfNeeded(app)
        XCTAssertTrue(app.tabBars.buttons["Home"].exists, "Home tab should be present after onboarding")
        return app
    }

    func testHomeTab() throws {
        let app = try launchAndEnsureHome()
        continueAfterFailure = true
        try app.performAccessibilityAudit()
    }

    func testStudyTab() throws {
        let app = try launchAndEnsureHome()
        continueAfterFailure = true
        app.tabBars.buttons["Study"].tap()
        XCTAssertTrue(app.tabBars.buttons["Study"].isSelected, "Study tab should be selected after tap")
        try app.performAccessibilityAudit()
    }

    func testPracticeTab() throws {
        let app = try launchAndEnsureHome()
        continueAfterFailure = true
        app.tabBars.buttons["Practice"].tap()
        XCTAssertTrue(app.tabBars.buttons["Practice"].isSelected, "Practice tab should be selected after tap")
        try app.performAccessibilityAudit()
    }

    func testProgressTab() throws {
        let app = try launchAndEnsureHome()
        continueAfterFailure = true
        app.tabBars.buttons["Progress"].tap()
        XCTAssertTrue(app.tabBars.buttons["Progress"].isSelected, "Progress tab should be selected after tap")
        try app.performAccessibilityAudit()
    }
}
