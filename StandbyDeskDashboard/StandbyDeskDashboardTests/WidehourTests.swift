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
        #expect(clocks.count == 19)
        #expect(clocks.filter { $0.artwork != nil }.count == 5)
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
                if scene == .pitch { continue }
                func marker(_ hour: Int, _ minute: Int) -> ArtworkLayer {
                    let layout = ArtworkLayout(size: size, hour24: hour, minute: minute)
                    return layout.sprite(for: scene)!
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

extension WidehourRenderingTests {
    @MainActor func testNightLineRolloverRegistration() throws {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        var clock = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        clock.choose(.night)
        clock.timeFormat = .twelveHour
        clock.timeZone = .utc
        var masks: [Data] = []
        for minute in [33,34] {
            let date = try XCTUnwrap(c.date(from: DateComponents(year: 2026,month: 12,day: 19,hour: 20,minute: minute)))
            let face = WidehourScene(configuration: clock, date: date)
                .frame(width: 956, height: 440)
            let renderer = ImageRenderer(content: face)
            renderer.scale = 2
            let image = try XCTUnwrap(renderer.uiImage)
            let attachment = XCTAttachment(image: image)
            attachment.name = "Boundary-203\(minute % 10)"
            attachment.lifetime = .keepAlways
            add(attachment)
            let mask = try XCTUnwrap(image.cgImage?.cropping(to: CGRect(x: 290, y: 140, width: 770, height: 407)))
            masks.append(try XCTUnwrap(UIImage(cgImage: mask).pngData()))
        }
        XCTAssertTrue(masks[0] == masks[1], "Unchanged 8, colon and tens slot moved at 8:34")
    }
}

extension WidehourTests {
    @Test func stableAnchorsAcrossADay() throws {
        let calendar = Calendar.autoupdatingCurrent
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 19)))
        var clock = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        clock.choose(.night)
        for size in [CGSize(width: 956,height: 440), CGSize(width: 440,height: 956),
                     CGSize(width: 667,height: 375), CGSize(width: 375,height: 667)] {
            for military in [false, true] {
                let scale: CGFloat = max(size.width, size.height) > 700 ? 3 : 2
                clock.timeFormat = military ? .twentyFourHour : .twelveHour
                func slots(_ minute: Int) -> (Int, ClockSlots) {
                    let date = start.addingTimeInterval(Double(minute) * 60)
                    let hour = calendar.component(.hour, from: date)
                    let digits = military || hour % 12 == 0 || hour % 12 >= 10 ? 2 : 1
                    let face = WidehourScene(configuration: clock, date: date)
                    return (digits, face.slots(for: size, pixelScale: scale))
                }
                var widthChanges = 0
                for minute in 0..<1440 {
                    let a = slots(minute), b = slots(minute + 1)
                    if a.0 == b.0 { #expect(a.1 == b.1) }
                    else {
                        widthChanges += 1
                        #expect(a.1.hourCenter.y == b.1.hourCenter.y)
                        #expect(a.1.minuteCenter.y == b.1.minuteCenter.y)
                    }
                }
                #expect(widthChanges == (military ? 0 : 4))
            }
        }
    }
}

