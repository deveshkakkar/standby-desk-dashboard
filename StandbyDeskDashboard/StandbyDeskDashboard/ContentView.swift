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
                        HStack(spacing: 12) {
                            Image(systemName: "rectangle.grid.2x2")
                                .accessibilityHidden(true)

                            Text(dashboard.name)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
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

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .modelContainer(for: Dashboard.self, inMemory: true)
    }
}
