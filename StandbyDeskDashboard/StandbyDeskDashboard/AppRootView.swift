import SwiftUI
import SwiftData

enum RootTab: Hashable { case clock, screens, widgets, integrations }

struct AppRootView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Query private var installedScreens: [Dashboard]
    @State private var current: DeskScreenConfiguration?
    private var quick: DeskScreenConfiguration {
        if let current { return current }
        var fallback = DeskScreenConfiguration.restored(hasScreens: !installedScreens.isEmpty)
        if WidehourTrial.enabled { fallback.name = fallback.suggestedName }
        return fallback
    }
    @State private var selectedTab = RootTab.clock
    private let testAppearance: ColorScheme?
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(testAppearance: ColorScheme? = nil, widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()) {
        self.testAppearance = testAppearance
        if WidehourTrial.enabled {
            _current = State(initialValue: try? TrialCurrent.read())
        }
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
    }

    #if DEBUG
    private var trialLocale: Locale {
        if ProcessInfo.processInfo.arguments.contains("-UITestSession"),
           let language = ProcessInfo.processInfo.environment["TrialLanguage"] {
            return Locale(identifier: language)
        }
        return .autoupdatingCurrent
    }
    #endif

    private var standardClock: some View {
        WidehourClock(initial: quick, publisher: widgetSnapshotPublisher, navigate: { selectedTab = $0 }) { current = $0 }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Group {
                #if DEBUG
                if WidehourTrial.enabled {
                    TrialClock(current: quick, publisher: widgetSnapshotPublisher) { current = $0 }
                        .environment(\.locale, trialLocale)
                        .environment(\.layoutDirection, trialLocale.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight)
                } else {
                    standardClock
                }
                #else
                standardClock
                #endif
            }
                .toolbar(.hidden, for: .tabBar)
                .tabItem { Label("Clock", systemImage: "clock.fill") }
                .tag(RootTab.clock)

            DeskScreenLibraryView(widgetSnapshotPublisher: widgetSnapshotPublisher, quick: quick)
                .tabItem { Label("Screens", systemImage: "display") }
                .tag(RootTab.screens)

            WidgetCatalogView(clock: quick)
                .tabItem { Label("Widgets", systemImage: "square.grid.2x2") }
                .tag(RootTab.widgets)

            IntegrationCenterView()
                .tabItem { Label("Integrations", systemImage: "link") }
                .tag(RootTab.integrations)
        }
        .onAppear {
            if current == nil { current = quick }
            if !WidehourTrial.enabled { quick.remember() }
        }
        .tint(selectedTab == .clock ? HorizonPalette.amber : HorizonSurface(scheme: colorScheme).accent)
        .preferredColorScheme(selectedTab == .clock ? .dark : testAppearance)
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

enum ClockFace: String, CaseIterable, Identifiable {
    case flip = "Flip", minimal = "Minimal", rolling = "Rolling", focus = "Focus"
    var id: Self { self }

    init(_ style: DeskScreenStyle, rolling: Bool) {
        switch style {
        case .flipClock: self = .flip
        case .minimal: self = rolling ? .rolling : .minimal
        case .focus: self = .focus
        }
    }

    var style: DeskScreenStyle {
        switch self {
        case .flip: .flipClock
        case .minimal, .rolling: .minimal
        case .focus: .focus
        }
    }

}

