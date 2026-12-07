import EventKit
import SwiftUI

struct WidgetCatalogView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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

    init(
        favoritesStore: any WidgetCatalogFavoritesStoring = WidgetCatalogFavoritesStore(),
        reloadCoordinator: WidgetCatalogReloadCoordinator = WidgetCatalogReloadCoordinator(),
        diagnostics: WidgetCatalogDiagnostics = WidgetCatalogDiagnostics(),
        settingsOpener: any AppSettingsOpening = UIApplicationSettingsOpener()
    ) {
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
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Search widgets")
                            .font(.headline)
                            .foregroundStyle(Color.primary)
                            .accessibilityAddTraits(.isHeader)
                        ZStack(alignment: .leading) {
                            if query.isEmpty {
                                Text("Timer, tracker, or shortcut")
                                    .font(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .foregroundStyle(Color.primary)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                            TextField("", text: $query)
                                .textFieldStyle(.plain)
                        }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(Color(uiColor: .systemBackground), in: .rect(cornerRadius: 10))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.primary.opacity(0.55), lineWidth: 1)
                                    .allowsHitTesting(false)
                            }
                            .submitLabel(.search)
                            .accessibilityLabel("Search widgets")
                            .accessibilityIdentifier("widget-search-field")
                        if !query.isEmpty {
                            Button("Clear Search") { query = "" }
                                .buttonStyle(.bordered)
                                .tint(.indigo)
                                .accessibilityIdentifier("widget-search-clear")
                        }
                    }
                }
                Section {
                    filterLayout {
                        // Keep the row label out of the menu's tinted label style.
                        Text("Capability")
                            .font(.body)
                            .foregroundStyle(Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                        Picker("Capability", selection: $filter) {
                            ForEach(DeskWidgetCatalogFilter.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .tint(Color(uiColor: .label))
                        .foregroundStyle(Color.primary)
                        .accessibilityIdentifier("widget-capability-filter")
                    }
                }
                Section {
                    CatalogHeading("Available Widgets")
                    if visibleWidgets.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("No widgets found", systemImage: "magnifyingglass")
                                .font(.headline)
                                .accessibilityIdentifier("widget-catalog-no-results")
                            Text("Try a different search or clear the filters.").font(.subheadline)
                            if !query.isEmpty { Button("Clear Search") { query = "" }.tint(.indigo).accessibilityIdentifier("widget-catalog-clear-search") }
                        }
                        .foregroundStyle(Color.primary)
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
                }

                Section {
                    DiagnosticsCard(reloadMessage: reloadMessage, storageWarning: storageWarning, reload: reloadAll)
                }

                Section {
                    WidgetSetupStep(number: 1, text: "Place your iPhone on its side while charging, then lock it.")
                    WidgetSetupStep(number: 2, text: "Press and hold either widget stack, then tap Add.")
                    WidgetSetupStep(number: 3, text: "Choose Desk Dashboard, add a widget, then edit its options.")
                }

                Section {
                    Label(
                        "iOS controls placement, rotation, refresh timing, and display timeout.",
                        systemImage: "info.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                // Real list content grows the scroll extent on iOS 26; safe-area
                // padding and content margins do not reliably move the last footer.
                Section {
                } footer: {
                    Color.clear.frame(height: 48).accessibilityHidden(true)
                }
            }
            .readableListEdges()
            .navigationTitle("StandBy Widgets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    let widget: DeskWidgetKind
    let isFavorite: Bool
    let toggleFavorite: () -> Void
    let openDetails: () -> Void

    var body: some View {
        layout {
            Button(action: openDetails) {
                HStack(spacing: 12) {
                layout {
                    Image(systemName: widget.systemImage).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(widget.title).font(.headline).foregroundStyle(Color.primary).fixedSize(horizontal: false, vertical: true)
                        Text(widget.capability).font(.caption).foregroundStyle(Color.primary).fixedSize(horizontal: false, vertical: true)
                        Text(widget.summary).font(.subheadline).foregroundStyle(Color.primary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(Color.primary)
                    .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("widget-catalog-row-\(widget.rawValue)")
            Button(action: toggleFavorite) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .foregroundStyle(isFavorite ? .indigo : .primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFavorite ? "Remove \(widget.title) from favorites" : "Add \(widget.title) to favorites")
            .accessibilityIdentifier("widget-favorite-\(widget.rawValue)")
        }
        .foregroundStyle(Color.primary)
        .padding(.vertical, 4)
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
    init(_ title: String) { self.title = title }
    var body: some View { Text(title).font(.headline).foregroundStyle(Color.primary).accessibilityAddTraits(.isHeader) }
}

struct WidgetCatalogView_Previews: PreviewProvider {
    static var previews: some View {
        WidgetCatalogView()
    }
}
