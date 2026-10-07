import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Dashboard.createdAt) private var dashboards: [Dashboard]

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
                        Label(dashboard.name, systemImage: "rectangle.grid.2x2")
                    }
                }
            }
            .navigationTitle("Desk Dashboards")
            .toolbar {
                Button("Add Dashboard", systemImage: "plus", action: addDashboard)
            }
        }
    }

    private func addDashboard() {
        modelContext.insert(Dashboard(name: "My Dashboard"))
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Dashboard.self, inMemory: true)
}

