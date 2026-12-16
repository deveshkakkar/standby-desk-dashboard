import SwiftUI

struct AppRootView: View {
    private enum RootTab: Hashable {
        case clock, screens, widgets, integrations
    }

    @State private var selectedTab = RootTab.clock
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()) {
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            DeskClockView()
                .tabItem { Label("Clock", systemImage: "clock.fill") }
                .tag(RootTab.clock)

            DeskScreenLibraryView(widgetSnapshotPublisher: widgetSnapshotPublisher)
                .tabItem { Label("Screens", systemImage: "display") }
                .tag(RootTab.screens)

            WidgetCatalogView()
                .tabItem { Label("Widgets", systemImage: "square.grid.2x2") }
                .tag(RootTab.widgets)

            IntegrationCenterView()
                .tabItem { Label("Integrations", systemImage: "link") }
                .tag(RootTab.integrations)
        }
        .onOpenURL { url in
            switch StandbyDeskURLRoute.resolve(url) {
            case .calendarDiagnostics:
                selectedTab = .widgets
                NotificationCenter.default.post(name: .standbyDeskShowCalendarDiagnostics, object: nil)
            case .integrations:
                selectedTab = .integrations
            case .screens:
                selectedTab = .screens
            case .unknown:
                break
            }
        }
    }
}

private struct DeskClockView: View {
    @AppStorage("desk.quick.style") private var style = DeskScreenStyle.flipClock
    @AppStorage("desk.quick.theme") private var theme = DeskScreenTheme.monochrome
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var isShowingClock = false
    private var configuration: DeskScreenConfiguration {
        DeskScreenConfiguration(
            name: style.title, style: style, theme: theme, timeZone: .local,
            showsSeconds: false, showsDate: true,
            caption: TimeZone.autoupdatingCurrent.localizedName(for: .generic, locale: .autoupdatingCurrent) ?? "Local time"
        )
    }

    private func swatch(_ theme: DeskScreenTheme) -> Color {
        switch theme {
        case .midnight: Color(red: 0.03, green: 0.28, blue: 0.64)
        case .sunset: Color(red: 0.74, green: 0.24, blue: 0.06)
        case .monochrome, .graphite: .black
        case .aurora: .teal
        }
    }

    private func clockDescription(at date: Date) -> String {
        guard style == .focus else {
            return date.formatted(date: .abbreviated, time: .shortened)
        }
        switch PomodoroWidgetStateStore().diagnosticLoad(at: date) {
        case .success(let state):
            let remaining = state.resolvedRemainingSeconds(at: date)
            return "\(state.phase.title), \(state.status.rawValue), \((remaining + 59) / 60) minutes remaining"
        case .failure(let error):
            return error.localizedDescription
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TimelineView(.periodic(
                        from: ClockWidgetTimelineSchedule.minuteEntries(startingAt: .now, count: 1).first ?? .now,
                        by: style == .focus ? 1 : 60
                    )) { context in
                        Button { isShowingClock = true } label: {
                            DeskScreenCanvas(configuration: configuration, isPreview: true, homeDate: context.date)
                                .accessibilityHidden(true)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(16)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Open \(style.title) full screen")
                        .accessibilityValue(clockDescription(at: context.date))
                        .accessibilityIdentifier("clock-preview")
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Clock style").font(.headline)
                        Picker("Clock style", selection: $style) {
                            Text("Flip").tag(DeskScreenStyle.flipClock)
                            Text("Minimal").tag(DeskScreenStyle.minimal)
                            Text("Focus").tag(DeskScreenStyle.focus)
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Color").font(.headline)
                        let layout = textSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                            : AnyLayout(HStackLayout(spacing: 8))
                        layout {
                            ForEach([DeskScreenTheme.midnight, .sunset, .monochrome]) { choice in
                                Button {
                                    theme = choice
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(swatch(choice))
                                            .frame(width: 24, height: 24)
                                            .overlay {
                                                if choice == theme {
                                                    Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                                                }
                                            }
                                            .accessibilityHidden(true)
                                        Text(choice.title).font(.subheadline.weight(.medium))
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .background(.background, in: RoundedRectangle(cornerRadius: 14))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 14)
                                            .strokeBorder(choice == theme ? Color.indigo : .clear, lineWidth: 2)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(choice == theme ? .isSelected : [])
                                .accessibilityIdentifier("clock-theme-\(choice.rawValue)")
                            }
                        }
                    }

                    Button { isShowingClock = true } label: {
                        Label(style == .focus ? "Open Focus timer" : "Open full screen",
                              systemImage: style == .focus ? "timer" : "arrow.up.left.and.arrow.down.right")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 30)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("open-clock")
                    Text(style == .focus
                         ? "Start or resume a session in the timer. It syncs with your Pomodoro widget."
                         : "Your iPhone stays awake in full screen. Tap anywhere to show controls.")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 560)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Desk Clock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { ReleaseGuideButton() } }
            .fullScreenCover(isPresented: $isShowingClock) {
                ForegroundDeskScreenView(configuration: configuration)
            }
        }
    }
}

