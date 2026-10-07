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
        XCTAssertTrue(app.staticTexts["My Dashboard"].waitForExistence(timeout: 2))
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
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            XCUIApplication().launch()
        }
    }
}
