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

enum DeskScreenTimeFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case twelveHour
    case twentyFourHour

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .twelveHour: "12h"
        case .twentyFourHour: "24h"
        }
    }
}

enum DeskScreenStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case flipClock
    case minimal
    case focus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flipClock: "Flip Clock"
        case .minimal: "Minimal Clock"
        case .focus: "Focus Screen"
        }
    }

    var summary: String {
        switch self {
        case .flipClock: "Bold split-flap inspired time for viewing across the room."
        case .minimal: "Quiet time, date, and a personal caption."
        case .focus: "A calmer clock paired with the active Pomodoro session."
        }
    }

    var systemImage: String {
        switch self {
        case .flipClock: "rectangle.split.3x1"
        case .minimal: "clock"
        case .focus: "timer"
        }
    }

    var defaultCaption: String {
        switch self {
        case .flipClock: "Less is more"
        case .minimal: "Make today count"
        case .focus: "Stay with the task"
        }
    }
}

enum DeskScreenTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case midnight
    case sunset
    case monochrome
    case aurora
    case graphite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .midnight: "Midnight"
        case .sunset: "Sunset"
        case .monochrome: "Mono"
        case .aurora: "Aurora"
        case .graphite: "Graphite"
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

    func makeScreen(
        style: DeskScreenStyle,
        existingScreens: [Dashboard]
    ) -> Dashboard {
        let count = existingScreens.filter { $0.screenStyle == style }.count
        let name = count == 0 ? style.title : "\(style.title) \(count + 1)"
        return Dashboard(
            name: name,
            screenStyle: style,
            screenTheme: style == .minimal ? .monochrome : .midnight,
            screenShowsSeconds: style != .minimal,
            screenShowsDate: true,
            screenCaption: style.defaultCaption
        )
    }

    func duplicate(_ dashboard: Dashboard) -> Dashboard {
        Dashboard(
            name: "\(dashboard.name) Copy",
            templateKind: dashboard.templateKind,
            timeZoneIdentifier: dashboard.timeZoneIdentifier,
            screenStyle: dashboard.screenStyle,
            screenTheme: dashboard.screenTheme,
            screenTimeFormat: dashboard.screenTimeFormat,
            screenShowsSeconds: dashboard.showsSeconds,
            screenShowsDate: dashboard.showsDate,
            screenCaption: dashboard.screenCaptionText,
            screenBurnInProtectionEnabled: dashboard.burnInProtectionEnabled,
            screenDimLevel: dashboard.dimLevel,
            screenShowsCaption: dashboard.showsCaption,
            screenAdjacentMinutes: dashboard.adjacentMinutes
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
