import Combine
import SwiftUI
import SwiftData
import UIKit
import WidgetKit

// A draft is a value. No model is inserted or changed while a picker or preview is open.
@MainActor
struct ScreenWriter {
    let context: ModelContext
    let publisher: any ClockWidgetSnapshotPublishing
    var commit: (ModelContext) throws -> Void = { try $0.save() }
    func save(_ draft: DeskScreenConfiguration, editing existing: Dashboard?) throws -> Bool {
        try saveWithReceipt(draft, editing: existing).synced
    }

    func saveWithReceipt(_ draft: DeskScreenConfiguration, editing existing: Dashboard?) throws -> (synced: Bool, id: UUID) {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw CocoaError(.fileWriteInvalidFileName) }
        let screen = existing ?? Dashboard(name: name)
        let original = existing.map(DeskScreenConfiguration.init(dashboard:))
        let previousID = screen.id
        let id = previousID ?? UUID()
        screen.id = id
        apply(draft, name: name, to: screen)
        if existing == nil { context.insert(screen) }
        do {
            try commit(context)
        } catch {
            // Restore only this draft; do not roll back unrelated pending edits in the context.
            screen.id = previousID
            if let original {
                apply(original, name: original.name, to: screen)
            } else {
                context.delete(screen)
            }
            throw error
        }
        return (publish(screen), id)
    }

    private func apply(_ draft: DeskScreenConfiguration, name: String, to screen: Dashboard) {
        screen.name = name
        screen.widehourLook = draft.look?.rawValue
        screen.widehourSceneID = draft.sceneID
        screen.widehourDetail = draft.detail.rawValue
        screen.screenStyleRawValue = draft.style.rawValue
        screen.screenThemeRawValue = draft.theme.rawValue
        screen.screenTimeFormatRawValue = draft.timeFormat.rawValue
        screen.timeZoneIdentifier = draft.timeZone.storedIdentifier
        screen.screenShowsSeconds = draft.showsSeconds
        screen.screenShowsDate = draft.showsDate
        screen.screenShowsCaption = draft.showsCaption
        screen.screenCaption = draft.caption
        screen.screenAdjacentMinutes = draft.adjacentMinutes
        screen.screenDimLevel = draft.dimLevel
        screen.screenBurnInProtectionEnabled = draft.burnInProtectionEnabled
    }

    func publish(_ screen: Dashboard) -> Bool {
        do {
            try publisher.publish(dashboard: screen)
            if let id = screen.id { PendingClockSnapshotPublicationStore().clear(id) }
            return true
        } catch {
            if let id = screen.id { PendingClockSnapshotPublicationStore().record(id) }
            return false
        }
    }

    func delete(_ screen: Dashboard) throws -> Bool {
        let id = screen.id
        context.delete(screen)
        try persist()
        guard let id else { return true }
        PendingClockSnapshotPublicationStore().clear(id)
        do {
            try publisher.remove(dashboard: Dashboard(id: id, name: "Deleted screen"))
            PendingClockSnapshotDeletionStore().clear(id)
            return true
        } catch {
            _ = PendingClockSnapshotDeletionStore().record(id)
            return false
        }
    }

    func persist() throws {
        do { try commit(context) }
        catch { context.rollback(); throw error }
    }
}

struct FocusIntervals: Equatable {
    var work: Int
    var rest: Int
    var longRest: Int
    var rounds: Int
    var automatic: Bool

    init(_ state: PomodoroWidgetState) {
        work = state.focusMinutes
        rest = state.breakMinutes
        longRest = state.longBreakMinutes
        rounds = state.focusSessionsBeforeLongBreak
        automatic = state.autoStartNextInterval
    }

    func apply(to current: inout PomodoroWidgetState, since original: Self) -> Bool {
        guard current.status == .idle, Self(current) == original, self != original else { return false }
        current.configure(focusMinutes: work, breakMinutes: rest, autoStartNextInterval: automatic,
                          longBreakMinutes: longRest, focusSessionsBeforeLongBreak: rounds)
        return true
    }

    func updateIfIdle(since original: Self) throws -> Bool {
        var applied = false
        try PomodoroWidgetStateStore().update { current in
            applied = apply(to: &current, since: original)
        }
        if applied { WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro) }
        return applied
    }
}

enum DashboardDetailMode: Equatable {
    case full
    case quickSave
}

struct ScreenSaveResult {
    let id: UUID
    let configuration: DeskScreenConfiguration
    let message: String
}

