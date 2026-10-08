import Foundation

enum DeskWidgetKind: String, CaseIterable, Identifiable {
    case clock
    case pomodoro
    case countdown
    case todayTasks
    case habit
    case deskNote
    case nextEvent
    case quickCounter
    case lastDone
    case routineChecklist
    case deskLauncher

    var id: Self { self }

    var title: String {
        switch self {
        case .clock: "Desk Clock"
        case .pomodoro: "Pomodoro"
        case .countdown: "Countdown"
        case .todayTasks: "Today Tasks"
        case .habit: "Habit Check-in"
        case .deskNote: "Desk Note"
        case .nextEvent: "Next Event"
        case .quickCounter: "Quick Counter"
        case .lastDone: "Last Done"
        case .routineChecklist: "Routine Checklist"
        case .deskLauncher: "Desk Launcher"
        }
    }

    var summary: String {
        switch self {
        case .clock: "A dashboard-aware clock with local or UTC time."
        case .pomodoro: "Start, pause, resume, and reset a focus session."
        case .countdown: "Track a deadline, trip, launch, or milestone."
        case .todayTasks: "Keep three priorities visible and check them off."
        case .habit: "Complete one daily habit and maintain its streak."
        case .deskNote: "Pin a short instruction, reminder, or reference."
        case .nextEvent: "See the next calendar event without opening the app."
        case .quickCounter: "Log water, reps, calls, or any repeated count."
        case .lastDone: "See when an irregular task was last completed."
        case .routineChecklist: "Run a recurring morning, shutdown, or travel checklist."
        case .deskLauncher: "Open four configurable apps, URLs, or shortcuts."
        }
    }

    var capability: String {
        switch self {
        case .pomodoro, .todayTasks, .habit, .quickCounter, .lastDone, .routineChecklist: "Interactive"
        case .clock, .countdown, .deskNote, .nextEvent, .deskLauncher: "Configurable"
        }
    }

    var systemImage: String {
        switch self {
        case .clock: "clock"
        case .pomodoro: "timer"
        case .countdown: "hourglass"
        case .todayTasks: "checklist"
        case .habit: "flame"
        case .deskNote: "note.text"
        case .nextEvent: "calendar"
        case .quickCounter: "plus.forwardslash.minus"
        case .lastDone: "checkmark.seal"
        case .routineChecklist: "list.bullet.clipboard"
        case .deskLauncher: "arrow.up.forward.app"
        }
    }
}
