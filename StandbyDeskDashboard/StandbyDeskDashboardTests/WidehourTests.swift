import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import StandbyDeskDashboard

@MainActor
struct WidehourTests {
    @Test func newAndReturningClocksStayDistinct() throws {
        let suite = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        #expect(DeskScreenConfiguration.restored(store).look == .cobalt)
        #expect(DeskScreenConfiguration.restored(store, hasScreens: true).look == nil)
        store.set(DeskScreenStyle.minimal.rawValue, forKey: "desk.quick.style")
        store.set(DeskScreenTheme.sunset.rawValue, forKey: "desk.quick.theme")
        store.set(true, forKey: "desk.quick.rolling")
        let old = DeskScreenConfiguration.restored(store)
        #expect(old.look == nil && old.theme == .sunset && old.adjacentMinutes)
        for look in WidehourLook.allCases {
            var clock = old
            clock.choose(look)
            clock.showsSeconds = true
            clock.showsDate = false
            clock.detail = .event
            clock.remember(store)
            let restored = DeskScreenConfiguration.restored(store)
            #expect(restored.look == look && restored.detail == .event)
            #expect(restored.showsSeconds && !restored.showsDate)
            #expect(DeskScreenConfiguration(dashboard: clock.makeDashboard()) == clock)
            let duplicate = DashboardFactory().duplicate(clock.makeDashboard())
            #expect(duplicate.widehourLook == look.rawValue && duplicate.widehourDetail == "event")
        }
    }

    @Test func ferryTurnsAtEveryHour() {
        let samples: [(Int,Int,Double)] = [(10,0,0.115),(10,21,0.3845),(10,59,0.872166667),(11,0,0.885),(11,1,0.872166667)]
        for (hour,minute,expected) in samples {
            #expect(abs(WidehourScene.ferryFraction(hour: hour, minute: minute) - expected) < 0.000001)
        }
        for minute in 0..<1440 {
            let next = (minute + 1) % 1440
            let a = WidehourScene.ferryFraction(hour: minute / 60, minute: minute % 60)
            let b = WidehourScene.ferryFraction(hour: next / 60, minute: next % 60)
            #expect(abs(abs(a - b) - 0.77 / 60) < 0.000001)
        }
    }

    @Test func saveThenEditPreservesIdentityAndSnapshot() throws {
        let container = try ModelContainer(for: Dashboard.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        var value = DeskScreenConfiguration.quick(.minimal, .sunset, false)
        value.choose(.cobalt)
        value.detail = .weather
        let model = value.makeDashboard()
        context.insert(model)
        try context.save()
        let id = model.id
        model.widehourLook = WidehourLook.fog.rawValue
        try context.save()
        let screens = try ModelContext(container).fetch(FetchDescriptor<Dashboard>())
        #expect(screens.count == 1 && screens.first?.id == id)
        #expect(screens.first?.widehourLook == "fog" && screens.first?.widehourDetail == "weather")
        #expect(value.look == .cobalt)
    }
}

import XCTest

final class WidehourRenderingTests: XCTestCase {
    @MainActor func testWidehourSamples() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let midnight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19)))
        var clock = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        clock.choose(.cobalt)
        clock.timeZone = .utc
        clock.burnInProtectionEnabled = false
        let paused = PomodoroWidgetState(status: .paused, remainingSeconds: 24 * 60 + 46)
        for format in [DeskScreenTimeFormat.twelveHour, .twentyFourHour] {
            clock.timeFormat = format
            for (label, minutes) in [("0111",71), ("0808",488), ("1021",621), ("1200",720), ("2359",1439), ("0000",1440), ("Paused",621)] {
                let date = midnight.addingTimeInterval(Double(minutes - 1440) * 60)
                let timer = label == "Paused" ? paused : nil
                for size in [CGSize(width: 375, height: 667), CGSize(width: 956, height: 440)] {
                    let view = WidehourScene(configuration: clock, date: date, focus: timer)
                        .frame(width: size.width, height: size.height)
                    let image = try XCTUnwrap(ImageRenderer(content: view).uiImage)
                    XCTAssertEqual(image.size, size)
                    let shot = XCTAttachment(image: image)
                    shot.name = "Boundary-\(format.rawValue)-\(label)-\(Int(size.width))"
                    shot.lifetime = .keepAlways
                    add(shot)
                }
            }
        }
    }
}

