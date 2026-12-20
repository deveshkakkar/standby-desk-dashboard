import Foundation
import SwiftData
import SwiftUI
import XCTest
import Testing
@testable import StandbyDeskDashboard

struct DashboardExpansionTests {
    @Test @MainActor
    func quickReceiptsIgnoreReplacedSavesAndOldTimeouts() throws {
        let design = DeskScreenConfiguration.quick(.minimal, .sunset, false)
        var named = design
        named.name = "Evening"
        let result = ScreenSaveResult(id: UUID(), configuration: named, message: "Evening saved")
        var state = QuickSaveFeedback()
        state.begin()
        let first = try #require(state.operation)
        state.clear()
        state.begin()
        let second = try #require(state.operation)
        state.finish(result, operation: first, current: design)
        #expect(state.message == nil)
        state.finish(result, operation: second, current: design)
        state.finish(ScreenSaveResult(id: UUID(), configuration: named, message: "Duplicate"), operation: second, current: design)
        state.clear(first)
        #expect(state.savedID == result.id && state.message == "Evening saved")
        state.clear()
        state.finish(result, operation: second, current: design)
        #expect(state.message == nil)
        state.begin()
        let third = try #require(state.operation)
        state.finish(result, operation: third, current: .quick(.minimal, .aurora, true))
        #expect(state.message == nil)
    }


    private final class SnapshotSpy: ClockWidgetSnapshotPublishing {
        var published: [UUID] = []
        var removed: [UUID] = []
        var unavailable = false

        func publish(dashboard: Dashboard) throws {
            if unavailable { throw CocoaError(.fileWriteNoPermission) }
            published.append(try XCTUnwrap(dashboard.id))
        }
        func remove(dashboard: Dashboard) throws {
            removed.append(try XCTUnwrap(dashboard.id))
        }
    }