extension WidehourTests {
    @Test func trialCopyKeepsAllDesignFieldsButNoSessionLevel() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: base) }
        let url = base.appending(path: "trial.json")
        var clock = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        clock.choose(.ember)
        clock.choose(.court)
        clock.name = "Study"
        clock.showsDate = false
        clock.timeZone = .utc
        clock.timeFormat = .twentyFourHour
        clock.showsSeconds = true
        clock.dimLevel = 0.63
        clock.showsCaption = true
        clock.caption = "Desk"
        clock.detail = .event
        let saved = clock.makeDashboard()
        let used = try TrialCurrent.save(clock, to: url)
        #expect(used.dimLevel == 0)
        #expect(try TrialCurrent.read(from: url) == used)
        saved.name = "Different name"
        #expect(DeskScreenConfiguration(dashboard: saved).matchesDesign(used))
        saved.widehourSceneID = "alpine"
        #expect(!DeskScreenConfiguration(dashboard: saved).matchesDesign(used))
        #expect(try TrialCurrent.read(from: url)?.artwork == .court)
        for key in [\DeskScreenConfiguration.showsDate, \.showsCaption, \.showsSeconds, \.burnInProtectionEnabled] {
            var changed = used
            changed[keyPath: key].toggle()
            #expect(!changed.matchesDesign(used))
        }
        var palette = clock
        palette.choose(.cobalt)
        palette.choose(.court)
        #expect(palette.matchesDesign(used))
        palette.detail = .weather
        #expect(!palette.matchesDesign(used))
        let original = try Data(contentsOf: url)
        let future = try JSONEncoder().encode(TrialCurrent(version: 2, clock: clock))
        for content in [Data("invalid".utf8), future] {
            try content.write(to: url, options: .atomic)
            #expect(throws: (any Error).self) { try TrialCurrent.save(palette, to: url) }
            #expect(try Data(contentsOf: url) == content)
        }
        try original.write(to: url, options: .atomic)
        try TrialCurrent.save(palette, to: url)
        #expect(try TrialCurrent.read(from: url)?.detail == .weather)
    }

    @Test func daylightSavingAndClockBoundarySlots() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        for (month,day,from,to) in [(3,8,1,3),(11,1,1,1)] {
            let instant = try #require(calendar.date(from: DateComponents(year: 2026,month: month,day: day,hour: from,minute: 59)))
            let next = instant.addingTimeInterval(60)
            #expect(calendar.component(.hour, from: next) == to)
            #expect(calendar.component(.minute, from: next) == 0)
            #expect(calendar.timeZone.secondsFromGMT(for: instant) != calendar.timeZone.secondsFromGMT(for: next))
        }
    }
}

extension WidehourRenderingTests {
    @MainActor func testTimeStripAtWidthChanges() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .gmt
        var clock = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        clock.choose(.night)
        clock.timeZone = .utc
        for (hour, minute) in [(8,8), (8,9), (8,10), (8,11), (9,59), (10,0), (11,11), (12,59), (13,0), (16,44), (23,59), (0,0)] {
            clock.timeFormat = hour == 23 || hour == 0 ? .twentyFourHour : .twelveHour
            let time = try XCTUnwrap(cal.date(from: DateComponents(year: 2026,month: 12,day: 19,hour: hour,minute: minute)))
            for size in [CGSize(width: 375,height: 667), CGSize(width: 667,height: 375),
                         CGSize(width: 440,height: 956), CGSize(width: 956,height: 440)] {
                let renderer = ImageRenderer(content: WidehourScene(configuration: clock, date: time).frame(width: size.width,height: size.height))
                let image = try XCTUnwrap(renderer.uiImage)
                let attachment = XCTAttachment(image: image)
                attachment.name = "Boundary-Strip-\(Int(size.width))-\(hour)-\(minute)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }
}

extension WidehourRenderingTests {
    @MainActor func testAmbientFrames() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 10, minute: 34)))
        for scene in [nil] + WidehourArtworkScene.allCases.map(Optional.some) {
            let looks: [WidehourLook] = scene == nil ? [.cobalt, .ember, .fog, .afterDark] : [.cobalt]
            for look in looks {
                var c = DeskScreenConfiguration.quick(.minimal, .midnight, false)
                c.choose(look)
                if let scene { c.choose(scene) }
                c.timeZone = .utc
                c.timeFormat = .twelveHour
                let name = scene?.rawValue ?? (look == .cobalt ? "crossing" : look.rawValue)
                for (w,h,k) in [(375,667,2),(667,375,2),(440,956,3),(956,440,3)] {
                    func frame(_ phase: AmbientPhase, _ id: String) throws -> Data {
                        let view = WidehourScene(configuration: c, date: date)
                            .environment(\.ambientPhase, phase)
                            .environment(\.displayScale, CGFloat(k))
                            .frame(width: CGFloat(w), height: CGFloat(h))
                        let r = ImageRenderer(content: view)
                        r.scale = CGFloat(k)
                        let image = try XCTUnwrap(r.uiImage)
                        let data = try XCTUnwrap(image.pngData())
                        if id != "restored" {
                            let shot = XCTAttachment(image: image)
                            shot.name = "Acceptance-\(name)-\(w)-\(id)"
                            shot.lifetime = .keepAlways
                            add(shot)
                        }
                        return data
                    }
                    let first = try frame(.off, "still")
                    let time = scene == .night ? 0.9 : 1.65
                    let moving = try frame(.sample(time), "moving")
                    XCTAssertNotEqual(first, moving, "\(name)-\(w)")
                    XCTAssertEqual(try frame(.off, "restored"), first)
                }
            }
        }
    }
}

