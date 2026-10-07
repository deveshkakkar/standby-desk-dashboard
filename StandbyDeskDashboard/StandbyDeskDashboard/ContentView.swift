import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Dashboard.createdAt) private var dashboards: [Dashboard]
    @State private var errorMessage = ""
    @State private var isShowingError = false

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
                    ContentUnavailableView(
                        "No Dashboards",
                        systemImage: "rectangle.grid.2x2",
                        description: Text("Create your first offline desk dashboard.")
                    )
                } else {
                    List(dashboards) { dashboard in
                        HStack(spacing: 12) {
                            Image(systemName: "rectangle.grid.2x2")
                                .accessibilityHidden(true)

                            Text(dashboard.name)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("dashboard-row")
                    }
                }
            }
            .navigationTitle("Desk Dashboards")
            .toolbar {
                Button("Add Dashboard", systemImage: "plus", action: addDashboard)
            }
            .alert("Couldn’t Update Dashboard", isPresented: $isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .task {
                repairDashboardIdentifiers()
            }
        }
    }

    private func addDashboard() {
        guard repairDashboardIdentifiers() else {
            return
        }

        let dashboard = Dashboard(name: "My Dashboard")
        modelContext.insert(dashboard)

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            presentError("The dashboard couldn’t be saved.")
            return
        }

        do {
            try widgetSnapshotPublisher.publish(dashboard: dashboard)
        } catch {
            presentError("The dashboard was saved, but the clock widget couldn’t refresh.")
        }
    }

    private func presentError(_ message: String) {
        errorMessage = message
        isShowingError = true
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

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .modelContainer(for: Dashboard.self, inMemory: true)
    }
}
