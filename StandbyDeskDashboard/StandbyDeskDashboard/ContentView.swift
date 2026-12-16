import SwiftData
import SwiftUI

struct DashboardListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Dashboard.createdAt) private var dashboards: [Dashboard]
    @State private var errorMessage = ""
    @State private var isShowingError = false
    @State private var createdDashboard: Dashboard?

    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
    }

    var body: some View {
        NavigationStack {
            Group {
                if dashboards.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "rectangle.grid.2x2")
                            .font(.title)
                            .imageScale(.large)
                            .accessibilityHidden(true)

                        Text("No Dashboards")
                            .font(.title2.weight(.semibold))

                        Text("Create your first offline desk dashboard.")
                            .font(.body)
                            .foregroundStyle(Color.primary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
                    .accessibilityElement(children: .combine)
                } else {
                    List {
                        ForEach(orderedDashboards) { dashboard in
                            NavigationLink {
                                DashboardDetailView(
                                    dashboard: dashboard,
                                    widgetSnapshotPublisher: widgetSnapshotPublisher
                                )
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "rectangle.grid.2x2")
                                        .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(dashboard.name)
                                            .fixedSize(horizontal: false, vertical: true)

                                        Text(
                                            "\(dashboard.templateKind.title) • \(dashboard.createdAt.formatted(.dateTime.month().day().hour().minute()))"
                                        )
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("dashboard-row")
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    togglePin(dashboard)
                                } label: {
                                    Label(
                                        dashboard.pinned ? "Unpin" : "Pin",
                                        systemImage: dashboard.pinned ? "pin.slash" : "pin"
                                    )
                                }
                                .tint(.indigo)

                                Button {
                                    duplicateDashboard(dashboard)
                                } label: {
                                    Label("Duplicate", systemImage: "plus.square.on.square")
                                }
                                .tint(.blue)
                            }
                        }
                        .onDelete(perform: deleteDashboards)
                    }
                }
            }
            .navigationTitle("Desk Dashboards")
            .toolbar {
                Button("Add Dashboard", systemImage: "plus") {
                    addDashboard(template: .custom)
                }

                Menu("New from Template", systemImage: "square.grid.2x2") {
                    ForEach(DashboardTemplateKind.templates) { template in
                        Button {
                            addDashboard(template: template)
                        } label: {
                            Label(template.title, systemImage: template.systemImage)
                        }
                    }
                }
            }
            .alert("Couldn’t Update Dashboard", isPresented: $isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .sheet(item: $createdDashboard) { dashboard in
                NavigationStack {
                    DashboardDetailView(
                        dashboard: dashboard,
                        widgetSnapshotPublisher: widgetSnapshotPublisher
                    )
                }
            }
            .task {
                repairDashboardIdentifiers()
            }
        }
    }

    private func addDashboard(template: DashboardTemplateKind) {
        guard repairDashboardIdentifiers() else {
            return
        }

        let factory = DashboardFactory()
        let dashboard = template == .custom
            ? factory.makeBlank(existingCount: dashboards.count)
            : factory.make(template: template, existingDashboards: dashboards)
        modelContext.insert(dashboard)

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            presentError("The dashboard couldn’t be saved.")
            return
        }

        createdDashboard = dashboard
    }

    private var orderedDashboards: [Dashboard] {
        DashboardOrdering.pinnedFirst(dashboards)
    }

    private func duplicateDashboard(_ source: Dashboard) {
        let duplicate = DashboardFactory().duplicate(source)
        modelContext.insert(duplicate)

        do {
            try modelContext.save()
            createdDashboard = duplicate
        } catch {
            modelContext.rollback()
            presentError("The dashboard couldn’t be duplicated.")
            return
        }

        do {
            try widgetSnapshotPublisher.publish(dashboard: duplicate)
        } catch {
            // The dashboard remains canonical even when widget publication needs attention.
        }
    }

    private func togglePin(_ dashboard: Dashboard) {
        dashboard.isPinned = !dashboard.pinned

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            presentError("The dashboard pin couldn’t be updated.")
        }
    }

    private func presentError(_ message: String) {
        errorMessage = message
        isShowingError = true
    }

    private func deleteDashboards(at offsets: IndexSet) {
        let deletedDashboards = offsets.map { orderedDashboards[$0] }
        for dashboard in deletedDashboards {
            try? widgetSnapshotPublisher.remove(dashboard: dashboard)
            modelContext.delete(dashboard)
        }

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            presentError("The dashboard couldn’t be deleted.")
            return
        }
    }

    @discardableResult
    private func repairDashboardIdentifiers() -> Bool {
        do {
            try DashboardIdentityRepairer().repairDuplicateIdentifiers(in: modelContext)
            return true
        } catch {
            presentError("Existing dashboards couldn’t be prepared for this update.")
            return false
        }
    }
}

