import SwiftUI

enum StandbyDeskURLRoute: Equatable {
    case calendarDiagnostics
    case unknown

    static func resolve(_ url: URL) -> Self {
        guard url.scheme == "standbydesk",
              url.host == "diagnostics",
              url.path == "/calendar"
        else {
            return .unknown
        }
        return .calendarDiagnostics
    }
}

struct AppRootView: View {
    private enum Section: Hashable {
        case widgets
        case dashboards
    }

    @State private var selectedSection = Section.widgets
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
    }

    var body: some View {
        TabView(selection: $selectedSection) {
            WidgetCatalogView()
                .tabItem {
                    Label("Widgets", systemImage: "square.grid.2x2")
                }
                .tag(Section.widgets)

            DashboardListView(widgetSnapshotPublisher: widgetSnapshotPublisher)
                .tabItem {
                    Label("Dashboards", systemImage: "rectangle.grid.2x2")
                }
                .tag(Section.dashboards)
        }
        .onOpenURL { url in
            if StandbyDeskURLRoute.resolve(url) == .calendarDiagnostics {
                selectedSection = .widgets
                NotificationCenter.default.post(name: .standbyDeskShowCalendarDiagnostics, object: nil)
            }
        }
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