extension WidehourTests {
    @Test func motionIsSeparateFromTheDesign() throws {
        var design = DeskScreenConfiguration.quick(.minimal, .midnight, false)
        #expect(!design.supportsAmbientMotion)
        for choice in WidehourLook.allCases {
            design.choose(choice)
            #expect(design.supportsAmbientMotion == (choice.face == 0))
        }
        design.choose(.pitch)
        #expect(design.supportsAmbientMotion)
        #expect(design.sceneID == "pitch")
        let encoded = try JSONEncoder().encode(design)
        #expect(!String(decoding: encoded, as: UTF8.self).contains(AmbientSwitch.key))
        design.style = .focus
        #expect(!design.supportsAmbientMotion)
        #expect(MotionConditions(lowPower: false, thermal: .nominal).reason(reduceMotion: false) == nil)
        #expect(MotionConditions(lowPower: false, thermal: .fair).reason(reduceMotion: true) != nil)
        #expect(MotionConditions(lowPower: true, thermal: .nominal).reason(reduceMotion: false) != nil)
        for level in [ProcessInfo.ThermalState.serious, .critical] {
            #expect(MotionConditions(lowPower: false, thermal: level).reason(reduceMotion: false) != nil)
        }
    }

    @Test func floodlightsUseCivilMinutes() {
        for (hour, minute, expected) in [(20,59,59),(21,0,60),(21,1,59),(23,59,1),(0,0,0)] {
            #expect(PitchLamps.count(hour: hour, minute: minute) == expected)
        }
        var previous = 0
        for minute in 1...1440 {
            let next = PitchLamps.count(hour: minute / 60, minute: minute % 60)
            #expect(abs(next - previous) == 1)
            previous = next
        }
    }
}

#if DEBUG
extension WidehourRenderingTests {
    @MainActor func testAmbientDriverLifecycle() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: AmbientCanvas { _, _ in }.environment(\.ambientPhase, .off))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        for mode in [AmbientPhase.off, .live, .off, .live, .off] {
            host.rootView = AmbientCanvas { _, _ in }.environment(\.ambientPhase, mode)
            try await Task.sleep(for: .milliseconds(200))
            let start = AmbientDriver.ticks
            let count = AmbientDriver.starts
            let now = ProcessInfo.processInfo.systemUptime
            try await Task.sleep(for: .milliseconds(750))
            let seconds = ProcessInfo.processInfo.systemUptime - now
            let frames = AmbientDriver.ticks - start
            print("AMBIENT_DRIVER phase=\(mode) seconds=\(seconds) callbacks=\(frames) starts=\(count)")
            XCTAssertEqual(AmbientDriver.starts, count)
            XCTAssertEqual(AmbientDriver.owner != nil, mode == .live)
            if mode == .live {
                XCTAssertGreaterThan(frames, 0)
                XCTAssertLessThanOrEqual(Double(frames), 15 * seconds + 1)
            } else {
                XCTAssertEqual(frames, 0)
            }
        }
    }
}
#endif