struct DashboardListView_Previews: PreviewProvider {
    static var previews: some View {
        DashboardListView()
            .modelContainer(for: Dashboard.self, inMemory: true)
    }
}

struct DeskScreenLibraryView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Dashboard.createdAt) private var screens: [Dashboard]
    @State private var errorMessage = ""
    @State private var isShowingError = false
    @State private var createdScreen: Dashboard?
    @State private var launchedScreen: Dashboard?

    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing
    private let pendingDeletionStore = PendingClockSnapshotDeletionStore()
    private let pendingPublicationStore = PendingClockSnapshotPublicationStore()

    init(
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            library(at: context.date)
        }
    }

    private func library(at sampleDate: Date) -> some View {
        NavigationStack {
            List {
                Section {
                    ForEach(DeskScreenStyle.allCases) { style in
                        Button {
                            createScreen(style: style)
                        } label: {
                            ScreenStyleRow(style: style, sampleDate: sampleDate)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("screen-preset-\(style.rawValue)")
                    }
                }

                header: {
                    Text("Start with a style")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .textCase(nil)
                }

                Section {
                    if screens.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("No Desk Screens").font(.headline)
                            Text("Choose a style above to create a foreground desk clock.")
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(.primary)
                    } else {
                        ForEach(orderedScreens) { screen in
                            DeskScreenRow(
                                screen: screen,
                                sampleDate: sampleDate,
                                launch: { launchedScreen = screen }
                            )
                                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                    Button {
                                        togglePin(screen)
                                    } label: {
                                        Label(
                                            screen.pinned ? "Unpin" : "Pin",
                                            systemImage: screen.pinned ? "pin.slash" : "pin"
                                        )
                                    }
                                    .tint(.indigo)
                                }
                        }
                        .onDelete(perform: deleteScreens)
                    }
                }

                header: {
                    Text("My Screens")
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .textCase(nil)
                } footer: {
                    Text("Foreground screens stay awake. Rotate sideways and plug in for desk use.")
                        .font(.body)
                        .foregroundStyle(Color(uiColor: .label))
                        .accessibilityIdentifier("library.footer")
                }

                // Real list content grows the scroll extent on iOS 26; safe-area
                // padding and content margins do not reliably move the last footer.
                Section {
                } footer: {
                    Color.clear.frame(height: 48).accessibilityHidden(true)
                }
            }
            .readableListEdges()
            // Rebuild cached offscreen cells when the preferred text size changes.
            // Otherwise List can retain their original font/layout measurements.
            .id(dynamicTypeSize)
            .navigationTitle("Desk Screens")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ReleaseGuideButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("New Screen", systemImage: "plus") {
                        ForEach(DeskScreenStyle.allCases) { style in
                            Button {
                                createScreen(style: style)
                            } label: {
                                Label(style.title, systemImage: style.systemImage)
                            }
                        }
                    }
                    .tint(Color.primary)
                }
            }
            .navigationDestination(for: Dashboard.self) { screen in
                DashboardDetailView(
                    dashboard: screen,
                    widgetSnapshotPublisher: widgetSnapshotPublisher
                )
            }
            .alert("Couldn’t Update Screen", isPresented: $isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .sheet(item: $createdScreen) { screen in
                NavigationStack {
                    DashboardDetailView(
                        dashboard: screen,
                        widgetSnapshotPublisher: widgetSnapshotPublisher
                    )
                }
            }
            .fullScreenCover(item: $launchedScreen) { screen in
                ForegroundDeskScreenView(dashboard: screen)
            }
            .task {
                seedScreenshotLibraryIfNeeded()
                repairScreenIdentifiers()
                retryPendingSnapshotDeletions()
                retryPendingSnapshotPublications()
            }
        }
    }

    private func seedScreenshotLibraryIfNeeded() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-UITestAppStoreScreenshots"),
              arguments.contains("-UITestInMemoryLibrary"),
              arguments.contains("-UITestSession"),
              screens.isEmpty else { return }
        // Fictional data in the UI test's in-memory library; never publish to widgets.
        modelContext.insert(Dashboard(
            name: "Quiet Desk",
            screenStyle: .minimal,
            screenShowsSeconds: false,
            screenCaption: "Make room for what matters."
        ))
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            presentScreenError("The screenshot demo couldn’t be prepared.")
        }
        #endif
    }

    private var orderedScreens: [Dashboard] {
        DashboardOrdering.pinnedFirst(screens)
    }

    private func createScreen(style: DeskScreenStyle) {
        guard repairScreenIdentifiers() else { return }
        let screen = DashboardFactory().makeScreen(style: style, existingScreens: screens)
        modelContext.insert(screen)

        do {
            try modelContext.save()
            createdScreen = screen
        } catch {
            modelContext.rollback()
            presentScreenError("The screen couldn’t be saved.")
        }
    }

    private func togglePin(_ screen: Dashboard) {
        screen.isPinned = !screen.pinned
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            presentScreenError("The screen pin couldn’t be updated.")
        }
    }

    private func deleteScreens(at offsets: IndexSet) {
        let deletedScreens = offsets.map { orderedScreens[$0] }
        var newlyRecordedTombstones = Set<UUID>()
        var removedSnapshots: [Dashboard] = []
        for screen in deletedScreens {
            do {
                try widgetSnapshotPublisher.remove(dashboard: screen)
                removedSnapshots.append(screen)
            } catch {
                if let identifier = screen.id,
                   pendingDeletionStore.record(identifier) {
                    newlyRecordedTombstones.insert(identifier)
                }
            }
        }

        for screen in deletedScreens {
            modelContext.delete(screen)
        }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            for identifier in newlyRecordedTombstones {
                pendingDeletionStore.clear(identifier)
            }
            for screen in removedSnapshots {
                do {
                    try widgetSnapshotPublisher.publish(dashboard: screen)
                } catch {
                    if let identifier = screen.id {
                        pendingPublicationStore.record(identifier)
                    }
                }
            }
            presentScreenError("The screen couldn’t be deleted.")
        }
    }

    private func presentScreenError(_ message: String) {
        errorMessage = message
        isShowingError = true
    }

    private func retryPendingSnapshotDeletions() {
        for identifier in pendingDeletionStore.pendingIdentifiers() {
            do {
                try widgetSnapshotPublisher.remove(
                    dashboard: Dashboard(id: identifier, name: "Pending Widget Cleanup")
                )
                pendingDeletionStore.clear(identifier)
            } catch {
                // Keep the tombstone for the next Screens-tab activation or app launch.
            }
        }
    }

    private func retryPendingSnapshotPublications() {
        for identifier in pendingPublicationStore.pendingIdentifiers() {
            guard let screen = screens.first(where: { $0.id == identifier }) else {
                pendingPublicationStore.clear(identifier)
                continue
            }
            do {
                try widgetSnapshotPublisher.publish(dashboard: screen)
                pendingPublicationStore.clear(identifier)
            } catch {
                // Keep the outbox entry until the App Group becomes available.
            }
        }
    }

    @discardableResult
    private func repairScreenIdentifiers() -> Bool {
        do {
            try DashboardIdentityRepairer().repairDuplicateIdentifiers(in: modelContext)
            return true
        } catch {
            presentScreenError("Existing screens couldn’t be prepared for this update.")
            return false
        }
    }
}

