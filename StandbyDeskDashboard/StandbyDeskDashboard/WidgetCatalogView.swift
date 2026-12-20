import EventKit
import SwiftUI

struct WidgetCatalogView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""
    @State private var selectedWidget: DeskWidgetKind?
    @State private var filter: DeskWidgetCatalogFilter = .all
    @State private var favoriteIDs: Set<String>
    @State private var reloadMessage: String?
    @State private var diagnosticsState: WidgetCatalogDiagnosticsState
    @State private var calendarState: CalendarAccessState
    @AccessibilityFocusState private var calendarDiagnosticsFocused: Bool
    private let favoritesStore: any WidgetCatalogFavoritesStoring
    private let reloadCoordinator: WidgetCatalogReloadCoordinator
    private let diagnostics: WidgetCatalogDiagnostics
    private let settingsOpener: any AppSettingsOpening
    private let forcedCalendarDenied: Bool
    private let clock: DeskScreenConfiguration?
    @Environment(\.verticalSizeClass) private var verticalSize

    init(
        clock: DeskScreenConfiguration? = nil,
        favoritesStore: any WidgetCatalogFavoritesStoring = WidgetCatalogFavoritesStore(),
        reloadCoordinator: WidgetCatalogReloadCoordinator = WidgetCatalogReloadCoordinator(),
        diagnostics: WidgetCatalogDiagnostics = WidgetCatalogDiagnostics(),
        settingsOpener: any AppSettingsOpening = UIApplicationSettingsOpener()
    ) {
        self.clock = clock
        self.favoritesStore = favoritesStore
        self.reloadCoordinator = reloadCoordinator
        self.diagnostics = diagnostics
        self.settingsOpener = settingsOpener
        forcedCalendarDenied = ProcessInfo.processInfo.arguments.contains("-UITestCalendarDenied")
        _favoriteIDs = State(initialValue: favoritesStore.favoriteIDs())
        _diagnosticsState = State(initialValue: diagnostics.state())
        _calendarState = State(initialValue: forcedCalendarDenied ? .denied : CalendarAccessState(status: EKEventStore.authorizationStatus(for: .event)))
    }

    private var filterLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout())
    }

    private var visibleWidgets: [DeskWidgetKind] {
        DeskWidgetKind.ordered(query: query, filter: filter, favoriteIDs: favoriteIDs)
    }

    var body: some View {
        let surface = HorizonSurface(scheme: colorScheme)
        NavigationStack {
            HStack(spacing: 0) {
                if verticalSize == .compact && !dynamicTypeSize.isAccessibilitySize, let clock {
                    DeskScreenCanvas(configuration: clock, isPreview: true)
                        .accessibilityHidden(true)
                }
                catalog
            }
                .readableListEdges()
                .background(surface.background)
            .navigationTitle("StandBy Widgets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ReleaseGuideButton()
                }
            }
            .navigationDestination(item: $selectedWidget) { WidgetDetailView(widget: $0) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refreshCalendarAccess() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .standbyDeskShowCalendarDiagnostics)) { _ in
                calendarDiagnosticsFocused = true
            }
        }
    }

    private var catalog: some View {
        let surface = HorizonSurface(scheme: colorScheme)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if verticalSize != .compact && !dynamicTypeSize.isAccessibilitySize, let clock {
                    TimelineView(.everyMinute) { time in
                        DeskScreenPreviewCard(configuration: clock, sampleDate: time.date)
                    }
                    .frame(maxWidth: 440)
                    .accessibilityHidden(true)
                }
                HStack {
                    Image(systemName: "magnifyingglass").accessibilityHidden(true)
                    ZStack(alignment: .leading) {
                        if query.isEmpty {
                            Text("Search widgets")
                                .foregroundStyle(surface.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                        TextField("", text: $query)
                            .frame(minHeight: 44)
                            .accessibilityLabel("Search widgets")
                            .submitLabel(.search)
                            .accessibilityIdentifier("widget-search-field")
                    }
                    if !query.isEmpty {
                        Button("Clear Search", systemImage: "xmark.circle.fill") { query = "" }
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityIdentifier("widget-search-clear")
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(surface.panel, in: .rect(cornerRadius: 14))
                filterLayout {
                    CatalogHeading("Widget examples", color: surface.text)
                    if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                    Picker("Filter widgets", selection: $filter) {
                        ForEach(DeskWidgetCatalogFilter.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .tint(surface.accent)
                    .accessibilityLabel("Filter widgets")
                    .accessibilityIdentifier("widget-capability-filter")
                }
                if visibleWidgets.isEmpty {
                    Text("No widgets found").font(.headline)
                        .accessibilityIdentifier("widget-catalog-no-results")
                    Button("Clear filters") { query = ""; filter = .all }
                        .accessibilityIdentifier("widget-catalog-clear-search")
                } else {
                    ForEach(visibleWidgets) { widget in
                        WidgetCatalogRow(
                            widget: widget,
                            isFavorite: favoriteIDs.contains(widget.rawValue),
                            toggleFavorite: { toggleFavorite(widget) },
                            openDetails: { selectedWidget = widget }
                        )
                    }
                }
                Divider()
                DisclosureGroup("How to add a widget") {
                    VStack(alignment: .leading, spacing: 12) {
                        WidgetSetupStep(number: 1, text: "Charge your iPhone on its side and lock it.")
                        WidgetSetupStep(number: 2, text: "Press and hold a StandBy widget stack, then tap Add.")
                        WidgetSetupStep(number: 3, text: "Choose Widehour, then add your widget.")
                        Text("iOS controls placement, rotation and refresh timing.").font(.footnote)
                    }.padding(.vertical, 8)
                }
                DiagnosticsCard(reloadMessage: reloadMessage, storageWarning: storageWarning, reload: reloadAll)
            }
            .foregroundStyle(surface.text)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var storageWarning: String? {
        if case .fallback(let message) = diagnosticsState { return message }
        return nil
    }

    private func toggleFavorite(_ widget: DeskWidgetKind) {
        favoritesStore.setFavorite(!favoriteIDs.contains(widget.rawValue), for: widget.rawValue)
        favoriteIDs = favoritesStore.favoriteIDs()
    }

    private func reloadAll() {
        let count = reloadCoordinator.reloadAll().count
        diagnosticsState = diagnostics.state()
        reloadMessage = "Requested reload for \(count) widgets. Updates are best-effort and may take time."
    }

    private func refreshCalendarAccess() {
        guard !forcedCalendarDenied else { return }
        calendarState = CalendarAccessState(status: EKEventStore.authorizationStatus(for: .event))
    }
}

private struct DiagnosticsCard: View {
    let reloadMessage: String?
    let storageWarning: String?
    let reload: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let storageWarning {
                Label("Shared widget data needs attention", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                Text(storageWarning).font(.subheadline)
            }
            Label("Widget refresh", systemImage: "arrow.clockwise.circle").font(.headline)
            Text("Request a best-effort refresh after changing widget data or configuration.").font(.subheadline)
            Button("Reload All Widgets", action: reload)
                .buttonStyle(.borderedProminent)
                .tint(Color(uiColor: .label))
                .foregroundStyle(Color(uiColor: .systemBackground))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityIdentifier("reload-all-widgets")
            if let reloadMessage { Text(reloadMessage).font(.footnote).accessibilityIdentifier("reload-all-widgets-feedback") }
        }.foregroundStyle(Color.primary).accessibilityElement(children: .contain)
    }
}

private struct CalendarAccessCard: View {
    @Binding var calendarState: CalendarAccessState
    let settingsOpener: any AppSettingsOpening
    @State private var isRequesting = false
    @State private var settingsFailureMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Next Event access")
                .font(.headline)
                .foregroundStyle(Color.primary)
                .accessibilityAddTraits(.isHeader)
            Text(statusText)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
            if calendarState == .notDetermined {
                Button("Allow Calendar Access") { requestAccess() }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(uiColor: .label))
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .disabled(isRequesting)
            } else if calendarState == .denied || calendarState == .restricted {
                Text(calendarState == .denied ? "Calendar access was denied." : "Calendar access is restricted on this device.")
                    .font(.footnote)
                    .foregroundStyle(Color.primary)
                Button("Open Settings") {
                    settingsFailureMessage = settingsOpenFailureMessage(opened: settingsOpener.openSettings())
                }
                    .tint(Color(uiColor: .label))
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("calendar-open-settings")
                if let settingsFailureMessage {
                    Text(settingsFailureMessage)
                        .font(.footnote)
                        .foregroundStyle(Color.primary)
                        .accessibilityIdentifier("calendar-open-settings-failure")
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var statusText: String {
        switch calendarState {
        case .authorized: "Calendar access is enabled."
        case .notDetermined: "Allow access here to show your next event."
        case .denied: "Calendar access is unavailable."
        case .restricted: "Calendar access is restricted."
        case .unavailable: "Calendar access is unavailable on this device."
        }
    }

    private func requestAccess() {
        isRequesting = true
        Task {
            let eventStore = EKEventStore()
            _ = try? await eventStore.requestFullAccessToEvents()
            await MainActor.run {
                calendarState = CalendarAccessState(status: EKEventStore.authorizationStatus(for: .event))
                isRequesting = false
            }
        }
    }
}

private struct WidgetCatalogRow: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type
    let widget: DeskWidgetKind
    let isFavorite: Bool
    let toggleFavorite: () -> Void
    let openDetails: () -> Void

    var body: some View {
        let surface = HorizonSurface(scheme: scheme)
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 14))
        HStack {
            Button(action: openDetails) {
                layout {
                    WidgetRepresentativePreview(widget: widget, compact: true)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(widget.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                        Text(widget.actionLanguage).font(.subheadline).foregroundStyle(surface.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(widget.title), \(widget.actionLanguage)")
            .accessibilityIdentifier("widget-catalog-row-\(widget.rawValue)")
            Button(action: toggleFavorite) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .foregroundStyle(isFavorite ? surface.accent : surface.secondary)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFavorite ? "Remove \(widget.title) from favorites" : "Add \(widget.title) to favorites")
            .accessibilityIdentifier("widget-favorite-\(widget.rawValue)")
        }
        .padding(.vertical, 4)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct WidgetSetupStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(number, format: .number)
                .bold()
                .foregroundStyle(Color.primary)
                .accessibilityHidden(true)

            Text(text)
                .multilineTextAlignment(.leading)
                .foregroundStyle(Color.primary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(number). \(text)")
    }
}

private struct CatalogHeading: View {
    let title: String
    let color: Color
    init(_ title: String, color: Color = .primary) { self.title = title; self.color = color }
    var body: some View { Text(title).font(.headline).foregroundStyle(color).accessibilityAddTraits(.isHeader) }
}

extension DeskWidgetKind {
    var actionLanguage: String {
        switch self {
        case .pomodoro: "Resume a focus session"
        case .countdown: "Keep the deadline in view"
        case .habit: "Check in today"
        case .deskNote: "Keep one note visible"
        case .quickCounter: "Tap to count"
        case .lastDone: "Mark it done"
        case .routineChecklist: "Work through the list"
        case .deskLauncher: "Open a desk shortcut"
        case .waterGoal: "Log a glass"
        case .medicationCheck: "Mark taken"
        case .quickExpense: "Log an expense"
        }
    }
}

struct WidgetRepresentativePreview: View {
    @ScaledMetric(relativeTo: .body) private var compactSide: CGFloat = 86
    let widget: DeskWidgetKind
    var compact = false

    private var sample: String {
        switch widget {
        case .pomodoro: "18:42"
        case .countdown: "3 days"
        case .habit: "7 days"
        case .deskNote: "Call Sam"
        case .quickCounter: "12"
        case .lastDone: "2h ago"
        case .routineChecklist: "2 of 3"
        case .deskLauncher: "Music"
        case .waterGoal: "5 / 8"
        case .medicationCheck: "Taken"
        case .quickExpense: "$4.50"
        }
    }

    var body: some View {
        let side: CGFloat = compact ? min(compactSide, 170) : 158
        Canvas { context, size in
            let symbol = Image(systemName: widget.systemImage)
            let center = size.width / 2
            context.draw(symbol, in: CGRect(x: center - side * 0.12, y: side * 0.18,
                                            width: side * 0.24, height: side * 0.24))
            let label = Text(sample).font(.system(size: side * 0.19, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
            context.draw(label, at: CGPoint(x: center, y: side * 0.67))
        }
        .foregroundStyle(HorizonPalette.amber)
        .frame(width: side, height: side)
        .background(HorizonPalette.raised, in: .rect(cornerRadius: side * 0.23))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example \(widget.title) widget, \(sample)")
    }
}

struct WidgetCatalogView_Previews: PreviewProvider {
    static var previews: some View {
        WidgetCatalogView()
    }
}
