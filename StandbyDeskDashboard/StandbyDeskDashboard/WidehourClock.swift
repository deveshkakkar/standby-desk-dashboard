import SwiftData
import SwiftUI

struct WidehourClock: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Query private var screens: [Dashboard]
    @AppStorage("widehour.visible") private var visible = true
    @State private var savedVisible = true
    @State private var design: DeskScreenConfiguration
    @State private var panel: Panel?
    @State private var dim: Double
    @State private var drag: Double?
    @State private var feedback = QuickSaveFeedback()
    @State private var snapshot: DeskScreenConfiguration
    @State private var saving = false
    @State private var focus = false
    @State private var guideVisible = false
    @State private var clockRevision = 0
    @State private var timer = PomodoroWidgetStateStore().load()
    @State private var hud: UUID?
    private let publisher: any ClockWidgetSnapshotPublishing
    private let navigate: ((RootTab) -> Void)?
    private let update: ((DeskScreenConfiguration) -> Void)?
    private var saved: Bool { navigate == nil }
    private var shown: Bool { saved ? savedVisible : visible }
    private var level: Double { drag ?? dim }
    private var showingHUD: Bool { drag != nil || hud != nil }
    private enum Panel: String { case customize = "Customize", display = "Display" }

    init(initial: DeskScreenConfiguration, publisher: any ClockWidgetSnapshotPublishing,
         navigate: ((RootTab) -> Void)?, update: ((DeskScreenConfiguration) -> Void)?) {
        _design = State(initialValue: initial)
        _snapshot = State(initialValue: initial)
        _dim = State(initialValue: initial.dimLevel)
        self.publisher = publisher
        self.navigate = navigate
        self.update = update
    }

    init(saved: DeskScreenConfiguration, publisher: any ClockWidgetSnapshotPublishing) {
        self.init(initial: saved, publisher: publisher, navigate: nil, update: nil)
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            ZStack {
                if saving && !wide && !type.isAccessibilitySize {
                    VStack(spacing: 0) {
                        scene().ignoresSafeArea(.container, edges: .top)
                        Color.clear.frame(height: min(394, proxy.size.height * 0.68))
                    }
                } else if let panel {
                    let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                    layout {
                        scene()
                            .ignoresSafeArea(.container, edges: wide ? .leading : .top)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .allowsHitTesting(false)
                        settings(panel)
                            .frame(width: wide ? proxy.size.width * 0.45 : nil,
                                   height: wide ? nil : min(proxy.size.height * 0.59, type.isAccessibilitySize ? 510 : (panel == .customize ? 408 : 332)))
                    }
                    .background(HorizonPalette.shell)
                } else {
                    scene(controlHeight: shown && !focus ? proxy.safeAreaInsets.top + 48 : 0).ignoresSafeArea()
                    // Keep the input view mounted through activation. A touch can begin
                    // before SwiftUI delivers the active phase and must retain its origin.
                    if !voiceOver {
                        DeskTouchSurface(dim: dim, tap: toggleControls) { value in
                            drag = value
                            hud = nil
                        } commit: { value in
                            dim = value
                            drag = nil
                            hud = UUID()
                        }
                        .accessibilityHidden(true)
                        .id(wide)
                    }
                    if shown && !focus {
                        controls(wide: wide)
                    }
                    if showingHUD {
                        VStack {
                            Label("\(DeskBrightnessDrag.percent(level))%", systemImage: "sun.max.fill")
                                .font(.system(.headline, design: .monospaced)).monospacedDigit()
                                .padding(10).background(.black.opacity(0.85), in: Capsule())
                                .accessibilityIdentifier("dim-percent")
                            Spacer()
                        }
                        .padding(.top, wide ? 4 : 52)
                        .allowsHitTesting(false)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .onChange(of: proxy.size) { drag = nil }
        }
        .background(HorizonPalette.shell.ignoresSafeArea())
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .tint(HorizonPalette.amber)
        .modifier(ClockAwake())
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityAction(.escape) { if panel != nil { panel = nil } else if saved { dismiss() } }
        .onChange(of: design) {
            feedback.clear()
            if !saved { design.remember(); update?(design) }
        }
        .onAppear {
            timer = PomodoroWidgetStateStore().load()
        }
        .onDisappear {
            if !saving { feedback.clear() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            clockRevision += 1
        }
        .onChange(of: phase) {
            drag = nil
            if phase == .active {
                clockRevision += 1
                timer = PomodoroWidgetStateStore().load()
            }
        }
        .task(id: hud) {
            guard hud != nil else { return }
            do { try await Task.sleep(for: .milliseconds(750)) } catch { return }
            hud = nil
        }
        .accessibilityHidden(focus || saving)
        .fullScreenCover(isPresented: $focus, onDismiss: { timer = PomodoroWidgetStateStore().load() }) {
            ForegroundDeskScreenView(configuration: focusDesign)
        }
        .sheet(isPresented: $saving) {
            if let token = feedback.operation {
                DashboardDetailView(initial: snapshot, widgetSnapshotPublisher: publisher, mode: .quickSave) { result in
                    feedback.finish(result, operation: token, current: design)
                }
            }
        }
        .overlay(alignment: .top) {
            if let token = feedback.operation, let message = feedback.message, !saving {
                Text(message).font(.subheadline.bold()).padding(12)
                    .background(.regularMaterial, in: Capsule()).padding(.top, 48)
                    .accessibilityIdentifier("clock-receipt").allowsHitTesting(false)
                    .task(id: token) {
                        UIAccessibility.post(notification: .announcement, argument: message)
                        do { try await Task.sleep(for: .seconds(3)) } catch { return }
                        feedback.clear(token)
                    }
            }
        }
    }

    private func scene(controlHeight: CGFloat = 0) -> some View {
        WidehourDetailReader(selection: design.look?.face == 0 && phase == .active ? design.detail : .date) { detail in
            TimelineView(.periodic(from: Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now,
                                   by: design.showsSeconds || design.style == .focus ? 1 : 60)) { time in
                if design.look != nil {
                    WidehourScene(configuration: design, date: time.date, detail: detail,
                                  hideHeader: showingHUD, controlHeight: controlHeight)
                        .modifier(AmbientHost(visible: design.supportsAmbientMotion && !focus && !saving && !guideVisible && panel != .customize))
                } else {
                    DeskScreenCanvas(configuration: design, isPreview: false, sessionDim: 0)
                }
            }
        }
        .id(clockRevision)
        .overlay(Color.black.opacity(level).allowsHitTesting(false))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("clock-preview")
        .accessibilityAction(named: shown ? "Hide controls" : "Show controls", toggleControls)
        .accessibilityAction { toggleControls() }
        .clipped()
    }

    private func toggleControls() {
        feedback.clear()
        if saved { savedVisible.toggle() } else { visible.toggle() }
    }

    private var focusDesign: DeskScreenConfiguration {
        var value = design
        value.style = .focus
        if value.look?.face != 0 { value.look = nil }
        value.dimLevel = dim
        return value
    }

    private func save() {
        guard !saving else { return }
        snapshot = design
        let base = design.suggestedName
        let names = Set(screens.map { $0.name.lowercased() })
        var suggestion = base
        var index = 2
        while names.contains(suggestion.lowercased()) {
            suggestion = "\(base) \(index)"
            index += 1
        }
        snapshot.name = suggestion
        feedback.begin()
        saving = true
    }

    private func controls(wide: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                Button { toggleControls() } label: {
                    Group {
                        if type > .xLarge { Text("Hide") }
                        else { Label("Hide controls", systemImage: "arrow.down.right.and.arrow.up.left") }
                    }
                        .frame(minHeight: 48).contentShape(Rectangle())
                }.accessibilityIdentifier("open-clock")
                Spacer()
                if saved {
                    Button { dismiss() } label: { Text("Exit").frame(minWidth: 52, minHeight: 48).contentShape(Rectangle()) }
                        .accessibilityIdentifier("exit-saved-screen")
                } else {
                    Button(action: save) {
                        Group {
                            if type > .xLarge { Text("Save") }
                            else { Label("Save", systemImage: "bookmark") }
                        }.frame(minHeight: 48).contentShape(Rectangle())
                    }
                        .accessibilityIdentifier("save-as-screen")
                }
            }
            .padding(.horizontal, 16)
            .overlay {
                if !wide && !type.isAccessibilitySize {
                    Image("WidehourMark").renderingMode(.original).resizable().scaledToFit()
                        .frame(width: 30, height: 30)
                        .background {
                            if design.artwork == .alpine {
                                RoundedRectangle(cornerRadius: 9).fill(HorizonPalette.shell).padding(-3)
                            }
                        }
                        .accessibilityHidden(true)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(design.artwork?.controlInk ?? .white)
            .background {
                if design.artwork == nil && (design.look == .fog || design.look == nil) {
                    HorizonPalette.shell.ignoresSafeArea(edges: .top)
                }
            }
            Spacer(minLength: 0)
            VStack(spacing: 1) {
                if type > .xLarge {
                    HStack(spacing: 8) {
                        focusShortcut
                        Menu {
                            if !saved { Button("Customize") { open(.customize) } }
                            Button("Display") { open(.display) }
                            if !saved {
                                Divider()
                                Button("Screens") { navigate?(.screens) }
                                Button("Widgets") { navigate?(.widgets) }
                                Button("Integrations") { navigate?(.integrations) }
                            }
                        } label: {
                            Text("More").font(.caption.bold()).frame(minWidth: 56, minHeight: 48)
                        }
                    }
                    .padding(.horizontal, 8)
                } else {
                    HStack(spacing: 0) {
                        if !saved { action("Customize", "slider.horizontal.3") { open(.customize) } }
                        focusShortcut
                        action("Display", "sun.max") { open(.display) }
                        if wide && !saved {
                            Divider().frame(height: 24)
                            destinations(wide: true)
                        }
                    }
                    if !wide && !saved {
                        HStack(spacing: 0) {
                            destination(.clock, "Clock", "clock", wide: false)
                            destinations(wide: false)
                        }
                    }
                }
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 6)
            .background(HorizonPalette.shell.ignoresSafeArea(edges: [.horizontal, .bottom]))
        }
        .foregroundStyle(HorizonPalette.text)
        .buttonStyle(.plain)
    }

    private func open(_ value: Panel) {
        feedback.clear()
        panel = value
    }

    private var focusShortcut: some View {
        Button { feedback.clear(); focus = true } label: {
            TimelineView(.periodic(from: .now, by: timer.status == .running ? 1 : 60)) { time in
                let seconds = timer.resolvedRemainingSeconds(at: time.date)
                VStack(spacing: 2) {
                    if type > .xLarge { Text("Focus").font(.caption.bold()) }
                    else { Label("Focus", systemImage: "timer").font(.subheadline.bold()) }
                    if timer.status != .idle {
                        Text((timer.status == .paused ? "Paused · " : "") + String(format: "%02d:%02d", seconds / 60, seconds % 60))
                            .font(.system(.caption2, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.48)
                    }
                }.frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
            }
        }
        .foregroundStyle(HorizonPalette.amber)
        .accessibilityIdentifier("Focus")
    }

    private func action(_ title: String, _ icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: icon).font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.78).lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
        }
    }

    @ViewBuilder private func destinations(wide: Bool) -> some View {
        destination(.screens, "Screens", "display", wide: wide)
        destination(.widgets, "Widgets", "square.grid.2x2", wide: wide)
        destination(.integrations, "Integrations", "link", wide: wide)
    }

    private func destination(_ tab: RootTab, _ name: String, _ icon: String, wide: Bool) -> some View {
        Button {
            feedback.clear()
            navigate?(tab)
        } label: {
            let row = wide ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 3))
            row {
                Image(systemName: icon).font(.subheadline)
                Text(name).font(wide ? .subheadline : .caption).lineLimit(1).minimumScaleFactor(0.72)
            }
            .foregroundStyle(tab == .clock ? HorizonPalette.text : HorizonPalette.secondary)
            .frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
        }
        .accessibilityAddTraits(tab == .clock ? .isSelected : [])
    }

    private func settings(_ value: Panel) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if value == .customize {
                        WidehourPicker(configuration: $design)
                        if design.look == nil {
                            FaceChoices(face: Binding(get: { ClockFace(design.style, rolling: design.adjacentMinutes) }, set: {
                                design.style = $0.style
                                design.adjacentMinutes = $0 == .rolling
                            }))
                            BackgroundChoices(theme: $design.theme)
                        }
                    } else {
                        displaySettings
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .background(HorizonPalette.shell)
            .navigationTitle(value.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(HorizonPalette.shell, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { panel = nil }.accessibilityIdentifier("collapse-customize")
                }
                if value == .display {
                    ToolbarItem(placement: .topBarLeading) {
                        ReleaseGuideButton(onOpen: { guideVisible = true }, onClose: { guideVisible = false })
                    }
                }
            }
        }
    }

    @ViewBuilder private var displaySettings: some View {
        HStack {
            Image(systemName: "sun.max")
            Slider(value: Binding(get: { 1 - dim / 0.75 }, set: { dim = 0.75 * (1 - $0) }))
                .accessibilityLabel("In-app brightness").accessibilityIdentifier("desk-brightness")
                .accessibilityValue("\(DeskBrightnessDrag.percent(dim))%")
            Text("\(DeskBrightnessDrag.percent(dim))%").monospacedDigit().lineLimit(1).fixedSize()
            Button("Reset") { dim = design.dimLevel }.frame(minHeight: 44)
                .accessibilityIdentifier("desk-brightness-reset")
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        if design.supportsAmbientMotion { AmbientSwitch() }
        Toggle("24-hour time", isOn: Binding(get: { design.uses24Hours }, set: {
            design.timeFormat = $0 ? .twentyFourHour : .twelveHour
        }))
        Toggle("Show date", isOn: $design.showsDate)
        if design.style != .focus { Toggle("Show seconds", isOn: $design.showsSeconds) }
        Text("Swipe down to dim, up to brighten. Reset restores this screen’s brightness.")
            .font(.footnote).foregroundStyle(HorizonPalette.secondary)
    }
}

// SwiftUI can present the next clock before the outgoing clock disappears.
// Restore the original app setting only after the last visible clock leaves.
@MainActor
struct ClockAwake: ViewModifier {
    private static var owners: Set<UUID> = []
    private static var original = false
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        content.onAppear {
            if Self.owners.isEmpty { Self.original = UIApplication.shared.isIdleTimerDisabled }
            Self.owners.insert(owner)
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            if Self.owners.remove(owner) != nil && Self.owners.isEmpty {
                UIApplication.shared.isIdleTimerDisabled = Self.original
            }
        }
    }
}
