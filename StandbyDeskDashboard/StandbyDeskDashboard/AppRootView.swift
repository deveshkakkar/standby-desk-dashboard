import SwiftUI

enum StandbyDeskURLRoute: Equatable {
    case calendarDiagnostics
    case integrations
    case screens
    case unknown

    static func resolve(_ url: URL) -> Self {
        guard url.scheme == "standbydesk" else { return .unknown }
        if url.host == "diagnostics", url.path == "/calendar" {
            return .calendarDiagnostics
        }
        if url.host == "integrations" { return .integrations }
        if url.host == "screens" { return .screens }
        return .unknown
    }
}

struct AppRootView: View {
    private enum RootTab: Int, Hashable {
        case widgets = 0
        case integrations = 1
        case screens = 2
    }

    @State private var selectedTab = RootTab.widgets
    @State private var isPresentingWelcome: Bool
    @AppStorage("releaseGuide.completed.v1") private var hasCompletedWelcome = false
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
        let processInfo = ProcessInfo.processInfo
        let arguments = processInfo.arguments
        let isRunningUITests = processInfo.environment["XCTestConfigurationFilePath"] != nil
        let forceWelcome = arguments.contains("-UITestShowWelcome")
        let suppressWelcome = arguments.contains("-UITestSkipWelcome") || isRunningUITests
        let completed = UserDefaults.standard.bool(forKey: "releaseGuide.completed.v1")
        _isPresentingWelcome = State(
            initialValue: forceWelcome || (!suppressWelcome && !completed)
        )
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            WidgetCatalogView()
                .tabItem {
                    Label("Widgets", systemImage: "square.grid.2x2")
                }
                .toolbarBackground(Color(uiColor: .systemBackground), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .tag(RootTab.widgets)

            IntegrationCenterView()
                .tabItem {
                    Label("Integrations", systemImage: "link")
                }
                .toolbarBackground(Color(uiColor: .systemBackground), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .tag(RootTab.integrations)

            DeskScreenLibraryView(widgetSnapshotPublisher: widgetSnapshotPublisher)
                .tabItem {
                    Label("Screens", systemImage: "display")
                }
                .toolbarBackground(Color(uiColor: .systemBackground), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
                .tag(RootTab.screens)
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
        .fullScreenCover(isPresented: $isPresentingWelcome) {
            ReleaseGuideView(presentation: .welcome) { destination in
                completeWelcome(destination: destination)
            }
        }
    }

    private func completeWelcome(destination: ReleaseGuideDestination) {
        hasCompletedWelcome = true
        selectedTab = switch destination {
        case .widgets: .widgets
        case .screens: .screens
        }
        isPresentingWelcome = false
    }
}

enum ReleaseGuideDestination {
    case widgets
    case screens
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
            ReleaseGuideView(presentation: .help) { _ in
                isPresentingGuide = false
            }
        }
    }
}

struct ReleaseGuideView: View {
    enum Presentation: Equatable {
        case welcome
        case help
    }

    let presentation: Presentation
    let onChoose: (ReleaseGuideDestination) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    hero
                    featureCards
                    standBySetup
                    privacyNote
                    if presentation == .help { actions }
                }
                .frame(maxWidth: 620)
                .padding(.horizontal, 20)
                .padding(.vertical, 28)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .safeAreaInset(edge: .bottom) {
                if presentation == .welcome {
                    actions
                        .frame(maxWidth: 620)
                        .padding(20)
                        .frame(maxWidth: .infinity)
                        .background(.bar)
                }
            }
            .navigationTitle(presentation == .welcome ? "Welcome" : "Desk Dashboard Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if presentation == .help {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
        .interactiveDismissDisabled(presentation == .welcome)
        .accessibilityIdentifier("release-guide")
    }

    private var hero: some View {
        VStack(spacing: 12) {
            Image(systemName: "iphone.gen3.landscape")
                .font(.system(size: 54, weight: .semibold))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.cyan, .indigo)
                .accessibilityHidden(true)
            Text("Make your charging iPhone useful")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            Text("Build a full-screen desk clock inside the app, or add focused utilities to Apple StandBy.")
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
                detail: "Launch configurable Flip, Minimal, and Focus screens in landscape. The app keeps the display awake only while a screen is open.",
                systemImage: "rectangle",
                tint: .cyan
            )
            ReleaseGuideCard(
                title: "StandBy Widgets",
                detail: "Add differentiated timers, trackers, and quick actions to Apple’s widget stacks. iOS controls their placement and refresh timing.",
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

    private var actions: some View {
        VStack(spacing: 12) {
            if presentation == .welcome {
                Button {
                    onChoose(.screens)
                } label: {
                    Label("Create a Desk Screen", systemImage: "rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("release-guide-open-screens")

                Button {
                    onChoose(.widgets)
                } label: {
                    Label("Explore Widgets", systemImage: "square.grid.2x2")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityIdentifier("release-guide-open-widgets")
            } else {
                Text(versionText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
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

// iOS 26 blurs text approaching floating navigation/tab bars, even when
// foregroundStyle is primary. Keep catalog/library text legible at those edges.
extension View {
    @ViewBuilder
    func readableListEdges() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(true)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