struct DashboardDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    @State private var draft: DeskScreenConfiguration
    @State private var intervals: FocusIntervals
    @State private var expanded = false
    @State private var previewing = false
    @State private var discarding = false
    @State private var failed = false
    @State private var committed = false
    @FocusState private var typing: Bool
    private let initial: DeskScreenConfiguration
    private let originalIntervals: FocusIntervals
    private let existing: Dashboard?
    private let publisher: any ClockWidgetSnapshotPublishing
    private let onSave: (ScreenSaveResult) -> Void
    private let mode: DashboardDetailMode

    init(initial: DeskScreenConfiguration, editing: Dashboard? = nil,
         widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing,
         mode: DashboardDetailMode = .full,
         onSave: @escaping (ScreenSaveResult) -> Void) {
        self.initial = initial
        self.existing = editing
        self.publisher = widgetSnapshotPublisher
        self.mode = mode
        self.onSave = onSave
        let settings = FocusIntervals(PomodoroWidgetStateStore().load())
        self.originalIntervals = settings
        _intervals = State(initialValue: settings)
        _draft = State(initialValue: initial)
    }

    private var changed: Bool { draft != initial || intervals != originalIntervals }
    private var surface: HorizonSurface { HorizonSurface(scheme: scheme) }
    private var face: Binding<ClockFace> {
        Binding(get: { ClockFace(draft.style, rolling: draft.adjacentMinutes) }, set: { choice in
            draft.style = choice.style
            if choice.style == .minimal { draft.adjacentMinutes = choice == .rolling }
        })
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let wide = verticalSize == .compact && !typeSize.isAccessibilitySize
                let layout = wide ? AnyLayout(HStackLayout(spacing: 16)) : AnyLayout(VStackLayout(spacing: 8))
                layout {
                    if !typing {
                        Button { previewing = true } label: {
                            DeskScreenCanvas(configuration: draft, isPreview: true)
                                .clipShape(.rect(cornerRadius: 22))
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                        .padding(12).foregroundStyle(.white)
                                }
                        }
                        .buttonStyle(.plain)
                        .frame(width: wide ? proxy.size.width * 0.44 : nil,
                               height: wide ? nil : min(230, proxy.size.height * (typeSize.isAccessibilitySize ? 0.2 : 0.32)))
                        .accessibilityLabel("Full-screen preview")
                        .accessibilityIdentifier("launch-full-screen-desk-mode")
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Name").font(.subheadline).foregroundStyle(surface.secondary)
                                    .accessibilityHidden(true)
                                TextField("Screen Name", text: $draft.name)
                                    .font(.title3.weight(.semibold))
                                    .focused($typing)
                                    .onSubmit { typing = false }
                                    .submitLabel(.done)
                                    .accessibilityLabel("Screen Name")
                                    .padding(.vertical, 10)
                                    .overlay(alignment: .bottom) { Divider() }
                            }
                            if mode == .quickSave {
                                DisclosureGroup(isExpanded: $expanded) {
                                    designControls
                                    details
                                } label: {
                                    Label("Edit details", systemImage: "slider.horizontal.3")
                                        .frame(minHeight: 44)
                                }
                            } else {
                                designControls
                                DisclosureGroup(isExpanded: $expanded) {
                                    details
                                } label: {
                                    Label("Details", systemImage: "slider.horizontal.3")
                                        .frame(minHeight: 44)
                                }
                            }

                        }
                        .padding(.vertical, 8)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .padding(.horizontal, 18)
            }
            .background(surface.background)
            .navigationTitle(existing == nil ? "Save screen" : "Edit screen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if changed { discarding = true } else { dismiss() } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(WidehourTrial.enabled && existing != nil ? "Update" : "Save", action: save)
                        .disabled(committed || draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("save-screen")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { typing = false }
                }
            }
            .interactiveDismissDisabled(changed)
            .confirmationDialog("Discard changes?", isPresented: $discarding, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
            .alert("Couldn’t save screen", isPresented: $failed) {
                Button("Retry", action: save)
                Button("Keep editing", role: .cancel) {}
            } message: { Text("Your changes are still here.") }
            .fullScreenCover(isPresented: $previewing) { ForegroundDeskScreenView(configuration: draft) }
        }
        .tint(surface.accent)
        .presentationDetents(mode == .quickSave && !expanded && !typeSize.isAccessibilitySize && verticalSize != .compact
                              ? [.height(394)] : [.large])
    }

    @ViewBuilder private var designControls: some View {
        WidehourPicker(configuration: $draft)
        if draft.look == nil {
            FaceChoices(face: face)
        }
        if draft.look == nil && draft.style == .minimal && draft.showsSeconds {
            Text("Turn off seconds in Details to show rolling minutes.")
                .font(.footnote).foregroundStyle(surface.secondary)
        }
        if draft.look == nil { BackgroundChoices(theme: $draft.theme) }
    }

    @ViewBuilder private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Time zone", selection: $draft.timeZone) {
                ForEach(DashboardClockTimeZone.allCases) { Text($0.title).tag($0) }
            }
            Picker("Time format", selection: $draft.timeFormat) {
                ForEach(DeskScreenTimeFormat.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("time-format-picker")
            if draft.style != .focus { Toggle("Seconds", isOn: $draft.showsSeconds) }
            Toggle("Date", isOn: $draft.showsDate)
            Toggle("Caption", isOn: $draft.showsCaption)
            if draft.showsCaption {
                TextField("Your caption", text: $draft.caption).focused($typing).submitLabel(.done)
            }
            Toggle("Burn-in protection", isOn: $draft.burnInProtectionEnabled)
                .accessibilityIdentifier("burn-in-protection-toggle")
            HStack {
                Text("In-app brightness")
                Spacer()
                Text("\(DeskBrightnessDrag.percent(draft.dimLevel))%").monospacedDigit()
            }
            Slider(value: Binding(get: { 0.75 - draft.dimLevel }, set: { draft.dimLevel = 0.75 - $0 }),
                   in: 0...0.75, step: 0.05)
                .accessibilityLabel("In-app brightness")
                .accessibilityValue("\(DeskBrightnessDrag.percent(draft.dimLevel))%")
                .accessibilityIdentifier("night-dimmer-slider")
            if draft.style == .focus {
                Divider()
                Text("Shared Focus intervals").font(.headline)
                Text("Applies to all Focus screens and the widget. Finish or reset an active timer before changing intervals.")
                    .font(.footnote)
                Stepper("Focus · \(intervals.work) min", value: $intervals.work, in: 5...120, step: 5)
                    .accessibilityIdentifier("focus-duration-stepper")
                Stepper("Break · \(intervals.rest) min", value: $intervals.rest, in: 1...60)
                    .accessibilityIdentifier("break-duration-stepper")
                Stepper("Long break · \(intervals.longRest) min", value: $intervals.longRest, in: 10...45, step: 5)
                    .accessibilityIdentifier("long-break-duration-stepper")
                Stepper("Every \(intervals.rounds) rounds", value: $intervals.rounds, in: 2...6)
                    .accessibilityIdentifier("long-break-rounds-stepper")
                Toggle("Auto-start next interval", isOn: $intervals.automatic)
                    .accessibilityIdentifier("auto-start-interval-toggle")
            }
        }
        .padding(.vertical)
    }

    private func save() {
        guard !committed else { return }
        let writer = ScreenWriter(context: context, publisher: publisher)
        do {
            let receipt = try writer.saveWithReceipt(draft, editing: existing)
            committed = true
            var result = "\(draft.name.trimmingCharacters(in: .whitespacesAndNewlines)) saved"
            if !receipt.synced { result += ". Widget sync pending." }
            if draft.style == .focus && intervals != originalIntervals {
                if (try? intervals.updateIfIdle(since: originalIntervals)) != true {
                    result += ". Timer unchanged. Finish your session or reopen to retry."
                }
            }
            dismiss()
            onSave(ScreenSaveResult(id: receipt.id, configuration: draft, message: result))
        } catch { failed = true }
    }
}

struct DeskScreenConfiguration: Codable, Equatable, Sendable {
    var look: WidehourLook?
    var sceneID: String?
    var detail: WidehourDetail = .date
    var name: String
    var style: DeskScreenStyle
    var theme: DeskScreenTheme
    var timeZone: DashboardClockTimeZone
    var timeFormat: DeskScreenTimeFormat
    var showsSeconds: Bool
    var showsDate: Bool
    var burnInProtectionEnabled: Bool
    var dimLevel: Double
    var showsCaption: Bool
    var adjacentMinutes: Bool
    var caption: String

