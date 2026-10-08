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
                            .foregroundStyle(.primary)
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
