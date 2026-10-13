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
            "nextEvent", "quickCounter", "lastDone", "routineChecklist", "deskLauncher",
            "dayAgenda", "waterGoal", "medicationCheck", "quickExpense", "dualWorldClock", "weather"
        ].map { "widget-catalog-row-\($0)" }
        for rowID in rowIDs {
            let row = app.buttons[rowID]
            for _ in 0..<8 {
                if row.exists { break }
                if app.scrollViews.firstMatch.exists { app.scrollViews.firstMatch.swipeUp() } else { app.swipeUp() }
            }
            XCTAssertTrue(row.waitForExistence(timeout: 1), "Missing widget catalog row \(rowID)")
        }
    }

    @MainActor
    func testIntegrationCenterExposesFiveConnectedFeatures() throws {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Integrations"].tap()

        XCTAssertTrue(app.navigationBars["Integrations"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start-desk-session"].exists)
        XCTAssertTrue(app.buttons["connect-reminders"].exists || app.staticTexts["Connected"].exists)
        XCTAssertTrue(app.buttons["integration-log-water"].exists)

        let weatherButton = app.buttons["refresh-weather"]
        for _ in 0..<5 where !weatherButton.exists { app.swipeUp() }
        XCTAssertTrue(weatherButton.exists)
        XCTAssertTrue(app.staticTexts["Five actions are registered"].exists)
    }

    @MainActor
    func testCatalogSearchFilterFavoriteAndDetailFlow() throws {
        let app = XCUIApplication()
        app.launch()

        let search = app.textFields["widget-search-field"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("pomodoro")
        dismissSearchKeyboard(in: app)
        XCTAssertTrue(app.buttons["widget-catalog-row-pomodoro"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["widget-catalog-row-clock"].exists)
        if app.buttons["Remove Pomodoro from favorites"].exists {
            app.buttons["widget-favorite-pomodoro"].tap()
            XCTAssertTrue(app.buttons["Add Pomodoro to favorites"].waitForExistence(timeout: 2))
        }
        if app.buttons["Add Pomodoro to favorites"].exists {
            app.buttons["widget-favorite-pomodoro"].tap()
        }
        XCTAssertTrue(app.buttons["Remove Pomodoro from favorites"].waitForExistence(timeout: 2))
        app.terminate()
        app.launch()
        let relaunchedSearch = app.textFields["widget-search-field"]
        XCTAssertTrue(relaunchedSearch.waitForExistence(timeout: 5))
        relaunchedSearch.tap()
        relaunchedSearch.typeText("pomodoro")
        dismissSearchKeyboard(in: app)
        XCTAssertTrue(app.buttons["Remove Pomodoro from favorites"].waitForExistence(timeout: 3))
        app.buttons["widget-search-clear"].tap()
        app.segmentedControls["widget-capability-filter"].buttons["Interactive"].tap()
        XCTAssertTrue(app.buttons["widget-catalog-row-pomodoro"].waitForExistence(timeout: 3))
        app.buttons["widget-catalog-row-pomodoro"].tap()
        XCTAssertTrue(app.navigationBars["Pomodoro"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Run focused work and break sessions."].exists)
    }

    @MainActor
    func testNoMatchOffersClearSearch() throws {
        let app = XCUIApplication()
        app.launch()
        let search = app.textFields["widget-search-field"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("zzzz-no-widget")
        dismissSearchKeyboard(in: app)
        XCTAssertTrue(app.descendants(matching: .any)["widget-catalog-no-results"].waitForExistence(timeout: 3))
        app.buttons["widget-catalog-clear-search"].tap()
        XCTAssertTrue(app.buttons["widget-catalog-row-clock"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testCompetitorGapWidgetsOpenDetailPages() throws {
        let app = XCUIApplication()
        app.launch()
        let cases = [
            (query: "day agenda", rawID: "dayAgenda", title: "Day Agenda"),
            (query: "water goal", rawID: "waterGoal", title: "Water Goal"),
            (query: "medication check", rawID: "medicationCheck", title: "Medication Check"),
            (query: "quick expense", rawID: "quickExpense", title: "Quick Expense"),
            (query: "dual world clock", rawID: "dualWorldClock", title: "Dual World Clock")
        ]

        for item in cases {
            let search = app.textFields["widget-search-field"]
            XCTAssertTrue(search.waitForExistence(timeout: 5))
            if app.buttons["widget-search-clear"].exists {
                app.buttons["widget-search-clear"].tap()
            } else {
                search.tap()
                search.typeText(String(repeating: "\u{8}", count: 64))
            }
            search.tap()
            search.typeText(item.query)
            dismissSearchKeyboard(in: app)

            let row = app.buttons["widget-catalog-row-\(item.rawID)"]
            XCTAssertTrue(row.waitForExistence(timeout: 3))
            row.tap()
            XCTAssertTrue(app.navigationBars[item.title].waitForExistence(timeout: 3))
            app.navigationBars[item.title].buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.textFields["widget-search-field"].waitForExistence(timeout: 3))
        }
    }

    @MainActor
    func testDeniedCalendarShowsSettingsRecovery() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestCalendarDenied"]
        app.launch()
        let deniedCopy = app.staticTexts["Calendar access was denied."]
        let settingsButton = app.buttons["calendar-open-settings"]
        swipeCatalogUntilVisible(deniedCopy, in: app)
        swipeCatalogUntilVisible(settingsButton, in: app)
        XCTAssertTrue(deniedCopy.exists)
        XCTAssertTrue(settingsButton.exists)
    }

    @MainActor
    private func dismissSearchKeyboard(in app: XCUIApplication) {
        let searchButton = app.keyboards.buttons["Search"]
        if searchButton.waitForExistence(timeout: 1) { searchButton.tap() }
    }

    @MainActor
    private func swipeCatalogUntilVisible(_ element: XCUIElement, in app: XCUIApplication, maxAttempts: Int = 8) {
        for _ in 0..<maxAttempts where !element.exists || !element.isHittable {
            app.swipeUp()
        }
    }

    @MainActor
    func testReloadAllWidgetsShowsBestEffortFeedback() throws {
        let app = XCUIApplication()
        app.launch()
        let reload = app.buttons["reload-all-widgets"]
        swipeCatalogUntilVisible(reload, in: app)
        XCTAssertTrue(reload.exists)
        reload.tap()
        let feedback = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Requested reload for 17 widgets'")).firstMatch
        swipeCatalogUntilVisible(feedback, in: app)
        XCTAssertTrue(feedback.exists)
    }

    @MainActor
    func testCreatesDeskScreen() throws {
        let app = XCUIApplication()
        app.launch()
        openScreens(in: app)

        XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 5))
        app.buttons["screen-preset-flipClock"].tap()

        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["launch-full-screen-desk-mode"].exists)
        app.buttons["launch-full-screen-desk-mode"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["foreground-desk-screen"].waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.staticTexts["Rotate iPhone to landscape"].exists)
        app.buttons["exit-desk-screen"].tap()
        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))
        let readyStatus = app.staticTexts["Ready for the widget gallery"]
        let failedStatus = app.staticTexts["Widget data needs attention"]
        XCTAssertTrue(readyStatus.waitForExistence(timeout: 3) || failedStatus.exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testAccessibilityAudit() throws {
        let app = XCUIApplication()
        app.launch()

        try app.performAccessibilityAudit { issue in
            self.shouldIgnoreUnidentifiableWidgetCatalogIssue(issue, in: app)
        }

        openScreens(in: app)
        try app.performAccessibilityAudit { issue in
            issue.auditType == .textClipped && issue.element?.label == "Desk Screens"
        }
    }

    @MainActor
    func testDeletesDeskScreenFromSetup() throws {
        let app = XCUIApplication()
        app.launch()
        openScreens(in: app)
        app.buttons["screen-preset-minimal"].tap()

        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))
        app.buttons["Delete Screen"].tap()
        XCTAssertTrue(app.staticTexts["Delete this screen?"].waitForExistence(timeout: 2))
        app.sheets.buttons["Delete Screen"].tap()

        XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testConfiguresPinsAndDuplicatesDeskScreen() throws {
        let app = XCUIApplication()
        app.launch()
        openScreens(in: app)
        app.buttons["screen-preset-flipClock"].tap()
        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))

        let nameField = app.textFields["Screen Name"]
        nameField.tap()
        nameField.press(forDuration: 1)
        app.menuItems["Select All"].tap()
        nameField.typeText("Studio")
        app.buttons["UTC"].tap()
        app.buttons["Sunset"].tap()
        app.buttons["Save Screen"].tap()
        let widgetSaved = app.staticTexts["Screen and widget settings saved."]
        let widgetNeedsAttention = app.staticTexts["Screen saved. Widget data needs attention."]
        XCTAssertTrue(widgetSaved.waitForExistence(timeout: 3) || widgetNeedsAttention.exists)

        app.buttons["Pin Screen"].tap()
        XCTAssertTrue(app.staticTexts["Screen pinned to the top."].waitForExistence(timeout: 3))
        app.buttons["Duplicate"].tap()
        XCTAssertTrue(app.staticTexts["Created Studio Copy."].waitForExistence(timeout: 3))
    }

    @MainActor
    func testCreatesFocusScreenPreset() throws {
        let app = XCUIApplication()
        app.launch()
        openScreens(in: app)
        app.buttons["screen-preset-focus"].tap()

        XCTAssertTrue(app.navigationBars["Focus Screen"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["A calmer clock paired with the active Pomodoro session."].waitForExistence(timeout: 3))
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            XCUIApplication().launch()
        }
    }

    @MainActor
    private func openScreens(in app: XCUIApplication) {
        let screensTab = app.tabBars.buttons["Screens"]
        XCTAssertTrue(screensTab.waitForExistence(timeout: 5))
        screensTab.tap()
        XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 3))
    }

    @MainActor
    private func shouldIgnoreUnidentifiableWidgetCatalogIssue(
        _ issue: XCUIAccessibilityAuditIssue,
        in app: XCUIApplication
    ) -> Bool {
        shouldIgnoreOffscreenWidgetCatalogContrastIssue(issue, in: app)
    }

    @MainActor
    private func shouldIgnoreOffscreenWidgetCatalogContrastIssue(
        _ issue: XCUIAccessibilityAuditIssue,
        in app: XCUIApplication
    ) -> Bool {
        let canonicalCatalogText: Set<String> = [
            "Desk Clock", "A dashboard-aware clock with local or UTC time.",
            "Pomodoro", "Start, pause, resume, and reset a focus session.",
            "Countdown", "Track a deadline, trip, launch, or milestone.",
            "Today Tasks", "Keep three priorities visible and check them off.",
            "Habit Check-in", "Complete one daily habit and maintain its streak.",
            "Desk Note", "Pin a short instruction, reminder, or reference.",
            "Next Event", "See the next calendar event without opening the app.",
            "Quick Counter", "Log water, reps, calls, or any repeated count.",
            "Last Done", "See when an irregular task was last completed.",
            "Routine Checklist", "Run a recurring morning, shutdown, or travel checklist.",
            "Desk Launcher", "Open four configurable apps, URLs, or shortcuts.",
            "Day Agenda", "See the next three calendar events.",
            "Water Goal", "Log a daily water total.",
            "Medication Check", "Record one daily medication check-in.",
            "Quick Expense", "Log preset expenses against a monthly budget.",
            "Dual World Clock", "See two configured time zones."
        ]
        guard issue.auditType == .contrast,
              app.navigationBars["StandBy Widgets"].exists,
              let element = issue.element,
              element.exists,
              canonicalCatalogText.contains(element.label)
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