    init(
        name: String,
        style: DeskScreenStyle,
        theme: DeskScreenTheme,
        timeZone: DashboardClockTimeZone,
        timeFormat: DeskScreenTimeFormat = .system,
        showsSeconds: Bool,
        showsDate: Bool,
        burnInProtectionEnabled: Bool = true,
        dimLevel: Double = 0,
        caption: String,
        showsCaption: Bool = true,
        adjacentMinutes: Bool = false
    ) {
        self.showsCaption = showsCaption
        self.adjacentMinutes = adjacentMinutes
        self.name = name
        self.style = style
        self.theme = theme
        self.timeZone = timeZone
        self.timeFormat = timeFormat
        self.showsSeconds = showsSeconds
        self.showsDate = showsDate
        self.burnInProtectionEnabled = burnInProtectionEnabled
        self.dimLevel = min(max(dimLevel, 0), 0.75)
        self.caption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init(dashboard: Dashboard) {
        self.init(
            name: dashboard.name,
            style: dashboard.screenStyle,
            theme: dashboard.screenTheme,
            timeZone: dashboard.clockTimeZone,
            timeFormat: dashboard.screenTimeFormat,
            showsSeconds: dashboard.showsSeconds,
            showsDate: dashboard.showsDate,
            burnInProtectionEnabled: dashboard.burnInProtectionEnabled,
            dimLevel: dashboard.dimLevel,
            caption: dashboard.screenCaptionText,
            showsCaption: dashboard.showsCaption,
            adjacentMinutes: dashboard.adjacentMinutes
        )
        sceneID = dashboard.widehourSceneID
        look = dashboard.widehourLook.flatMap(WidehourLook.init(rawValue:))
        detail = dashboard.widehourDetail.flatMap(WidehourDetail.init(rawValue:)) ?? .date
    }

    static func quick(_ style: DeskScreenStyle, _ theme: DeskScreenTheme, _ rolling: Bool) -> Self {
        let wheel = style == .minimal && rolling
        return Self(name: wheel ? "Rolling Minutes" : style.title, style: style, theme: theme,
                    timeZone: .local, showsSeconds: false, showsDate: true, caption: "",
                    showsCaption: false, adjacentMinutes: wheel)
    }

    func makeDashboard() -> Dashboard {
        Dashboard(name: name, timeZoneIdentifier: timeZone.storedIdentifier, screenStyle: style,
                  screenTheme: theme, screenTimeFormat: timeFormat, screenShowsSeconds: showsSeconds,
                  screenShowsDate: showsDate, screenCaption: caption, screenBurnInProtectionEnabled: burnInProtectionEnabled,
                  screenDimLevel: dimLevel, screenShowsCaption: showsCaption, screenAdjacentMinutes: adjacentMinutes,
                  widehourLook: look?.rawValue, widehourDetail: detail.rawValue, widehourSceneID: sceneID)
    }

    func minutes(at date: Date) -> (previous: String, current: String, next: String, rolls: Bool) {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = resolvedTimeZone
        let minute = calendar.component(.minute, from: date)
        func digits(_ value: Int) -> String { String(format: "%02d", value % 60) }
        // At the hour, update both columns together so 11:59 never passes through 12:59.
        return (digits(minute + 59), digits(minute), digits(minute + 1), minute != 0)
    }

    var resolvedTimeZone: TimeZone {
        switch timeZone {
        case .local: .autoupdatingCurrent
        case .utc: TimeZone(secondsFromGMT: 0) ?? .gmt
        }
    }
}

struct DeskScreenCanvas: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let configuration: DeskScreenConfiguration
    let isPreview: Bool
    let sessionDim: Double?
    let sampleDate: Date?
    let homeDate: Date?
    var pomodoroState: PomodoroWidgetState?

    init(
        configuration: DeskScreenConfiguration,
        isPreview: Bool,
        sessionDim: Double? = nil,
        sampleDate: Date? = nil,
        homeDate: Date? = nil,
        pomodoroState: PomodoroWidgetState? = nil
    ) {
        self.configuration = configuration
        self.isPreview = isPreview
        self.sessionDim = sessionDim
        self.sampleDate = sampleDate
        self.homeDate = homeDate
        self.pomodoroState = pomodoroState
    }

    var body: some View {
        if configuration.look != nil {
            if let date = sampleDate ?? homeDate {
                WidehourScene(configuration: configuration, date: date)
                    .overlay(Color.black.opacity(configuration.dimLevel))
            } else {
                TimelineView(.periodic(from: Calendar.current.dateInterval(of: .minute, for: Date())?.start ?? Date(),
                                       by: configuration.showsSeconds || pomodoroState?.status == .running ? 1 : 60)) { context in
                    WidehourScene(configuration: configuration, date: context.date,
                                  focus: configuration.style == .focus ? pomodoroState : nil)
                        .overlay(Color.black.opacity(sessionDim ?? configuration.dimLevel))
                }
            }
        } else if let homeDate {
            homePreview(at: homeDate)
        } else {
            fixedCanvas
        }
    }

    private var fixedCanvas: some View {
        GeometryReader { geometry in
            if let sampleDate {
                rendered(at: sampleDate, size: geometry.size)
                    .transaction { $0.disablesAnimations = true }
            } else {
                TimelineView(.periodic(
                    from: ClockWidgetTimelineSchedule.minuteEntries(startingAt: .now, count: 1).first ?? .now,
                    by: configuration.showsSeconds || pomodoroState?.status == .running ? 1 : 60
                )) { context in
                    rendered(at: context.date, size: geometry.size)
                }
            }
        }
    }

