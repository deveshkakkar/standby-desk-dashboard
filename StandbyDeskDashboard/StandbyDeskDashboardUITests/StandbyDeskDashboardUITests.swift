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
        app.buttons["Integrations"].firstMatch.tap()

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
    private func launchJourney() -> XCUIApplication {
        let app = makeApp()
        app.launchArguments.append("-ShowAcceptanceTouches")
        app.launch()
        showControls(app)
        return app
    }

    @MainActor
    private func surface(_ app: XCUIApplication) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.51, dy: 0.46))
    }

    @MainActor
    private func showControls(_ app: XCUIApplication) {
        if !app.buttons["open-clock"].waitForExistence(timeout: 2) { surface(app).tap() }
        XCTAssertTrue(app.buttons["open-clock"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func customize(_ app: XCUIApplication, face: Int) {
        app.buttons["Customize"].tap()
        app.buttons["wide-face-\(face)"].tap()
    }

    @MainActor
    private func done(_ app: XCUIApplication) { app.buttons["collapse-customize"].tap() }

    @MainActor
    func testClockImmediateDisplay() {
        let app = launchJourney()
        captureAcceptance("Home")
        app.buttons["open-clock"].tap()
        XCTAssertTrue(app.buttons["Customize"].waitForNonExistence(timeout: 3))
        captureAcceptance("Full")
        app.terminate()
        app.launch()
        XCTAssertFalse(app.buttons["Customize"].exists)
        surface(app).tap()
        XCTAssertTrue(app.buttons["Customize"].waitForExistence(timeout: 4))
    }

    @MainActor
    func testIllustratedSceneFrames() {
        let app = makeApp()
        app.launchEnvironment["WidehourSceneProof"] = "1"
        app.launch()
        showControls(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        customize(app, face: 0)
        app.buttons["palette-cobalt"].tap()
        app.buttons["scene-night"].tap()
        for wide in [true, false] {
            let layout = wide ? "Landscape" : "Portrait"
            XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
            Thread.sleep(forTimeInterval: 0.85)
            captureAcceptance(layout + "-Picker")
            for scene in ["night", "alpine", "court", "vinyl"] {
                let choice = app.buttons["scene-" + scene]
                choice.tap()
                XCTAssertTrue(choice.isSelected)
                XCTAssertFalse(app.buttons["palette-cobalt"].isSelected)
                done(app)
                Thread.sleep(forTimeInterval: 0.35)
                captureAcceptance(layout + "-" + scene + "-Visible")
                app.buttons["open-clock"].tap()
                XCTAssertTrue(app.buttons["Customize"].waitForNonExistence(timeout: 3))
                captureAcceptance(layout + "-" + scene)
                surface(app).tap()
                XCTAssertTrue(app.buttons["Customize"].waitForExistence(timeout: 3))
                app.buttons["Customize"].tap()
            }
            app.buttons["scene-night"].tap()
        }
        app.buttons["palette-cobalt"].tap()
        XCTAssertFalse(app.buttons["scene-night"].isSelected)
        done(app)
    }

    @MainActor
    func testClockSceneJourney() throws {
        let app = launchJourney()
        let buttons = app.buttons
        buttons["Customize"].tap()
        if !buttons["scene-night"].exists { buttons["wide-face-0"].tap() }
        for scene in ["alpine", "court", "vinyl", "night"] {
            buttons["scene-" + scene].tap()
            Thread.sleep(forTimeInterval: 0.65)
        }
        done(app)
        buttons["save-as-screen"].tap()
        let name = try XCTUnwrap(app.textFields["Screen Name"].value as? String)
        XCTAssertTrue(name.hasPrefix("Night Line"))
        captureAcceptance("SceneSave")
        buttons["save-screen"].tap()
        XCTAssertTrue(app.staticTexts["clock-receipt"].waitForExistence(timeout: 5))
        buttons["Customize"].tap()
        buttons["scene-alpine"].tap()
        done(app)
        app.terminate()
        app.launch()
        showControls(app)
        captureAcceptance("AlpineReturn")
        openScreens(in: app)
        let card = buttons["Open " + name].firstMatch
        captureAcceptance("SceneLibrary")
        card.tap()
        let exit = buttons["exit-saved-screen"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        captureAcceptance("SceneReopened")
        let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.35))
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.66))
        upper.press(forDuration: 0.08, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.2)
        captureAcceptance("SceneDim")
        buttons["Display"].tap()
        let level = app.sliders["desk-brightness"]
        XCTAssertNotEqual(level.value as? String, "100%")
        buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(level.value as? String, "100%")
        done(app)
        exit.tap()
        let edit = buttons["Edit " + name].firstMatch
        edit.tap()
        XCTAssertTrue(buttons["scene-night"].isSelected)
        buttons["scene-court"].tap()
        buttons["Cancel"].tap()
        buttons["Discard changes"].tap()
        edit.tap()
        XCTAssertTrue(buttons["scene-night"].isSelected)
        buttons["scene-vinyl"].tap()
        captureAcceptance("SceneEdit")
        buttons["save-screen"].tap()
        card.tap()
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        captureAcceptance("SceneEdited")
        exit.tap()
        app.tabBars.buttons["Clock"].tap()
        buttons["Customize"].tap()
        XCTAssertTrue(buttons["scene-alpine"].isSelected)
        buttons["scene-night"].tap()
        done(app)
        let focus = buttons["Focus"], toggle = buttons["foreground-focus-toggle"]
        focus.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        if toggle.value as? String != "running" { toggle.tap() }
        Thread.sleep(forTimeInterval: 13.95)
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        Thread.sleep(forTimeInterval: 0.45)
        captureAcceptance("ScenePaused")
        buttons["exit-desk-screen"].tap()
        let paused = focus.label
        XCTAssertTrue(paused.contains("Paused"))
        captureAcceptance("SceneShortcut")
        focus.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        Thread.sleep(forTimeInterval: 0.55)
        captureAcceptance("SceneReturn")
        buttons["exit-desk-screen"].tap()
        XCTAssertEqual(focus.label, paused)
        focus.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "running")
        Thread.sleep(forTimeInterval: 1.2)
        toggle.tap()
        buttons["exit-desk-screen"].tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        Thread.sleep(forTimeInterval: 0.7)
        buttons["open-clock"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        surface(app).tap()
        buttons["Customize"].tap()
        buttons["palette-cobalt"].tap()
        done(app)
    }

    @MainActor
    func testWidehourReference() {
        let app = makeApp()
        app.launchEnvironment["WidehourReference"] = "1"
        app.launch()
        showControls(app)
        customize(app, face: 0)
        app.buttons["palette-cobalt"].tap()
        done(app)
        defer { XCUIDevice.shared.orientation = .portrait }
        for wide in [false,true] {
            let label = wide ? "Landscape" : "Portrait"
            XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
            Thread.sleep(forTimeInterval: 0.8)
            captureAcceptance(label + "-Clock")
            app.buttons["open-clock"].tap()
            XCTAssertFalse(app.buttons["Customize"].exists)
            Thread.sleep(forTimeInterval: 0.35)
            captureAcceptance(label + "-Rest")
            surface(app).tap()
            app.buttons["Display"].tap()
            captureAcceptance(label + "-Display")
            done(app)
            app.buttons["Customize"].tap()
            captureAcceptance(label + "-Customize")
            app.buttons["above-time"].tap()
            captureAcceptance(label + "-Details")
            app.navigationBars.buttons.firstMatch.tap()
            for (index, name) in [(1, "Flip"), (2, "Rolling"), (0, "Crossing")] {
                app.buttons["wide-face-\(index)"].tap()
                done(app)
                app.buttons["open-clock"].tap()
                captureAcceptance(label + "-" + name)
                surface(app).tap()
                if index != 0 { app.buttons["Customize"].tap() }
            }
        }
    }

    @MainActor
    func testClockQuickCopy() throws {
        let app = launchJourney()
        app.buttons["save-as-screen"].tap()
        let field = app.textFields["Screen Name"]
        let name = try XCTUnwrap(field.value as? String)
        XCTAssertFalse(name.isEmpty)
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        XCTAssertFalse(app.buttons["Rolling"].exists)
        XCTAssertTrue(app.buttons["save-screen"].isHittable)
        captureAcceptance("QuickSave")
        app.buttons["save-screen"].tap()
        XCTAssertTrue(app.staticTexts["clock-receipt"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["clock-receipt"].label, "\(name) saved")
        captureAcceptance("Receipt")
        openScreens(in: app)
        XCTAssertTrue(app.buttons["Open \(name)"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testClockReturnJourney() throws {
        let app = launchJourney()
        let hide = app.buttons["open-clock"]
        hide.tap()
        captureAcceptance("LiveRest")
        Thread.sleep(forTimeInterval: 1.0)
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.67, dy: 0.31))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.67, dy: 0.69))
        top.press(forDuration: 0.05, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.2)
        Thread.sleep(forTimeInterval: 0.8)
        bottom.press(forDuration: 0.05, thenDragTo: top, withVelocity: .slow, thenHoldForDuration: 0.2)
        surface(app).tap()
        // This journey exercises the Crossing palette even on an upgraded install.
        customize(app, face: 0)
        app.buttons["palette-cobalt"].tap()
        done(app)
        app.buttons["save-as-screen"].tap()
        let name = try XCTUnwrap(app.textFields["Screen Name"].value as? String)
        captureAcceptance("LiveSave")
        app.buttons["save-screen"].tap()
        XCTAssertTrue(app.staticTexts["clock-receipt"].waitForExistence(timeout: 5))
        customize(app, face: 0)
        app.buttons["palette-ember"].tap()
        captureAcceptance("LiveCustomize")
        done(app)
        let shortcut = app.buttons["Focus"]
        shortcut.tap()
        let toggle = app.buttons["foreground-focus-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        if toggle.value as? String != "running" { toggle.tap() }
        Thread.sleep(forTimeInterval: 13.3)
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        captureAcceptance("LivePaused")
        let exit = app.buttons["exit-desk-screen"]
        // The wall clock reloads its shortcut in the cover's onDismiss.
        // XCTest can see the underlying button while the cover is sliding away.
        func exitFocus() {
            exit.tap()
            XCTAssertTrue(exit.waitForNonExistence(timeout: 5))
            XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        }
        exitFocus()
        let paused = shortcut.label
        captureAcceptance("LiveShortcut")
        shortcut.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        captureAcceptance("LiveReturn")
        exitFocus()
        XCTAssertEqual(shortcut.label, paused)
        app.terminate()
        app.launch()
        XCTAssertTrue(shortcut.waitForExistence(timeout: 10))
        XCTAssertEqual(shortcut.label, paused)
        openScreens(in: app)
        let card = app.buttons["Open \(name)"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        captureAcceptance("LiveScreens")
        card.tap()
        XCTAssertFalse(app.buttons["Customize"].exists)
        app.buttons["Display"].tap()
        app.buttons["desk-brightness-reset"].tap()
        done(app)
        shortcut.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        exitFocus()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        Thread.sleep(forTimeInterval: 0.7)
        hide.tap()
        Thread.sleep(forTimeInterval: 1.4)
        captureAcceptance("SavedWide")
        surface(app).tap()
        app.buttons["exit-saved-screen"].tap()
        XCTAssertTrue(app.buttons["exit-saved-screen"].waitForNonExistence(timeout: 5))
        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 0.7)
        let edit = app.buttons["Edit \(name)"].firstMatch
        edit.tap()
        app.buttons["palette-fog"].tap()
        captureAcceptance("PaletteEdit")
        app.buttons["save-screen"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        captureAcceptance("SavedFog")
        app.tabBars.buttons["Clock"].tap()
        customize(app, face: 0)
        XCTAssertTrue(app.buttons["palette-ember"].isSelected)
        app.buttons["palette-cobalt"].tap()
        done(app)
    }

    @MainActor
    func testClockSavedCopyRoundTrip() throws {
        let app = launchJourney()
        customize(app, face: 3)
        app.buttons["Minimal"].tap()
        app.buttons["clock-theme-sunset"].tap()
        captureAcceptance("Personalize")
        done(app)
        app.buttons["save-as-screen"].tap()
        let name = app.textFields["Screen Name"]
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: try XCTUnwrap(name.value as? String).count))
        name.typeText("Evening\n")
        app.buttons["save-screen"].tap()
        let receipt = app.staticTexts["clock-receipt"]
        XCTAssertTrue(receipt.waitForExistence(timeout: 5))
        XCTAssertEqual(receipt.label, "Evening saved")
        app.buttons["Customize"].tap()
        app.buttons["clock-theme-aurora"].tap()
        XCTAssertFalse(receipt.exists)
        app.buttons["wide-face-2"].tap()
        done(app)
        captureAcceptance("AfterChange")
        app.terminate()
        app.launch()
        openScreens(in: app)
        let card = app.buttons["Open Evening"].firstMatch
        captureAcceptance("SavedCards")
        card.tap()
        captureAcceptance("Evening")
        app.buttons["exit-saved-screen"].tap()
        let edit = app.buttons["Edit Evening"].firstMatch
        edit.tap()
        XCTAssertTrue(app.buttons["Minimal"].isSelected)
        XCTAssertTrue(app.buttons["clock-theme-sunset"].isSelected)
        captureAcceptance("Edit")
        app.buttons["clock-theme-aurora"].tap()
        app.buttons["save-screen"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        openScreens(in: app)
        card.tap()
        captureAcceptance("Updated")
        app.buttons["exit-saved-screen"].tap()
        edit.tap()
        XCTAssertTrue(app.buttons["clock-theme-aurora"].isSelected)
        XCTAssertTrue(app.buttons["Minimal"].isSelected)
        app.buttons["Cancel"].tap()
        app.tabBars.buttons["Clock"].tap()
        app.buttons["Customize"].tap()
        XCTAssertTrue(app.buttons["wide-face-2"].isSelected)
        XCTAssertFalse(receipt.exists)
        app.buttons["wide-face-0"].tap()
        done(app)
    }

    @MainActor
    func testClockSwipeBothOrientations() throws {
        let app = launchJourney()
        defer { XCUIDevice.shared.orientation = .portrait }
        app.buttons["open-clock"].tap()
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            let up = app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.31))
            let down = app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.69))
            up.press(forDuration: 0.1, thenDragTo: down, withVelocity: .slow, thenHoldForDuration: 0.2)
            captureAcceptance("Dim-\(orientation.rawValue)")
            down.press(forDuration: 0.1, thenDragTo: up, withVelocity: .slow, thenHoldForDuration: 0.2)
            captureAcceptance("Restored-\(orientation.rawValue)")
            XCTAssertTrue(app.staticTexts["dim-percent"].waitForNonExistence(timeout: 3))
            XCTAssertFalse(app.buttons["Display"].exists)
            surface(app).tap()
            app.buttons["Display"].tap()
            XCTAssertEqual(app.sliders["desk-brightness"].value as? String, "100%")
            done(app)
            app.buttons["open-clock"].tap()
        }
        surface(app).tap()
    }

    @MainActor
    func testClockTemporaryFocus() throws {
        let app = launchJourney()
        let toggle = app.buttons["foreground-focus-toggle"]
        app.buttons["Focus"].tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        if toggle.value as? String != "running" { toggle.tap() }
        XCTAssertEqual(toggle.value as? String, "running")
        captureAcceptance("TimerStarted")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        captureAcceptance("TimerPaused")
        app.buttons["exit-desk-screen"].tap()
        let shortcut = app.buttons["Focus"]
        let paused = shortcut.label
        XCTAssertTrue(paused.contains("Paused"), paused)
        captureAcceptance("PausedShortcut")
        shortcut.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        captureAcceptance("TimerReturned")
        app.buttons["exit-desk-screen"].tap()
        XCTAssertEqual(shortcut.label, paused)
        shortcut.tap()
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "running")
        toggle.tap()
        app.buttons["exit-desk-screen"].tap()
    }

    @MainActor
    func testDeskIdleAndOpposingSwipes() throws {
        let app = launchJourney()
        app.buttons["open-clock"].tap()
        let center = surface(app)
        center.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.46)))
        XCTAssertFalse(app.buttons["Customize"].exists)
        XCTAssertFalse(app.staticTexts["dim-percent"].exists)
        center.tap()
        app.buttons["Display"].tap()
        let slider = app.sliders["desk-brightness"]
        XCTAssertEqual(slider.value as? String, "100%")
        slider.adjust(toNormalizedSliderPosition: 0.4)
        let dimmed = slider.value as? String
        XCTAssertNotEqual(dimmed, "100%")
        XCUIDevice.shared.orientation = .landscapeRight
        XCTAssertEqual(slider.value as? String, dimmed)
        app.buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(slider.value as? String, "100%")
        XCUIDevice.shared.orientation = .portrait
        done(app)
    }

    @MainActor
    func testDeskFocusSurvivesAppearanceAndBackground() throws {
        let app = launchJourney()
        app.buttons["Focus"].tap()
        let toggle = app.buttons["foreground-focus-toggle"]
        if toggle.value as? String != "running" { toggle.tap() }
        app.buttons["exit-desk-screen"].tap()
        customize(app, face: 0)
        app.buttons["palette-ember"].tap()
        done(app)
        app.buttons["Focus"].tap()
        XCTAssertEqual(toggle.value as? String, "running")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "running")
        toggle.tap()
        captureAcceptance("Focus-Returned")
        app.buttons["exit-desk-screen"].tap()
    }

    @MainActor
    func testDeskLargestTextAtMaximumDim() throws {
        let app = makeApp()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        showControls(app)
        captureAcceptance("LargeClock")
        app.buttons["More"].tap()
        app.buttons["Customize"].tap()
        app.buttons["wide-face-0"].tap()
        let night = app.buttons["scene-night"]
        for _ in 0..<8 where !night.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(night.isHittable)
        night.tap()
        captureAcceptance("ScenesLargeType")
        done(app)
        XCTAssertTrue(app.buttons["Focus"].isHittable)
        app.buttons["More"].tap()
        app.buttons["Display"].tap()
        let slider = app.sliders["desk-brightness"]
        slider.adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(slider.value as? String, "0%")
        captureAcceptance("Large-Text-Dim")
        app.buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(slider.value as? String, "100%")
        done(app)
    }

    @MainActor
    func testTemporaryBrightnessAndPickerDrafts() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestInMemoryLibrary")
        app.launch()
        customize(app, face: 3)
        app.buttons["classic-Rolling"].tap()
        done(app)
        app.buttons["save-as-screen"].tap()
        app.buttons["Edit details"].tap()
        app.buttons["clock-theme-aurora"].tap()
        XCTAssertTrue(app.buttons["clock-theme-aurora"].isSelected)
        captureAcceptance("Aurora")
        app.scrollViews.firstMatch.swipeUp()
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
        XCTAssertNotEqual(draft, "100%")
        let launch = app.buttons["launch-full-screen-desk-mode"]
        launch.tap()
        let brightness = app.sliders["desk-brightness"]
        XCTAssertTrue(brightness.waitForExistence(timeout: 5))
        let initial = try XCTUnwrap(brightness.value as? String)
        XCTAssertEqual(initial, draft)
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
        app.buttons["save-screen"].tap()
        openScreens(in: app)
        let play = app.buttons["launch-desk-screen"].firstMatch
        for _ in 0..<5 where !play.isHittable { app.swipeUp() }
        play.tap()
        app.buttons["Display"].tap()
        XCTAssertTrue(brightness.waitForExistence(timeout: 5))
        XCTAssertEqual(brightness.value as? String, initial)
        done(app)
        XCUIDevice.shared.orientation = .landscapeRight
        defer { XCUIDevice.shared.orientation = .portrait }
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.32))
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.75))
        high.press(forDuration: 0.1, thenDragTo: low)
        app.buttons["Display"].tap()
        XCTAssertTrue(brightness.waitForExistence(timeout: 3))
        XCTAssertNotEqual(brightness.value as? String, initial)
        app.buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(brightness.value as? String, initial)
        brightness.adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(brightness.value as? String, "0%")
        done(app)
        XCTAssertTrue(app.buttons["exit-saved-screen"].isHittable)
        app.buttons["exit-saved-screen"].tap()
    }

    @MainActor
    func testCreatesDeskScreen() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestInMemoryLibrary")
        app.launch()
        customize(app, face: 3)
        app.buttons["Minimal"].tap()
        app.buttons["clock-theme-sunset"].tap()
        done(app)
        openScreens(in: app)
        XCTAssertTrue(app.buttons["save-current"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Clock"].tap()
        app.buttons["save-as-screen"].tap()
        app.buttons["Edit details"].tap()
        XCTAssertTrue(app.buttons["clock-theme-sunset"].isSelected)
        app.buttons["clock-theme-aurora"].tap()
        app.buttons["Cancel"].tap()
        app.buttons["Discard changes"].tap()
        openScreens(in: app)
        XCTAssertFalse(app.buttons["launch-desk-screen"].exists)
        app.tabBars.buttons["Clock"].tap()
        app.buttons["save-as-screen"].tap()
        app.buttons["save-screen"].tap()
        XCTAssertTrue(app.buttons["save-screen"].waitForNonExistence(timeout: 6))
        app.buttons["Customize"].tap()
        app.buttons["classic-Flip"].tap()
        app.buttons["clock-theme-midnight"].tap()
        done(app)
        openScreens(in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "launch-desk-screen").count, 1)
        app.buttons["launch-desk-screen"].tap()
        XCTAssertTrue(app.buttons["exit-saved-screen"].waitForExistence(timeout: 5))
        app.buttons["exit-saved-screen"].tap()
        app.buttons["screen-row"].tap()
        XCTAssertTrue(app.buttons["Minimal"].isSelected)
        XCTAssertTrue(app.buttons["clock-theme-sunset"].isSelected)
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testSettledFlipContrast() throws {
        try auditSettledClock(scene: nil)
    }

    @MainActor
    func testSettledCourtContrast() throws {
        try auditSettledClock(scene: "court")
    }

    @MainActor
    func testSettledFloodlightsContrast() throws {
        try auditSettledClock(scene: "pitch")
    }

    @MainActor
    private func auditSettledClock(scene: String?) throws {
        let app = makeApp()
        let face = scene?.capitalized ?? "Flip"
        app.launchArguments += [
            "-UITestDisableAnimations", "-widehour.look", scene != nil ? "cobalt" : "classic",
            "-desk.quick.style", "flipClock", "-desk.quick.theme", "monochrome",
            "-widehour.scene", scene ?? "court", "-widehour.format", "twelveHour",
            "-widehour.date", "YES", "-widehour.seconds", "NO", "-widehour.detail", "date"
        ]
        // Exercise AM regardless of the test host's local hour, using the live time source.
        let utcHour = Int(Date.now.timeIntervalSince1970 / 3600) % 24
        let offset = (utcHour + 6) % 24 - 12
        app.launchEnvironment["TZ"] = "Etc/GMT" + (offset >= 0 ? "+" : "") + String(offset)
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        let device = XCUIDevice.shared
        defer { device.orientation = .portrait }
        continueAfterFailure = true
        for large in [false, true] {
            if large {
                app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            }
            app.launch()
            showControls(app)
            for wide in [false, true] {
                device.orientation = wide ? .landscapeLeft : .portrait
                // Match the layout test's settling interval after UIKit rotation.
                Thread.sleep(forTimeInterval: 0.7)
                XCTAssertEqual(app.frame.width > app.frame.height, wide)
                let label = (large ? "Largest" : "Contrast") + face + (wide ? "Wide" : "")
                XCTAssertTrue(app.buttons["clock-preview"].firstMatch.label.contains("AM"))
                // Dynamic Type compares snapshots. Keep the burn-in grid stationary
                // during that comparison. Live rollover has separate coverage.
                let second = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
                if !large && second >= 50 { Thread.sleep(forTimeInterval: 62 - second) }
                captureAcceptance(label)
                if !large {
                    try app.performAccessibilityAudit { issue in
                        self.attachAccessibilityFinding(issue, in: app, stage: label)
                        return false
                    }
                }
            }
            app.terminate()
        }
    }

    @MainActor
    func testClockAccessibilityAudit() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestDisableAnimations")
        app.launch()
        showControls(app)
        try app.performAccessibilityAudit { issue in
            self.attachAccessibilityFinding(issue, in: app, stage: "Clock")
            return false
        }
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
        waitForAuditToSettle(in: app, navigationTitle: "Screens")
        try app.performAccessibilityAudit { issue in
            self.attachAccessibilityFinding(issue, in: app, stage: "Library-Top")
            return self.shouldIgnoreObscuredListContrastIssue(issue, in: app)
        }

        app.buttons["save-current"].tap()
        XCTAssertTrue(app.buttons["save-screen"].waitForExistence(timeout: 5))
        app.buttons["save-screen"].tap()
        XCTAssertTrue(app.buttons["launch-desk-screen"].waitForExistence(timeout: 5))
        waitForAuditToSettle(in: app, navigationTitle: "Screens")
        try app.performAccessibilityAudit()
    }

    @MainActor
    func testLargestTextKeepsCatalogAndLibraryOperable() throws {
        let app = makeApp()
        app.launchArguments += ["-UITestInMemoryLibrary", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        app.buttons["More"].tap()
        openWidgets(in: app)
        let search = app.textFields["widget-search-field"]
        search.tap()
        search.typeText("pomodoro")
        dismissSearchKeyboard(in: app)
        let pomodoro = app.buttons["widget-catalog-row-pomodoro"]
        swipeCatalogUntilVisible(pomodoro, in: app)
        XCTAssertTrue(pomodoro.isHittable)
        captureAcceptance("LargeWidgets")
        openScreens(in: app)
        let starter = app.buttons["save-current"]
        for _ in 0..<5 where !starter.isHittable { app.swipeUp() }
        XCTAssertTrue(starter.isHittable)
        starter.tap()
        let save = app.buttons["save-screen"]
        XCTAssertTrue(save.waitForExistence(timeout: 4))
        XCTAssertTrue(save.isHittable)
        XCTAssertTrue(app.buttons["Cancel"].isHittable)
        captureAcceptance("LargeEditor")
        save.tap()
        XCTAssertTrue(app.buttons["launch-desk-screen"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testDeletesDeskScreenFromSetup() throws {
        let app = makeApp()
        app.launchArguments.append("-UITestInMemoryLibrary")
        app.launch()
        app.buttons["save-as-screen"].tap()
        app.buttons["save-screen"].tap()
        openScreens(in: app)
        app.descendants(matching: .any)["screen-options"].firstMatch.tap()
        app.buttons["Delete"].tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["save-current"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testConfiguresPinsAndDuplicatesDeskScreen() throws {
        let app = makeApp()
        app.launch()
        customize(app, face: 3)
        app.buttons["Minimal"].tap()
        app.buttons["clock-theme-sunset"].tap()
        done(app)
        app.buttons["save-as-screen"].tap()
        let name = app.textFields["Screen Name"]
        name.tap()
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (name.value as? String ?? "").count))
        let title = "Evening " + UUID().uuidString.prefix(4)
        name.typeText(title + "\n")
        captureAcceptance("Editor")
        app.buttons["save-screen"].tap()
        XCTAssertTrue(app.buttons["save-screen"].waitForNonExistence(timeout: 6))
        app.buttons["Customize"].tap()
        app.buttons["classic-Flip"].tap()
        app.buttons["clock-theme-monochrome"].tap()
        done(app)
        app.terminate()
        app.launch()
        openScreens(in: app)
        let launch = app.buttons["Open \(title)"].firstMatch
        for _ in 0..<8 where !launch.isHittable { app.swipeUp() }
        launch.tap()
        XCTAssertTrue(app.buttons["exit-saved-screen"].waitForExistence(timeout: 5))
        captureAcceptance("Reopened")
        app.buttons["exit-saved-screen"].tap()
        app.descendants(matching: .any)["Options for \(title)"].firstMatch.tap()
        app.buttons["Pin"].tap()
        app.descendants(matching: .any)["Options for \(title)"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Unpin"].exists)
        app.buttons["Duplicate"].tap()
        captureAcceptance("Pinned")
        let copy = app.buttons["Open \(title) Copy"].firstMatch
        for _ in 0..<12 where !copy.exists { app.swipeUp() }
        XCTAssertTrue(copy.exists)
    }

    @MainActor
    func testCreatesFocusScreenPreset() throws {
        let app = makeApp()
        app.launch()
        customize(app, face: 3)
        app.buttons["Focus"].tap()
        done(app)
        app.buttons["save-as-screen"].tap()
        let savedName = try XCTUnwrap(app.textFields["Screen Name"].value as? String)
        app.buttons["Edit details"].tap()
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(app.steppers["focus-duration-stepper"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.steppers["break-duration-stepper"].exists)
        XCTAssertTrue(app.switches["auto-start-interval-toggle"].exists)
        XCTAssertTrue(app.steppers["long-break-duration-stepper"].exists)
        XCTAssertTrue(app.steppers["long-break-rounds-stepper"].exists)
        app.buttons["save-screen"].tap()
        XCTAssertTrue(app.buttons["save-screen"].waitForNonExistence(timeout: 6))
        app.buttons["Focus"].tap()
        let toggle = app.buttons["foreground-focus-toggle"]
        let more = app.descendants(matching: .any)["focus-options"].firstMatch
        more.tap()
        app.buttons["Reset Focus"].tap()
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "running")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        reopenFocusScreen(named: savedName, in: app)
        XCTAssertEqual(toggle.value as? String, "paused")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "running")
        more.tap()
        app.buttons["Skip Interval"].tap()
        XCTAssertTrue(app.buttons["Start Break"].waitForExistence(timeout: 4))
        reopenFocusScreen(named: savedName, in: app)
        XCTAssertEqual(toggle.label, "Start Break")
        more.tap()
        app.buttons["Reset Focus"].tap()
        XCTAssertEqual(toggle.value as? String, "idle")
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
        customize(app, face: 0)
        app.buttons["palette-cobalt"].tap()
        app.buttons["collapse-customize"].tap()
        attachAppStoreScreenshot("00-Desk-Clock")
        openWidgets(in: app)
        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
        attachAppStoreScreenshot("01-Widgets")

        openScreens(in: app)
        XCTAssertTrue(app.buttons["Open Quiet Desk"].waitForExistence(timeout: 5))
        attachAppStoreScreenshot("02-Desk-Screens")

        let launch = app.buttons["launch-desk-screen"].firstMatch
        for _ in 0..<8 where !launch.isHittable { app.swipeUp() }
        XCTAssertTrue(launch.isHittable)
        launch.tap()
        XCTAssertTrue(app.buttons["exit-saved-screen"].waitForExistence(timeout: 5))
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
    func testClockIsReadyWithoutSetupAndFocusIsReachable() {
        let app = launchJourney()
        XCTAssertTrue(app.buttons["open-clock"].isHittable)
        XCTAssertFalse(app.buttons["wide-face-1"].exists)
        app.buttons["Display"].tap()
        app.buttons["release-guide-button"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["release-guide"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["release-guide-privacy"].exists)
        app.navigationBars["Widehour Guide"].buttons["Done"].tap()
        done(app)
        app.buttons["Focus"].tap()
        XCTAssertTrue(app.buttons["foreground-focus-toggle"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testReleaseGuideRemainsAvailableFromWidgetCatalog() throws {
        let app = makeApp()
        app.launch()
        openWidgets(in: app)

        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 5))
        app.buttons["release-guide-button"].tap()
        XCTAssertTrue(app.navigationBars["Widehour Guide"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Version 1.0 (1)"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["StandBy Widgets"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testReleaseScreenStylesRemainOperableInLandscape() {
        let app = launchJourney()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        for (index, name) in [(1,"Flip"), (2,"Rolling"), (3,"Minimal"), (0,"Crossing")] {
            customize(app, face: index)
            if index == 3 { app.buttons["Minimal"].tap() }
            done(app)
            XCTAssertTrue(app.buttons["open-clock"].isHittable)
            XCTAssertTrue(app.buttons["Focus"].isHittable)
            captureAcceptance("Wide-" + name)
        }
        app.buttons["Focus"].tap()
        XCTAssertTrue(app.buttons["foreground-focus-toggle"].isHittable)
        XCTAssertTrue(app.buttons["focus-options"].isHittable)
        captureAcceptance("Wide-Focus")
        app.buttons["exit-desk-screen"].tap()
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
        let launch = app.buttons["Open \(name)"].firstMatch
        for _ in 0..<12 where !launch.isHittable { app.swipeUp() }
        XCTAssertTrue(launch.isHittable)
        launch.tap()
        app.buttons["Focus"].tap()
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
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("-UITestSession")
        return app
    }

    @MainActor
    private func openWidgets(in app: XCUIApplication) {
        let widgets = app.buttons["Widgets"].firstMatch
        XCTAssertTrue(widgets.waitForExistence(timeout: 5))
        widgets.tap()
    }

    @MainActor
    private func openScreens(in app: XCUIApplication) {
        let screensTab = app.buttons["Screens"].firstMatch
        XCTAssertTrue(screensTab.waitForExistence(timeout: 5))
        screensTab.tap()
        XCTAssertTrue(app.navigationBars["Screens"].waitForExistence(timeout: 3))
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
        if app.navigationBars["Screens"].exists,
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

extension StandbyDeskDashboardUITests {
    @MainActor private func trial(frozen: Bool = false, language: String? = nil, large: Bool = false) -> XCUIApplication {
        let app = makeApp()
        app.launchArguments.append("-WidehourTrial")
        if frozen { app.launchEnvironment["ControlStudy"] = "1" }
        else { app.launchArguments.append("-ShowAcceptanceTouches") }
        if let language { app.launchEnvironment["TrialLanguage"] = language; app.launchArguments += ["-AppleLanguages", "(\(language))", "-AppleLocale", language] }
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["trial-clock"].firstMatch.waitForExistence(timeout: 12))
        return app
    }

    @MainActor private func revealTrial(_ app: XCUIApplication) {
        if !app.buttons["trial-change"].exists && !app.buttons["trial-menu"].exists { surface(app).tap() }
        if app.buttons["trial-menu"].exists { app.buttons["trial-menu"].tap() }
        XCTAssertTrue(app.buttons["trial-change"].waitForExistence(timeout: 3))
    }

    @MainActor private func choose(_ scene: String, in app: XCUIApplication) {
        app.buttons["trial-change"].tap()
        app.buttons["try-" + scene].tap()
        app.buttons["trial-use"].tap()
    }

    @MainActor func testTrialLayouts() {
        let app = trial(frozen: true)
        revealTrial(app)
        choose("night", in: app)
        defer { XCUIDevice.shared.orientation = .portrait }
        for wide in [false,true] {
            let label = wide ? "Wide" : "Tall"
            XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
            Thread.sleep(forTimeInterval: 0.7)
            captureAcceptance(label + "-Clean")
            surface(app).tap()
            captureAcceptance(label + "-Actions")
            app.buttons["trial-change"].tap()
            captureAcceptance(label + "-Draft")
            app.buttons["try-court"].tap()
            captureAcceptance(label + "-Court")
            app.buttons["try-vinyl"].tap()
            captureAcceptance(label + "-Vinyl")
            XCTAssertTrue(app.buttons["try-pitch"].isHittable)
            app.buttons["try-pitch"].tap()
            XCTAssertTrue(app.buttons["try-pitch"].isSelected)
            captureAcceptance(label + "-Floodlights")
            app.buttons["trial-cancel"].tap()
            captureAcceptance(label + "-Restored")
        }
    }

    @MainActor func testTrialSavedReturn() throws {
        let app = trial()
        revealTrial(app)
        choose("court", in: app)
        captureAcceptance("CurrentCourt")
        surface(app).tap()
        app.buttons["trial-saved"].tap()
        if app.buttons["save-copy"].exists { app.buttons["save-copy"].tap() }
        XCTAssertTrue(app.staticTexts["saved-match"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["save-copy"].exists)
        let edit = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Edit Centre Court'")).firstMatch
        for _ in 0..<8 where !edit.isHittable { app.swipeUp() }
        XCTAssertTrue(edit.waitForExistence(timeout: 4))
        captureAcceptance("SavedCopy")
        app.buttons["saved-done"].tap()
        revealTrial(app)
        app.buttons["trial-change"].tap()
        app.buttons["try-alpine"].tap()
        captureAcceptance("TryingMountains")
        app.buttons["trial-cancel"].tap()
        app.terminate()
        app.launch()
        revealTrial(app)
        app.buttons["trial-change"].tap()
        XCTAssertTrue(app.buttons["try-court"].isSelected)
        app.buttons["try-alpine"].tap()
        app.buttons["trial-use"].tap()
        app.terminate()
        app.launch()
        revealTrial(app)
        app.buttons["trial-saved"].tap()
        let use = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Use Centre Court'")).firstMatch
        for _ in 0..<8 where !use.isHittable { app.swipeUp() }
        use.tap()
        XCTAssertTrue(app.buttons["trial-saved"].waitForNonExistence(timeout: 3))
        captureAcceptance("UsingCopy")
        surface(app).tap()
        app.buttons["trial-saved"].tap()
        for _ in 0..<8 where !edit.isHittable { app.swipeUp() }
        edit.tap()
        app.buttons["scene-night"].tap()
        app.buttons["save-screen"].tap()
        app.buttons["saved-done"].tap()
        app.terminate()
        app.launch()
        revealTrial(app)
        app.buttons["trial-change"].tap()
        XCTAssertTrue(app.buttons["try-court"].isSelected)
        app.buttons["trial-cancel"].tap()
    }
}

extension StandbyDeskDashboardUITests {
    @MainActor func testTrialExpandedControls() {
        for option in ["de", "ar", "largest"] {
            let app = trial(language: option == "largest" ? nil : option, large: option == "largest")
            revealTrial(app)
            captureAcceptance(option + "-Commands")
            app.buttons["trial-change"].tap()
            let last = app.buttons["try-pitch"]
            for _ in 0..<4 where !last.isHittable { app.swipeUp() }
            XCTAssertTrue(last.isHittable)
            captureAcceptance(option + "-Choices")
            last.tap()
            XCTAssertTrue(app.buttons["trial-use"].isHittable)
            captureAcceptance(option + "-Inspect")
            app.buttons["trial-cancel"].tap()
            app.terminate()
        }
    }

    @MainActor func testTrialBrightness() throws {
        let app = trial()
        revealTrial(app)
        app.buttons["trial-display"].tap()
        let slider = app.sliders["desk-brightness"]
        XCTAssertEqual(slider.value as? String, "100%")
        app.buttons["trial-done"].tap()
        surface(app).tap()
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.3))
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.74))
        for index in 1...3 {
            XCUIDevice.shared.press(.home)
            app.activate()
            high.press(forDuration: 0.05, thenDragTo: low, withVelocity: .slow, thenHoldForDuration: 0.1)
            captureAcceptance("ImmediateDim-\(index)")
            XCTAssertTrue(app.staticTexts["trial-hud"].waitForNonExistence(timeout: 3))
            XCTAssertFalse(app.buttons["trial-display"].exists)
            XCTAssertFalse(app.buttons["trial-menu"].exists)
            revealTrial(app)
            app.buttons["trial-display"].tap()
            let level = try XCTUnwrap(slider.value as? String)
            print("TRIAL_AX",index,level)
            XCTAssertNotEqual(level, "100%")
            app.buttons["desk-brightness-reset"].tap()
            let restored = expectation(for: NSPredicate(format: "value == %@", "100%"), evaluatedWith: slider)
            wait(for: [restored], timeout: 3)
            app.buttons["trial-done"].tap()
            surface(app).tap()
        }
    }
}

extension StandbyDeskDashboardUITests {
    @MainActor private func trialShot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.55)
        captureAcceptance(name)
    }

    @MainActor private func clean(_ app: XCUIApplication) {
        if app.buttons["trial-change"].exists { surface(app).tap() }
    }

    @MainActor func testTrialDemoFirst() {
        let app = trial()
        trialShot("Launch")
        if app.buttons["trial-change"].exists {
            let faded = app.buttons["trial-change"].waitForNonExistence(timeout: 8)
            print("TRIAL_AUTO_FADE", faded)
            clean(app)
        }
        trialShot("FirstClean")
        revealTrial(app)
        trialShot("FirstTap")
        app.buttons["trial-change"].tap()
        trialShot("FiveScenes")
        app.buttons["try-court"].tap()
        trialShot("TryingCourt")
        app.buttons["trial-use"].tap()
        trialShot("CourtApplied")
        XCTAssertFalse(app.buttons["trial-change"].exists)
    }

    @MainActor func testTrialDemoReturn() throws {
        let app = trial()
        let b = app.buttons
        trialShot("Return")
        revealTrial(app)
        b["trial-saved"].tap()
        if b["save-copy"].exists { b["save-copy"].tap() }
        XCTAssertTrue(app.staticTexts["saved-match"].waitForExistence(timeout: 4))
        trialShot("Keep")
        b["saved-done"].tap()
        revealTrial(app)
        b["trial-change"].tap()
        b["try-alpine"].tap()
        trialShot("MountainDraft")
        b["trial-cancel"].tap()
        trialShot("Canceled")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["trial-clock"].firstMatch.waitForExistence(timeout: 10))
        trialShot("AfterCancel")
        revealTrial(app)
        choose("alpine", in: app)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["trial-clock"].firstMatch.waitForExistence(timeout: 10))
        trialShot("AfterUse")
        revealTrial(app)
        b["trial-saved"].tap()
        let copy = b.matching(NSPredicate(format: "label BEGINSWITH 'Use Centre Court'")).firstMatch
        for _ in 0..<8 where !copy.isHittable { app.swipeUp() }
        copy.tap()
        trialShot("CopyUsed")
        surface(app).tap()
        b["trial-focus"].tap()
        let toggle = b["foreground-focus-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        if toggle.value as? String != "running" { toggle.tap() }
        Thread.sleep(forTimeInterval: 13.95)
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        trialShot("Pause")
        b["exit-desk-screen"].tap()
        let paused = b["trial-focus"].label
        print("OBSERVED_PAUSE", paused)
        trialShot("PauseReturn")
        b["trial-change"].tap()
        b["try-night"].tap()
        b["trial-use"].tap()
        surface(app).tap()
        XCTAssertEqual(b["trial-focus"].label, paused)
        b["trial-focus"].tap()
        XCTAssertEqual(toggle.value as? String, "paused")
        trialShot("PauseReentry")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "running")
        Thread.sleep(forTimeInterval: 1.3)
        toggle.tap()
        b["exit-desk-screen"].tap()
        clean(app)
        XCUIDevice.shared.press(.home)
        app.activate()
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.29))
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.7))
        high.press(forDuration: 0.1, thenDragTo: low, withVelocity: .slow, thenHoldForDuration: 0.16)
        captureAcceptance("ForegroundSwipe")
        low.press(forDuration: 0.1, thenDragTo: high, withVelocity: .slow, thenHoldForDuration: 0.16)
        trialShot("RestoredLight")
    }

    @MainActor func testTrialPreviewIsolation() {
        let app = trial()
        revealTrial(app)
        choose("night", in: app)
        surface(app).tap()
        let b = app.buttons
        b["trial-change"].tap()
        b["try-crossing"].tap()
        b["Colors"].tap()
        b["Ember"].tap()
        b["try-alpine"].tap()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.press(.home)
        app.activate()
        // Activation can present a portrait frame before landscape is restored.
        for _ in 0..<25 {
            if app.frame.width > app.frame.height { break }
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        Thread.sleep(forTimeInterval: 0.7)
        XCTAssertTrue(b["try-alpine"].isSelected)
        b["trial-cancel"].tap()
        XCTAssertTrue(b["trial-cancel"].waitForNonExistence(timeout: 3))
        revealTrial(app)
        b["trial-change"].tap()
        XCTAssertTrue(b["try-night"].isSelected)
        b["try-court"].tap()
        app.terminate()
        app.launch()
        revealTrial(app)
        b["trial-change"].tap()
        XCTAssertTrue(b["try-night"].isSelected)
        b["trial-cancel"].tap()
    }
}

