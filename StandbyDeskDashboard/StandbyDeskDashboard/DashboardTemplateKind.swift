import Foundation

enum DashboardTemplateKind: String, Codable, CaseIterable, Identifiable {
    case custom
    case deepWork
    case dailyPlan
    case meetingMode
    case personalOverview

    static let templates: [DashboardTemplateKind] = [
        .deepWork,
        .dailyPlan,
        .meetingMode,
        .personalOverview
    ]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .custom: "Custom"
        case .deepWork: "Deep Work"
        case .dailyPlan: "Daily Plan"
        case .meetingMode: "Meeting Mode"
        case .personalOverview: "Personal Overview"
        }
    }

    var summary: String {
        switch self {
        case .custom: "Start with a clock and customize later."
        case .deepWork: "Clock and focus-first setup."
        case .dailyPlan: "Today’s priorities at a glance."
        case .meetingMode: "Time and meeting context."
        case .personalOverview: "A balanced daily overview."
        }
    }

    var systemImage: String {
        switch self {
        case .custom: "rectangle.grid.2x2"
        case .deepWork: "brain.head.profile"
        case .dailyPlan: "checklist"
        case .meetingMode: "person.2"
        case .personalOverview: "square.grid.2x2"
        }
    }
}

enum DashboardClockTimeZone: String, Codable, CaseIterable, Identifiable {
    case local
    case utc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .local: "Local Time"
        case .utc: "UTC"
        }
    }

    var storedIdentifier: String? {
        switch self {
        case .local: nil
        case .utc: "UTC"
        }
    }
}

struct DashboardFactory {
    func makeBlank(existingCount: Int) -> Dashboard {
        Dashboard(name: "Desk Dashboard \(existingCount + 1)")
    }

    func make(
        template: DashboardTemplateKind,
        existingDashboards: [Dashboard]
    ) -> Dashboard {
        let existingCount = existingDashboards.filter { dashboard in
            dashboard.templateKind == template
        }.count
        let name = existingCount == 0 ? template.title : "\(template.title) \(existingCount + 1)"
        return Dashboard(name: name, templateKind: template)
    }

    func duplicate(_ dashboard: Dashboard) -> Dashboard {
        Dashboard(
            name: "\(dashboard.name) Copy",
            templateKind: dashboard.templateKind,
            timeZoneIdentifier: dashboard.timeZoneIdentifier
        )
    }
}

enum DashboardOrdering {
    static func pinnedFirst(_ dashboards: [Dashboard]) -> [Dashboard] {
        dashboards.sorted { lhs, rhs in
            if lhs.pinned != rhs.pinned {
                return lhs.pinned && !rhs.pinned
            }
            return lhs.createdAt > rhs.createdAt
        }
    }
}