struct FaceChoices: View {
    @Binding var face: ClockFace
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let surface = HorizonSurface(scheme: scheme)
        let row = size <= .xLarge ? AnyLayout(HStackLayout(spacing: 2)) : AnyLayout(VStackLayout(spacing: 2))
        row {
            ForEach(ClockFace.allCases) { item in
                Button { face = item } label: {
                    Text(item.rawValue).font(.subheadline.weight(.semibold))
                        .foregroundStyle(face == item ? surface.accent : surface.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(face == item ? surface.panel : .clear, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("classic-\(item.rawValue)")
                .accessibilityAddTraits(face == item ? .isSelected : [])
            }
        }
    }
}

struct BackgroundChoices: View {
    @Binding var theme: DeskScreenTheme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let surface = HorizonSurface(scheme: scheme)
        let row = size <= .large ? AnyLayout(HStackLayout(spacing: 2)) : AnyLayout(VStackLayout(spacing: 4))
        row {
            ForEach(DeskScreenTheme.allCases) { choice in
                Button { theme = choice } label: {
                    let layout = size <= .large ? AnyLayout(VStackLayout(spacing: 7)) : AnyLayout(HStackLayout(spacing: 12))
                    layout {
                        Circle()
                            .fill(LinearGradient(colors: choice.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                            .overlay { Circle().strokeBorder(.white.opacity(0.35)) }
                            .frame(width: 32, height: 32)
                            .overlay {
                                if theme == choice {
                                    Circle().stroke(surface.accent, lineWidth: 2).padding(-3)
                                    Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white)
                                }
                            }
                        Text(choice.title).font(.caption.weight(.medium))
                            .foregroundStyle(theme == choice ? surface.accent : surface.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(choice.title)
                .accessibilityIdentifier("clock-theme-\(choice.rawValue)")
                .accessibilityAddTraits(theme == choice ? .isSelected : [])
            }
        }
    }
}

@MainActor
struct QuickSaveFeedback {
    private(set) var operation: UUID?
    private(set) var savedID: UUID?
    private(set) var message: String?

    mutating func begin() {
        self = Self()
        operation = UUID()
    }

    mutating func finish(_ result: ScreenSaveResult, operation token: UUID, current: DeskScreenConfiguration) {
        guard operation == token, savedID == nil else { return }
        savedID = result.id
        var saved = result.configuration
        saved.name = current.name
        if saved == current {
            message = result.message
        } else {
            UIAccessibility.post(notification: .announcement, argument: result.message)
        }
    }

    mutating func clear(_ token: UUID? = nil) {
        if token == nil || token == operation { self = Self() }
    }
}

struct ReleaseGuideButton: View {
    var onOpen: () -> Void = {}
    var onClose: () -> Void = {}
    @State private var isPresentingGuide = false

    var body: some View {
        Button("Help", systemImage: "questionmark.circle") {
            onOpen()
            isPresentingGuide = true
        }
        .tint(Color.primary)
        .accessibilityIdentifier("release-guide-button")
        .sheet(isPresented: $isPresentingGuide, onDismiss: onClose) {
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
            .navigationTitle("Widehour Guide")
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
            Image("WidehourMark")
                .renderingMode(.original).resizable().scaledToFit()
                .frame(width: 54, height: 54)
                .padding(8).background(HorizonPalette.shell, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityHidden(true)
            Text("Using your desk clock")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            Text("Tap the clock to hide or show controls. Swipe down to dim or up to brighten.")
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
                detail: "Choose Customize to change your clock, then Save. Open it from Screens or tap Edit. In full screen, swipe down to dim and up to brighten.",
                systemImage: "rectangle",
                tint: .cyan
            )
            ReleaseGuideCard(
                title: "StandBy Widgets",
                detail: "Choose a timer or tracker in Widgets. Add it to StandBy on your Lock Screen using the steps below.",
                systemImage: "square.grid.2x2",
                tint: HorizonPalette.lavender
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
            ReleaseGuideStep(number: 3, text: "Choose Widehour, add a widget, and edit its options.")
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
                .background(Color(red: 0.54, green: 0.23, blue: 0.08), in: Circle())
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

// MARK: - Widehour

// Widehour styling for the iOS 17+ app target.
// Apply these colors to the dark app shell. The saved clock themes own the faces.
enum HorizonPalette {
    static let shell = color(0x05112C)
    static let raised = color(0x102443)
    static let line = color(0x323239)
    static let text = color(0xDFF6FF)
    static let secondary = color(0xB1CBED)
    static let amber = color(0xFFCD4B)
    static let lavender = color(0x6DA8FF)

    private static func color(_ rgb: UInt32) -> Color {
        Color(
            .sRGB,
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255,
            opacity: 1
        )
    }
}

// Use on a native Button. The 56-point minimum can grow for Dynamic Type.
struct HorizonPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Color.black)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(HorizonPalette.amber, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.55)
    }
}
