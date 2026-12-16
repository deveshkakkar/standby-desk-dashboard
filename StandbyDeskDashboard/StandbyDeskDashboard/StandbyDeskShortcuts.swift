import AppIntents
import WidgetKit

struct StartDeskSessionIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static let title: LocalizedStringResource = "Start Desk Session"
    static let description = IntentDescription("Start a four-hour StandBy Desk Session Live Activity.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await LiveDeskSessionController().start(
            title: "Desk Session",
            duration: 4 * 60 * 60,
            weatherSummary: DeskWeatherSnapshotStore().load().map {
                $0.activitySummary()
            } ?? "Open the app to refresh weather",
            nextReminderTitle: "Open the app to refresh reminders",
            waterSummary: "Water available in the widget"
        )
        return .result(dialog: "Desk Session started.")
    }
}

struct EndDeskSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "End Desk Session"

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        await LiveDeskSessionController().end()
        return .result(dialog: "Desk Session ended.")
    }
}

struct LogDeskWaterIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static let title: LocalizedStringResource = "Log Water"
    static let description = IntentDescription("Log water locally and mirror it to Health when authorized.")

    @Parameter(title: "Milliliters", default: 250)
    var milliliters: Int

    init() {}

    init(milliliters: Int) {
        self.milliliters = milliliters
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let result = try await IntegratedWaterLogger().log(milliliters: Double(milliliters))
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.waterGoal)
        switch result {
        case .mirrored:
            return .result(dialog: "Water logged locally and in Health.")
        case .localOnly:
            return .result(dialog: "Water logged locally. Connect Health in the app to mirror future logs.")
        case .healthWriteFailed:
            return .result(dialog: "Water logged locally. Health could not be updated.")
        }
    }
}

struct CompleteNextReminderIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static let title: LocalizedStringResource = "Complete Next Reminder"

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let service = EventKitRemindersService()
        guard service.authorizationState == .authorized else {
            return .result(dialog: "Open Desk Dashboard and allow Reminders access first.")
        }
        guard let reminder = try await service.incompleteReminders().first else {
            return .result(dialog: "There are no incomplete reminders.")
        }
        try service.complete(id: reminder.id)
        return .result(dialog: "The next reminder is complete.")
    }
}

struct RefreshDeskWidgetsIntent: AppIntent {
    static let title: LocalizedStringResource = "Refresh Desk Widgets"

    func perform() async throws -> some IntentResult & ProvidesDialog {
        WidgetCenter.shared.reloadAllTimelines()
        return .result(dialog: "Widget refresh requested.")
    }
}

struct StandbyDeskAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartDeskSessionIntent(),
            phrases: ["Start a desk session in \(.applicationName)"],
            shortTitle: "Start Desk Session",
            systemImageName: "rectangle.inset.filled.and.person.filled"
        )
        AppShortcut(
            intent: EndDeskSessionIntent(),
            phrases: ["End my desk session in \(.applicationName)"],
            shortTitle: "End Desk Session",
            systemImageName: "stop.circle"
        )
        AppShortcut(
            intent: LogDeskWaterIntent(),
            phrases: ["Log water in \(.applicationName)"],
            shortTitle: "Log Water",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: CompleteNextReminderIntent(),
            phrases: ["Complete my next reminder in \(.applicationName)"],
            shortTitle: "Complete Reminder",
            systemImageName: "checkmark.circle"
        )
        AppShortcut(
            intent: RefreshDeskWidgetsIntent(),
            phrases: ["Refresh my widgets in \(.applicationName)"],
            shortTitle: "Refresh Widgets",
            systemImageName: "arrow.clockwise"
        )
    }
}
