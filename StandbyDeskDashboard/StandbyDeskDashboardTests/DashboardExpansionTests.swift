import Foundation
import SwiftData
import SwiftUI
import XCTest
import Testing
@testable import StandbyDeskDashboard

struct DashboardExpansionTests {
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
        #expect(focus.screenCaptionText == "Stay with the task")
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
        let host = try XCTUnwrap(scene.keyWindow?.rootViewController)
        defer { app.isIdleTimerDisabled = original }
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