    @Test @MainActor
    func draftsRollbackAndRetryWithoutPrematureWidgetWrites() throws {
        let container = try ModelContainer(for: Dashboard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let spy = SnapshotSpy()
        var writer = ScreenWriter(context: context, publisher: spy)
        let fetch = FetchDescriptor<Dashboard>()
        var draft = DeskScreenConfiguration.quick(.minimal, .sunset, false)
        draft.name = "Evening"
        draft.dimLevel = 0.375
        #expect(try context.fetchCount(fetch) == 0)
        writer.commit = { _ in throw CocoaError(.fileWriteOutOfSpace) }
        do { _ = try writer.save(draft, editing: nil); Issue.record("Save must fail") } catch {}
        #expect(try context.fetchCount(fetch) == 0)
        #expect(spy.published.isEmpty)
        writer.commit = { try $0.save() }
        let receipt = try writer.saveWithReceipt(draft, editing: nil)
        #expect(receipt.synced)
        let saved = try #require(context.fetch(fetch).first)
        let id = try #require(saved.id)
        #expect(receipt.id == id)
        let created = saved.createdAt
        saved.isPinned = true
        try context.save()
        #expect(try context.fetchCount(fetch) == 1)
        #expect(DeskScreenConfiguration(dashboard: saved) == draft)
        #expect(DeskBrightnessDrag.percent(saved.dimLevel) == 50)
        draft.theme = .aurora
        #expect(saved.screenTheme == .sunset)
        writer.commit = { _ in throw CocoaError(.fileWriteOutOfSpace) }
        do { _ = try writer.save(draft, editing: saved); Issue.record("Edit must fail") } catch {}
        #expect(saved.screenTheme == .sunset)
        let reloaded = try ModelContext(container).fetch(fetch)
        #expect(reloaded.first?.screenTheme == .sunset)
        do { _ = try writer.delete(saved); Issue.record("Delete must fail") } catch {}
        #expect(try context.fetchCount(fetch) == 1)
        #expect(spy.removed.isEmpty && spy.published == [id])
        writer.commit = { try $0.save() }
        spy.unavailable = true
        let published = try writer.save(draft, editing: saved)
        #expect(!published)
        #expect(saved.screenTheme == .aurora && saved.id == id && saved.createdAt == created && saved.pinned)
        #expect(PendingClockSnapshotPublicationStore().pendingIdentifiers().contains(id))
        let removed = try writer.delete(saved)
        #expect(removed && spy.removed == [id])
        #expect(!PendingClockSnapshotPublicationStore().pendingIdentifiers().contains(id))
        #expect(try context.fetchCount(fetch) == 0)
    }

    @Test
    func focusEditsProtectActiveAndNewerWidgetSessions() {
        let original = FocusIntervals(.fallback)
        var edited = original
        edited.work = 50
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        for elapsed in [22, 750, 1478] {
            var state = PomodoroWidgetState.fallback
            state.toggle(at: start)
            let running = state
            let changed = edited.apply(to: &state, since: original)
            #expect(!changed && state == running)
            let instant = start.addingTimeInterval(Double(elapsed))
            #expect(state.resolvedRemainingSeconds(at: instant) == 1500 - elapsed)
            state.toggle(at: instant)
            let paused = state
            let applied = edited.apply(to: &state, since: original)
            #expect(!applied && state == paused)
            #expect(state.resolvedRemainingSeconds(at: instant.addingTimeInterval(300)) == 1500 - elapsed)
        }
        var idle = PomodoroWidgetState.fallback
        let saved = edited.apply(to: &idle, since: original)
        #expect(saved && idle.focusMinutes == 50)
        edited.work = 10
        let stale = edited.apply(to: &idle, since: original)
        #expect(!stale && idle.focusMinutes == 50)
    }

    @Test
    func everyQuickFaceRoundTripsWithoutChangingStoredChoices() {
        for style in DeskScreenStyle.allCases {
            for theme in DeskScreenTheme.allCases {
                for rolling in [true, false] {
                    let draft = DeskScreenConfiguration.quick(style, theme, rolling)
                    let saved = draft.makeDashboard()
                    #expect(DeskScreenConfiguration(dashboard: saved) == draft)
                    #expect(saved.screenCaptionText.isEmpty)
                    #expect(saved.adjacentMinutes == (rolling && style == .minimal))
                }
            }
        }
    }

    @Test
    func brightnessUsesTotalTravelAndLocksDirection() throws {
        var drag = DeskBrightnessDrag(startDim: 0.30, height: 600)
        #expect(drag.update(dx: 0, dy: 8) == nil)
        for _ in 0..<60 {
            let result = drag.update(dx: 2, dy: 120)
            let dim = try #require(result)
            #expect(abs(dim - 0.45) < 0.0001)
            #expect(DeskBrightnessDrag.percent(dim) == 40)
        }
        let brighter = drag.update(dx: 0, dy: -120)
        #expect(DeskBrightnessDrag.percent(try #require(brighter)) == 80)
        #expect(drag.update(dx: 0, dy: 600) == 0.75)
        #expect(drag.update(dx: 0, dy: -600) == 0)
        for dx: CGFloat in [12, 50] {
            var rejected = DeskBrightnessDrag(startDim: 0.3, height: 600)
            #expect(rejected.update(dx: dx, dy: 12) == nil)
            #expect(rejected.update(dx: 0, dy: 80) == nil)
        }
        var level = 0.30
        for index in 0..<20 {
            var next = DeskBrightnessDrag(startDim: level, height: 600)
            let result = next.update(dx: 0, dy: index.isMultiple(of: 2) ? 120 : -120)
            level = try #require(result)
        }
        #expect(abs(level - 0.30) < 0.0001)
    }

    @Test
    func minuteNeighborsWrapAndLegacyScreensKeepTheirAppearance() throws {
        let screen = Dashboard(name: "Midnight", timeZoneIdentifier: "UTC", screenStyle: .minimal)
        screen.screenShowsCaption = nil
        screen.screenAdjacentMinutes = nil
        #expect(screen.showsCaption && !screen.adjacentMinutes)
        screen.screenShowsCaption = false
        screen.screenAdjacentMinutes = true
        let copy = DashboardFactory().duplicate(screen)
        let configuration = DeskScreenConfiguration(dashboard: copy)
        #expect(configuration.adjacentMinutes && !configuration.showsCaption)
        #expect(configuration.showsSeconds)
        let midnight = Date(timeIntervalSince1970: 0)
        for boundary in [midnight, midnight.addingTimeInterval(36000), midnight.addingTimeInterval(43200)] {
            let before = configuration.minutes(at: boundary.addingTimeInterval(-1))
            let after = configuration.minutes(at: boundary)
            #expect(before.rolls && !after.rolls)
            #expect([before.previous, before.current, before.next] == ["58", "59", "00"])
            #expect([after.previous, after.current, after.next] == ["59", "00", "01"])
        }
        copy.screenShowsCaption = true
        #expect(!screen.showsCaption)
    }

    @Test
    func approvedTemplatesCreateOrdinaryDashboards() {
        let dashboards = DashboardTemplateKind.templates.map { template in
            DashboardFactory().make(template: template, existingDashboards: [])
        }

        #expect(dashboards.map(\.name) == [
            "Deep Work",
            "Daily Plan",
            "Meeting Mode",
            "Personal Overview"
        ])
        #expect(dashboards.map(\.templateKind) == DashboardTemplateKind.templates)
    }

    @Test
    func duplicateHasIndependentIdentityAndCopiedConfiguration() throws {
        let original = Dashboard(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Deep Work",
            isPinned: true,
            templateKind: .deepWork,
            timeZoneIdentifier: "UTC",
            screenStyle: .focus,
            screenTheme: .sunset,
            screenTimeFormat: .twentyFourHour,
            screenShowsSeconds: false,
            screenShowsDate: true,
            screenCaption: "Ship the work",
            screenBurnInProtectionEnabled: false,
            screenDimLevel: 0.55
        )

        let duplicate = DashboardFactory().duplicate(original)
        let duplicateID = try #require(duplicate.id)
        let originalID = try #require(original.id)

        #expect(duplicateID != originalID)
        #expect(duplicate.name == "Deep Work Copy")
        #expect(duplicate.templateKind == .deepWork)
        #expect(duplicate.clockTimeZone == .utc)
        #expect(duplicate.screenStyle == .focus)
        #expect(duplicate.screenTheme == .sunset)
        #expect(duplicate.screenTimeFormat == .twentyFourHour)
        #expect(!duplicate.showsSeconds)
        #expect(duplicate.screenCaptionText == "Ship the work")
        #expect(!duplicate.burnInProtectionEnabled)
        #expect(duplicate.dimLevel == 0.55)
        #expect(!duplicate.pinned)
    }

    @Test
    func pinnedDashboardsSortBeforeNewerUnpinnedDashboards() {
        let pinned = Dashboard(
            name: "Pinned",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            isPinned: true
        )
        let newer = Dashboard(
            name: "Newer",
            createdAt: Date(timeIntervalSince1970: 1_700_000_100)
        )

        #expect(DashboardOrdering.pinnedFirst([newer, pinned]).map(\.name) == ["Pinned", "Newer"])
    }

    @Test
    func renamePinAndTimeZonePersist() throws {
        let container = try ModelContainer(
            for: Dashboard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let dashboard = Dashboard(name: "Original")
        context.insert(dashboard)
        try context.save()

        dashboard.screenShowsCaption = false
        dashboard.screenAdjacentMinutes = true
        dashboard.name = "Studio"
        dashboard.isPinned = true
        dashboard.timeZoneIdentifier = "UTC"
        dashboard.screenStyleRawValue = DeskScreenStyle.minimal.rawValue
        dashboard.screenThemeRawValue = DeskScreenTheme.monochrome.rawValue
        dashboard.screenTimeFormatRawValue = DeskScreenTimeFormat.twelveHour.rawValue
        dashboard.screenShowsSeconds = false
        dashboard.screenShowsDate = true
        dashboard.screenCaption = "Quiet desk"
        dashboard.screenBurnInProtectionEnabled = false
        dashboard.screenDimLevel = 0.4
        try context.save()

        let fetched = try #require(context.fetch(FetchDescriptor<Dashboard>()).first)
        #expect(fetched.name == "Studio")
        #expect(fetched.pinned)
        #expect(fetched.clockTimeZone == .utc)
        #expect(fetched.screenStyle == .minimal)
        #expect(fetched.screenTheme == .monochrome)
        #expect(fetched.screenTimeFormat == .twelveHour)
        #expect(!fetched.showsSeconds)
        #expect(fetched.showsDate)
        #expect(fetched.screenCaptionText == "Quiet desk")
        #expect(!fetched.burnInProtectionEnabled)
        #expect(fetched.dimLevel == 0.4)
        #expect(!fetched.showsCaption && fetched.adjacentMinutes)
    }

    @Test
    func screenPresetsCreateDistinctMigrationSafeConfigurations() {
        let factory = DashboardFactory()
        let flip = factory.makeScreen(style: .flipClock, existingScreens: [])
        let minimal = factory.makeScreen(style: .minimal, existingScreens: [flip])
        let focus = factory.makeScreen(style: .focus, existingScreens: [flip, minimal])

        #expect(flip.name == "Flip Clock")
        #expect(flip.showsSeconds)
        #expect(minimal.name == "Minimal Clock")
        #expect(!minimal.showsSeconds)
        #expect(minimal.screenTheme == .monochrome)
        #expect(focus.name == "Focus Screen")
        #expect(focus.screenCaptionText.isEmpty && !focus.showsCaption)
        #expect(focus.burnInProtectionEnabled)
        #expect(focus.screenTimeFormat == .system)
        #expect(focus.dimLevel == 0)

        flip.screenStyleRawValue = nil
        flip.screenThemeRawValue = nil
        flip.screenTimeFormatRawValue = nil
        flip.screenShowsSeconds = nil
        flip.screenShowsDate = nil
        flip.screenCaption = nil
        flip.screenBurnInProtectionEnabled = nil
        flip.screenDimLevel = nil
        #expect(flip.screenStyle == .flipClock)
        #expect(flip.screenTheme == .midnight)
        #expect(flip.showsSeconds)
        #expect(flip.showsDate)
        #expect(flip.burnInProtectionEnabled)
        #expect(flip.screenTimeFormat == .system)
        #expect(flip.dimLevel == 0)
    }

    @Test
    func burnInProtectionCyclesWithinAConstrainedEnvelope() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let offsets = (0..<8).map { minute in
            DeskScreenBurnInProtection.offset(
                at: start.addingTimeInterval(TimeInterval(minute * 60)),
                enabled: true,
                isPreview: false
            )
        }

        let uniqueOffsets = Set(offsets.map { "\($0.width),\($0.height)" })
        #expect(uniqueOffsets.count == 8)
        #expect(offsets.allSatisfy { abs($0.width) <= 6 && abs($0.height) <= 4 })
        #expect(
            DeskScreenBurnInProtection.offset(
                at: start.addingTimeInterval(8 * 60),
                enabled: true,
                isPreview: false
            ) == offsets[0]
        )
        #expect(DeskScreenBurnInProtection.offset(at: start, enabled: false, isPreview: false) == .zero)
        #expect(DeskScreenBurnInProtection.offset(at: start, enabled: true, isPreview: true) == .zero)
    }

    @Test
    func nightDimmerClampsToTheSupportedLocalOverlayRange() {
        let dashboard = Dashboard(name: "Night", screenDimLevel: 2)
        #expect(dashboard.dimLevel == 0.75)

        dashboard.screenDimLevel = -1
        #expect(dashboard.dimLevel == 0)
    }
}


