import XCTest

final class StandbyDeskDashboardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCreatesDashboard() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["Desk Dashboards"].waitForExistence(timeout: 5))
        app.buttons["Add Dashboard"].tap()

        XCTAssertTrue(app.staticTexts["Add to StandBy"].waitForExistence(timeout: 3))
        let readyStatus = app.staticTexts["Ready for the widget gallery"]
        let failedStatus = app.staticTexts["Widget data needs attention"]
        XCTAssertTrue(readyStatus.waitForExistence(timeout: 3) || failedStatus.exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Desk Dashboards"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testAccessibilityAudit() throws {
        let app = XCUIApplication()
        app.launch()

        try app.performAccessibilityAudit { issue in
            issue.auditType == .textClipped
                && issue.element?.label == "Desk Dashboards"
        }
    }

    @MainActor
    func testDeletesDashboardFromSetup() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Add Dashboard"].tap()

        XCTAssertTrue(app.staticTexts["Add to StandBy"].waitForExistence(timeout: 3))
        app.buttons["Delete Dashboard"].tap()
        XCTAssertTrue(app.staticTexts["Delete this dashboard?"].waitForExistence(timeout: 2))
        app.sheets.buttons["Delete Dashboard"].tap()

        XCTAssertTrue(app.navigationBars["Desk Dashboards"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testEditsPinsAndDuplicatesDashboard() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Add Dashboard"].tap()
        XCTAssertTrue(app.staticTexts["Dashboard Settings"].waitForExistence(timeout: 3))

        let nameField = app.textFields["Dashboard Name"]
        nameField.tap()
        nameField.press(forDuration: 1)
        app.menuItems["Select All"].tap()
        nameField.typeText("Studio")
        app.buttons["UTC"].tap()
        app.buttons["Save Changes"].tap()
        let widgetSaved = app.staticTexts["Dashboard and widget settings saved."]
        let widgetNeedsAttention = app.staticTexts["Dashboard saved. Widget data needs attention."]
        XCTAssertTrue(widgetSaved.waitForExistence(timeout: 3) || widgetNeedsAttention.exists)

        app.buttons["Pin Dashboard"].tap()
        XCTAssertTrue(app.staticTexts["Dashboard pinned to the top."].waitForExistence(timeout: 3))
        app.buttons["Duplicate"].tap()
        XCTAssertTrue(app.staticTexts["Created Studio Copy."].waitForExistence(timeout: 3))
    }

    @MainActor
    func testCreatesDeepWorkTemplate() throws {
        let app = XCUIApplication()
        app.launch()
        app.buttons["New from Template"].tap()
        app.buttons["Deep Work"].tap()

        XCTAssertTrue(app.navigationBars["Deep Work"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Clock and focus-first setup."].waitForExistence(timeout: 3))
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            XCUIApplication().launch()
        }
    }
}
