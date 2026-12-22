#if DEBUG
import SwiftUI
import SwiftData
import OSLog

/// Opt in with -WidehourTrial in a Debug launch. No shipping preference is changed.
struct TrialClock: View {
    let current: DeskScreenConfiguration
    let publisher: any ClockWidgetSnapshotPublishing
    let applied: (DeskScreenConfiguration) -> Void
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var scale
    @Environment(\.layoutDirection) private var direction
    @Environment(\.locale) private var locale
    private var expandedLanguage: Bool {
        direction == .rightToLeft || locale.language.languageCode?.identifier == "de" || locale.language.languageCode?.identifier == "fr"
    }
    @AppStorage("widehour.trial.introduced") private var introduced = false
    @State private var shown = false
    @State private var idle = false
    @State private var offeredFallback = false
    @State private var draft: DeskScreenConfiguration?
    @State private var palette = WidehourLook.cobalt
    @State private var sheet: Sheet?
    @State private var pending: DeskScreenConfiguration?
    @State private var focus = false
    @State private var openFocusOnDismiss = false
    @State private var timer = PomodoroWidgetStateStore().load()
    @State private var dim = 0.0
    @State private var drag: Double?
    @State private var hud: UUID?
    @State private var revision = 0
    @State private var active = false

    private enum Sheet: String, Identifiable {
        case saved, display, more, colors, faces, scenes, commands, widgets, integrations, help
        var id: String { rawValue }
    }