final class DeskAcceptanceTests: XCTestCase {
    @MainActor
    func testForegroundRestoresBothIdleTimerStates() async throws {
        let app = UIApplication.shared
        let scene = try XCTUnwrap(app.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let original = app.isIdleTimerDisabled
        let clock = try XCTUnwrap(scene.keyWindow?.rootViewController)
        // Isolate the foreground view from the new always-awake root clock.
        let host = UIViewController()
        host.modalPresentationStyle = .fullScreen
        await withCheckedContinuation { continuation in
            clock.present(host, animated: false) { continuation.resume() }
        }
        await Task.yield()
        defer {
            host.dismiss(animated: false)
            app.isIdleTimerDisabled = original
        }
        let config = DeskScreenConfiguration(dashboard: Dashboard(name: "Idle timer"))
        for initial in [false, true] {
            app.isIdleTimerDisabled = initial
            let face = UIHostingController(rootView: ForegroundDeskScreenView(configuration: config))
            face.modalPresentationStyle = .fullScreen
            await withCheckedContinuation { continuation in
                host.present(face, animated: false) { continuation.resume() }
            }
            XCTAssertTrue(app.isIdleTimerDisabled)
            await withCheckedContinuation { continuation in
                face.dismiss(animated: false) { continuation.resume() }
            }
            // UIKit dismissal completion may precede SwiftUI's onDisappear callback.
            for _ in 0..<50 where app.isIdleTimerDisabled != initial {
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertEqual(app.isIdleTimerDisabled, initial)
        }
    }

    @MainActor
    func testMinuteBoundariesInBothOrientations() throws {
        for zone in [DashboardClockTimeZone.local, .utc] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone == .utc ? .gmt : .autoupdatingCurrent
            for (hour, minute) in [(0, 0), (9, 59), (11, 59), (12, 0), (23, 59)] {
                let instant = try XCTUnwrap(calendar.date(from: DateComponents(
                    year: 2026, month: 12, day: 15, hour: hour, minute: minute)))
                for format in [DeskScreenTimeFormat.twelveHour, .twentyFourHour] {
                    let face = DeskScreenConfiguration(
                        name: "Boundary", style: .minimal, theme: .aurora, timeZone: zone,
                        timeFormat: format, showsSeconds: false, showsDate: true,
                        caption: "Desk", adjacentMinutes: true)
                    if hour == 23 {
                        let next = instant.addingTimeInterval(60)
                        XCTAssertEqual(calendar.component(.day, from: next), 16)
                        XCTAssertEqual(calendar.component(.hour, from: next), 0)
                        XCTAssertFalse(face.minutes(at: next).rolls)
                    }
                    let values = face.minutes(at: instant)
                    XCTAssertEqual([values.previous, values.current, values.next],
                                   minute == 59 ? ["58", "59", "00"] : ["59", "00", "01"])
                    for portrait in [true, false] {
                        let size = portrait ? CGSize(width: 375, height: 667) : CGSize(width: 667, height: 375)
                        let renderer = ImageRenderer(content: DeskScreenCanvas(
                            configuration: face, isPreview: false, sampleDate: instant)
                            .frame(width: size.width, height: size.height))
                        let image = try XCTUnwrap(renderer.uiImage)
                        XCTAssertEqual(image.size, size)
                        let capture = XCTAttachment(image: image)
                        capture.name = String(format: "Boundary-%@-%02d%02d-%@-%@",
                                              zone == .utc ? "UTC" : "Local", hour, minute, format.rawValue,
                                              portrait ? "portrait" : "landscape")
                        capture.lifetime = .keepAlways
                        add(capture)
                    }
                }
            }
        }
    }
}
