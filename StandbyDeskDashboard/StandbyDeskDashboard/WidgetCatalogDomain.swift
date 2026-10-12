import Foundation

enum DeskWidgetCapability: String, CaseIterable, Hashable, Sendable {
    case interactive
    case configurable
    case informational

    var title: String { rawValue.capitalized }
}

enum DeskWidgetCatalogFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case interactive
    case configurable

    var id: Self { self }
    var title: String { rawValue.capitalized }
    var capability: DeskWidgetCapability? {
        switch self { case .all: nil; case .interactive: .interactive; case .configurable: .configurable }
    }
}

struct DeskWidgetMetadata: Equatable, Sendable {
    let purpose: String
    let setupSteps: [String]
    let caveat: String
    let actionSummary: String
}

extension DeskWidgetKind {
    var capabilities: Set<DeskWidgetCapability> {
        switch self {
        case .clock, .countdown, .deskNote, .deskLauncher: [.configurable]
        case .nextEvent: [.interactive, .informational]
        case .pomodoro: [.interactive]
        case .todayTasks, .habit, .quickCounter, .lastDone, .routineChecklist: [.interactive, .configurable]
        case .dayAgenda, .dualWorldClock: [.configurable, .informational]
        case .weather: [.informational]
        case .waterGoal, .medicationCheck, .quickExpense: [.interactive, .configurable]
        }
    }

    var metadata: DeskWidgetMetadata {
        let purpose: String
        let steps: [String]
        let caveat: String
        let actions: String
        switch self {
        case .clock: purpose = "Keep local or UTC time visible in StandBy."; steps = ["Add Desk Clock from the StandBy widget gallery.", "Choose its dashboard and timezone in Edit Widget."]; caveat = "Snapshot publication and refresh timing are best-effort; iOS controls refresh timing."; actions = "Configurable timezone and dashboard selection."
        case .pomodoro: purpose = "Run focused work and break sessions."; steps = ["Add Pomodoro from the StandBy widget gallery.", "Use Start, Pause, Resume, or Reset on the widget."]; caveat = "Interactive actions may require authentication on a locked device."; actions = "Interactive Start, Pause, Resume, and Reset actions."
        case .countdown: purpose = "Keep a deadline, trip, launch, or milestone visible."; steps = ["Add Countdown from the StandBy widget gallery.", "Edit its title and target date in widget configuration."]; caveat = "WidgetKit timing is not a real-time guarantee."; actions = "Configurable title and target date."
        case .todayTasks: purpose = "Keep three priorities visible and check them off."; steps = ["Add Today Tasks from the StandBy widget gallery.", "Configure up to three task labels in Edit Widget."]; caveat = "Task actions may require authentication on a locked device."; actions = "Interactive task toggles and configurable labels."
        case .habit: purpose = "Complete one daily habit and maintain its streak."; steps = ["Add Habit Check-in from the StandBy widget gallery.", "Choose the habit label in Edit Widget."]; caveat = "The streak is local device state and follows the device calendar."; actions = "Interactive completion and configurable habit label."
        case .deskNote: purpose = "Pin a short instruction, reminder, or reference."; steps = ["Add Desk Note from the StandBy widget gallery.", "Edit note text in widget configuration."]; caveat = "Notes are intentionally short for StandBy readability."; actions = "Configurable note text."
        case .nextEvent: purpose = "See the next calendar event without opening the app."; steps = ["Allow Calendar access in this app when prompted.", "Add Next Event from the StandBy widget gallery."]; caveat = "Denied or restricted Calendar access never fabricates an event."; actions = "Interactive meeting link when an event provides one; otherwise informational and read-only."
        case .quickCounter: purpose = "Log water, reps, calls, or any repeated count."; steps = ["Add Quick Counter from the StandBy widget gallery.", "Configure its label and goal in Edit Widget."]; caveat = "Interactive actions may require authentication on a locked device."; actions = "Interactive increment, decrement, and reset actions."
        case .lastDone: purpose = "See when an irregular task was last completed."; steps = ["Add Last Done from the StandBy widget gallery.", "Configure the task label and tap Done after completing it."]; caveat = "The timestamp is local and is not synchronized across devices."; actions = "Interactive Done action and configurable task label."
        case .routineChecklist: purpose = "Run a recurring morning, shutdown, or travel checklist."; steps = ["Add Routine Checklist from the StandBy widget gallery.", "Configure checklist items in Edit Widget."]; caveat = "Reset timing follows the device calendar and WidgetKit schedule."; actions = "Interactive checklist items and configurable labels."
        case .deskLauncher: purpose = "Open four configurable apps, URLs, or shortcuts."; steps = ["Add Desk Launcher from the StandBy widget gallery.", "Configure labels and destinations in Edit Widget."]; caveat = "A destination may require authentication; iOS controls locked-device opening."; actions = "Configurable labels and destinations with direct links."
        case .dayAgenda: purpose = "See the next three calendar events."; steps = ["Allow Calendar access.", "Add Day Agenda."]; caveat = "Read-only and honest about permission."; actions = "Read-only agenda."
        case .waterGoal: purpose = "Log a daily water total locally."; steps = ["Set a goal and increment.", "Add Water Goal."]; caveat = "Logging tool, not health advice."; actions = "Log, undo, reset."
        case .medicationCheck: purpose = "Record one daily medication check-in."; steps = ["Configure the item.", "Add Medication Check."]; caveat = "Local logging aid, not medical advice."; actions = "Taken and Undo."
        case .quickExpense: purpose = "Log preset expenses against a monthly budget."; steps = ["Configure budget and presets.", "Add Quick Expense."]; caveat = "No bank connection or sync."; actions = "Add preset and undo."
        case .dualWorldClock: purpose = "Keep two configured clocks visible."; steps = ["Choose two IANA zones.", "Add Dual World Clock."]; caveat = "No location inference."; actions = "Two configurable clocks."
        case .weather: purpose = "Keep the latest local conditions visible in StandBy."; steps = ["Open Integrations and refresh Weather.", "Add Weather from the StandBy widget gallery."]; caveat = "The widget shows the last app-refreshed WeatherKit snapshot and marks stale data."; actions = "Current conditions with a cached offline fallback."
        }
        return DeskWidgetMetadata(purpose: purpose, setupSteps: steps, caveat: caveat, actionSummary: actions)
    }

