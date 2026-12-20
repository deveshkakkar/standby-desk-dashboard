import Observation
import SwiftUI
import UIKit
import WidgetKit

@MainActor
@Observable
final class IntegrationCenterViewModel {
    private(set) var reminders: [DeskReminderItem] = []
    private(set) var remindersState: IntegrationAuthorizationState
    private(set) var healthState: IntegrationAuthorizationState
    private(set) var healthWaterMilliliters: Double?
    private(set) var weatherState: IntegrationAuthorizationState
    private(set) var weather: DeskWeatherSummary?
    private(set) var isDeskSessionActive: Bool
    private(set) var isLoading = false
    private(set) var message: String?

    var selectedDurationHours = 4

    private let remindersService: any RemindersIntegrating
    private let healthService: any HealthWaterIntegrating
    private let weatherService: any DeskWeatherIntegrating
    private let deskSessionController: any DeskSessionControlling

    init(
        remindersService: any RemindersIntegrating = EventKitRemindersService(),
        healthService: any HealthWaterIntegrating = HealthKitWaterService(),
        weatherService: any DeskWeatherIntegrating = LiveDeskWeatherService(),
        deskSessionController: any DeskSessionControlling = LiveDeskSessionController()
    ) {
        self.remindersService = remindersService
        self.healthService = healthService
        self.weatherService = weatherService
        self.deskSessionController = deskSessionController
        remindersState = remindersService.authorizationState
        healthState = healthService.authorizationState
        weatherState = weatherService.authorizationState
        weather = weatherService.cachedSummary()
        isDeskSessionActive = deskSessionController.isActive
    }

    func refreshExistingAccess() async {
        remindersState = remindersService.authorizationState
        healthState = healthService.authorizationState
        weatherState = weatherService.authorizationState
        isDeskSessionActive = deskSessionController.isActive
        weather = weatherService.cachedSummary()

        if remindersState == .authorized {
            await loadReminders()
        } else {
            reminders = []
        }
        if healthState == .authorized {
            await loadHealthWater()
        } else {
            healthWaterMilliliters = nil
        }
    }

    func requestRemindersAccess() async {
        await run {
            let granted = try await remindersService.requestAccess()
            remindersState = remindersService.authorizationState
            guard granted, remindersState == .authorized else {
                reminders = []
                message = "Reminders access was not granted. You can change access in Settings."
                return
            }
            reminders = try await remindersService.incompleteReminders()
            message = "Reminders are connected."
        } errorMessage: { IntegrationUserMessage.reminders(for: $0) }
    }

    func completeReminder(_ reminder: DeskReminderItem) async {
        await run {
            try remindersService.complete(id: reminder.id)
            reminders = try await remindersService.incompleteReminders()
            message = "Completed \(reminder.title)."
        } errorMessage: { IntegrationUserMessage.reminders(for: $0) }
    }

    func requestHealthAccess() async {
        await run {
            try await healthService.requestAccess()
            healthState = healthService.authorizationState
            guard healthState == .authorized else {
                healthWaterMilliliters = nil
                message = "Health access was not granted. Water logging still works locally."
                return
            }
            healthWaterMilliliters = try await healthService.todayTotalMilliliters()
            message = "Health water sync is connected."
        } errorMessage: { IntegrationUserMessage.health(for: $0) }
    }

