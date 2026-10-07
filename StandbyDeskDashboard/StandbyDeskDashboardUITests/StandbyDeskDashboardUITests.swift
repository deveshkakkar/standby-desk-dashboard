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
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            XCUIApplication().launch()
        }
    }
}
