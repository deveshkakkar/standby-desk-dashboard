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
        let dashboardRows = app.descendants(matching: .any).matching(identifier: "dashboard-row")
        let initialCount = dashboardRows.count
        app.buttons["Add Dashboard"].tap()

        let rowAdded = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in dashboardRows.count == initialCount + 1 },
            object: nil
        )
        XCTAssertEqual(XCTWaiter.wait(for: [rowAdded], timeout: 3), .completed)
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
