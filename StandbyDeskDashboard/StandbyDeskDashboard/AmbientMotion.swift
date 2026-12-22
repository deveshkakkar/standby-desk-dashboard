import SwiftUI
import Combine
import OSLog

extension DeskScreenConfiguration {
    var supportsAmbientMotion: Bool {
        look?.face == 0 && style != .focus && (sceneID == nil || artwork != nil)
    }
}

enum AmbientPhase: Equatable, Sendable {
    case off
    case live
    #if DEBUG
    case sample(Double)
    #endif
}

extension EnvironmentValues {
    @Entry var ambientPhase: AmbientPhase = .off
}

struct MotionConditions: Equatable {
    var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    var thermal = ProcessInfo.processInfo.thermalState

    func reason(reduceMotion: Bool) -> String? {
        if reduceMotion { return "Paused while Reduce Motion is on." }
        if lowPower { return "Paused in Low Power Mode." }
        if thermal == .serious || thermal == .critical { return "Paused while your device cools." }
        return nil
    }
}

// Only a full-size clock can install this modifier. A thumbnail or a widget
// inherits no driver, even if the preference is on.
struct AmbientHost: ViewModifier {
    let visible: Bool
    @Environment(\.scenePhase) private var activity
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage(AmbientSwitch.key) private var requested = false
    @State private var conditions = MotionConditions()

    func body(content: Content) -> some View {
        let run = requested && visible && activity == .active && conditions.reason(reduceMotion: reduced) == nil
        content
            .environment(\.ambientPhase, run ? .live : .off)
            .onReceive(MotionConditions.updates) { _ in conditions = MotionConditions() }
    }
}

extension MotionConditions {
    static var updates: some Publisher<Notification, Never> {
        let center = NotificationCenter.default
        return center.publisher(for: .NSProcessInfoPowerStateDidChange)
            .merge(with: center.publisher(for: ProcessInfo.thermalStateDidChangeNotification),
                   center.publisher(for: UIApplication.didBecomeActiveNotification))
    }
}

struct AmbientSwitch: View {
    static let key = "widehour.ambientMotion"
    @AppStorage(AmbientSwitch.key) private var requested = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var conditions = MotionConditions()

    var body: some View {
        let reason = requested ? conditions.reason(reduceMotion: reduced) : nil
        Toggle(isOn: Binding(get: { requested }, set: { value in
            if value { AmbientDriver.origin = ContinuousClock.now }
            requested = value
        })) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Ambient Motion")
                if let reason { Text(reason).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .accessibilityIdentifier("ambient-motion")
        .accessibilityLabel("Ambient Motion")
        .accessibilityHint(reason ?? "Moves details in illustrated clocks.")
        .onReceive(MotionConditions.updates) { _ in conditions = MotionConditions() }
    }
}

@MainActor
enum AmbientDriver {
    static var origin = ContinuousClock.now
    static var elapsed: Double { seconds(since: origin) }
    static var owner: UUID?

    private static func seconds(since start: ContinuousClock.Instant) -> Double {
        let span = start.duration(to: .now).components
        return Double(span.seconds) + Double(span.attoseconds) / 1e18
    }

    static func run(_ render: @MainActor (Double) async -> Void) async {
        let identity = UUID()
        owner = identity
        #if DEBUG
        starts += 1
        record("start")
        #endif
        defer {
            if owner == identity { owner = nil }
            #if DEBUG
            record("stop")
            #endif
        }
        while !Task.isCancelled && owner == identity {
            let start = ContinuousClock.now
            #if DEBUG
            ticks += 1
            #endif
            await render(elapsed)
            let cost = seconds(since: start)
            do { try await Task.sleep(for: .seconds(max(0.012, 0.084 - cost))) }
            catch { return }
        }
    }

    #if DEBUG
    static var ticks = 0
    static var starts = 0
    static let trace = ProcessInfo.processInfo.arguments.contains("-MotionTrace")
    static func record(_ event: String) {
        if trace {
            Logger(subsystem: "Widehour.Motion", category: "Clock")
                .notice("\(event, privacy: .public) starts=\(starts) callbacks=\(ticks)")
        }
    }
    #endif
}

/// Only this clipped drawing surface observes frame changes. Sleep after each
/// tick, never catch up frames. A covering clock can take over during dismissal.
struct AmbientCanvas: View {
    let draw: (inout GraphicsContext, Double) -> Void
    @Environment(\.ambientPhase) private var phase
    @State private var tick: Double?

    init(_ draw: @escaping (inout GraphicsContext, Double) -> Void) { self.draw = draw }

    var body: some View {
        if phase != .off {
            let time = sampleTime
            Canvas { context, _ in draw(&context, time) }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
                .transaction { $0.animation = nil }
                .task(id: phase) {
                    guard phase == .live else { return }
                    await AmbientDriver.run { tick = $0 }
                }
        }
    }

    private var sampleTime: Double {
        #if DEBUG
        if case .sample(let seconds) = phase { return seconds }
        #endif
        return tick ?? AmbientDriver.elapsed
    }
}

struct MotionSeed {
    var value: UInt32
    mutating func next() -> Double {
        value = value &* 1_664_525 &+ 1_013_904_223
        return Double(value) / 4_294_967_296
    }
}