    private func rendered(at date: Date, size: CGSize) -> some View {
        let burnInOffset = DeskScreenBurnInProtection.offset(
            at: date,
            enabled: configuration.burnInProtectionEnabled,
            isPreview: isPreview
        )
        let portrait = !isPreview && size.height > size.width
        let canvas = isPreview ? CGSize(width: 380, height: 220)
            : portrait ? CGSize(width: 390, height: 720) : CGSize(width: 844, height: 390)
        let scale = min(size.width / canvas.width, size.height / canvas.height)

        return ZStack {
            ZStack {
                LinearGradient(
                    colors: configuration.theme.backgroundColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if configuration.theme == .graphite {
                    Canvas { context, bounds in
                        for y in stride(from: 6.0, to: bounds.height, by: 13.0) {
                            for x in stride(from: 6.0, to: bounds.width, by: 13.0) {
                                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: .color(.white.opacity(0.13)))
                            }
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            .ignoresSafeArea(.container, edges: isPreview ? [] : .all)

            Group {
                if isPreview, sampleDate != nil, size.width < 180 {
                    thumbnail(at: date)
                } else {
                    screenContent(at: date, portrait: portrait)
                }
            }
                .dynamicTypeSize(...(!isPreview && configuration.style == .flipClock ? DynamicTypeSize.accessibility5 : .xLarge))
                .padding(isPreview ? 18 : 32)
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.2)) { content in
                    content.offset(burnInOffset)
                }
                .frame(width: canvas.width, height: canvas.height)
                .scaleEffect(scale)
                .position(x: size.width / 2, y: size.height / 2)
                .clipped()

            Color.black
                .ignoresSafeArea(.container, edges: isPreview ? [] : .all)
                .opacity(sessionDim ?? configuration.dimLevel)
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
        .foregroundStyle(configuration.theme.foregroundColor)
    }

    // The home card can grow with its text, unlike a fixed landscape presentation.
    private func homePreview(at date: Date) -> some View {
        GeometryReader { proxy in
            let designSize = CGSize(width: 390, height: 260)
            let scale = min(proxy.size.width / designSize.width, proxy.size.height / designSize.height)
            ZStack {
                if configuration.theme == .graphite {
                    Canvas { context, bounds in
                        for y in stride(from: 6.0, to: bounds.height, by: 13.0) {
                            for x in stride(from: 6.0, to: bounds.width, by: 13.0) {
                                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: .color(.white.opacity(0.13)))
                            }
                        }
                    }
                    .accessibilityHidden(true)
                }
                screenContent(at: date)
                    .foregroundStyle(configuration.theme.foregroundColor)
                    .padding(18)
            }
            .frame(width: designSize.width, height: designSize.height)
            .scaleEffect(min(scale, 1), anchor: .center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minHeight: 216)
        .background(LinearGradient(
            colors: configuration.theme.backgroundColors,
            startPoint: .topLeading, endPoint: .bottomTrailing
        ))
    }

    @ViewBuilder
    private func screenContent(at date: Date, portrait: Bool = false) -> some View {
        switch configuration.style {
        case .flipClock:
            if portrait { portraitFlip(at: date) } else { flipClock(at: date) }
        case .minimal:
            if configuration.adjacentMinutes && !configuration.showsSeconds {
                minuteColumn(at: date, portrait: portrait)
            } else {
                minimalClock(at: date)
            }
        case .focus:
            if pomodoroState == nil, case .failure(let error) = PomodoroWidgetStateStore().diagnosticLoad(at: date) {
                VStack(spacing: 12) {
                    Label("Timer unavailable", systemImage: "exclamationmark.triangle")
                    Text(error.localizedDescription).font(.caption).multilineTextAlignment(.center)
                }
            } else {
                focusScreen(at: date, portrait: portrait)
            }
        }
    }

    // A small card has room for the primary value. The row supplies its accessible description.
    @ViewBuilder
    private func thumbnail(at date: Date) -> some View {
        switch configuration.style {
        case .flipClock:
            HStack(spacing: 8) {
                flipGroup(twoDigit(component: .hour, from: date))
                flipSeparator
                flipGroup(twoDigit(component: .minute, from: date))
            }
        case .minimal:
            if configuration.adjacentMinutes && !configuration.showsSeconds {
                minuteColumn(at: date, portrait: false)
            } else {
                thumbnailValue(timeString(date))
            }
        case .focus:
            if let state = try? PomodoroWidgetStateStore().diagnosticLoad(at: date).get() {
                HStack {
                    Image(systemName: "timer").font(.system(size: 54))
                    thumbnailValue(durationString(state.resolvedRemainingSeconds(at: date)))
                }
            } else {
                Image(systemName: "exclamationmark.triangle").font(.largeTitle)
            }
        }
    }

    private func thumbnailValue(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 76, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(.white)
    }

    private func portraitFlip(at date: Date) -> some View {
        VStack(spacing: 12) {
            if configuration.showsDate {
                Text(dateString(date)).font(.headline).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.7)
            }
            VStack(spacing: 10) {
                flipGroup(twoDigit(component: .hour, from: date), stacked: true)
                    .overlay(alignment: .bottomLeading) {
                        if let period = dayPeriodString(date) {
                            // Keep Dynamic Type within the space below the digit on both flap heights.
                            Text(period)
                                .font(.headline.bold())
                                .lineLimit(1)
                                .minimumScaleFactor(0.35)
                                .frame(height: configuration.showsSeconds ? 22 : 32, alignment: .bottom)
                                .padding(8)
                        }
                    }
                flipGroup(twoDigit(component: .minute, from: date), stacked: true)
                if configuration.showsSeconds {
                    flipGroup(twoDigit(component: .second, from: date), stacked: true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeString(date))
            if configuration.showsCaption && !configuration.caption.isEmpty {
                Text(configuration.caption).lineLimit(2).multilineTextAlignment(.center)
            }
        }
    }

    private func minuteColumn(at date: Date, portrait: Bool) -> some View {
        let minutes = configuration.minutes(at: date)
        let size: CGFloat = isPreview ? (homeDate == nil ? 54 : 74) : (portrait ? 86 : 110)
        let clock = HStack(spacing: size * 0.06) {
            Text(twoDigit(component: .hour, from: date))
            Text(":").foregroundStyle(configuration.theme.foregroundColor)
            VStack(spacing: 0) {
                ForEach([minutes.previous, minutes.current, minutes.next], id: \.self) { number in
                    Text(number)
                        .fixedSize()
                        .scaleEffect(number == minutes.current ? 1 : 0.48)
                        .opacity(number == minutes.current ? 1 : 0.42)
                        .frame(width: size * 1.31, height: size * 0.84)
                        .transition(.asymmetric(insertion: .move(edge: .bottom), removal: .move(edge: .top)))
                }
            }
            .clipped()
            .animation(reduceMotion || sampleDate != nil || !minutes.rolls ? nil : .easeInOut(duration: 0.32),
                       value: minutes.current)
            if let period = dayPeriodString(date) {
                Text(period).font(.system(size: size * 0.22, weight: .semibold))
            }
        }
        .font(.system(size: size, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.48)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(timeString(date))
        let details = VStack(alignment: portrait ? .trailing : .leading, spacing: 6) {
            if configuration.showsDate { Text(dateString(date)).bold() }
            if configuration.showsCaption && !configuration.caption.isEmpty { Text(configuration.caption).lineLimit(2) }
        }
        .font(isPreview ? .caption : .headline)
        .frame(maxWidth: homeDate != nil ? 310 : (isPreview ? 130 : 250), alignment: homeDate != nil ? .center : (portrait ? .trailing : .leading))

        let layout = portrait || homeDate != nil ? AnyLayout(VStackLayout(spacing: 6))
                              : AnyLayout(HStackLayout(spacing: isPreview ? 14 : 30))
        return layout {
            clock
            details
        }
    }

    private func flipClock(at date: Date) -> some View {
        VStack(spacing: isPreview ? 10 : 20) {
            HStack(spacing: isPreview ? 8 : 14) {
                flipGroup(twoDigit(component: .hour, from: date))
                flipSeparator
                flipGroup(twoDigit(component: .minute, from: date))
                if configuration.showsSeconds {
                    flipSeparator
                    flipGroup(twoDigit(component: .second, from: date))
                }

                if let dayPeriod = dayPeriodString(date) {
                    Text(dayPeriod)
                        .font(isPreview ? .subheadline.bold() : .headline.bold())
                        .foregroundStyle(.white)
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .padding(.vertical, 6)
                        .background(.black, in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeString(date))

            if configuration.showsDate {
                Text(dateString(date))
                    .font(isPreview ? .subheadline.weight(.medium) : .title3)
                    .lineLimit(isPreview ? nil : 1)
                    .minimumScaleFactor(0.55)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if configuration.showsCaption && !configuration.caption.isEmpty {
                Text(configuration.caption)
                    .font(isPreview ? .subheadline.weight(.medium) : .headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(isPreview ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func flipGroup(_ value: String, stacked: Bool = false) -> some View {
        HStack(spacing: isPreview ? 4 : 8) {
            ForEach(Array(value.enumerated()), id: \.offset) { _, digit in
                SplitFlapDigit(
                    value: String(digit),
                    fontSize: stacked ? (configuration.showsSeconds ? 112 : 148) : configuration.showsSeconds ? (isPreview ? 43 : 98) : (isPreview ? 68 : 154),
                    cardHeight: stacked && configuration.showsSeconds ? 145 : isPreview ? 92 : 202,
                    cornerRadius: isPreview ? 12 : 24,
                    foregroundColor: configuration.theme.foregroundColor,
                    panelColor: configuration.theme.panelColor,
                    reduceMotion: reduceMotion || sampleDate != nil
                )
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var flipSeparator: some View {
        VStack(spacing: isPreview ? 14 : 28) {
            Circle()
            Circle()
        }
        .frame(width: isPreview ? 5 : 9)
        .foregroundStyle(configuration.theme.secondaryColor)
        .accessibilityHidden(true)
    }

    @ScaledMetric(relativeTo: .largeTitle) private var minimalSize: CGFloat = 132

    private func minimalClock(at date: Date) -> some View {
        VStack(spacing: isPreview ? 8 : 18) {
            Text(timeString(date))
                .font(.system(size: isPreview ? 54 : minimalSize, weight: .medium, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.2)
                .lineLimit(1)
                .contentTransition(.numericText())

            if configuration.showsDate {
                Text(dateString(date))
                    .font(isPreview ? .caption : .title2)
            }

            if configuration.showsCaption && !configuration.caption.isEmpty {
                Text(configuration.caption)
                    .font(isPreview ? .caption2 : .headline)
                    .foregroundStyle(configuration.theme.secondaryColor)
            }
        }
    }

    private func focusScreen(at date: Date, portrait: Bool) -> some View {
        var state = pomodoroState ?? PomodoroWidgetStateStore().load(at: date)
        state.reconcile(at: date)
        let seconds = state.resolvedRemainingSeconds(at: date)
        let size: CGFloat = isPreview ? 86 : (portrait ? 105 : 146)
        let round = state.phase == .work ? state.focusRoundInCycle + 1
            : max(1, (state.completedFocusSessions - 1) % state.focusSessionsBeforeLongBreak + 1)
        return VStack(spacing: isPreview ? 7 : 14) {
            Text("\(state.phase.title) · \(round) of \(state.focusSessionsBeforeLongBreak)")
                .font(isPreview ? .headline : .title2.bold())
            Text(durationString(seconds))
                .font(.system(size: size, weight: .semibold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                .accessibilityLabel("\(seconds / 60) minutes \(seconds % 60) seconds remaining")
            Group {
                if state.status == .paused {
                    Text("Paused")
                } else if let end = state.endDate, state.status == .running {
                    Text("Ends \(timeString(end))")
                }
            }.font(isPreview ? .body : .title3)
        }
        .padding(.bottom, isPreview ? 0 : 38)
    }

    private func twoDigit(component: Calendar.Component, from date: Date) -> String {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = configuration.resolvedTimeZone
        var value = calendar.component(component, from: date)
        if component == .hour, usesTwelveHourClock {
            value %= 12
            if value == 0 { value = 12 }
        }
        return String(format: "%02d", value)
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate(timeTemplate)
        return formatter.string(from: date)
    }

    private var timeTemplate: String {
        switch configuration.timeFormat {
        case .system:
            configuration.showsSeconds ? "jmmss" : "jmm"
        case .twelveHour:
            configuration.showsSeconds ? "hmmssa" : "hmma"
        case .twentyFourHour:
            configuration.showsSeconds ? "HHmmss" : "HHmm"
        }
    }

    private var usesTwelveHourClock: Bool {
        switch configuration.timeFormat {
        case .twelveHour:
            true
        case .twentyFourHour:
            false
        case .system:
            DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent)?
                .contains("a") == true
        }
    }

    private func dayPeriodString(_ date: Date) -> String? {
        guard usesTwelveHourClock else { return nil }
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate("a")
        return formatter.string(from: date)
    }

    private func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return formatter.string(from: date)
    }

    private func durationString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", max(seconds, 0) / 60, max(seconds, 0) % 60)
    }

    private func pomodoroPhaseSymbol(_ phase: PomodoroPhase) -> String {
        switch phase {
        case .work: "brain.head.profile"
        case .breakTime: "cup.and.saucer.fill"
        case .longBreak: "bed.double.fill"
        }
    }
}

enum DeskScreenBurnInProtection {
    private static let offsets: [CGSize] = [
        CGSize(width: -6, height: -4),
        CGSize(width: 0, height: -4),
        CGSize(width: 6, height: -4),
        CGSize(width: 6, height: 0),
        CGSize(width: 6, height: 4),
        CGSize(width: 0, height: 4),
        CGSize(width: -6, height: 4),
        CGSize(width: -6, height: 0)
    ]

    static func offset(at date: Date, enabled: Bool, isPreview: Bool) -> CGSize {
        guard enabled, !isPreview else { return .zero }
        let minute = Int(floor(date.timeIntervalSinceReferenceDate / 60))
        let index = ((minute % offsets.count) + offsets.count) % offsets.count
        return offsets[index]
    }
}

private struct SplitFlapDigit: View {
    let value: String
    let fontSize: CGFloat
    let cardHeight: CGFloat
    let cornerRadius: CGFloat
    let foregroundColor: Color
    let panelColor: Color
    let reduceMotion: Bool

    @State private var displayedValue: String
    @State private var previousValue: String
    @State private var topRotation = 0.0
    @State private var bottomRotation = 0.0

    init(
        value: String,
        fontSize: CGFloat,
        cardHeight: CGFloat,
        cornerRadius: CGFloat,
        foregroundColor: Color,
        panelColor: Color,
        reduceMotion: Bool
    ) {
        self.value = value
        self.fontSize = fontSize
        self.cardHeight = cardHeight
        self.cornerRadius = cornerRadius
        self.foregroundColor = foregroundColor
        self.panelColor = panelColor
        self.reduceMotion = reduceMotion
        _displayedValue = State(initialValue: value)
        _previousValue = State(initialValue: value)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                cardHalf(value: displayedValue, isTop: true)
                cardHalf(value: previousValue, isTop: false)
            }

            VStack(spacing: 0) {
                cardHalf(value: previousValue, isTop: true)
                    .rotation3DEffect(
                        .degrees(topRotation),
                        axis: (x: 1, y: 0, z: 0),
                        anchor: .bottom,
                        perspective: 0.68
                    )
                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                cardHalf(value: displayedValue, isTop: false)
                    .rotation3DEffect(
                        .degrees(bottomRotation),
                        axis: (x: 1, y: 0, z: 0),
                        anchor: .top,
                        perspective: 0.68
                    )
            }

            Rectangle()
                .fill(.black.opacity(0.42))
                .frame(height: 1)

            HStack {
                hinge
                Spacer(minLength: 0)
                hinge
            }
            .padding(.horizontal, 4)
        }
        .frame(height: cardHeight)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(.white.opacity(0.09), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.32), radius: 8, y: 5)
        .onChange(of: value) { _, newValue in
            animate(to: newValue)
        }
    }

    private func cardHalf(value: String, isTop: Bool) -> some View {
        ZStack {
            panelColor

            // Each flap draws half of the same glyph at the hinge.
            Canvas { context, size in
                let digit = Text(value)
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(foregroundColor)
                context.draw(digit, at: CGPoint(x: size.width / 2, y: isTop ? size.height : 0))
            }

            LinearGradient(
                colors: isTop
                    ? [.white.opacity(0.055), .clear, .black.opacity(0.12)]
                    : [.black.opacity(0.20), .clear, .white.opacity(0.025)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: cardHeight / 2)
        .clipped()
    }

    private var hinge: some View {
        Capsule()
            .fill(.black.opacity(0.72))
            .frame(width: 4, height: 12)
            .overlay {
                Capsule()
                    .stroke(.white.opacity(0.12), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }

    private func animate(to newValue: String) {
        guard newValue != displayedValue else { return }
        previousValue = displayedValue
        displayedValue = newValue

        guard !reduceMotion else {
            topRotation = -90
            bottomRotation = 0
            return
        }

        topRotation = 0
        bottomRotation = 90
        withAnimation(.easeIn(duration: 0.18)) {
            topRotation = -90
        }
        withAnimation(.easeOut(duration: 0.24).delay(0.18)) {
            bottomRotation = 0
        }
    }
}

struct DeskBrightnessDrag {
    let startDim: Double
    let height: CGFloat
    private(set) var vertical: Bool?

    static func percent(_ dim: Double) -> Int {
        Int((100 * (1 - min(0.75, max(0, dim)) / 0.75)).rounded())
    }

    mutating func update(dx: CGFloat, dy: CGFloat) -> Double? {
        if vertical == nil {
            guard hypot(dx, dy) >= 12 else { return nil }
            vertical = abs(dy) >= 1.35 * abs(dx)
        }
        guard vertical == true else { return nil }
        return min(0.75, max(0, startDim + 0.75 * dy / max(height, 1)))
    }
}

// The surface sits behind the controls. UIKit reports cancellation and extra fingers
// explicitly, so only a completed one-finger drag can commit a temporary level.
struct DeskTouchSurface: UIViewRepresentable {
    let dim: Double
    let tap: () -> Void
    let preview: (Double?) -> Void
    let commit: (Double) -> Void
    var interaction: () -> Void = {}
    private static let edgeInset: CGFloat = 32

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.isMultipleTouchEnabled = true
        return view
    }

    func updateUIView(_ view: Surface, context: Context) { view.input = self }

    final class Surface: UIView {
        var input: DeskTouchSurface?
        private var origin = CGPoint.zero
        private var awaitingActiveOrigin = false
        private var beganDuringActivation = false
        private var drag: DeskBrightnessDrag?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard event?.allTouches?.count == 1, let touch = touches.first, let input else {
                cancelDrag()
                return
            }
            input.interaction()
            origin = touch.location(in: self)
            beganDuringActivation = window?.windowScene?.activationState != .foregroundActive
            awaitingActiveOrigin = beganDuringActivation
            guard bounds.insetBy(dx: DeskTouchSurface.edgeInset, dy: DeskTouchSurface.edgeInset).contains(origin) else { return }
            drag = DeskBrightnessDrag(startDim: input.dim, height: bounds.height)
        }

        private func value(_ touches: Set<UITouch>) -> Double? {
            guard let point = touches.first?.location(in: self) else { return nil }
            // During the Home transition UIKit reports a moving coordinate space.
            // Don't let that apparent diagonal motion lock a vertical drag out.
            if awaitingActiveOrigin {
                guard window?.windowScene?.activationState == .foregroundActive else { return nil }
                origin = point
                awaitingActiveOrigin = false
                return nil
            }
            return drag?.update(dx: point.x - origin.x, dy: point.y - origin.y)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard event?.allTouches?.count == 1 else { cancelDrag(); return }
            if let level = value(touches) { input?.preview(level) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard event?.allTouches?.count == 1 else { cancelDrag(); return }
            guard drag != nil else { return }
            if let level = value(touches) {
                input?.commit(level)
            } else if drag?.vertical == nil && !beganDuringActivation {
                input?.tap()
            }
            drag = nil
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            cancelDrag()
        }

        private func cancelDrag() {
            drag = nil
            input?.preview(nil)
        }
    }
}

struct ForegroundDeskScreenView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sessionDim: Double?
    @State private var pendingDim: Double?
    @State private var showingLevel = false
    @State private var adjustingSlider = false
    @State private var feedbackGeneration = 0
    private var effectiveDim: Double { pendingDim ?? sessionDim ?? configuration.dimLevel }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityVoiceOverEnabled) private var accessibilityVoiceOverEnabled
    @Environment(\.scenePhase) private var scenePhase
    @State private var focusStorageError: String?
    @State private var timerReadError: PomodoroWidgetStateStoreError?
    @State private var isConfirmingTimerRecovery = false
    @State private var showingTimerActions = false
    @State private var pomodoroState = PomodoroWidgetStateStore().load()
    @State private var chromeVisible = true
    @State private var chromeRevealGeneration = 0
    @AppStorage("desk.brightnessHintShown") private var brightnessHintShown = false

    let configuration: DeskScreenConfiguration

    init(configuration: DeskScreenConfiguration) {
        self.configuration = configuration
    }

    init(dashboard: Dashboard) {
        configuration = DeskScreenConfiguration(dashboard: dashboard)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                DeskScreenCanvas(
                    configuration: configuration,
                    isPreview: false,
                    sessionDim: effectiveDim,
                    pomodoroState: pomodoroState
                )
                    .ignoresSafeArea(.container, edges: configuration.look == nil ? [] : .all)
                    .opacity(timerReadError == nil ? 1 : 0)
                    .accessibilityIdentifier("foreground-desk-screen")
                    .contentShape(Rectangle())

                if !accessibilityVoiceOverEnabled && scenePhase == .active {
                    DeskTouchSurface(dim: sessionDim ?? configuration.dimLevel, tap: revealChrome) { dim in
                        pendingDim = dim
                        showingLevel = false
                    } commit: { dim in
                        sessionDim = dim
                        pendingDim = nil
                        if chromeVisible { chromeRevealGeneration &+= 1 }
                        showingLevel = true
                        feedbackGeneration += 1
                    }
                    .id([geometry.size.width, geometry.size.height])
                    .accessibilityHidden(true)
                }


                if let timerReadError {
                    VStack(spacing: 16) {
                        Label("Focus timer unavailable", systemImage: "exclamationmark.triangle")
                            .font(.title2.bold())
                        Text(timerReadError.localizedDescription)
                            .multilineTextAlignment(.center)
                        Button("Try Again", action: loadFocusTimer)
                            .buttonStyle(.borderedProminent)
                        if timerReadError == .corruptData {
                            Button("Reset Saved Timer", role: .destructive) {
                                isConfirmingTimerRecovery = true
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black)
                    .accessibilityIdentifier("focus-storage-error")
                }

                if configuration.style == .focus, timerReadError == nil {
                    VStack {
                        Spacer()
                        focusControls.padding(.bottom, 12)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if crossingFocus {
                    HStack {
                        Button { dismiss() } label: {
                            Label("Clock", systemImage: "chevron.left").frame(minHeight: 48).contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("exit-desk-screen")
                        Spacer()
                        Button { showingTimerActions = true } label: {
                            Label("Options", systemImage: "ellipsis").frame(minHeight: 48).contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("focus-options")
                        .confirmationDialog("Focus options", isPresented: $showingTimerActions) {
                            Button("Skip Interval", action: skipFocusTimer)
                            Button("Reset Focus", role: .destructive, action: resetFocusTimer)
                            Button("Cancel", role: .cancel) {}
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.large)
                    .font(.subheadline.bold())
                    .foregroundStyle(configuration.artwork?.controlInk ?? .white)
                    .padding(.horizontal, 16)
                    .overlay {
                        if pendingDim != nil || showingLevel {
                            Text("\(DeskBrightnessDrag.percent(effectiveDim))%")
                                .foregroundStyle(.white).padding(8).background(.black, in: Capsule())
                        }
                    }
                } else if showsChrome || pendingDim != nil || showingLevel {
                    VStack(spacing: 4) {
                        brightnessBar
                        if !brightnessHintShown && pendingDim == nil && !showingLevel && timerReadError == nil && geometry.size.height > geometry.size.width {
                            Text("Swipe down to dim. Up to brighten.")
                                .font(.footnote)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .background(.black.opacity(0.65), in: Capsule())
                                .allowsHitTesting(false)
                                .onDisappear { brightnessHintShown = true }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: showsChrome)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in cancelBrightness() }
        .task(id: feedbackGeneration) {
            guard showingLevel else { return }
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { showingLevel = false }
        }
        .modifier(ClockAwake())
        .onAppear {
            if configuration.style == .focus { loadFocusTimer() }
            revealChrome()
        }
        .onReceive(Timer.publish(every: configuration.style == .focus ? 1 : 60, on: .main, in: .common).autoconnect()) { date in
            reconcileFocusTimer(at: date)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { cancelBrightness() }
            if phase == .active, configuration.style == .focus {
                loadFocusTimer()
            }
        }
        .confirmationDialog("Reset saved timer data?", isPresented: $isConfirmingTimerRecovery) {
            Button("Reset Saved Timer", role: .destructive) {
                recoverFocusTimer()
                loadFocusTimer()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This replaces unreadable timer data with a new 25-minute Focus session.")
        }
        .alert("Focus Timer Couldn’t Be Saved", isPresented: Binding(
            get: { focusStorageError != nil },
            set: { if !$0 { focusStorageError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(focusStorageError ?? "Try again.")
        }
        .onChange(of: accessibilityVoiceOverEnabled) { _, isEnabled in
            cancelBrightness()
            if isEnabled {
                chromeVisible = true
            } else {
                revealChrome()
            }
        }
        .task(id: chromeRevealGeneration) {
            guard !accessibilityVoiceOverEnabled else { return }
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            chromeVisible = false
        }
    }

    private var brightnessBar: some View {
        HStack(spacing: 8) {
            if pendingDim != nil || showingLevel {
                Label("\(DeskBrightnessDrag.percent(effectiveDim))%", systemImage: "sun.max.fill")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("brightness-feedback")
            } else if timerReadError == nil {
                Image(systemName: "sun.max.fill").accessibilityHidden(true)
                Slider(value: Binding<Double>(
                    get: { 0.75 - effectiveDim },
                    set: { sessionDim = 0.75 - $0 }
                ), in: 0...0.75, step: 0.05, onEditingChanged: { editing in
                    adjustingSlider = editing
                    revealChrome()
                })
                .tint(.white)
                .accessibilityIdentifier("desk-brightness")
                .accessibilityLabel("In-app brightness")
                .accessibilityValue("\(DeskBrightnessDrag.percent(effectiveDim))%")
                Text("\(DeskBrightnessDrag.percent(effectiveDim))%")
                    .font(.subheadline.monospacedDigit())
                    .accessibilityHidden(true)
                Button {
                    sessionDim = nil
                    revealChrome()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Reset in-app brightness")
                .accessibilityIdentifier("desk-brightness-reset")
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark").frame(width: 48, height: 48)
            }
            .accessibilityLabel("Exit desk screen")
            .accessibilityIdentifier("exit-desk-screen")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.leading, 14)
        .frame(maxWidth: pendingDim != nil || showingLevel ? nil : 420)
        .background(.black.opacity(0.9), in: Capsule())
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .transition(.opacity)
    }

    private var crossingFocus: Bool { configuration.style == .focus && configuration.look?.face == 0 }

    private var showsChrome: Bool {
        chromeVisible || adjustingSlider || showingTimerActions || accessibilityVoiceOverEnabled || timerReadError != nil
    }

    private func cancelBrightness() {
        pendingDim = nil
        showingLevel = false
        adjustingSlider = false
    }

    private var focusControls: some View {
        ZStack {
            Button(action: toggleFocusTimer) {
                Label(focusToggleTitle, systemImage: pomodoroState.status == .running ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .frame(minWidth: 148, minHeight: 52)
                    .padding(.horizontal, 12)
                    .background(HorizonPalette.amber, in: Capsule())
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("foreground-focus-toggle")
            .accessibilityValue(pomodoroState.status.rawValue)

            if showsChrome && !crossingFocus {
                HStack {
                    Spacer()
                    Button {
                        revealChrome()
                        showingTimerActions = true
                    } label: {
                        Image(systemName: "ellipsis").font(.title2)
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Focus options")
                    .accessibilityIdentifier("focus-options")
                    .confirmationDialog("Focus options", isPresented: $showingTimerActions) {
                        Button("Skip Interval", action: skipFocusTimer)
                        Button("Reset Focus", role: .destructive, action: resetFocusTimer)
                        Button("Cancel", role: .cancel) {}
                    }
                }
            }
        }
        .frame(maxWidth: 340)
        .padding(.horizontal, 12)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .foregroundStyle(.white)
    }

    private var focusToggleTitle: String {
        switch pomodoroState.status {
        case .idle: "Start \(pomodoroState.phase.title)"
        case .running: "Pause \(pomodoroState.phase.title)"
        case .paused: "Resume \(pomodoroState.phase.title)"
        }
    }

    private func toggleFocusTimer() {
        updateFocusTimer { $0.toggle(at: .now) }
    }

    private func resetFocusTimer() {
        updateFocusTimer { $0.reset() }
    }

    private func skipFocusTimer() {
        updateFocusTimer { $0.skip(at: .now) }
    }

    private func updateFocusTimer(_ change: (inout PomodoroWidgetState) -> Void) {
        revealChrome()
        // Widget actions may have changed canonical state while this screen was open.
        do {
            pomodoroState = try PomodoroWidgetStateStore().update(change)
            timerReadError = nil
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        } catch {
            handleFocusStorageFailure(error)
        }
    }

    private func recoverFocusTimer() {
        do {
            try PomodoroWidgetStateStore().recoverCorruptTimer()
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        } catch {
            handleFocusStorageFailure(error)
        }
    }

    private func handleFocusStorageFailure(_ error: Error) {
        timerReadError = error as? PomodoroWidgetStateStoreError ?? .appGroupUnavailable
        focusStorageError = "The timer change wasn’t saved. Your previous session is unchanged. Try again, or reopen the app."
    }

    private func loadFocusTimer() {
        switch PomodoroWidgetStateStore().diagnosticLoad() {
        case .success(let state):
            pomodoroState = state
            timerReadError = nil
        case .failure(let error):
            timerReadError = error
        }
    }

    private func revealChrome() {
        showingLevel = false
        chromeVisible = true
        chromeRevealGeneration &+= 1
    }

    private func reconcileFocusTimer(at date: Date) {
        guard configuration.style == .focus, timerReadError == nil else { return }
        do {
            let updated = try PomodoroWidgetStateStore().update { $0.reconcile(at: date) }
            guard updated != pomodoroState else { return }
            pomodoroState = updated
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        } catch {
            handleFocusStorageFailure(error)
        }
    }
}

extension DeskScreenTheme {
    var backgroundColors: [Color] {
        switch self {
        case .midnight: [Color(red: 0.05, green: 0.16, blue: 0.34), .black]
        case .sunset: [Color(red: 0.21, green: 0.055, blue: 0.20), Color(red: 0.72, green: 0.22, blue: 0.08)]
        case .monochrome: [Color(white: 0.12), .black]
        case .aurora: [Color(red: 0.05, green: 0.22, blue: 0.26), Color(red: 0.14, green: 0.08, blue: 0.30), .black]
        case .graphite: [Color(white: 0.14), Color(white: 0.045)]
        }
    }
}

private extension DeskScreenTheme {
    var foregroundColor: Color {
        switch self {
        case .midnight: .cyan
        case .sunset: .white
        case .monochrome, .aurora, .graphite: .white
        }
    }

    var secondaryColor: Color {
        switch self {
        case .midnight: .cyan.opacity(0.9)
        case .sunset: .white.opacity(0.9)
        case .monochrome, .aurora, .graphite: .white.opacity(0.65)
        }
    }

    var panelColor: Color {
        switch self {
        case .midnight: Color(red: 0.03, green: 0.09, blue: 0.18)
        case .sunset: .black.opacity(0.28)
        case .monochrome, .graphite, .aurora: Color(white: 0.20)
        }
    }
}