    var capability: String { capabilities.map(\.title).sorted().joined(separator: " · ") }
    var widgetKindIdentifier: String {
        switch self {
        case .clock: WidgetIdentifiers.clock
        case .pomodoro: WidgetIdentifiers.pomodoro
        case .countdown: WidgetIdentifiers.countdown
        case .todayTasks: WidgetIdentifiers.todayTasks
        case .habit: WidgetIdentifiers.habit
        case .deskNote: WidgetIdentifiers.deskNote
        case .nextEvent: WidgetIdentifiers.nextEvent
        case .quickCounter: WidgetIdentifiers.quickCounter
        case .lastDone: WidgetIdentifiers.lastDone
        case .routineChecklist: WidgetIdentifiers.routineChecklist
        case .deskLauncher: WidgetIdentifiers.deskLauncher
        case .dayAgenda: WidgetIdentifiers.dayAgenda
        case .waterGoal: WidgetIdentifiers.waterGoal
        case .medicationCheck: WidgetIdentifiers.medicationCheck
        case .quickExpense: WidgetIdentifiers.quickExpense
        case .dualWorldClock: WidgetIdentifiers.dualWorldClock
        case .weather: WidgetIdentifiers.weather
        }
    }

    static func matching(query: String, filter: DeskWidgetCatalogFilter) -> [DeskWidgetKind] {
        let normalized = query.split(whereSeparator: { $0.isWhitespace }).joined().lowercased()
        return allCases.filter { widget in
            let filterMatch = filter.capability.map(widget.capabilities.contains) ?? true
            let title = widget.title.split(whereSeparator: { $0.isWhitespace }).joined().lowercased()
            let summary = widget.summary.split(whereSeparator: { $0.isWhitespace }).joined().lowercased()
            return filterMatch && (normalized.isEmpty || title.contains(normalized) || summary.contains(normalized))
        }
    }

    static func ordered(query: String, filter: DeskWidgetCatalogFilter, favoriteIDs: Set<String>) -> [DeskWidgetKind] {
        matching(query: query, filter: filter).sorted { lhs, rhs in
            let leftFavorite = favoriteIDs.contains(lhs.rawValue)
            let rightFavorite = favoriteIDs.contains(rhs.rawValue)
            if leftFavorite != rightFavorite { return leftFavorite }
            return allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
        }
    }
}
