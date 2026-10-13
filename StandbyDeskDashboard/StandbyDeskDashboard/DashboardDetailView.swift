import SwiftUI
import UIKit
import WidgetKit

struct DashboardDetailView: View {
    private enum WidgetStatus {
        case publishing
        case ready
        case failed
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var isConfirmingDeletion = false
    @State private var deletionErrorMessage: String?
    @State private var widgetStatus = WidgetStatus.publishing
    @State private var draftName: String
    @State private var selectedTimeZone: DashboardClockTimeZone
    @State private var selectedStyle: DeskScreenStyle
    @State private var selectedTheme: DeskScreenTheme
    @State private var showsSeconds: Bool
    @State private var showsDate: Bool
    @State private var caption: String
    @State private var isPresentingScreen = false
    @State private var operationMessage: String?

    let dashboard: Dashboard
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing
    private let pendingDeletionStore = PendingClockSnapshotDeletionStore()
    private let pendingPublicationStore = PendingClockSnapshotPublicationStore()

    init(
        dashboard: Dashboard,
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.dashboard = dashboard
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
        _draftName = State(initialValue: dashboard.name)
        _selectedTimeZone = State(initialValue: dashboard.clockTimeZone)
        _selectedStyle = State(initialValue: dashboard.screenStyle)
        _selectedTheme = State(initialValue: dashboard.screenTheme)
        _showsSeconds = State(initialValue: dashboard.showsSeconds)
        _showsDate = State(initialValue: dashboard.showsDate)
        _caption = State(initialValue: dashboard.screenCaptionText)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                clockPreview
                launchScreenControl
                dashboardControls
                standbyInstructions
            }
            .padding()
        }
        .navigationTitle(dashboard.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button("Delete Screen", systemImage: "trash", role: .destructive) {
                    isConfirmingDeletion = true
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: dismiss.callAsFunction)
            }
        }
        .confirmationDialog(
            "Delete this screen?",
            isPresented: $isConfirmingDeletion,
            titleVisibility: .visible
        ) {
            Button("Delete Screen", role: .destructive, action: deleteDashboard)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the foreground screen and its saved widget snapshot.")
        }
        .alert("Couldn’t Delete Screen", isPresented: deletionErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deletionErrorMessage ?? "Try again.")
        }
        .fullScreenCover(isPresented: $isPresentingScreen) {
            ForegroundDeskScreenView(configuration: draftConfiguration)
        }
    }

    private var clockPreview: some View {
        DeskScreenCanvas(configuration: draftConfiguration, isPreview: true)
            .frame(maxWidth: .infinity, minHeight: 220)
            .clipShape(.rect(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .stroke(.white.opacity(0.14), lineWidth: 1)
            }
            .accessibilityIdentifier("desk-screen-preview")
    }

    private var launchScreenControl: some View {
        Button {
            isPresentingScreen = true
        } label: {
            Label("Launch Full-Screen Desk Mode", systemImage: "arrow.up.left.and.arrow.down.right")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .accessibilityIdentifier("launch-full-screen-desk-mode")
    }

    private var widgetStatusCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: widgetStatusSymbol)
                .foregroundStyle(widgetStatusColor)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(widgetStatusTitle)
                    .font(.headline)

                Text(widgetStatusMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if widgetStatus == .failed {
                    Button("Try Again", action: publishWidgetSnapshot)
                        .buttonStyle(.bordered)
                        .padding(.top, 4)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private var standbyInstructions: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Use as a desk clock")
                .font(.title2.bold())

            instruction(number: 1, text: "Launch the screen, then rotate your iPhone to landscape.")
            instruction(number: 2, text: "Connect power for a longer desk or nightstand session.")
            instruction(number: 3, text: "Optionally create a Charger automation in Shortcuts that opens standbydesk://screens.")

            Label(
                "This is a foreground app screen, not a replacement for Apple’s native StandBy clock faces. Auto-lock returns to normal when you exit.",
                systemImage: "info.circle"
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private var dashboardControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Screen Configuration")
                .font(.title2.bold())

            TextField("Screen Name", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words)

            Picker("Style", selection: $selectedStyle) {
                ForEach(DeskScreenStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }

            Picker("Theme", selection: $selectedTheme) {
                ForEach(DeskScreenTheme.allCases) { theme in
                    Text(theme.title).tag(theme)
                }
            }
            .pickerStyle(.segmented)

            Picker("Clock Time Zone", selection: $selectedTimeZone) {
                ForEach(DashboardClockTimeZone.allCases) { timeZone in
                    Text(timeZone.title).tag(timeZone)
                }
            }
            .pickerStyle(.segmented)

            Toggle("Show Seconds", isOn: $showsSeconds)
            Toggle("Show Date", isOn: $showsDate)

            TextField("Caption", text: $caption, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...3)

            Button("Save Screen", systemImage: "checkmark", action: saveDashboardSettings)
                .buttonStyle(.borderedProminent)
                .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            HStack {
                Button(
                    dashboard.pinned ? "Unpin Screen" : "Pin Screen",
                    systemImage: dashboard.pinned ? "pin.slash" : "pin",
                    action: togglePin
                )
                .buttonStyle(.bordered)

                Button("Duplicate", systemImage: "plus.square.on.square", action: duplicateDashboard)
                    .buttonStyle(.bordered)
            }

            Label(selectedStyle.summary, systemImage: selectedStyle.systemImage)
                .font(.footnote)
                .foregroundStyle(.secondary)

            if let operationMessage {
                Text(operationMessage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func instruction(number: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number, format: .number)
                .font(.headline)
                .frame(width: 28, height: 28)
                .background(.tint, in: Circle())
                .foregroundStyle(.white)
                .accessibilityHidden(true)

            Text(text)
                .font(.body)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(number). \(text)")
    }

    private var widgetStatusSymbol: String {
        switch widgetStatus {
        case .publishing: "arrow.triangle.2.circlepath"
        case .ready: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private var widgetStatusColor: Color {
        switch widgetStatus {
        case .publishing: .secondary
        case .ready: .green
        case .failed: .orange
        }
    }

    private var widgetStatusTitle: String {
        switch widgetStatus {
        case .publishing: "Preparing widget data"
        case .ready: "Ready for the widget gallery"
        case .failed: "Widget data needs attention"
        }
    }

    private var widgetStatusMessage: String {
        switch widgetStatus {
        case .publishing:
            "Saving the latest clock snapshot."
        case .ready:
            "Desk Clock can use this screen’s name and timezone after you configure the widget."
        case .failed:
            "The screen is saved, but the shared widget snapshot could not be updated. Check the App Group capability and try again."
        }
    }

    private func publishWidgetSnapshot() {
        widgetStatus = .publishing

        do {
            try widgetSnapshotPublisher.publish(dashboard: dashboard)
            widgetStatus = .ready
        } catch {
            widgetStatus = .failed
        }
    }

    private func saveDashboardSettings() {
        let trimmedName = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            return
        }

        dashboard.name = trimmedName
        dashboard.timeZoneIdentifier = selectedTimeZone.storedIdentifier
        dashboard.screenStyleRawValue = selectedStyle.rawValue
        dashboard.screenThemeRawValue = selectedTheme.rawValue
        dashboard.screenShowsSeconds = showsSeconds
        dashboard.screenShowsDate = showsDate
        dashboard.screenCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            try modelContext.save()
            operationMessage = "Screen settings saved."
        } catch {
            modelContext.rollback()
            operationMessage = "Settings could not be saved."
            return
        }

    }

    private func togglePin() {
        dashboard.isPinned = !dashboard.pinned

        do {
            try modelContext.save()
            operationMessage = dashboard.pinned
                ? "Screen pinned to the top."
                : "Screen unpinned."
        } catch {
            modelContext.rollback()
            operationMessage = "The pin could not be updated."
        }
    }

    private func duplicateDashboard() {
        let duplicate = DashboardFactory().duplicate(dashboard)
        modelContext.insert(duplicate)

        do {
            try modelContext.save()
            operationMessage = "Created \(duplicate.name)."
        } catch {
            modelContext.rollback()
            operationMessage = "The screen could not be duplicated."
            return
        }

    }

    private var deletionErrorBinding: Binding<Bool> {
        Binding(
            get: { deletionErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    deletionErrorMessage = nil
                }
            }
        )
    }

    private func deleteDashboard() {
        var newlyRecordedTombstone: UUID?
        var snapshotWasRemoved = false
        do {
            try widgetSnapshotPublisher.remove(dashboard: dashboard)
            snapshotWasRemoved = true
        } catch {
            if let identifier = dashboard.id,
               pendingDeletionStore.record(identifier) {
                newlyRecordedTombstone = identifier
            }
        }
        modelContext.delete(dashboard)

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            if let newlyRecordedTombstone {
                pendingDeletionStore.clear(newlyRecordedTombstone)
            }
            if snapshotWasRemoved {
                do {
                    try widgetSnapshotPublisher.publish(dashboard: dashboard)
                } catch {
                    if let identifier = dashboard.id {
                        pendingPublicationStore.record(identifier)
                    }
                }
            }
            deletionErrorMessage = "The screen is still available. Try deleting it again."
            return
        }
        dismiss()
    }

    private var draftConfiguration: DeskScreenConfiguration {
        DeskScreenConfiguration(
            name: draftName,
            style: selectedStyle,
            theme: selectedTheme,
            timeZone: selectedTimeZone,
            showsSeconds: showsSeconds,
            showsDate: showsDate,
            caption: caption
        )
    }
}

struct DeskScreenConfiguration: Equatable, Sendable {
    let name: String
    let style: DeskScreenStyle
    let theme: DeskScreenTheme
    let timeZone: DashboardClockTimeZone
    let showsSeconds: Bool
    let showsDate: Bool
    let caption: String

    init(
        name: String,
        style: DeskScreenStyle,
        theme: DeskScreenTheme,
        timeZone: DashboardClockTimeZone,
        showsSeconds: Bool,
        showsDate: Bool,
        caption: String
    ) {
        self.name = name
        self.style = style
        self.theme = theme
        self.timeZone = timeZone
        self.showsSeconds = showsSeconds
        self.showsDate = showsDate
        self.caption = caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? style.defaultCaption
            : caption.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init(dashboard: Dashboard) {
        self.init(
            name: dashboard.name,
            style: dashboard.screenStyle,
            theme: dashboard.screenTheme,
            timeZone: dashboard.clockTimeZone,
            showsSeconds: dashboard.showsSeconds,
            showsDate: dashboard.showsDate,
            caption: dashboard.screenCaptionText
        )
    }

    var resolvedTimeZone: TimeZone {
        switch timeZone {
        case .local: .autoupdatingCurrent
        case .utc: TimeZone(secondsFromGMT: 0) ?? .gmt
        }
    }
}

struct DeskScreenCanvas: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let configuration: DeskScreenConfiguration
    let isPreview: Bool
    var pomodoroState: PomodoroWidgetState?

    init(
        configuration: DeskScreenConfiguration,
        isPreview: Bool,
        pomodoroState: PomodoroWidgetState? = nil
    ) {
        self.configuration = configuration
        self.isPreview = isPreview
        self.pomodoroState = pomodoroState
    }

    var body: some View {
        TimelineView(
            .periodic(from: .now, by: configuration.showsSeconds ? 1 : 60)
        ) { context in
            ZStack {
                LinearGradient(
                    colors: configuration.theme.backgroundColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                screenContent(at: context.date)
                    .padding(isPreview ? 18 : 32)
            }
            .foregroundStyle(configuration.theme.foregroundColor)
        }
    }

    @ViewBuilder
    private func screenContent(at date: Date) -> some View {
        switch configuration.style {
        case .flipClock:
            flipClock(at: date)
        case .minimal:
            minimalClock(at: date)
        case .focus:
            focusScreen(at: date)
        }
    }

    private func flipClock(at date: Date) -> some View {
        VStack(spacing: isPreview ? 10 : 20) {
            HStack(spacing: isPreview ? 8 : 16) {
                flipPanel(twoDigit(component: .hour, from: date))
                flipPanel(twoDigit(component: .minute, from: date))
                if configuration.showsSeconds {
                    flipPanel(twoDigit(component: .second, from: date))
                }
            }

            if configuration.showsDate {
                Text(dateString(date))
                    .font(isPreview ? .caption : .title3)
            }

            Text(configuration.caption)
                .font(isPreview ? .caption2 : .headline)
                .foregroundStyle(configuration.theme.secondaryColor)
                .lineLimit(1)
        }
    }

    private func flipPanel(_ value: String) -> some View {
        ZStack {
            Text(value)
                .id(value)
                .font(.system(size: isPreview ? 48 : 112, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.55)
                .transition(
                    reduceMotion
                        ? .identity
                        : .asymmetric(
                            insertion: .modifier(
                                active: FlipCardRotationModifier(angle: -90),
                                identity: FlipCardRotationModifier(angle: 0)
                            ),
                            removal: .modifier(
                                active: FlipCardRotationModifier(angle: 90),
                                identity: FlipCardRotationModifier(angle: 0)
                            )
                        )
                )
        }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.48), value: value)
            .frame(maxWidth: .infinity, maxHeight: isPreview ? 105 : 220)
            .background(configuration.theme.panelColor, in: .rect(cornerRadius: isPreview ? 14 : 28))
            .overlay {
                Rectangle()
                    .fill(.black.opacity(0.24))
                    .frame(height: 1)
            }
    }

    private func minimalClock(at date: Date) -> some View {
        VStack(spacing: isPreview ? 8 : 18) {
            Text(timeString(date))
                .font(.system(size: isPreview ? 54 : 132, weight: .light, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText())

            if configuration.showsDate {
                Text(dateString(date))
                    .font(isPreview ? .caption : .title2)
            }

            Text(configuration.caption)
                .font(isPreview ? .caption2 : .headline)
                .foregroundStyle(configuration.theme.secondaryColor)
        }
    }

    private func focusScreen(at date: Date) -> some View {
        var pomodoro = pomodoroState ?? PomodoroWidgetStateStore().load(at: date)
        pomodoro.reconcile(at: date)
        return HStack(spacing: isPreview ? 16 : 42) {
            VStack(alignment: .leading, spacing: isPreview ? 6 : 14) {
                Text(timeString(date))
                    .font(.system(size: isPreview ? 42 : 104, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                if configuration.showsDate {
                    Text(dateString(date))
                        .font(isPreview ? .caption : .title3)
                }
                Text(configuration.caption)
                    .font(isPreview ? .caption2 : .headline)
                    .foregroundStyle(configuration.theme.secondaryColor)
            }

            Spacer(minLength: 0)

            VStack(spacing: isPreview ? 6 : 12) {
                Image(systemName: pomodoro.phase == .work ? "brain.head.profile" : "cup.and.saucer.fill")
                    .font(isPreview ? .title2 : .system(size: 48))
                Text(pomodoro.phase.title.uppercased())
                    .font(isPreview ? .caption.bold() : .title3.bold())
                if pomodoro.status == .running, let endDate = pomodoro.endDate {
                    Text(endDate, style: .timer)
                        .font(.system(size: isPreview ? 28 : 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Text(durationString(pomodoro.resolvedRemainingSeconds(at: date)))
                        .font(.system(size: isPreview ? 28 : 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: isPreview ? 130 : 300)
            .padding(isPreview ? 12 : 24)
            .background(configuration.theme.panelColor, in: .rect(cornerRadius: isPreview ? 16 : 30))
        }
    }

    private func twoDigit(component: Calendar.Component, from date: Date) -> String {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = configuration.resolvedTimeZone
        return String(format: "%02d", calendar.component(component, from: date))
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate(configuration.showsSeconds ? "jmmss" : "jmm")
        return formatter.string(from: date)
    }

    private func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return formatter.string(from: date)
    }

    private func durationString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", max(seconds, 0) / 60, max(seconds, 0) % 60)
    }
}

private struct FlipCardRotationModifier: ViewModifier {
    let angle: Double

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(
                .degrees(angle),
                axis: (x: 1, y: 0, z: 0),
                anchor: angle < 0 ? .bottom : .top,
                perspective: 0.62
            )
            .opacity(abs(angle) >= 89 ? 0.15 : 1)
    }
}

struct ForegroundDeskScreenView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var previousIdleTimerDisabled = false
    @State private var pomodoroState = PomodoroWidgetStateStore().load()

    let configuration: DeskScreenConfiguration

    init(configuration: DeskScreenConfiguration) {
        self.configuration = configuration
    }

    init(dashboard: Dashboard) {
        configuration = DeskScreenConfiguration(dashboard: dashboard)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                DeskScreenCanvas(
                    configuration: configuration,
                    isPreview: false,
                    pomodoroState: pomodoroState
                )
                    .accessibilityIdentifier("foreground-desk-screen")

                if configuration.style == .focus {
                    VStack {
                        Spacer()
                        focusControls
                            .padding(.bottom, 24)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 48, height: 48)
                        .background(.black.opacity(0.36), in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .padding(20)
                .accessibilityLabel("Exit desk screen")
                .accessibilityIdentifier("exit-desk-screen")

                if geometry.size.height > geometry.size.width {
                    VStack {
                        Spacer()
                        Label("Rotate iPhone to landscape", systemImage: "iphone.gen3.rotate")
                            .font(.headline)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(.black.opacity(0.72), in: Capsule())
                            .foregroundStyle(.white)
                            .padding(.bottom, 28)
                    }
                    .frame(maxWidth: .infinity)
                    .allowsHitTesting(false)
                }
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            previousIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
            pomodoroState = PomodoroWidgetStateStore().load()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = previousIdleTimerDisabled
        }
    }

    private var focusControls: some View {
        HStack(spacing: 14) {
            Button(action: toggleFocusTimer) {
                Label(focusToggleTitle, systemImage: pomodoroState.status == .running ? "pause.fill" : "play.fill")
            }
            .accessibilityIdentifier("foreground-focus-toggle")
            .accessibilityValue(pomodoroState.status.rawValue)

            Button(action: resetFocusTimer) {
                Label("Reset", systemImage: "arrow.counterclockwise")
            }
            .accessibilityIdentifier("foreground-focus-reset")
        }
        .buttonStyle(.borderedProminent)
        .tint(.black.opacity(0.58))
        .foregroundStyle(.white)
    }

    private var focusToggleTitle: String {
        switch pomodoroState.status {
        case .idle: "Start Focus"
        case .running: "Pause Focus"
        case .paused: "Resume Focus"
        }
    }

    private func toggleFocusTimer() {
        var updated = pomodoroState
        updated.toggle(at: .now)
        try? PomodoroWidgetStateStore().save(updated)
        pomodoroState = updated
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
    }

    private func resetFocusTimer() {
        var updated = pomodoroState
        updated.reset()
        try? PomodoroWidgetStateStore().save(updated)
        pomodoroState = updated
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
    }
}

private extension DeskScreenTheme {
    var backgroundColors: [Color] {
        switch self {
        case .midnight: [Color(red: 0.015, green: 0.035, blue: 0.10), .black]
        case .sunset: [Color(red: 0.30, green: 0.06, blue: 0.10), Color(red: 0.95, green: 0.32, blue: 0.12)]
        case .monochrome: [Color(white: 0.12), .black]
        }
    }

    var foregroundColor: Color {
        switch self {
        case .midnight: .cyan
        case .sunset: .white
        case .monochrome: .white
        }
    }

    var secondaryColor: Color {
        switch self {
        case .midnight: .cyan.opacity(0.72)
        case .sunset: .white.opacity(0.8)
        case .monochrome: .white.opacity(0.65)
        }
    }

    var panelColor: Color {
        switch self {
        case .midnight: Color(red: 0.03, green: 0.09, blue: 0.18)
        case .sunset: .black.opacity(0.28)
        case .monochrome: Color(white: 0.20)
        }
    }
}

struct DashboardDetailView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            DashboardDetailView(dashboard: Dashboard(name: "Deep Work"))
        }
    }
}
