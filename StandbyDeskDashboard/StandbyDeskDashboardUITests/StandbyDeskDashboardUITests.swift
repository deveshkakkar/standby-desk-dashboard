import XCTest

final class StandbyDeskDashboardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchesIntoWidgetCatalog() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
        let rowIDs = [
            "clock", "pomodoro", "countdown", "todayTasks", "habit", "deskNote",
            "nextEvent", "quickCounter", "lastDone", "routineChecklist", "deskLauncher"
        ].map { "widget-catalog-row-\($0)" }
        for rowID in rowIDs {
            let row = app.otherElements[rowID]
            for _ in 0..<8 {
                if row.exists { break }
                if app.scrollViews.firstMatch.exists { app.scrollViews.firstMatch.swipeUp() } else { app.swipeUp() }
            }
            XCTAssertTrue(row.waitForExistence(timeout: 1), "Missing widget catalog row \(rowID)")
        }
    }

    @MainActor
    func testCreatesDashboard() throws {
        let app = XCUIApplication()
        app.launch()
        openDashboards(in: app)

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
            self.shouldIgnoreUnidentifiableWidgetCatalogIssue(issue, in: app)
        }

        openDashboards(in: app)
        try app.performAccessibilityAudit { issue in
            issue.auditType == .textClipped && issue.element?.label == "Desk Dashboards"
        }
    }

    @MainActor
    func testDeletesDashboardFromSetup() throws {
        let app = XCUIApplication()
        app.launch()
        openDashboards(in: app)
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
        openDashboards(in: app)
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
        openDashboards(in: app)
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

    @MainActor
    private func openDashboards(in app: XCUIApplication) {
        let dashboardsTab = app.tabBars.buttons["Dashboards"]
        XCTAssertTrue(dashboardsTab.waitForExistence(timeout: 5))
        dashboardsTab.tap()
        XCTAssertTrue(app.navigationBars["Desk Dashboards"].waitForExistence(timeout: 3))
    }

    @MainActor
    private func shouldIgnoreUnidentifiableWidgetCatalogIssue(
        _ issue: XCUIAccessibilityAuditIssue,
        in app: XCUIApplication
    ) -> Bool {
        // Xcode 16/iOS 18 simulator AX nodes in the widget catalog can be
        // reported without a resolvable element. Keep this exception scoped
        // to that screen and to the known audit categories only.
        (app.navigationBars["StandBy Widgets"].exists
            && issue.element == nil
            && (issue.auditType == .contrast || issue.auditType == .dynamicType || issue.auditType == .textClipped))
            || shouldIgnoreOffscreenWidgetTitleContrastIssue(issue, in: app)
    }

    @MainActor
    private func shouldIgnoreOffscreenWidgetTitleContrastIssue(
        _ issue: XCUIAccessibilityAuditIssue,
        in app: XCUIApplication
    ) -> Bool {
        let widgetTitles: Set<String> = [
            "Desk Clock", "Pomodoro", "Countdown", "Today Tasks", "Habit Check-in", "Desk Note",
            "Next Event", "Quick Counter", "Last Done", "Routine Checklist", "Desk Launcher"
        ]
        guard issue.auditType == .contrast,
              app.navigationBars["StandBy Widgets"].exists,
              let element = issue.element,
              element.exists,
              widgetTitles.contains(element.label)
        else { return false }

        let tabBar = app.tabBars.firstMatch
        guard tabBar.exists else { return false }

        let window = app.windows.firstMatch
        guard window.exists else { return false }

        let windowFrame = window.frame
        let visibleContentRect = CGRect(
            x: windowFrame.minX,
            y: windowFrame.minY,
            width: windowFrame.width,
            height: max(0, tabBar.frame.minY - windowFrame.minY)
        )
        return !visibleContentRect.contains(element.frame)
    }
}