extension WidehourTests {
    @Test func artworkIsAnOptionalOverride() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var clock = DeskScreenConfiguration.restored(defaults)
        #expect(clock.look == .cobalt && clock.artwork == nil)
        clock.choose(.ember)
        let earlier = clock.makeDashboard()
        clock.choose(.night)
        #expect(clock.look == .ember && clock.artwork == .night)
        clock.remember(defaults)
        let restored = DeskScreenConfiguration.restored(defaults)
        #expect(restored.look == .ember && restored.artwork == .night)
        let copy = DashboardFactory().duplicate(clock.makeDashboard())
        clock.choose(.fog)
        #expect(clock.artwork == nil && clock.sceneID == nil)
        #expect(DeskScreenConfiguration(dashboard: copy).artwork == .night)
        #expect(DeskScreenConfiguration(dashboard: earlier).look == .ember)
        #expect(earlier.widehourSceneID == nil)
        earlier.widehourSceneID = "future-scene"
        let unknown = DeskScreenConfiguration(dashboard: earlier)
        #expect(unknown.look == .ember && unknown.artwork == nil)
        #expect(unknown.makeDashboard().widehourSceneID == "future-scene")
        unknown.remember(defaults)
        let loaded = DeskScreenConfiguration.restored(defaults)
        #expect(loaded.sceneID == "future-scene" && loaded.artwork == nil)
        let container = try ModelContainer(for: Dashboard.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        context.insert(earlier)
        for look in WidehourLook.allCases {
            clock.choose(look)
            context.insert(clock.makeDashboard())
        }
        clock.look = nil
        context.insert(clock.makeDashboard())
        for scene in WidehourArtworkScene.allCases {
            clock.choose(scene)
            context.insert(clock.makeDashboard())
        }
        try context.save()
        let reader = ModelContext(container)
        let clocks = try reader.fetch(FetchDescriptor<Dashboard>()).map(DeskScreenConfiguration.init(dashboard:))
        #expect(clocks.count == 18)
        #expect(clocks.filter { $0.artwork != nil }.count == 4)
        #expect(clocks.contains(unknown))
        #expect(clocks.filter { $0.look == nil }.count == 1)
    }

    @Test func artworkAssetsAndEndpoints() throws {
        let sizes = ["l": CGSize(width: 956, height: 440), "p": CGSize(width: 440, height: 956),
                     "ls": CGSize(width: 667, height: 375), "ps": CGSize(width: 375, height: 667)]
        for scene in WidehourArtworkScene.allCases {
            let base = "wh-" + scene.rawValue
            for part in ["thumb", "sprite"] {
                #expect(UIImage(named: base + "-" + part) != nil)
            }
            for (variant, size) in sizes {
                for layer in ["back","front"] {
                    #expect(UIImage(named: base + "-" + variant + "-" + layer) != nil)
                }
                func marker(_ hour: Int, _ minute: Int) -> ArtworkLayer {
                    let layout = ArtworkLayout(size: size, hour24: hour, minute: minute)
                    return layout.sprite(for: scene)
                }
                #expect(ArtworkLayout(size: size, hour24: 10, minute: 59).variant == variant)
                let left = marker(10, 0), last = marker(10, 59), right = marker(11, 0)
                if scene == .vinyl {
                    #expect(last.center.x < left.center.x && last.center.y > left.center.y)
                    #expect(right.center == left.center && right.center == marker(0, 0).center)
                    #expect(marker(11, 59).center == last.center)
                } else {
                    #expect(right.center.x > last.center.x)
                    #expect(abs(last.center.x - marker(11, 1).center.x) < 0.0001)
                    #expect(abs(last.center.y - marker(11, 1).center.y) < 0.0001)
                    #expect(abs(marker(11, 59).center.x - marker(12, 1).center.x) < 0.0001)
                    #expect(marker(12, 0).center == marker(0, 0).center)
                    #expect(marker(23, 59).center == marker(11, 59).center)
                    #expect(right.mirrored == (scene == .night))
                    #expect(!left.mirrored)
                    if scene == .night {
                        let ratio = variant.hasPrefix("p") ? 0.697 : 0.674
                        let rail = size.height * (ratio + 0.377 * (1 - ratio))
                        #expect(abs(left.center.y + 14 * left.size.height / 36 - rail) < 0.001)
                    } else {
                        #expect(marker(10, 30).center.y < left.center.y)
                    }
                }
            }
        }
    }
}

extension WidehourRenderingTests {
    @MainActor func testIllustrationsAtBoundaries() throws {
        var clock = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        clock.timeZone = .utc
        clock.timeFormat = .twelveHour
        let paused = PomodoroWidgetState(status: .paused, remainingSeconds: 24 * 60 + 46)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        for scene in WidehourArtworkScene.allCases {
            clock.choose(scene)
            for (hour, minute) in [(17,51),(10,24),(11,11),(23,58),(23,59),(0,0),(10,59),(11,0),(11,1),(11,59),(12,0)] {
                let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: hour, minute: minute)))
                for size in [CGSize(width: 667, height: 375), CGSize(width: 375, height: 667),
                             CGSize(width: 956, height: 440), CGSize(width: 440, height: 956)] {
                    let face = WidehourScene(configuration: clock, date: date)
                    let image = try XCTUnwrap(ImageRenderer(content: face.frame(width: size.width, height: size.height)).uiImage)
                    XCTAssertEqual(image.size, size)
                    if [51,24,11,58].contains(minute) {
                        let shot = XCTAttachment(image: image)
                        shot.name = "Boundary-\(scene.rawValue)-\(hour)-\(minute)-\(Int(size.width))"
                        shot.lifetime = .keepAlways
                        add(shot)
                    }
                }
            }
            for (label, text) in [("Focus", nil), ("Weather", "16°C · Clear"), ("Busy", "Busy tomorrow 11:30 AM")] {
                let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 17, minute: 51)))
                let face = WidehourScene(configuration: clock, date: date, focus: text == nil ? paused : nil, detail: text)
                let image = try XCTUnwrap(ImageRenderer(content: face.frame(width: 956, height: 440)).uiImage)
                let shot = XCTAttachment(image: image)
                shot.name = "Boundary-\(scene.rawValue)-\(label)"
                shot.lifetime = .keepAlways
                add(shot)
            }
        }
    }
}
