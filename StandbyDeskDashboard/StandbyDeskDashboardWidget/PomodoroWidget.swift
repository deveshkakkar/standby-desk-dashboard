import AppIntents
import SwiftUI
import WidgetKit

struct TogglePomodoroIntent: AppIntent {
    static let title: LocalizedStringResource = "Start or Pause Pomodoro"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let store = PomodoroWidgetStateStore()
        try store.update { state in
            state.toggle(at: .now)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        return .result()
    }
}

struct ResetPomodoroIntent: AppIntent {
    static let title: LocalizedStringResource = "Reset Pomodoro"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let store = PomodoroWidgetStateStore()
        try store.update { state in
            state.reset()
        }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        return .result()
    }
}

struct SkipPomodoroIntent: AppIntent {
    static let title: LocalizedStringResource = "Skip Pomodoro Interval"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let store = PomodoroWidgetStateStore()
        try store.update { state in
            state.skip(at: .now)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        return .result()
    }
}

struct PomodoroWidgetEntry: TimelineEntry {
    let date: Date
    let state: PomodoroWidgetState
    var storageMessage: String? = nil
}

struct PomodoroWidgetProvider: TimelineProvider {
    private let store = PomodoroWidgetStateStore()

    func placeholder(in context: Context) -> PomodoroWidgetEntry {
        PomodoroWidgetEntry(date: Date(timeIntervalSince1970: 1_700_000_000), state: .fallback)
    }

    func getSnapshot(in context: Context, completion: @escaping (PomodoroWidgetEntry) -> Void) {
        completion(context.isPreview ? PomodoroWidgetEntry(date: .now, state: .fallback) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PomodoroWidgetEntry>) -> Void) {
        let now = Date.now
        let entry = entry(at: now)
        let policy: TimelineReloadPolicy
        if let endDate = entry.state.endDate, entry.state.status == .running {
            policy = .after(endDate)
        } else if entry.storageMessage != nil {
            policy = .after(now.addingTimeInterval(60))
        } else {
            policy = .never
        }
        completion(Timeline(entries: [entry], policy: policy))
    }

    private func entry(at date: Date) -> PomodoroWidgetEntry {
        switch store.diagnosticLoad(at: date) {
        case .success(let state): PomodoroWidgetEntry(date: date, state: state)
        case .failure(let error): PomodoroWidgetEntry(date: date, state: .fallback, storageMessage: error.localizedDescription)
        }
    }
}

struct PomodoroWidgetView: View {
    let entry: PomodoroWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let storageMessage = entry.storageMessage {
                Label("Timer unavailable", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                Text(storageMessage).font(.caption)
                Link("Open Desk Dashboard", destination: URL(string: "standbydesk://screens")!)
                    .font(.caption.bold())
            } else {
            HStack(spacing: 6) {
                Label(
                    entry.state.phase.title,
                    systemImage: phaseSymbol
                )
                Spacer(minLength: 4)
                Text("\(entry.state.focusMinutes)/\(entry.state.breakMinutes)")
                    .monospacedDigit()
                    .accessibilityLabel(
                        "\(entry.state.focusMinutes) minutes focus, \(entry.state.breakMinutes) minutes break"
                    )
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.84))

            Spacer(minLength: 0)

            timerText
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.65)
                .lineLimit(1)
                .monospacedDigit()
                .invalidatableContent()

            HStack(spacing: 8) {
                Button(intent: TogglePomodoroIntent()) {
                    Label(toggleTitle, systemImage: toggleSymbol)
                        .labelStyle(.iconOnly)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white.opacity(0.24))
                .accessibilityLabel(toggleTitle)

                Button(intent: ResetPomodoroIntent()) {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .labelStyle(.iconOnly)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .accessibilityLabel("Reset timer")

                Button(intent: SkipPomodoroIntent()) {
                    Label("Skip", systemImage: "forward.end.fill")
                        .labelStyle(.iconOnly)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .accessibilityLabel("Skip interval")
            }
            }
        }
        .foregroundStyle(.white)
        .widgetAccentable()
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: phaseColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    @ViewBuilder
    private var timerText: some View {
        if entry.state.status == .running, let endDate = entry.state.endDate, endDate > entry.date {
            Text(timerInterval: entry.date...endDate, countsDown: true)
        } else {
            Text(formattedRemaining)
        }
    }

    private var formattedRemaining: String {
        let seconds = entry.state.resolvedRemainingSeconds(at: entry.date)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private var toggleTitle: String {
        switch entry.state.status {
        case .idle: "Start"
        case .running: "Pause"
        case .paused: "Resume"
        }
    }

    private var toggleSymbol: String {
        entry.state.status == .running ? "pause.fill" : "play.fill"
    }

    private var phaseSymbol: String {
        switch entry.state.phase {
        case .work: "brain.head.profile"
        case .breakTime: "cup.and.saucer"
        case .longBreak: "bed.double.fill"
        }
    }

    private var phaseColors: [Color] {
        switch entry.state.phase {
        case .work: [Color(red: 0.30, green: 0.07, blue: 0.06), .black]
        case .breakTime: [Color(red: 0.015, green: 0.15, blue: 0.15), .black]
        case .longBreak: [Color(red: 0.08, green: 0.06, blue: 0.23), .black]
        }
    }
}

struct StandbyDeskDashboardPomodoroWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetIdentifiers.pomodoro, provider: PomodoroWidgetProvider()) { entry in
            PomodoroWidgetView(entry: entry)
        }
        .configurationDisplayName("Pomodoro")
        .description("Run custom focus cycles, long breaks, and skip controls.")
        .supportedFamilies([.systemSmall])
    }
}