struct ReleaseGuideButton: View {
    @State private var isPresentingGuide = false

    var body: some View {
        Button("Help", systemImage: "questionmark.circle") {
            isPresentingGuide = true
        }
        .tint(Color.primary)
        .accessibilityIdentifier("release-guide-button")
        .sheet(isPresented: $isPresentingGuide) {
            ReleaseGuideView()
        }
    }
}

struct ReleaseGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    hero
                    featureCards
                    standBySetup
                    privacyNote
                    Text(versionText).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: 620)
                .padding(.horizontal, 20)
                .padding(.vertical, 28)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Desk Dashboard Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("release-guide")
    }

    private var hero: some View {
        VStack(spacing: 12) {
            Image(systemName: "iphone.gen3.landscape")
                .font(.system(size: 54, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.cyan, .indigo)
                .accessibilityHidden(true)
            Text("Using your desk clock")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            Text("Choose a style in Clock, then tap Open full screen. Tap to show controls. Swipe up to brighten or down to dim. Reset restores the starting level. This only affects the open screen, never device brightness.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("release-guide-hero")
    }

    private var featureCards: some View {
        VStack(spacing: 12) {
            ReleaseGuideCard(
                title: "Desk Screens",
                detail: "Use Screens to save a clock with your own caption, time zone, or timer settings.",
                systemImage: "rectangle",
                tint: .cyan
            )
            ReleaseGuideCard(
                title: "StandBy Widgets",
                detail: "Choose a timer or tracker in Widgets. Add it to StandBy on your Lock Screen using the steps below.",
                systemImage: "square.grid.2x2",
                tint: .indigo
            )
            ReleaseGuideCard(
                title: "Optional Connections",
                detail: "Reminders, Health, Weather, Siri, and Live Activities stay disconnected until you choose to use them.",
                systemImage: "link",
                tint: .orange
            )
        }
    }

    private var standBySetup: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Add a StandBy widget", systemImage: "iphone.gen3")
                .font(.headline)
            ReleaseGuideStep(number: 1, text: "Place the iPhone on its side while charging, then lock it.")
            ReleaseGuideStep(number: 2, text: "Press and hold a widget stack, then tap Add.")
            ReleaseGuideStep(number: 3, text: "Choose Desk Dashboard, add a widget, and edit its options.")
            Text("Third-party apps cannot replace Apple’s permanent StandBy clock face. Desk Screens provide the custom foreground experience; widgets and Live Activities use Apple’s supported StandBy surfaces.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .releaseGuideSurface()
        .accessibilityIdentifier("release-guide-setup")
    }

    private var privacyNote: some View {
        Label {
            Text("Local-first by default. Permissions are requested only when you connect a feature, and the core Desk Screens work offline.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "hand.raised.fill")
                .foregroundStyle(.green)
        }
        .font(.subheadline)
        .releaseGuideSurface()
        .accessibilityIdentifier("release-guide-privacy")
    }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "Version \(version) (\(build))"
    }
}

private struct ReleaseGuideCard: View {
    let title: String
    let detail: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .releaseGuideSurface()
        .accessibilityElement(children: .combine)
    }
}

private struct ReleaseGuideStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(number, format: .number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(.indigo, in: Circle())
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(number). \(text)")
    }
}

private extension View {
    func releaseGuideSurface() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

extension Notification.Name {
    static let standbyDeskShowCalendarDiagnostics = Notification.Name("standbyDeskShowCalendarDiagnostics")
}

struct AppRootView_Previews: PreviewProvider {
    static var previews: some View {
        AppRootView()
            .modelContainer(for: Dashboard.self, inMemory: true)
    }
}

// Keep list text readable at both the navigation and floating tab bar edges.
// Earlier iOS keeps its native opaque bars.
extension View {
    @ViewBuilder
    func readableListEdges() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectStyle(.hard, for: .bottom)
                .scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