    private var design: DeskScreenConfiguration { draft ?? current }
    private var level: Double { drag ?? dim }
    private var controls: Bool { shown || draft != nil }
    private var fallbackLanguage: Bool { expandedLanguage || type > .large }
    private var ink: Color {
        if level > 0.4 { return .white }
        if let scene = design.artwork { return scene.controlInk }
        return design.look == .fog ? Color(uiColor: .init(red: 0.04, green: 0.12, blue: 0.17, alpha: 1)) : HorizonPalette.text
    }

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let width = proxy.size.width + safe.leading + safe.trailing
            let height = proxy.size.height + safe.top + safe.bottom
            let size = CGSize(width: width, height: height)
            let tall = height > width * 1.18
            let top = ClockSlots(size: size, scale: scale, hourLength: 2).top
            let free = max(0, top - safe.top - 4)
            ZStack(alignment: .top) {
                if active && !focus {
                    liveFace
                        .ignoresSafeArea()
                        .overlay { shade }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("trial-clock")
                        .accessibilityAction(named: controls ? "Hide controls" : "Show controls", toggle)
                        .accessibilityAction { toggle() }
                }
                // A foreground drag can begin before SwiftUI publishes the active phase.
                if !voiceOver && sheet == nil && !focus {
                    DeskTouchSurface(dim: dim, tap: toggle, preview: preview, commit: adjust,
                                     interaction: { idle = false; trace("touchDown", dim) })
                        .accessibilityHidden(true)
                        .id(tall)
                }
                if hud != nil || drag != nil {
                    Label("\(DeskBrightnessDrag.percent(level))%", systemImage: "sun.max.fill")
                        .monospacedDigit().padding(10)
                        .background(.black.opacity(0.85), in: Capsule())
                        .accessibilityIdentifier("trial-hud")
                        .allowsHitTesting(false)
                        .onAppear { trace("HUD", level) }
                        .onChange(of: level) { trace("HUD", level) }
                        .overlay { controlShade }
                } else if controls && sheet == nil && !focus {
                    band(tall: tall, free: free, width: proxy.size.width)
                        .frame(maxWidth: .infinity)
                        .frame(height: max(48, free), alignment: .center)
                        .padding(.horizontal, 8)
                        .foregroundStyle(ink)
                        .buttonStyle(.plain)
                        .background { if level > 0.4 { HorizonPalette.shell.ignoresSafeArea(edges: .top) } }
                        .overlay { controlShade }
                        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in idle = false })
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .onChange(of: proxy.size) { drag = nil }
        }
        .background(HorizonPalette.shell.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .tint(HorizonPalette.amber)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .modifier(ClockAwake())
        .onAppear {
            active = true
            timer = PomodoroWidgetStateStore().load()
            if !introduced {
                introduced = true
                shown = true
                idle = !ProcessInfo.processInfo.arguments.contains("-TrialManualHide")
            }
        }
        .onDisappear { active = false; idle = false }
        .onChange(of: phase) {
            drag = nil
            if phase == .background { idle = false }
            if phase == .active {
                revision += 1
                timer = PomodoroWidgetStateStore().load()
                trace("foreground", dim)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            revision += 1
        }
        .task(id: timer.endDate) {
            guard timer.status == .running, let deadline = timer.endDate else { return }
            do { try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow))) } catch { return }
            timer = PomodoroWidgetStateStore().load()
        }
        .task(id: idle && phase == .active) {
            guard idle, phase == .active else { return }
            do { try await Task.sleep(for: .seconds(6)) } catch { return }
            guard idle, !voiceOver, !switchControl, !UIAccessibility.isAssistiveTouchRunning,
                  draft == nil, sheet == nil, !focus, phase == .active else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { shown = false }
            idle = false
        }
        .task(id: hud) {
            guard hud != nil else { return }
            do { try await Task.sleep(for: .milliseconds(750)) } catch { return }
            hud = nil
        }
        .onChange(of: sheet) { idle = false }
        .accessibilityAction(.escape) { cancel() }
        .accessibilityHidden(sheet != nil || focus)
        .sheet(item: $sheet, onDismiss: {
            if openFocusOnDismiss { openFocusOnDismiss = false; focus = true }
        }) { item in
            panel(item)
                .presentationBackground(HorizonPalette.shell)
                .environment(\.layoutDirection, direction)
                .environment(\.locale, locale)
                .environment(\.trialShade, level)
                .overlay { controlShade }
                .alert("Clock couldn’t be saved", isPresented: failure) { retryButtons }
        }
        .fullScreenCover(isPresented: $focus, onDismiss: {
            timer = PomodoroWidgetStateStore().load()
            revision += 1
        }) {
            ForegroundDeskScreenView(configuration: focusDesign)
        }
        .alert("Clock couldn’t be saved", isPresented: sheet == nil ? failure : .constant(false)) { retryButtons }
    }

    private var failure: Binding<Bool> {
        Binding(get: { pending != nil }, set: { _ in })
    }

    @ViewBuilder private var retryButtons: some View {
        Button("Retry") { if let pending { commit(pending) } }
        Button("Keep editing", role: .cancel) { pending = nil }
    }

    private var controlShade: some View {
        Color.black.opacity(min(0.43, level)).ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }

    private var shade: some View {
        Color.black.opacity(level).ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }

    private var liveFace: some View {
        WidehourDetailReader(selection: phase == .active && !controls && design.look?.face == 0 ? design.detail : .date) { detail in
            if design.look != nil {
                TimelineView(.periodic(from: Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now,
                                       by: design.showsSeconds ? 1 : 60)) { tick in
                    WidehourScene(configuration: design, date: tick.date, detail: detail,
                                  hideHeader: controls || hud != nil || drag != nil)
                        .modifier(AmbientHost(visible: design.supportsAmbientMotion && draft == nil &&
                                              sheet == nil && !focus))
                }
            } else {
                DeskScreenCanvas(configuration: design, isPreview: false, sessionDim: 0)
            }
        }
        .id(revision)
    }

    private var focusDesign: DeskScreenConfiguration {
        var result = current
        result.style = .focus
        if result.look?.face != 0 { result.look = nil }
        result.dimLevel = dim
        return result
    }

    private func toggle() {
        idle = false
        guard draft == nil else { if type.isAccessibilitySize { sheet = .scenes }; return }
        shown.toggle()
    }

    private func preview(_ value: Double?) {
        if value == nil { trace("cancelled", dim) }
        drag = value
        hud = nil
    }

    private func adjust(_ value: Double) {
        trace("gesture", value)
        dim = value
        drag = nil
        hud = UUID()
        trace("committed", dim)
    }

    private func trace(_ event: String, _ value: Double) {
        if ProcessInfo.processInfo.arguments.contains("-UITestSession") {
            let percent = DeskBrightnessDrag.percent(value)
            Logger(subsystem: "Widehour.Trial", category: "Brightness")
                .notice("TRIAL_DIM \(event, privacy: .public) \(value, privacy: .public) \(percent, privacy: .public)")
        }
    }

    private func cancel() {
        draft = nil
        shown = false
        idle = false
        sheet = nil
    }

    private func commit(_ candidate: DeskScreenConfiguration, finish: Bool = true) {
        do {
            let value = try TrialCurrent.save(candidate)
            pending = nil
            applied(value)
            if finish { cancel() }
        } catch {
            pending = candidate
        }
    }

    private func change() {
        idle = false
        palette = current.look.flatMap { $0.face == 0 ? $0 : nil } ?? .cobalt
        offeredFallback = false
        draft = current
    }

    private func select(_ scene: WidehourArtworkScene?) {
        offeredFallback = true
        var value = design
        value.choose(palette)
        if let scene { value.choose(scene) }
        value.name = value.suggestedName
        draft = value
    }

    private var working: Binding<DeskScreenConfiguration> {
        Binding(get: { design }, set: { value in
            if draft != nil {
                var next = value
                next.name = next.suggestedName
                draft = next
            } else {
                commit(value, finish: false)
            }
        })
    }

    private var choices: [WidehourArtworkScene?] { [nil] + WidehourArtworkScene.allCases.map(Optional.some) }

    @ViewBuilder private func band(tall: Bool, free: CGFloat, width: CGFloat) -> some View {
        let fits = type <= .xLarge && free >= (tall ? 96 : 48)
        let labels = choices.reduce(CGFloat.zero) { $0 + choiceWidth($1) }
        let buttons = ["Cancel", "Colors", "All faces", "Use clock"].map {
            max(44, ceil(($0 as NSString).size(withAttributes: [.font:UIFont.preferredFont(forTextStyle: .body)]).width))
        }.reduce(0, +)
        let row = labels + 20
        let needed = tall ? max(row, buttons + 30) : labels + buttons + 40
        let roomy = width - 16 >= needed && type <= .large && !expandedLanguage
        let illustrated = design.look?.face == 0
        if draft == nil {
            if fits && illustrated && !expandedLanguage && type <= .large {
                if tall {
                    VStack(spacing: 0) {
                        HStack(spacing: 6) { changeButton; savedButton }
                        HStack(spacing: 6) { focusButton; displayButton; moreButton }
                    }
                    .font(.subheadline.weight(.medium))
                } else if width > 610 {
                    HStack(spacing: 10) { commands }
                        .font(.subheadline.weight(.medium))
                } else { menuButton }
            } else { menuButton }
        } else if fits && illustrated && roomy {
            if tall {
                VStack(spacing: 2) {
                    HStack(spacing: 4) { samples }
                    HStack(spacing: 10) { cancelButton; colorsButton; facesButton; useButton }
                }
                .font(.subheadline)
            } else {
                HStack(spacing: 4) {
                    cancelButton
                    samples
                    colorsButton
                    facesButton
                    useButton
                }.font(.subheadline)
            }
        } else {
            HStack(spacing: 12) {
                cancelButton
                if !type.isAccessibilitySize {
                    Button("Choices") { sheet = .scenes }.frame(minHeight: 44).accessibilityIdentifier("trial-choices")
                }
                useButton
            }
            .font(type.isAccessibilitySize ? .caption2.weight(.medium) : .subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .frame(minHeight: 48)
            .background(HorizonPalette.shell, in: Capsule())
            .onAppear {
                if !offeredFallback && sheet == nil {
                    offeredFallback = true
                    sheet = .scenes
                }
            }
            .accessibilityAction(named: "Change selection") { sheet = .scenes }
            .foregroundStyle(.white)
        }
    }

    private var menuButton: some View {
        Button { sheet = .commands } label: {
            Label("Clock controls", systemImage: "slider.horizontal.3")
                .font(.body.weight(.medium)).padding(.horizontal, 14).frame(minHeight: 48)
                .background(HorizonPalette.shell, in: Capsule()).foregroundStyle(.white)
        }.accessibilityIdentifier("trial-menu")
    }

    @ViewBuilder private var commands: some View {
        changeButton
        savedButton
        focusButton
        displayButton
        moreButton
    }

    private func command(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(localized(title), systemImage: icon)
                .foregroundStyle(sheet == .commands ? HorizonPalette.text : ink)
                .fixedSize(horizontal: sheet != .commands, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }
    }
    private func localized(_ title: String) -> String {
        guard locale.language.languageCode?.identifier == "de" else { return title }
        return ["Change clock": "Uhr ändern", "Saved": "Gespeicherte Uhren", "Display": "Bildschirmeinstellungen", "More": "Weitere Optionen"][title] ?? title
    }

    private var changeButton: some View {
        command("Change clock", "slider.horizontal.3") {
            let fallback = sheet == .commands
            change()
            if fallback || fallbackLanguage { offeredFallback = true; sheet = .scenes }
        }.accessibilityIdentifier("trial-change")
    }
    private var savedButton: some View {
        command("Saved", "bookmark") { sheet = .saved }.accessibilityIdentifier("trial-saved")
    }
    private var displayButton: some View {
        command("Display", "sun.max") { sheet = .display }.accessibilityIdentifier("trial-display")
    }
    private var moreButton: some View {
        command("More", "ellipsis") { sheet = .more }.accessibilityIdentifier("trial-more")
    }
    private var focusButton: some View {
        Button {
            idle = false
            if sheet == nil { focus = true }
            else { openFocusOnDismiss = true; sheet = nil }
        } label: {
            TimelineView(.periodic(from: .now, by: timer.status == .running ? 1 : 60)) { tick in
                VStack(spacing: 0) {
                    Label("Focus", systemImage: "timer")
                    if timer.status != .idle || timer.phase != .work {
                        let seconds = timer.resolvedRemainingSeconds(at: tick.date)
                        Text((timer.status == .paused ? "Paused " : timer.phase.title + " ") + String(format: "%02d:%02d", seconds / 60, seconds % 60))
                            .font(.system(.caption, design: .monospaced))
                    }
                }
                .fixedSize()
                .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
            }
        }
        .foregroundStyle(timer.status == .idle ? (sheet == .commands ? HorizonPalette.text : ink) : design.artwork == .alpine && sheet == nil ? ink : HorizonPalette.amber)
        .accessibilityIdentifier("trial-focus")
    }

    private var cancelButton: some View {
        Button(action: cancel) { Text("Cancel").fixedSize().frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
            .accessibilityIdentifier("trial-cancel")
    }
    private var useButton: some View {
        Button { commit(design) } label: { Text("Use clock").bold().fixedSize().frame(minHeight: 44).contentShape(Rectangle()) }
            .accessibilityIdentifier("trial-use")
    }
    private var facesButton: some View {
        Button { offeredFallback = true; sheet = .faces } label: { Text("All faces").fixedSize().frame(minHeight: 44).contentShape(Rectangle()) }
    }
    private var colorsButton: some View {
        Button { sheet = .colors } label: { Text("Colors").fixedSize().frame(minHeight: 44).contentShape(Rectangle()) }
            .opacity(design.artwork == nil && design.look?.face == 0 ? 1 : 0)
            .disabled(design.artwork != nil || design.look?.face != 0)
            .accessibilityHidden(design.artwork != nil || design.look?.face != 0)
    }

    private func choiceWidth(_ choice: WidehourArtworkScene?) -> CGFloat {
        let font = UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize)
        let words = (choice?.title ?? "Crossing").split(separator: " ")
        return max(44, ceil(words.map { (String($0) as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0))
    }

    private var samples: some View {
        ForEach(choices, id: \.self) { choice in
            let selected = design.artwork == choice
            let name = choice?.title ?? "Crossing"
            Button { select(choice) } label: {
                VStack(spacing: 3) {
                    TrialSample(scene: choice, palette: palette)
                        .frame(maxWidth: 98).frame(height: 25)
                        .clipShape(.rect(cornerRadius: 5))
                        .overlay {
                            if selected {
                                RoundedRectangle(cornerRadius: 5).strokeBorder(ink, lineWidth: 2)
                                Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette)
                                    .foregroundStyle(.black, .white).frame(maxWidth: .infinity, alignment: .trailing)
                                    .padding(.trailing, 3)
                            }
                        }
                    ViewThatFits(in: .horizontal) {
                        Text(name).fixedSize()
                        Text(name.replacingOccurrences(of: " ", with: "\n")).fixedSize()
                    }
                    .font(.caption.weight(selected ? .bold : .regular))
                    .multilineTextAlignment(.center)
                    .frame(height: 32, alignment: .top)
                }
                .frame(minWidth: choiceWidth(choice), maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
            }
            .accessibilityLabel(name)
            .accessibilityValue(selected ? "Selected" : "")
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("try-" + (choice?.rawValue ?? "crossing"))
        }
    }

    private func destination(_ page: some View) -> some View {
        page.safeAreaInset(edge: .bottom) {
            Button("Done") { sheet = nil }
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(HorizonPalette.shell)
        }
    }

    @ViewBuilder private func panel(_ item: Sheet) -> some View {
        switch item {
        case .saved:
            DeskScreenLibraryView(widgetSnapshotPublisher: publisher, quick: current, useClock: { commit($0) })
        case .widgets: destination(WidgetCatalogView(clock: current))
        case .integrations: destination(IntegrationCenterView())
        case .help: ReleaseGuideView()
        default:
            NavigationStack {
                List {
                    switch item {
                    case .commands: commands
                    case .scenes:
                        ForEach(choices, id: \.self) { choice in
                            Button {
                                select(choice)
                                sheet = nil
                            } label: {
                                HStack {
                                    TrialSample(scene: choice, palette: palette).frame(width: 66, height: 38).clipped()
                                    Text(choice?.title ?? "Crossing")
                                    if design.artwork == choice && design.look?.face == 0 { Image(systemName: "checkmark") }
                                }.frame(minHeight: 44)
                            }
                            .accessibilityIdentifier("try-" + (choice?.rawValue ?? "crossing"))
                        }
                        if design.artwork == nil && design.look?.face == 0 { colorsButton }
                        facesButton
                    case .colors:
                        ForEach(WidehourLook.allCases.filter { $0.face == 0 }, id: \.self) { tone in
                            Button {
                                palette = tone
                                select(nil)
                                sheet = nil
                            } label: {
                                HStack {
                                    TrialSample(scene: nil, palette: tone).frame(width: 66, height: 38).clipped()
                                    Text(tone.title)
                                    if palette == tone { Image(systemName: "checkmark") }
                                }.frame(minHeight: 44)
                            }
                        }
                    case .faces:
                        ForEach(["Scenes", "Flip", "Rolling", "Classic"], id: \.self) { name in
                            Button(name) {
                                if name == "Scenes" { sheet = .scenes; return }
                                if name == "Classic" { working.wrappedValue.look = nil; working.wrappedValue.sceneID = nil }
                                else { working.wrappedValue.choose(name == "Flip" ? .flare : .lichen) }
                            }
                        }
                        if let look = design.look, look.face != 0 {
                            ForEach(WidehourLook.allCases.filter { $0.face == look.face }, id: \.self) { option in
                                Button(option.title) { working.wrappedValue.choose(option); sheet = nil }
                            }
                        } else if design.look == nil {
                            FaceChoices(face: Binding(get: { ClockFace(design.style, rolling: design.adjacentMinutes) }, set: {
                                var next = design
                                next.style = $0.style
                                next.adjacentMinutes = $0 == .rolling
                                working.wrappedValue = next
                            }))
                            BackgroundChoices(theme: working.theme)
                        }
                    case .display:
                        if design.supportsAmbientMotion {
                            TimelineView(.everyMinute) { clock in
                                WidehourScene(configuration: design, date: clock.date)
                                    .modifier(AmbientHost(visible: true))
                                    .aspectRatio(2.16, contentMode: .fit)
                                    .overlay(Color.black.opacity(level).allowsHitTesting(false))
                                    .accessibilityHidden(true)
                            }
                            .listRowInsets(EdgeInsets())
                        }
                        Slider(value: Binding(get: { 1 - dim / 0.75 }, set: { dim = 0.75 * (1 - $0) }))
                            .accessibilityLabel("In-app brightness")
                            .accessibilityValue("\(DeskBrightnessDrag.percent(dim))%")
                            .accessibilityIdentifier("desk-brightness")
                        Button("Reset") { dim = 0; trace("reset", dim) }.accessibilityIdentifier("desk-brightness-reset")
                        if design.supportsAmbientMotion { AmbientSwitch() }
                        Text("Swipe down on the clock to dim it. Swipe up to brighten it.")
                        Toggle("Show date", isOn: working.showsDate)
                        if design.style != .focus { Toggle("Show seconds", isOn: working.showsSeconds) }
                        formatSettings
                    case .more:
                        if design.look?.face == 0 {
                            NavigationLink("Above the time") { WidehourDetailPicker(selection: working.detail) }
                        }
                        formatSettings
                        Section {
                            Button("StandBy widgets") { sheet = .widgets }
                            Button("Weather and calendar access") { sheet = .integrations }
                            Button("Help") { sheet = .help }
                        } footer: {
                            Text("Illustrated clocks run while Widehour is open. Place widgets separately in iOS StandBy.")
                        }
                    default: EmptyView()
                    }
                }
                .navigationTitle(item == .commands ? "Clock controls" : item.rawValue.capitalized)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { sheet = nil }.accessibilityIdentifier("trial-done") }
            }
        }
    }

    @ViewBuilder private var formatSettings: some View {
        Picker("Time format", selection: working.timeFormat) {
            ForEach(DeskScreenTimeFormat.allCases) { Text($0.title).tag($0) }
        }
        Picker("Time zone", selection: working.timeZone) {
            ForEach(DashboardClockTimeZone.allCases) { Text($0.title).tag($0) }
        }
    }
}

private struct TrialSample: View {
    let scene: WidehourArtworkScene?
    let palette: WidehourLook

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if let scene {
                let height = size.height * (scene == .night ? 6.5 : 3.5)
                WidehourArtwork(scene: scene, hour24: 10, minute: 30) { Color.clear }
                    .frame(width: height * 2.16, height: height)
                    .position(x: size.width / 2, y: height * (scene == .alpine ? 0.10 : scene == .night ? -0.20 : -0.14))
            } else {
                let name = ["Cobalt", "Ember", "Fog", "Night"][palette.palette]
                ZStack {
                    Image(decorative: name + "-Landscape-sky").resizable()
                    Image(decorative: name + "-Landscape-ridge").resizable()
                    Image(decorative: name + "-Ferry").resizable().scaledToFit().frame(width: size.width * 0.45)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}
#endif