    func logWater() async {
        await run {
            let result = try await IntegratedWaterLogger(healthService: healthService).log(
                milliliters: 250
            )
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.waterGoal)
            switch result {
            case .mirrored:
                message = "Logged 250 mL locally and in Health."
                healthWaterMilliliters = try? await healthService.todayTotalMilliliters()
            case .localOnly:
                message = "Logged 250 mL locally. Connect Health to mirror future logs."
            case .healthWriteFailed:
                message = "Logged 250 mL locally. Health could not be updated. Your local log was saved."
            }
        } errorMessage: { IntegrationUserMessage.health(for: $0) }
    }

    func refreshWeather() async {
        await run {
            weather = try await weatherService.refresh()
            weatherState = weatherService.authorizationState
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.weather)
            message = "Weather refreshed."
        } errorMessage: { IntegrationUserMessage.weather(for: $0) }
    }

    func startDeskSession() async {
        await run {
            try await deskSessionController.start(
                title: "Desk Session",
                duration: TimeInterval(selectedDurationHours * 60 * 60),
                weatherSummary: weather.map(\.activitySummary) ?? "Weather not loaded",
                nextReminderTitle: reminders.first?.title ?? "No incomplete reminders",
                waterSummary: healthWaterMilliliters.map {
                    "\($0.formatted(.number.precision(.fractionLength(0)))) mL today"
                } ?? "Use Water Goal to log water"
            )
            isDeskSessionActive = true
            message = "Desk Session started. Tap its StandBy Live Activity to expand it."
        } errorMessage: { IntegrationUserMessage.liveActivity(for: $0) }
    }

    func endDeskSession() async {
        await deskSessionController.end()
        isDeskSessionActive = false
        message = "Desk Session ended."
    }

    private func loadReminders() async {
        do {
            let loaded = try await remindersService.incompleteReminders()
            remindersState = remindersService.authorizationState
            reminders = remindersState == .authorized ? loaded : []
        } catch {
            reminders = []
            remindersState = remindersService.authorizationState
            message = IntegrationUserMessage.reminders(for: error)
        }
    }

    private func loadHealthWater() async {
        do {
            let loaded = try await healthService.todayTotalMilliliters()
            healthState = healthService.authorizationState
            healthWaterMilliliters = healthState == .authorized ? loaded : nil
        } catch {
            healthWaterMilliliters = nil
            healthState = healthService.authorizationState
            message = IntegrationUserMessage.health(for: error)
        }
    }

    private func run(
        operation: () async throws -> Void,
        errorMessage: (Error) -> String
    ) async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await operation()
        } catch is CancellationError {
            return
        } catch {
            message = errorMessage(error)
        }
    }
}

