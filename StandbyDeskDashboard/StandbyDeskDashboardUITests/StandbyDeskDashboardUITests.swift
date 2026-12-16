import XCTest

final class StandbyDeskDashboardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testWidgetCatalogListsEveryWidget() throws {
        let app = makeApp()
        app.launch()
        openWidgets(in: app)

        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
        let rowIDs = [
            "pomodoro", "countdown", "habit", "deskNote", "quickCounter", "lastDone",
            "routineChecklist", "deskLauncher", "waterGoal", "medicationCheck", "quickExpense"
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
        let app = makeApp()
        app.launch()
        app.tabBars.buttons["Integrations"].tap()

        XCTAssertTrue(app.navigationBars["Integrations"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["start-desk-session"].exists)
        XCTAssertTrue(app.buttons["connect-reminders"].exists || app.staticTexts["Connected"].exists)
        let water = app.buttons["integration-log-water"]
        for _ in 0..<6 where !water.exists { app.swipeUp() }
        XCTAssertTrue(water.exists)

        let weatherButton = app.buttons["refresh-weather"]
        for _ in 0..<5 where !weatherButton.exists { app.swipeUp() }
        XCTAssertTrue(weatherButton.exists)
        let shortcuts = app.staticTexts["Five actions are registered"]
        for _ in 0..<6 where !shortcuts.exists { app.swipeUp() }
        XCTAssertTrue(shortcuts.exists)
    }

    @MainActor
    func testCatalogSearchFilterFavoriteAndDetailFlow() throws {
        let app = makeApp()
        app.launch()
        openWidgets(in: app)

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
        openWidgets(in: app)
        let relaunchedSearch = app.textFields["widget-search-field"]
        XCTAssertTrue(relaunchedSearch.waitForExistence(timeout: 5))
        relaunchedSearch.tap()
        relaunchedSearch.typeText("pomodoro")
        dismissSearchKeyboard(in: app)
        XCTAssertTrue(app.buttons["Remove Pomodoro from favorites"].waitForExistence(timeout: 3))
        app.buttons["widget-search-clear"].tap()
        app.buttons["widget-capability-filter"].tap()
        app.buttons["Interactive"].tap()
        XCTAssertTrue(app.buttons["widget-catalog-row-pomodoro"].waitForExistence(timeout: 3))
        app.buttons["widget-catalog-row-pomodoro"].tap()
        XCTAssertTrue(app.navigationBars["Pomodoro"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Run focused work and break sessions."].exists)
    }

    @MainActor
    func testNoMatchOffersClearSearch() throws {
        let app = makeApp()
        app.launch()
        openWidgets(in: app)
        let search = app.textFields["widget-search-field"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("zzzz-no-widget")
        dismissSearchKeyboard(in: app)
        XCTAssertTrue(app.descendants(matching: .any)["widget-catalog-no-results"].waitForExistence(timeout: 3))
        app.buttons["widget-catalog-clear-search"].tap()
        XCTAssertTrue(app.buttons["widget-catalog-row-pomodoro"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testCompetitorGapWidgetsOpenDetailPages() throws {
        let app = makeApp()
        app.launch()
        openWidgets(in: app)
        let cases = [
            (query: "water goal", rawID: "waterGoal", title: "Water Goal"),
            (query: "medication check", rawID: "medicationCheck", title: "Medication Check"),
            (query: "quick expense", rawID: "quickExpense", title: "Quick Expense")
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
        let app = makeApp()
        app.launch()
        openWidgets(in: app)
        let reload = app.buttons["reload-all-widgets"]
        swipeCatalogUntilVisible(reload, in: app)
        XCTAssertTrue(reload.exists)
        reload.tap()
        let feedback = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Requested reload for 11 widgets'")).firstMatch
        swipeCatalogUntilVisible(feedback, in: app)
        XCTAssertTrue(feedback.exists)
    }

    @MainActor
    private func captureAcceptance(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "Acceptance-\(name)"
        image.lifetime = .keepAlways
        add(image)
    }

    @MainActor
    func testDeskIdleAndOpposingSwipes() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Flip"].waitForExistence(timeout: 8))
        app.buttons["Flip"].tap()
        app.buttons["open-clock"].tap()
        let slider = app.sliders["desk-brightness"]
        let exit = app.buttons["exit-desk-screen"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        let initial = try XCTUnwrap(slider.value as? String)
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        captureAcceptance("Flip-Visible")
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: exit)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 12), .completed)
        XCTAssertFalse(slider.exists)
        captureAcceptance("Flip-Idle")
        center.tap()
        XCTAssertTrue(exit.waitForExistence(timeout: 3))
        center.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
        XCTAssertEqual(slider.value as? String, initial)
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.45))
        edge.press(forDuration: 0.05, thenDragTo: lower)
        XCTAssertEqual(slider.value as? String, initial)
        for index in 0..<20 {
            let down = index.isMultiple(of: 2)
            (down ? center : lower).press(forDuration: 0.05, thenDragTo: down ? lower : center,
                                          withVelocity: .fast, thenHoldForDuration: 0)
            if index == 0 {
                captureAcceptance("Brightness-Feedback")
                XCTAssertTrue(slider.waitForExistence(timeout: 3))
                XCTAssertNotEqual(slider.value as? String, initial)
            }
        }
        center.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 3))
        XCTAssertEqual(slider.value as? String, initial)
        XCTAssertFalse(app.descendants(matching: .any)["brightness-feedback"].exists)
        exit.tap()
    }

    @MainActor
    func testDeskFocusSurvivesAppearanceAndBackground() throws {
        let app = makeApp()
        app.launch()
        XCTAssertTrue(app.buttons["Focus"].waitForExistence(timeout: 8))
        app.buttons["Focus"].tap()
        let open = app.buttons["open-clock"]
        open.tap()
        let toggle = app.buttons["foreground-focus-toggle"]
        let exit = app.buttons["exit-desk-screen"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        let wasRunning = toggle.value as? String == "running"
        if !wasRunning { toggle.tap() }
        XCTAssertEqual(toggle.value as? String, "running")
        exit.tap()
        app.buttons["clock-theme-sunset"].tap()
        open.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "running")
        let slider = app.sliders["desk-brightness"]
        slider.adjust(toNormalizedSliderPosition: 0.6)
        let level = try XCTUnwrap(slider.value as? String)
        XCTAssertNotEqual(level, "100%")
        captureAcceptance("Focus-Running")
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeRight
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "running")
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 3))
        XCTAssertEqual(slider.value as? String, level)
        captureAcceptance("Focus-Returned")
        if !wasRunning { toggle.tap() }
        exit.tap()
        XCUIDevice.shared.orientation = .portrait
        app.buttons["Flip"].tap()
        app.buttons["clock-theme-monochrome"].tap()
    }

    @MainActor
    func testDeskLargestTextAtMaximumDim() throws {
        let app = makeApp()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["Flip"].waitForExistence(timeout: 8))
        app.buttons["Flip"].tap()
        app.buttons["open-clock"].tap()
        let slider = app.sliders["desk-brightness"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        slider.adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(slider.value as? String, "0%")
        let reset = app.buttons["desk-brightness-reset"]
        let exit = app.buttons["exit-desk-screen"]
        for element in [reset, exit, slider] {
            XCTAssertTrue(element.isHittable)
            XCTAssertTrue(app.frame.contains(element.frame))
        }
        captureAcceptance("Large-Text-Dim")
        reset.tap()
        XCTAssertEqual(slider.value as? String, "100%")
        exit.tap()
    }

    @MainActor
    func testTemporaryBrightnessAndPickerDrafts() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestInMemoryLibrary")
        app.launch()
        openScreens(in: app)
        app.buttons["screen-preset-minimal"].tap()
        let background = app.buttons["edit-Background"]
        XCTAssertTrue(background.waitForExistence(timeout: 5))
        let original = background.value as? String
        background.tap()
        app.buttons["choice-Sunset"].tap()
        app.buttons["Cancel"].tap()
        XCTAssertEqual(background.value as? String, original)
        background.tap()
        app.buttons["choice-Aurora"].tap()
        app.buttons["Apply"].tap()
        XCTAssertEqual(background.value as? String, "Aurora")
        background.tap()
        XCTAssertTrue(app.buttons["choice-Aurora"].isSelected)
        app.buttons["choice-Midnight"].tap()
        app.navigationBars["Background"].swipeDown()
        XCTAssertTrue(background.waitForExistence(timeout: 4))
        XCTAssertEqual(background.value as? String, "Aurora")
        let adjacent = app.switches["adjacent-minutes-toggle"]
        adjacent.tap()
        let dimmer = app.sliders["night-dimmer-slider"]
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<8 where !scroll.frame.insetBy(dx: 0, dy: 12).contains(dimmer.frame) {
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.8))
            let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.45))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTAssertTrue(dimmer.isHittable)
        dimmer.adjust(toNormalizedSliderPosition: 0.4)
        let draft = try XCTUnwrap(dimmer.value as? String)
        XCTAssertNotEqual(draft, "0%")
        let launch = app.buttons["launch-full-screen-desk-mode"]
        launch.tap()
        let brightness = app.sliders["desk-brightness"]
        XCTAssertTrue(brightness.waitForExistence(timeout: 5))
        let initial = try XCTUnwrap(brightness.value as? String)
        XCTAssertNotEqual(initial, "100%")
        let face = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        face.name = "Adjacent-Minutes"
        face.lifetime = .keepAlways
        add(face)
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.3))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.68))
        top.press(forDuration: 0.1, thenDragTo: bottom)
        XCTAssertTrue(brightness.waitForExistence(timeout: 3))
        XCTAssertNotEqual(brightness.value as? String, initial)
        app.buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(brightness.value as? String, initial)
        bottom.press(forDuration: 0.1, thenDragTo: top)
        XCTAssertTrue(brightness.waitForExistence(timeout: 3))
        XCTAssertNotEqual(brightness.value as? String, initial)
        app.buttons["exit-desk-screen"].tap()
        XCTAssertEqual(dimmer.value as? String, draft)
        launch.tap()
        XCTAssertTrue(brightness.waitForExistence(timeout: 5))
        XCTAssertEqual(brightness.value as? String, initial)
        app.buttons["exit-desk-screen"].tap()
        app.buttons["Save Screen"].tap()
        XCTAssertTrue(app.staticTexts["Screen settings saved."].waitForExistence(timeout: 4))
        app.buttons["Done"].tap()
        let play = app.buttons["launch-desk-screen"].firstMatch
        for _ in 0..<5 where !play.isHittable { app.swipeUp() }
        play.tap()
        XCTAssertTrue(brightness.waitForExistence(timeout: 5))
        XCTAssertEqual(brightness.value as? String, initial)
        XCUIDevice.shared.orientation = .landscapeRight
        defer { XCUIDevice.shared.orientation = .portrait }
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.32))
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.75))
        high.press(forDuration: 0.1, thenDragTo: low)
        XCTAssertTrue(brightness.waitForExistence(timeout: 3))
        XCTAssertNotEqual(brightness.value as? String, initial)
        app.buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(brightness.value as? String, initial)
        brightness.adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(brightness.value as? String, "0%")
        XCTAssertTrue(app.buttons["exit-desk-screen"].isHittable)
        app.buttons["exit-desk-screen"].tap()
    }

    @MainActor
    func testCreatesDeskScreen() throws {
        let app = makeApp()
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
        XCTAssertTrue(app.sliders["desk-brightness"].exists)
        app.buttons["exit-desk-screen"].tap()
        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))
        let save = app.buttons["Save Screen"]
        for _ in 0..<8 where !save.isHittable { app.swipeUp() }
        XCTAssertTrue(save.isHittable)
        save.tap()
        XCTAssertTrue(app.staticTexts["Screen settings saved."].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testClockAccessibilityAudit() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestDisableAnimations")
        app.launch()
        waitForAuditToSettle(in: app, navigationTitle: "Desk Clock")
        try app.performAccessibilityAudit()
    }

    @MainActor
    func testAccessibilityAudit() throws {
        continueAfterFailure = true
        let app = makeApp()
        app.launchArguments += ["-UITestInMemoryLibrary", "-UITestDisableAnimations"]
        app.launch()
        openWidgets(in: app)

        waitForAuditToSettle(in: app, navigationTitle: "StandBy Widgets")
        try app.performAccessibilityAudit { issue in
            self.attachAccessibilityFinding(issue, in: app, stage: "Catalog")
            return self.shouldIgnoreObscuredListContrastIssue(issue, in: app, allowTabBarOverlap: true)
        }

        openScreens(in: app)
        waitForAuditToSettle(in: app, navigationTitle: "Desk Screens")
        try app.performAccessibilityAudit { issue in
            self.attachAccessibilityFinding(issue, in: app, stage: "Library-Top")
            return self.shouldIgnoreObscuredListContrastIssue(issue, in: app)
        }

        let footer = revealLibraryFooter(in: app)
        XCTAssertGreaterThanOrEqual(footer.frame.minY, app.navigationBars.firstMatch.frame.maxY)
        XCTAssertLessThanOrEqual(footer.frame.maxY, app.tabBars.firstMatch.frame.minY,
                                 "Audit the entire footer above the tab bar.")
        waitForAuditToSettle(in: app, navigationTitle: "Desk Screens")
        try app.performAccessibilityAudit { issue in
            self.attachAccessibilityFinding(issue, in: app, stage: "Library-Footer")
            return self.shouldIgnoreObscuredListContrastIssue(issue, in: app)
        }
    }

    @MainActor
    func testLargestTextKeepsCatalogAndLibraryOperable() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestInMemoryLibrary")
        app.launch()
        openScreens(in: app)
        let labels = [
            "Flip Clock", "Bold split-flap inspired time for viewing across the room.",
            "Minimal Clock", "Quiet time, date, and a personal caption.",
            "Focus Screen", "A calmer clock paired with the active Pomodoro session.",
            "No Desk Screens", "Choose a style above to create a foreground desk clock.",
            "Foreground screens stay awake. Rotate sideways and plug in for desk use."
        ]
        var baselineHeights: [String: CGFloat] = [:]
        for label in labels {
            let text = label.hasPrefix("Foreground screens")
                ? revealLibraryFooter(in: app)
                : app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
            revealText(text, in: app)
            baselineHeights[label] = text.frame.height
        }
        app.terminate()

        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        openWidgets(in: app)
        XCTAssertTrue(app.textFields["widget-search-field"].waitForExistence(timeout: 5))
        let catalog = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        catalog.name = "Release-Catalog-LargestText"
        catalog.lifetime = .keepAlways
        add(catalog)
        app.textFields["widget-search-field"].tap()
        app.textFields["widget-search-field"].typeText("pomodoro")
        dismissSearchKeyboard(in: app)
        let result = app.buttons["widget-catalog-row-pomodoro"]
        for _ in 0..<10 where !result.exists { app.swipeUp() }
        XCTAssertTrue(result.waitForExistence(timeout: 3))
        openScreens(in: app)
        for (index, label) in labels.enumerated() {
            let text = label.hasPrefix("Foreground screens")
                ? revealLibraryFooter(in: app)
                : app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
            revealText(text, in: app)
            XCTAssertGreaterThan(text.frame.height, (baselineHeights[label] ?? 0) + 5, "Text must resize: \(label)")
            XCTAssertTrue(
                text.frame.minX >= app.windows.firstMatch.frame.minX - 1
                    && text.frame.maxX <= app.windows.firstMatch.frame.maxX + 1,
                "Largest-text content must fit the screen width: \(label)"
            )
            let library = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            library.name = "Release-Library-LargestText-\(index)"
            library.lifetime = .keepAlways
            add(library)
        }
        let minimal = app.buttons["screen-preset-minimal"]
        for _ in 0..<20 where !minimal.isHittable { app.swipeDown() }
        XCTAssertTrue(minimal.isHittable)
        minimal.tap()
        XCTAssertTrue(app.buttons["launch-full-screen-desk-mode"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testDeletesDeskScreenFromSetup() throws {
        let app = makeApp()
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
        let app = makeApp()
        app.launch()
        openScreens(in: app)
        app.buttons["screen-preset-flipClock"].tap()
        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.switches["burn-in-protection-toggle"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.segmentedControls["time-format-picker"].exists)
        XCTAssertTrue(app.sliders["night-dimmer-slider"].exists)

        let nameField = app.textFields["Screen Name"]
        nameField.tap()
        let existingName = nameField.value as? String ?? ""
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existingName.count))
        nameField.typeText("Studio\n")
        app.buttons["UTC"].tap()
        app.buttons["edit-Background"].tap()
        app.buttons["choice-Sunset"].tap()
        app.buttons["Apply"].tap()
        let save = app.buttons["Save Screen"]
        for _ in 0..<8 where !save.isHittable { app.swipeUp() }
        XCTAssertTrue(save.isHittable)
        save.tap()
        XCTAssertTrue(app.staticTexts["Screen settings saved."].waitForExistence(timeout: 3))

        app.buttons["Pin Screen"].tap()
        XCTAssertTrue(app.staticTexts["Screen pinned to the top."].waitForExistence(timeout: 3))
        app.buttons["Duplicate"].tap()
        XCTAssertTrue(app.staticTexts["Created Studio Copy."].waitForExistence(timeout: 3))
        app.terminate()
        app.launch()
        openScreens(in: app)
        XCTAssertTrue(app.staticTexts["Studio"].waitForExistence(timeout: 3), "Saved screen must survive relaunch.")
    }

    @MainActor
    func testCreatesFocusScreenPreset() throws {
        let app = makeApp()
        app.launch()
        openScreens(in: app)
        app.buttons["screen-preset-focus"].tap()

        XCTAssertTrue(app.staticTexts["Screen Configuration"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["A calmer clock paired with the active Pomodoro session."].waitForExistence(timeout: 3))
        XCTAssertTrue(app.steppers["focus-duration-stepper"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.steppers["break-duration-stepper"].exists)
        XCTAssertTrue(app.switches["auto-start-interval-toggle"].exists)
        XCTAssertTrue(app.steppers["long-break-duration-stepper"].exists)
        XCTAssertTrue(app.steppers["long-break-rounds-stepper"].exists)
        let screenName = try XCTUnwrap(app.textFields["Screen Name"].value as? String)
        let autoStart = app.switches["auto-start-interval-toggle"]
        if autoStart.value as? String == "1" { autoStart.tap() }
        app.buttons["Save Screen"].tap()
        XCTAssertTrue(app.staticTexts["Screen and focus intervals saved."].waitForExistence(timeout: 3))
        app.buttons["launch-full-screen-desk-mode"].tap()
        let focusToggle = app.buttons["foreground-focus-toggle"]
        XCTAssertTrue(focusToggle.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["foreground-focus-skip"].exists)
        focusToggle.tap()
        expectation(
            for: NSPredicate(format: "value == %@", "running"),
            evaluatedWith: focusToggle
        )
        waitForExpectations(timeout: 3)
        focusToggle.tap()
        expectation(for: NSPredicate(format: "value == %@", "paused"), evaluatedWith: focusToggle)
        waitForExpectations(timeout: 3)
        reopenFocusScreen(named: screenName, in: app)
        XCTAssertEqual(app.buttons["foreground-focus-toggle"].value as? String, "paused")
        XCTAssertEqual(app.buttons["foreground-focus-toggle"].label, "Resume Focus")
        app.buttons["foreground-focus-toggle"].tap()
        expectation(for: NSPredicate(format: "value == %@", "running"), evaluatedWith: app.buttons["foreground-focus-toggle"])
        waitForExpectations(timeout: 3)
        app.buttons["foreground-focus-skip"].tap()
        XCTAssertTrue(app.buttons["Start Break"].waitForExistence(timeout: 3))
        reopenFocusScreen(named: screenName, in: app)
        XCTAssertEqual(app.buttons["foreground-focus-toggle"].value as? String, "idle")
        XCTAssertEqual(app.buttons["foreground-focus-toggle"].label, "Start Break")
        app.buttons["foreground-focus-reset"].tap()
        expectation(
            for: NSPredicate(format: "value == %@", "idle"),
            evaluatedWith: focusToggle
        )
        waitForExpectations(timeout: 3)
        app.buttons["exit-desk-screen"].tap()
    }

    @MainActor
    func testAppStoreScreenshots() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = makeApp()
        app.launchArguments += ["-UITestInMemoryLibrary", "-UITestAppStoreScreenshots"]
        app.launchEnvironment["UITestAppearance"] = "Light"
        app.launch()
        XCTAssertTrue(app.buttons["open-clock"].waitForExistence(timeout: 5))
        app.buttons["Flip"].tap()
        app.buttons["clock-theme-midnight"].tap()
        attachAppStoreScreenshot("00-Desk-Clock")
        openWidgets(in: app)
        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
        attachAppStoreScreenshot("01-Widgets")

        openScreens(in: app)
        let demo = app.staticTexts["Quiet Desk"]
        revealText(demo, in: app)
        XCTAssertTrue(demo.isHittable)
        attachAppStoreScreenshot("02-Desk-Screens")

        let launch = app.buttons["launch-desk-screen"].firstMatch
        for _ in 0..<8 where !launch.isHittable { app.swipeUp() }
        XCTAssertTrue(launch.isHittable)
        launch.tap()
        XCTAssertTrue(app.buttons["exit-desk-screen"].waitForExistence(timeout: 5))
        attachAppStoreScreenshot("03-Minimal-Clock")
    }

    @MainActor
    private func attachAppStoreScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "AppStore-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)]) {
            makeApp().launch()
        }
    }

    @MainActor
    func testClockIsReadyWithoutSetupAndFocusIsReachable() throws {
        let app = makeApp()
        app.launch()
        let open = app.buttons["open-clock"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        XCTAssertTrue(open.isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["release-guide"].exists)
        app.buttons["Flip"].tap()
        let home = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        home.name = "Release-Clock"
        home.lifetime = .keepAlways
        add(home)
        open.tap()
        let exit = app.buttons["exit-desk-screen"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        exit.tap()
        app.buttons["Minimal"].tap()
        app.buttons["clock-theme-sunset"].tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["clock-theme-sunset"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["clock-theme-sunset"].isSelected)
        XCTAssertTrue(app.buttons["Minimal"].isSelected)
        app.buttons["Focus"].tap()
        XCTAssertEqual(open.label, "Open Focus timer")
        open.tap()
        XCTAssertTrue(app.buttons["foreground-focus-toggle"].waitForExistence(timeout: 5))
        exit.tap()
        app.buttons["Flip"].tap()
        app.buttons["clock-theme-monochrome"].tap()
        app.buttons["release-guide-button"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["release-guide"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["release-guide-setup"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["release-guide-privacy"].exists)
        app.buttons["Done"].tap()
        openScreens(in: app)
    }

    @MainActor
    func testReleaseGuideRemainsAvailableFromWidgetCatalog() throws {
        let app = makeApp()
        app.launch()
        openWidgets(in: app)

        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
        app.buttons["release-guide-button"].tap()
        XCTAssertTrue(app.navigationBars["Desk Dashboard Guide"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Version 1.0 (1)"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testReleaseScreenStylesRemainOperableInLandscape() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = makeApp()
        app.launch()
        openScreens(in: app)

        for style in ["flipClock", "minimal", "focus"] {
            app.buttons["screen-preset-\(style)"].tap()
            XCTAssertTrue(app.buttons["launch-full-screen-desk-mode"].waitForExistence(timeout: 3))
            app.buttons["launch-full-screen-desk-mode"].tap()
            XCUIDevice.shared.orientation = .landscapeLeft
            let landscape = NSPredicate { _, _ in
                let frame = app.windows.firstMatch.frame
                return frame.width > frame.height
            }
            expectation(for: landscape, evaluatedWith: app.windows.firstMatch)
            waitForExpectations(timeout: 5)
            let exit = app.buttons["exit-desk-screen"]
            XCTAssertTrue(exit.waitForExistence(timeout: 3))
            XCTAssertTrue(exit.isHittable)
            XCTAssertTrue(app.windows.firstMatch.frame.insetBy(dx: -1, dy: -1).contains(exit.frame))
            print("RELEASE_GEOMETRY: window=\(app.windows.firstMatch.frame) screen=\(app.descendants(matching: .any)["foreground-desk-screen"].firstMatch.frame)")
            let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screenshot.name = "Release-\(style)-landscape"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            if style == "focus" {
                XCTAssertTrue(app.buttons["foreground-focus-toggle"].isHittable)
                XCTAssertTrue(app.buttons["foreground-focus-skip"].isHittable)
            }
            exit.tap()
            XCUIDevice.shared.orientation = .portrait
            app.buttons["Done"].tap()
            XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 3))
        }
    }

    @MainActor
    func testReleaseCatalogAndLibraryAppearances() throws {
        for appearance in ["Light", "Dark"] {
            let app = makeApp()
            app.launchEnvironment["UITestAppearance"] = appearance
            app.launch()
            openWidgets(in: app)
            XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
            let catalog = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            catalog.name = "Release-Catalog-\(appearance)"
            catalog.lifetime = .keepAlways
            add(catalog)
            openScreens(in: app)
            let library = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            library.name = "Release-Library-\(appearance)"
            library.lifetime = .keepAlways
            add(library)
            app.terminate()
        }
    }

    @MainActor
    private func reopenFocusScreen(named name: String, in app: XCUIApplication) {
        app.terminate()
        app.launch()
        openScreens(in: app)
        let launch = app.buttons["Launch \(name)"]
        for _ in 0..<12 where !launch.isHittable { app.swipeUp() }
        XCTAssertTrue(launch.isHittable)
        launch.tap()
        XCTAssertTrue(app.buttons["foreground-focus-toggle"].waitForExistence(timeout: 3))
    }

    @MainActor
    private func waitForAuditToSettle(in app: XCUIApplication, navigationTitle: String) {
        XCTAssertTrue(app.navigationBars[navigationTitle].waitForExistence(timeout: 5))
        // Allow list layout and scroll deceleration to finish before sampling contrast.
        let idle = XCTestExpectation(description: "Accessibility audit settling interval")
        XCTAssertEqual(XCTWaiter.wait(for: [idle], timeout: 1), .timedOut)
    }

    @MainActor
    private func attachAccessibilityFinding(
        _ issue: XCUIAccessibilityAuditIssue,
        in app: XCUIApplication,
        stage: String
    ) {
        let elementDetails: String
        if let element = issue.element, element.exists {
            elementDetails = "frame=\(element.frame) type=\(element.elementType.rawValue) identifier=\(element.identifier) label=\(element.label)\n\(element.debugDescription)"
        } else {
            elementDetails = "unmapped or unavailable element"
        }
        let details = "\(stage): \(issue.compactDescription): \(issue.detailedDescription)\nElement: \(elementDetails)"
        print("RELEASE_ACCESSIBILITY: \(details)")
        let attachment = XCTAttachment(string: details)
        attachment.name = "Accessibility-\(stage)-\(issue.compactDescription)"
        attachment.lifetime = .keepAlways
        add(attachment)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Accessibility-\(stage)-\(issue.compactDescription)-Screenshot"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    private func revealLibraryFooter(in app: XCUIApplication) -> XCUIElement {
        let footer = app.staticTexts["library.footer"]
        for _ in 0..<12 where !footer.exists || !footer.isHittable {
            // SwiftUI List is a collection view on current iOS and a table on older runtimes.
            if app.collectionViews.firstMatch.exists {
                app.collectionViews.firstMatch.swipeUp()
            } else if app.tables.firstMatch.exists {
                app.tables.firstMatch.swipeUp()
            } else {
                app.swipeUp()
            }
        }
        XCTAssertTrue(footer.exists && footer.isHittable, "Library footer must be reachable.")
        revealText(footer, in: app)
        return footer
    }

    @MainActor
    private func revealText(_ text: XCUIElement, in app: XCUIApplication) {
        let top = app.navigationBars.firstMatch.frame.maxY
        let bottom = app.tabBars.firstMatch.frame.minY
        let viewportHeight = bottom - top
        func scroll(by distance: CGFloat) {
            // Slow, bounded drags avoid momentum skipping over a nearly fitting
            // paragraph and oscillating between its first and last lines on SE.
            // Short corrections otherwise stay inside the gesture threshold and never scroll.
            let magnitude = min(viewportHeight * 0.2, max(abs(distance), 24))
            let delta = distance < 0 ? -magnitude : magnitude
            let start = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: app.frame.midX, dy: top + viewportHeight * 0.5))
            let end = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: app.frame.midX, dy: top + viewportHeight * 0.5 + delta))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        var sawFirstLine = false
        var sawLastLine = false
        for _ in 0..<60 {
            if text.exists {
                let frame = text.frame
                if frame.minY >= top && frame.maxY <= bottom { return }
                // A wrapped AX paragraph may exceed the viewport. Verify that both
                // ends can scroll into view instead of requiring simultaneous fit.
                if frame.height > viewportHeight {
                    sawFirstLine = sawFirstLine || (frame.minY >= top && frame.minY < bottom)
                    sawLastLine = sawLastLine || (frame.maxY > top && frame.maxY <= bottom)
                    if sawFirstLine && sawLastLine { return }
                    if !sawFirstLine && frame.minY < top {
                        scroll(by: top - frame.minY + 4)
                        continue
                    }
                } else if frame.minY < top {
                    scroll(by: top - frame.minY + 4)
                    continue
                }
            }
            if text.exists {
                scroll(by: min(-8, bottom - text.frame.maxY - 4))
            } else {
                scroll(by: -viewportHeight * 0.2)
            }
        }
        XCTFail("Text was not fully reachable in the scrollable viewport: \(text.debugDescription)")
    }

    @MainActor
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-UITestSession")
        return app
    }

    @MainActor
    private func openWidgets(in app: XCUIApplication) {
        let widgets = app.tabBars.buttons["Widgets"]
        XCTAssertTrue(widgets.waitForExistence(timeout: 5))
        widgets.tap()
    }

    @MainActor
    private func openScreens(in app: XCUIApplication) {
        let screensTab = app.tabBars.buttons["Screens"]
        XCTAssertTrue(screensTab.waitForExistence(timeout: 5))
        screensTab.tap()
        XCTAssertTrue(app.navigationBars["Desk Screens"].waitForExistence(timeout: 3))
    }

    @MainActor
    private func shouldIgnoreObscuredListContrastIssue(
        _ issue: XCUIAccessibilityAuditIssue,
        in app: XCUIApplication,
        allowTabBarOverlap: Bool = false
    ) -> Bool {
        let canonicalCatalogText: Set<String> = [
            "Pomodoro", "Start, pause, resume, and reset a focus session.",
            "Countdown", "Track a deadline, trip, launch, or milestone.",
            "Habit Check-in", "Complete one daily habit and maintain its streak.",
            "Desk Note", "Pin a short instruction, reminder, or reference.",
            "Quick Counter", "Log water, reps, calls, or any repeated count.",
            "Last Done", "See when an irregular task was last completed.",
            "Routine Checklist", "Run a recurring morning, shutdown, or travel checklist.",
            "Desk Launcher", "Open four configurable apps, URLs, or shortcuts.",
            "Water Goal", "Log a daily water total.",
            "Medication Check", "Record one daily medication check-in.",
            "Quick Expense", "Log preset expenses against a monthly budget.",
            "Configurable", "Interactive", "Configurable · Interactive"
        ]
        guard issue.auditType == .contrast,
              let element = issue.element,
              element.exists,
              !element.frame.isEmpty
        else { return false }

        let navigationBar = app.navigationBars.firstMatch
        // The sticky section header can slide under the navigation bar on scroll.
        // Match its actual frame; a readable header or an unmapped finding still fails.
        if app.navigationBars["Desk Screens"].exists,
           element.label == "Start with a style",
           navigationBar.exists,
           element.frame.intersects(navigationBar.frame) {
            return true
        }

        guard app.navigationBars["StandBy Widgets"].exists,
              canonicalCatalogText.contains(element.label)
        else { return false }
        let tabBar = app.tabBars.firstMatch
        guard tabBar.exists else { return false }

        // iOS 26 glass overlays scrollable catalog rows. Exclude only mapped row
        // text whose frame actually intersects the bar; it can scroll into view.
        // Library/footer audits must still verify the entire footer above the bar.
        return allowTabBarOverlap && element.frame.intersects(tabBar.frame)
    }
}