extension StandbyDeskDashboardUITests {
    @MainActor func testTrialLiveMinute() {
        let app = makeApp()
        app.launchArguments += ["-WidehourTrial", "-WidehourProfile", "-ShowAcceptanceTouches"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["trial-clock"].firstMatch.waitForExistence(timeout: 12))
        revealTrial(app)
        choose("night", in: app)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        Thread.sleep(forTimeInterval: 1)
        let second = Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        Thread.sleep(forTimeInterval: (114 - second).truncatingRemainder(dividingBy: 60))
        print("ROLLOVER_BEGIN")
        Thread.sleep(forTimeInterval: 11)
        surface(app).tap()
        app.buttons["trial-change"].tap()
        app.buttons["try-court"].tap()
        app.buttons["trial-use"].tap()
        Thread.sleep(forTimeInterval: 2.5)
        print("ROLLOVER_END")
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor func testTrialTemporary() {
        let app = trial()
        revealTrial(app)
        choose("alpine", in: app)
        surface(app).tap()
        app.buttons["trial-saved"].tap()
        app.buttons["copy-options"].firstMatch.tap()
        app.buttons["Open temporarily"].tap()
        let exit = app.buttons["exit-saved-screen"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        trialShot("Temporary")
        app.buttons["Display"].tap()
        app.sliders["desk-brightness"].adjust(toNormalizedSliderPosition: 0.3)
        done(app)
        exit.tap()
        app.buttons["saved-done"].tap()
        revealTrial(app)
        app.buttons["trial-display"].tap()
        XCTAssertEqual(app.sliders["desk-brightness"].value as? String, "100%")
        app.buttons["trial-done"].tap()
        app.buttons["trial-change"].tap()
        XCTAssertTrue(app.buttons["try-alpine"].isSelected)
        app.buttons["trial-cancel"].tap()
    }

    @MainActor func testTrialDarkPreview() {
        let app = trial()
        revealTrial(app)
        choose("night", in: app)
        surface(app).tap()
        app.buttons["trial-display"].tap()
        let slider = app.sliders["desk-brightness"]
        slider.adjust(toNormalizedSliderPosition: 0)
        trialShot("Minimum")
        app.buttons["trial-done"].tap()
        app.buttons["trial-change"].tap()
        app.buttons["try-alpine"].tap()
        trialShot("DimAlpine")
        app.buttons["trial-cancel"].tap()
        surface(app).tap()
        app.buttons["trial-display"].tap()
        XCTAssertEqual(slider.value as? String, "0%")
        app.buttons["desk-brightness-reset"].tap()
        XCTAssertEqual(slider.value as? String, "100%")
        app.buttons["trial-done"].tap()
    }
}

extension StandbyDeskDashboardUITests {
    @MainActor func testTrialAccessAndLegacy() throws {
        let app = trial()
        revealTrial(app)
        let b = app.buttons
        b["trial-more"].tap()
        XCTAssertTrue(b["StandBy widgets"].waitForExistence(timeout: 5))
        b["StandBy widgets"].tap()
        XCTAssertTrue(app.textFields["widget-search-field"].waitForExistence(timeout: 5))
        trialShot("TrialWidgets")
        b["Done"].firstMatch.tap()
        revealTrial(app)
        b["trial-change"].tap()
        b["All faces"].tap()
        b["Flip"].tap()
        b["Flare"].tap()
        trialShot("FlipInspection")
        b["trial-cancel"].tap()
        revealTrial(app)
        b["trial-change"].tap()
        b["All faces"].tap()
        b["Classic"].tap()
        b["classic-Minimal"].tap()
        b["clock-theme-sunset"].tap()
        b["trial-done"].tap()
        trialShot("ClassicInspection")
        b["trial-cancel"].tap()
        XCTAssertFalse(b["trial-change"].exists)
        XCTAssertFalse(b["try-night"].exists)
    }

    @MainActor func testTrialCompareSettled() {
        let app = makeApp()
        app.launchArguments.append("-ShowAcceptanceTouches")
        app.launch()
        showControls(app)
        customize(app, face: 0)
        app.buttons["scene-night"].tap()
        done(app)
        app.buttons["open-clock"].tap()
        Thread.sleep(forTimeInterval: 0.6)
        captureAcceptance("SettledStart")
        surface(app).tap()
        app.buttons["Customize"].tap()
        app.buttons["scene-court"].tap()
        done(app)
        app.buttons["open-clock"].tap()
        captureAcceptance("SettledEnd")
        surface(app).tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Customize"].waitForExistence(timeout: 7))
        app.buttons["Customize"].tap()
        XCTAssertTrue(app.buttons["scene-court"].isSelected)
    }
}

extension StandbyDeskDashboardUITests {
    @MainActor func testAmbientJourney() throws {
        let app = makeApp()
        app.launchArguments += ["-ShowAcceptanceTouches", "-MotionTrace"]
        let toggle = app.switches["ambient-motion"].firstMatch
        func changeMotion(to expected: String) {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
            let updated = expectation(for: NSPredicate(format: "value == %@", expected), evaluatedWith: toggle)
            wait(for: [updated], timeout: 4)
        }
        func display(_ expected: String) {
            showControls(app)
            app.buttons["Display"].tap()
            XCTAssertTrue(toggle.waitForExistence(timeout: 4))
            Thread.sleep(forTimeInterval: 0.55)
            XCTAssertEqual(toggle.value as? String, expected)
        }
        app.launch()
        showControls(app)
        customize(app, face: 0)
        app.buttons["palette-cobalt"].tap()
        done(app)
        display("0")
        changeMotion(to: "1")
        captureAcceptance("MotionEnabled")
        done(app)
        app.buttons["open-clock"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        for id in ["alpine", "pitch"] {
            surface(app).tap()
            customize(app, face: 0)
            let scene = app.buttons["scene-" + id]
            if !scene.isHittable { app.swipeUp() }
            scene.tap()
            XCTAssertTrue(scene.isSelected)
            done(app)
            app.buttons["open-clock"].tap()
            Thread.sleep(forTimeInterval: 2)
            captureAcceptance("Motion-" + id)
        }
        app.terminate()
        app.launch()
        display("1")
        changeMotion(to: "0")
        done(app)
        app.terminate()
        app.launch()
        display("0")
        captureAcceptance("MotionOffReturn")
        done(app)
    }
}

extension StandbyDeskDashboardUITests {
    @MainActor func testAmbientTrialPersistence() {
        let app = trial()
        revealTrial(app)
        choose("night", in: app)
        let toggle = app.switches["ambient-motion"].firstMatch
        func openDisplay() {
            revealTrial(app)
            app.buttons["trial-display"].tap()
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            Thread.sleep(forTimeInterval: 0.55)
        }
        func change(to value: String) {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
            let updated = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: toggle)
            wait(for: [updated], timeout: 4)
        }
        openDisplay()
        let original = toggle.value as? String
        if original == "0" { change(to: "1") }
        captureAcceptance("TrialAmbient")
        app.buttons["trial-done"].tap()
        revealTrial(app)
        app.buttons["trial-change"].tap()
        app.buttons["try-pitch"].tap()
        app.buttons["trial-cancel"].tap()
        app.terminate()
        app.launch()
        openDisplay()
        XCTAssertEqual(toggle.value as? String, "1")
        if original == "0" { change(to: "0") }
        app.buttons["trial-done"].tap()
    }
}
