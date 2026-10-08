import Foundation

enum DeskWidgetKind: String, CaseIterable, Identifiable {
    case clock
    case pomodoro
    case countdown
    case todayTasks
    case habit
    case deskNote

    var id: Self { self }

    var title: String {
        switch self {
        case .clock: "Desk Clock"
        case .pomodoro: "Pomodoro"
        case .countdown: "Countdown"
        case .todayTasks: "Today Tasks"
        case .habit: "Habit Check-in"
        case .deskNote: "Desk Note"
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
        }
    }

    var capability: String {
        switch self {
        case .pomodoro, .todayTasks, .habit: "Interactive"
        case .clock, .countdown, .deskNote: "Configurable"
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
        }
    }
}