private struct ScreenStyleRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let style: DeskScreenStyle
    let sampleDate: Date

    var body: some View {
        let row = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        row {
            DeskScreenPreviewCard(
                configuration: DeskScreenConfiguration(
                    name: style.title,
                    style: style,
                    theme: style == .minimal ? .monochrome : .midnight,
                    timeZone: .local,
                    showsSeconds: false,
                    showsDate: false,
                    caption: style.defaultCaption,
                    showsCaption: false
                ),
                sampleDate: sampleDate
            )
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 104)
            VStack(alignment: .leading, spacing: 4) {
                Text(style.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text(style.summary).font(.subheadline).foregroundStyle(Color.primary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
        .foregroundStyle(Color.primary)
    }
}

private struct DeskScreenRow: View {
    let screen: Dashboard
    let sampleDate: Date
    let launch: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            NavigationLink(value: screen) {
                VStack(alignment: .leading, spacing: 8) {
                    DeskScreenPreviewCard(
                        configuration: DeskScreenConfiguration(dashboard: screen),
                        sampleDate: sampleDate
                    )

                    HStack(spacing: 6) {
                        Text(screen.name)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        if screen.pinned {
                            Image(systemName: "pin.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("Pinned")
                        }
                    }
                    Text("\(screen.screenStyle.title) · \(screen.screenTheme.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("screen-row")

            Button(action: launch) {
                Image(systemName: "play.fill")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Launch \(screen.name)")
            .accessibilityIdentifier("launch-desk-screen")
        }
    }
}

private struct DeskScreenPreviewCard: View {
    let configuration: DeskScreenConfiguration
    let sampleDate: Date

    var body: some View {
        DeskScreenCanvas(
            configuration: configuration,
            isPreview: true,
            sampleDate: sampleDate,
            pomodoroState: nil
        )
        .aspectRatio(2.05, contentMode: .fit)
        .drawingGroup()
        .dynamicTypeSize(.medium)
        .accessibilityHidden(true)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
        }

    }
}

struct DeskScreenLibraryView_Previews: PreviewProvider {
    static var previews: some View {
        DeskScreenLibraryView()
            .modelContainer(for: Dashboard.self, inMemory: true)
    }
}
