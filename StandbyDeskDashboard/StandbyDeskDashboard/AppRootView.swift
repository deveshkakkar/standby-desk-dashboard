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
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            WidgetCatalogView()
                .tabItem {
                    Label("Widgets", systemImage: "square.grid.2x2")
                }
                .tag(RootTab.widgets)

            IntegrationCenterView()
                .tabItem {
                    Label("Integrations", systemImage: "link")
                }
                .tag(RootTab.integrations)

            DeskScreenLibraryView(widgetSnapshotPublisher: widgetSnapshotPublisher)
                .tabItem {
                    Label("Screens", systemImage: "rectangle.landscape")
                }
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