struct IntegrationCenterView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var model: IntegrationCenterViewModel

    private var surface: HorizonSurface { HorizonSurface(scheme: colorScheme) }

    init(model: IntegrationCenterViewModel = IntegrationCenterViewModel()) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            List {
                deskSessionSection
                remindersSection
                healthSection
                weatherSection
                shortcutsSection
                if let message = model.message {
                    Section {
                        Label(message, systemImage: "info.circle")
                            .accessibilityIdentifier("integration-feedback")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(surface.background)
            .navigationTitle("Integrations")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ReleaseGuideButton()
                }
            }
            .accessibilityIdentifier("integration-center")
            .task { await model.refreshExistingAccess() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await model.refreshExistingAccess() }
                }
            }
            .disabled(model.isLoading)
        }
    }

    private var deskSessionSection: some View {
        Section {
            Label("Desk Session Live Activity", systemImage: "rectangle.inset.filled.and.person.filled")
                .font(.headline)
            Text("Start a timed session that you can expand in StandBy.")
                .font(.subheadline)
            Picker("Duration", selection: $model.selectedDurationHours) {
                Text("2 hr").tag(2)
                Text("4 hr").tag(4)
                Text("8 hr").tag(8)
            }
            .pickerStyle(.segmented)
            if model.isDeskSessionActive {
                Button("End Desk Session", role: .destructive) {
                    Task { await model.endDeskSession() }
                }
                .accessibilityIdentifier("end-desk-session")
            } else {
                Button("Start Desk Session") {
                    Task { await model.startDeskSession() }
                }
                .buttonStyle(.borderedProminent)
                .tint(surface.accent)
                .accessibilityIdentifier("start-desk-session")
            }
            Text("This is a Live Activity, not a replacement for Apple’s permanent StandBy clock. It ends after at most eight hours.")
                .font(.footnote)
        } header: { Text("Full-screen StandBy") }
    }

    private var remindersSection: some View {
        Section {
            integrationStatusLabel(model.remindersState)
            if model.remindersState == .authorized {
                if model.reminders.isEmpty {
                    Text("No incomplete reminders.")
                } else {
                    ForEach(model.reminders) { reminder in
                        Button {
                            Task { await model.completeReminder(reminder) }
                        } label: {
                            Label(reminder.title, systemImage: "circle")
                        }
                        .accessibilityLabel("Complete \(reminder.title)")
                    }
                }
            } else if model.remindersState == .notDetermined {
                Button("Connect Reminders") {
                    Task { await model.requestRemindersAccess() }
                }
                .accessibilityIdentifier("connect-reminders")
            } else {
                Text("Allow Reminders access in Settings to view and complete tasks.")
                    .font(.footnote)
            }
        } header: { Text("Apple Reminders") } footer: {
            Text("Connect to see incomplete tasks here and tap one to mark it complete.")
        }
    }

    private var healthSection: some View {
        Section {
            integrationStatusLabel(model.healthState)
            if let total = model.healthWaterMilliliters {
                Text("Health today: \(total.formatted(.number.precision(.fractionLength(0)))) mL")
            }
            if model.healthState == .notDetermined {
                Button("Connect Health") {
                    Task { await model.requestHealthAccess() }
                }
                .accessibilityIdentifier("connect-health")
            }
            Button("Log 250 mL") {
                Task { await model.logWater() }
            }
            .accessibilityIdentifier("integration-log-water")
            Text("Log locally every time. After authorization, the same entry is also written to Health.")
                .font(.footnote)
        } header: { Text("Health Water") }
    }

    private var weatherSection: some View {
        Section {
            integrationStatusLabel(model.weatherState)
            if let weather = model.weather {
                AttributedWeatherContent {
                    Label(weather.conciseDescription, systemImage: weather.symbolName)
                        .font(.headline)
                    Text(weather.locationName)
                    TimelineView(.periodic(from: .now, by: 60)) { context in
                        if weather.isStale(at: context.date) {
                            Label("Saved weather · refresh needed", systemImage: "clock.arrow.circlepath")
                                .font(.footnote)
                                .accessibilityIdentifier("weather-stale-status")
                        }
                    }
                    if let updatedAt = weather.updatedAt {
                        Text("Updated \(updatedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.footnote)
                    }
                    HStack {
                        ForEach(weather.hourly.prefix(3), id: \.date) { hour in
                            VStack {
                                Text(hour.date, format: .dateTime.hour())
                                Image(systemName: hour.symbolName)
                                Text("\(hour.temperatureCelsius.formatted(.number.precision(.fractionLength(0))))°")
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            Button(model.weather == nil ? "Connect Weather" : "Refresh Weather") {
                Task { await model.refreshWeather() }
            }
            .accessibilityIdentifier("refresh-weather")
            Text("Refresh only when you want to use your location. Saved weather can be shown again without a new request.")
                .font(.footnote)
        } header: { Text("Weather") }
    }

    private var shortcutsSection: some View {
        Section {
            Label("Five actions are registered", systemImage: "sparkles")
                .font(.headline)
            Text("Start Desk Session · End Desk Session · Log Water · Complete Next Reminder · Refresh Desk Widgets")
        } header: { Text("Siri & Shortcuts") } footer: {
            Text("Add these actions from the Shortcuts app, Siri, Back Tap, or the Action Button.")
        }
    }

    private func integrationStatusLabel(_ state: IntegrationAuthorizationState) -> some View {
        let value: (String, String) = switch state {
        case .authorized: ("Connected", "checkmark.circle.fill")
        case .notDetermined: ("Not connected", "circle.dashed")
        case .denied: ("Access denied", "xmark.circle")
        case .restricted: ("Access restricted", "lock.circle")
        case .unavailable: ("Unavailable", "exclamationmark.triangle")
        }
        return Label(value.0, systemImage: value.1)
            .foregroundStyle(state == .authorized ? surface.accent : surface.secondary)
    }
}

struct IntegrationCenterView_Previews: PreviewProvider {
    static var previews: some View {
        IntegrationCenterView()
    }
}

@MainActor
private struct AttributedWeatherContent<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var assets = DeskWeatherAttributionStore().load()
    @State private var isLoading = false
    @State private var failed = false
    let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let assets,
               let image = UIImage(data: colorScheme == .dark ? assets.lightMark : assets.darkMark) {
                content
                HStack {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 110, height: 24)
                        .accessibilityLabel("Apple Weather")
                    Spacer()
                    Link("Data sources", destination: assets.legalURL)
                        .frame(minHeight: 44)
                        .accessibilityLabel("Apple Weather data sources")
                }
            } else if failed {
                Text("Weather attribution could not be loaded. Connect to the internet and try again to view the saved weather.")
                    .font(.footnote)
                Button("Retry Weather Attribution") { Task { await load() } }
            } else {
                ProgressView("Preparing weather attribution")
            }
        }
        .task { if assets == nil { await load() } }
    }

    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        failed = false
        defer { isLoading = false }
        do { assets = try await DeskWeatherAttributionStore().refresh() }
        catch { failed = true }
    }
}
