import Combine
import SwiftUI
import UIKit
import WidgetKit

struct DashboardDetailView: View {
    private enum PickerDimension: String, Identifiable {
        case layout
        case background
        case details

        var id: String { rawValue }

        var title: String {
            switch self {
            case .layout: "Layout"
            case .background: "Background"
            case .details: "Details"
            }
        }
    }

    private enum WidgetStatus {
        case publishing
        case ready
        case failed
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var isNameFocused: Bool
    @State private var isConfirmingDeletion = false
    @State private var deletionErrorMessage: String?
    @State private var widgetStatus = WidgetStatus.publishing
    @State private var draftName: String
    @State private var selectedTimeZone: DashboardClockTimeZone
    @State private var selectedStyle: DeskScreenStyle
    @State private var selectedTheme: DeskScreenTheme
    @State private var selectedTimeFormat: DeskScreenTimeFormat
    @State private var showsSeconds: Bool
    @State private var showsDate: Bool
    @State private var showsCaption: Bool
    @State private var adjacentMinutes: Bool
    @State private var burnInProtectionEnabled: Bool
    @State private var dimLevel: Double
    @State private var caption: String
    @State private var focusMinutes: Int
    @State private var breakMinutes: Int
    @State private var autoStartsNextInterval: Bool
    @State private var longBreakMinutes: Int
    @State private var focusRoundsBeforeLongBreak: Int
    @State private var isPresentingScreen = false
    @State private var operationMessage: String?
    @State private var activePicker: PickerDimension?
    @State private var pickerStyle: DeskScreenStyle
    @State private var pickerTheme: DeskScreenTheme
    @State private var pickerShowsCaption: Bool
    @State private var pickerAdjacentMinutes: Bool

    let dashboard: Dashboard
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing
    private let pendingDeletionStore = PendingClockSnapshotDeletionStore()
    private let pendingPublicationStore = PendingClockSnapshotPublicationStore()
    @State private var previewSampleDate = Date.now

    init(
        dashboard: Dashboard,
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        let pomodoroState = PomodoroWidgetStateStore().load()
        self.dashboard = dashboard
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
        _draftName = State(initialValue: dashboard.name)
        _selectedTimeZone = State(initialValue: dashboard.clockTimeZone)
        _selectedStyle = State(initialValue: dashboard.screenStyle)
        _selectedTheme = State(initialValue: dashboard.screenTheme)
        _selectedTimeFormat = State(initialValue: dashboard.screenTimeFormat)
        _showsSeconds = State(initialValue: dashboard.showsSeconds)
        _showsDate = State(initialValue: dashboard.showsDate)
        _showsCaption = State(initialValue: dashboard.screenShowsCaption ?? true)
        _adjacentMinutes = State(initialValue: dashboard.screenAdjacentMinutes ?? false)
        _burnInProtectionEnabled = State(initialValue: dashboard.burnInProtectionEnabled)
        _dimLevel = State(initialValue: dashboard.dimLevel)
        _caption = State(initialValue: dashboard.screenCaptionText)
        _focusMinutes = State(initialValue: pomodoroState.focusMinutes)
        _breakMinutes = State(initialValue: pomodoroState.breakMinutes)
        _autoStartsNextInterval = State(initialValue: pomodoroState.autoStartNextInterval)
        _longBreakMinutes = State(initialValue: pomodoroState.longBreakMinutes)
        _focusRoundsBeforeLongBreak = State(initialValue: pomodoroState.focusSessionsBeforeLongBreak)
        _pickerStyle = State(initialValue: dashboard.screenStyle)
        _pickerTheme = State(initialValue: dashboard.screenTheme)
        _pickerShowsCaption = State(initialValue: dashboard.screenShowsCaption ?? true)
        _pickerAdjacentMinutes = State(initialValue: dashboard.screenAdjacentMinutes ?? false)
    }

    var body: some View {
        GeometryReader { geometry in
            if verticalSizeClass == .compact {
                HStack(alignment: .top, spacing: 20) {
                    VStack(spacing: 14) {
                        clockPreview
                        launchScreenControl
                    }
                    .frame(maxWidth: .infinity)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            dashboardControls
                            standbyInstructions
                        }
                        .padding(.vertical)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding()
            } else {
                VStack(spacing: 12) {
                    clockPreview
                        .frame(maxHeight: geometry.size.height * 0.30)
                        .padding(.horizontal)
                    launchScreenControl.padding(.horizontal)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            dashboardControls
                            standbyInstructions
                        }
                        .padding()
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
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
        .sheet(item: $activePicker) { dimension in
            pickerSheet(for: dimension)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var clockPreview: some View {
        DeskScreenCanvas(configuration: draftConfiguration, isPreview: true)
            .aspectRatio(1.9, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .stroke(.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
            .accessibilityIdentifier("desk-screen-preview")
    }

    private var launchScreenControl: some View {
        Button {
            isPresentingScreen = true
        } label: {
            Label("Full-screen preview", systemImage: "arrow.up.left.and.arrow.down.right")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(.indigo)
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

            configurationCard(title: "Presentation", systemImage: selectedStyle.systemImage) {
                TextField("Screen Name", text: $draftName)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .focused($isNameFocused)
                    .submitLabel(.done)
                    .onSubmit { isNameFocused = false }

                Label(selectedStyle.summary, systemImage: "sparkles")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            configurationCard(title: "Appearance", systemImage: "paintpalette") {
                editorRow("Layout", value: selectedStyle.title, systemImage: selectedStyle.systemImage) {
                    openPicker(.layout)
                }

                editorRow("Background", value: selectedTheme.title, systemImage: "paintpalette") {
                    openPicker(.background)
                }

                editorRow(
                    "Details",
                    value: showsCaption ? "Caption on" : "Caption off",
                    systemImage: "text.alignleft"
                ) {
                    openPicker(.details)
                }

                Picker("Clock Time Zone", selection: $selectedTimeZone) {
                    ForEach(DashboardClockTimeZone.allCases) { timeZone in
                        Text(timeZone.title).tag(timeZone)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Time Format", selection: $selectedTimeFormat) {
                    ForEach(DeskScreenTimeFormat.allCases) { format in
                        Text(format.title).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("time-format-picker")

                Toggle("Show Seconds", isOn: $showsSeconds)
                Toggle("Show Date", isOn: $showsDate)
                Toggle("Show Caption", isOn: $showsCaption)
                    .accessibilityIdentifier("show-caption-toggle")

                if selectedStyle == .minimal {
                    Toggle("Adjacent Minutes", isOn: $adjacentMinutes)
                        .accessibilityIdentifier("adjacent-minutes-toggle")
                    Text("Seconds take priority in a crowded Minimal face; adjacent minutes never change the saved seconds setting.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Toggle("Burn-in Protection", isOn: $burnInProtectionEnabled)
                    .accessibilityIdentifier("burn-in-protection-toggle")

                if burnInProtectionEnabled {
                    Label(
                        "Moves foreground content a few points each minute to reduce static pixels.",
                        systemImage: "move.3d"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Night Dimmer")
                        Spacer()
                        Text(dimLevel, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }

                    Slider(value: $dimLevel, in: 0...0.75, step: 0.05)
                        .accessibilityLabel("Night Dimmer")
                        .accessibilityValue(
                            Text(dimLevel, format: .percent.precision(.fractionLength(0)))
                        )
                        .accessibilityIdentifier("night-dimmer-slider")
                }

                TextField("Caption", text: $caption, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...3)
            }

            if selectedStyle == .focus {
                configurationCard(title: "Focus Intervals", systemImage: "timer") {
                    intervalStepper(
                        title: "Focus Length",
                        value: $focusMinutes,
                        range: 5...120,
                        step: 5,
                        accessibilityIdentifier: "focus-duration-stepper"
                    )

                    Divider()

                    intervalStepper(
                        title: "Break Length",
                        value: $breakMinutes,
                        range: 1...60,
                        step: 1,
                        accessibilityIdentifier: "break-duration-stepper"
                    )

                    Divider()

                    Toggle("Auto-start Next Interval", isOn: $autoStartsNextInterval)
                        .accessibilityIdentifier("auto-start-interval-toggle")

                    Divider()

                    intervalStepper(
                        title: "Long Break",
                        value: $longBreakMinutes,
                        range: 10...45,
                        step: 5,
                        accessibilityIdentifier: "long-break-duration-stepper"
                    )

                    intervalStepper(
                        title: "Long Break Every",
                        value: $focusRoundsBeforeLongBreak,
                        range: 2...6,
                        step: 1,
                        accessibilityIdentifier: "long-break-rounds-stepper",
                        unit: "rounds"
                    )

                    Label(
                        "Saving new intervals resets the current focus cycle.",
                        systemImage: "arrow.counterclockwise"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }

            Button("Save Screen", systemImage: "checkmark", action: saveDashboardSettings)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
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

            if let operationMessage {
                Text(operationMessage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func configurationCard<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        }
    }

    private func intervalStepper(
        title: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int,
        accessibilityIdentifier: String,
        unit: String = "min"
    ) -> some View {
        Stepper(value: value, in: range, step: step) {
            HStack {
                Text(title)
                Spacer()
                Text("\(value.wrappedValue) \(unit)")
                    .font(.body.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier(accessibilityIdentifier)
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

    private func editorRow(
        _ title: String,
        value: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Label(title, systemImage: systemImage)
                Spacer(minLength: 12)
                Text(value)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(value)
        .accessibilityIdentifier("edit-\(title)")
    }

    private func openPicker(_ dimension: PickerDimension) {
        previewSampleDate = .now
        pickerStyle = selectedStyle
        pickerTheme = selectedTheme
        pickerShowsCaption = showsCaption
        pickerAdjacentMinutes = adjacentMinutes
        activePicker = dimension
    }

    private func pickerSheet(for dimension: PickerDimension) -> some View {
        let layout = verticalSizeClass == .compact
            ? AnyLayout(HStackLayout(spacing: 16))
            : AnyLayout(VStackLayout(spacing: 16))
        return NavigationStack {
            layout {
                DeskScreenCanvas(configuration: pickerConfiguration, isPreview: true)
                    .aspectRatio(1.9, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 20))
                    .frame(maxWidth: .infinity, maxHeight: 220)
                    .accessibilityIdentifier("picker-live-preview")

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 12)], spacing: 12) {
                            switch dimension {
                            case .layout:
                                ForEach(DeskScreenStyle.allCases) { style in
                                    pickerChoice(
                                        preview: choiceConfiguration(style: style),
                                        title: style.title,
                                        subtitle: style.summary,
                                        systemImage: style.systemImage,
                                        isSelected: pickerStyle == style
                                    ) {
                                        pickerStyle = style
                                    }
                                    .id(style.id)
                                }
                            case .background:
                                ForEach(DeskScreenTheme.allCases) { theme in
                                    pickerChoice(
                                        preview: choiceConfiguration(theme: theme),
                                        title: theme.title,
                                        subtitle: "Live preview",
                                        systemImage: "circle.lefthalf.filled",
                                        isSelected: pickerTheme == theme
                                    ) {
                                        pickerTheme = theme
                                    }
                                    .id(theme.id)
                                }
                            case .details:
                                pickerChoice(
                                    title: pickerShowsCaption ? "Caption shown" : "Caption hidden",
                                    subtitle: "Caption",
                                    systemImage: pickerShowsCaption ? "text.quote" : "eye.slash",
                                    isSelected: pickerShowsCaption
                                ) {
                                    pickerShowsCaption.toggle()
                                }
                                if pickerStyle == .minimal {
                                    pickerChoice(
                                        title: pickerAdjacentMinutes ? "Adjacent minutes" : "Current minute only",
                                        subtitle: "Minimal layout",
                                        systemImage: "clock.arrow.2.circlepath",
                                        isSelected: pickerAdjacentMinutes
                                    ) {
                                        pickerAdjacentMinutes.toggle()
                                    }
                                }
                            }
                        }
                    }
                    .onAppear {
                        switch dimension {
                        case .layout: proxy.scrollTo(pickerStyle.id)
                        case .background: proxy.scrollTo(pickerTheme.id)
                        case .details: break
                        }
                    }
                }
            }
            .padding()
            .navigationTitle(dimension.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { activePicker = nil }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        switch dimension {
                        case .layout: selectedStyle = pickerStyle
                        case .background: selectedTheme = pickerTheme
                        case .details:
                            showsCaption = pickerShowsCaption
                            adjacentMinutes = pickerAdjacentMinutes
                        }
                        activePicker = nil
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func pickerChoice(
        preview: DeskScreenConfiguration? = nil,
        title: String,
        subtitle: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    if let preview {
                        DeskScreenCanvas(configuration: preview, isPreview: true, sampleDate: previewSampleDate)
                            .aspectRatio(1.9, contentMode: .fit)
                            .clipShape(.rect(cornerRadius: 10))
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: systemImage).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .indigo)
                    }
                }
                Text(title)
                    .font(.headline)
                if preview == nil {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 94, alignment: .leading)
            .padding(12)
            .background(.thinMaterial, in: .rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityLabel(title)
        .accessibilityIdentifier("choice-\(title)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    private var pickerConfiguration: DeskScreenConfiguration { choiceConfiguration() }

    private func choiceConfiguration(style: DeskScreenStyle? = nil, theme: DeskScreenTheme? = nil) -> DeskScreenConfiguration {
        DeskScreenConfiguration(
            name: draftName,
            style: style ?? pickerStyle,
            theme: theme ?? pickerTheme,
            timeZone: selectedTimeZone,
            timeFormat: selectedTimeFormat,
            showsSeconds: showsSeconds,
            showsDate: showsDate,
            burnInProtectionEnabled: burnInProtectionEnabled,
            dimLevel: dimLevel,
            caption: caption,
            showsCaption: pickerShowsCaption,
            adjacentMinutes: pickerAdjacentMinutes
        )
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
        dashboard.screenTimeFormatRawValue = selectedTimeFormat.rawValue
        dashboard.screenShowsSeconds = showsSeconds
        dashboard.screenShowsDate = showsDate
        dashboard.screenShowsCaption = showsCaption
        dashboard.screenAdjacentMinutes = adjacentMinutes
        dashboard.screenBurnInProtectionEnabled = burnInProtectionEnabled
        dashboard.screenDimLevel = dimLevel
        dashboard.screenCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            operationMessage = "Settings could not be saved."
            return
        }

        if selectedStyle == .focus {
            guard let pomodoroState = try? PomodoroWidgetStateStore().loadForMutation() else {
                operationMessage = "Screen saved. Open Focus to recover timer data before changing intervals."
                return
            }
            let intervalsChanged = pomodoroState.focusMinutes != focusMinutes
                || pomodoroState.breakMinutes != breakMinutes
                || pomodoroState.autoStartNextInterval != autoStartsNextInterval
                || pomodoroState.longBreakMinutes != longBreakMinutes
                || pomodoroState.focusSessionsBeforeLongBreak != focusRoundsBeforeLongBreak

            do {
                if intervalsChanged {
                    try PomodoroWidgetStateStore().update { current in
                        current.configure(
                            focusMinutes: focusMinutes,
                            breakMinutes: breakMinutes,
                            autoStartNextInterval: autoStartsNextInterval,
                            longBreakMinutes: longBreakMinutes,
                            focusSessionsBeforeLongBreak: focusRoundsBeforeLongBreak
                        )
                    }
                    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
                }
                operationMessage = "Screen and focus intervals saved."
            } catch {
                operationMessage = "Screen saved. Focus intervals could not be updated."
            }
        } else {
            operationMessage = "Screen settings saved."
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
            timeFormat: selectedTimeFormat,
            showsSeconds: showsSeconds,
            showsDate: showsDate,
            burnInProtectionEnabled: burnInProtectionEnabled,
            dimLevel: dimLevel,
            caption: caption,
            showsCaption: showsCaption,
            adjacentMinutes: adjacentMinutes
        )
    }
}

struct DeskScreenConfiguration: Equatable, Sendable {
    let name: String
    let style: DeskScreenStyle
    let theme: DeskScreenTheme
    let timeZone: DashboardClockTimeZone
    let timeFormat: DeskScreenTimeFormat
    let showsSeconds: Bool
    let showsDate: Bool
    let burnInProtectionEnabled: Bool
    let dimLevel: Double
    let showsCaption: Bool
    let adjacentMinutes: Bool
    let caption: String

    init(
        name: String,
        style: DeskScreenStyle,
        theme: DeskScreenTheme,
        timeZone: DashboardClockTimeZone,
        timeFormat: DeskScreenTimeFormat = .system,
        showsSeconds: Bool,
        showsDate: Bool,
        burnInProtectionEnabled: Bool = true,
        dimLevel: Double = 0,
        caption: String,
        showsCaption: Bool = true,
        adjacentMinutes: Bool = false
    ) {
        self.showsCaption = showsCaption
        self.adjacentMinutes = adjacentMinutes
        self.name = name
        self.style = style
        self.theme = theme
        self.timeZone = timeZone
        self.timeFormat = timeFormat
        self.showsSeconds = showsSeconds
        self.showsDate = showsDate
        self.burnInProtectionEnabled = burnInProtectionEnabled
        self.dimLevel = min(max(dimLevel, 0), 0.75)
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
            timeFormat: dashboard.screenTimeFormat,
            showsSeconds: dashboard.showsSeconds,
            showsDate: dashboard.showsDate,
            burnInProtectionEnabled: dashboard.burnInProtectionEnabled,
            dimLevel: dashboard.dimLevel,
            caption: dashboard.screenCaptionText,
            showsCaption: dashboard.showsCaption,
            adjacentMinutes: dashboard.adjacentMinutes
        )
    }

    func minutes(at date: Date) -> (previous: String, current: String, next: String) {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = resolvedTimeZone
        let minute = calendar.component(.minute, from: date)
        func digits(_ value: Int) -> String { String(format: "%02d", value % 60) }
        return (digits(minute + 59), digits(minute), digits(minute + 1))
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
    var sessionDim: Double?
    let sampleDate: Date?
    let homeDate: Date?
    var pomodoroState: PomodoroWidgetState?

    init(
        configuration: DeskScreenConfiguration,
        isPreview: Bool,
        sessionDim: Double? = nil,
        sampleDate: Date? = nil,
        homeDate: Date? = nil,
        pomodoroState: PomodoroWidgetState? = nil
    ) {
        self.configuration = configuration
        self.isPreview = isPreview
        self.sessionDim = sessionDim
        self.sampleDate = sampleDate
        self.homeDate = homeDate
        self.pomodoroState = pomodoroState
    }

    var body: some View {
        if let homeDate {
            homePreview(at: homeDate)
        } else {
            fixedCanvas
        }
    }

    private var fixedCanvas: some View {
        GeometryReader { geometry in
            if let sampleDate {
                rendered(at: sampleDate, size: geometry.size)
                    .transaction { $0.disablesAnimations = true }
            } else {
                TimelineView(.periodic(
                    from: ClockWidgetTimelineSchedule.minuteEntries(startingAt: .now, count: 1).first ?? .now,
                    by: configuration.showsSeconds || configuration.style == .focus ? 1 : 60
                )) { context in
                    rendered(at: context.date, size: geometry.size)
                }
            }
        }
    }

    private func rendered(at date: Date, size: CGSize) -> some View {
        let burnInOffset = DeskScreenBurnInProtection.offset(
            at: date,
            enabled: configuration.burnInProtectionEnabled,
            isPreview: isPreview
        )
        let portrait = !isPreview && size.height > size.width
        let canvas = isPreview ? CGSize(width: 380, height: 220)
            : portrait ? CGSize(width: 390, height: 720) : CGSize(width: 844, height: 390)
        let scale = min(size.width / canvas.width, size.height / canvas.height)

        return ZStack {
            LinearGradient(
                colors: configuration.theme.backgroundColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if configuration.theme == .graphite {
                Canvas { context, bounds in
                    for y in stride(from: 6.0, to: bounds.height, by: 13.0) {
                        for x in stride(from: 6.0, to: bounds.width, by: 13.0) {
                            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)), with: .color(.white.opacity(0.13)))
                        }
                    }
                }
                .accessibilityHidden(true)
            }
            Group {
                if isPreview, sampleDate != nil, size.width < 180 {
                    thumbnail(at: date)
                } else {
                    screenContent(at: date, portrait: portrait)
                }
            }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .padding(isPreview ? 18 : 32)
                .offset(burnInOffset)
                .frame(width: canvas.width, height: canvas.height)
                .scaleEffect(scale)
                .position(x: size.width / 2, y: size.height / 2)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 1.2),
                    value: burnInOffset
                )

            Color.black
                .opacity(sessionDim ?? configuration.dimLevel)
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .foregroundStyle(configuration.theme.foregroundColor)
    }

    // The home card can grow with its text, unlike a fixed landscape presentation.
    private func homePreview(at date: Date) -> some View {
        screenContent(at: date)
            .foregroundStyle(configuration.theme.foregroundColor)
            .padding(.horizontal, 14)
            .padding(.top, 34)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity, minHeight: 200)
            .background(LinearGradient(
                colors: configuration.theme.backgroundColors,
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
    }

    @ViewBuilder
    private func screenContent(at date: Date, portrait: Bool = false) -> some View {
        switch configuration.style {
        case .flipClock:
            if portrait { portraitFlip(at: date) } else { flipClock(at: date) }
        case .minimal:
            if configuration.adjacentMinutes && !configuration.showsSeconds {
                minuteColumn(at: date, portrait: portrait)
            } else {
                minimalClock(at: date)
            }
        case .focus:
            if pomodoroState == nil, case .failure(let error) = PomodoroWidgetStateStore().diagnosticLoad(at: date) {
                VStack(spacing: 12) {
                    Label("Timer unavailable", systemImage: "exclamationmark.triangle")
                    Text(error.localizedDescription).font(.caption).multilineTextAlignment(.center)
                }
            } else if portrait {
                portraitFocus(at: date)
            } else {
                focusScreen(at: date)
            }
        }
    }

    // A small card has room for the primary value. The row supplies its accessible description.
    @ViewBuilder
    private func thumbnail(at date: Date) -> some View {
        switch configuration.style {
        case .flipClock:
            HStack(spacing: 8) {
                flipGroup(twoDigit(component: .hour, from: date))
                flipSeparator
                flipGroup(twoDigit(component: .minute, from: date))
            }
        case .minimal:
            if configuration.adjacentMinutes && !configuration.showsSeconds {
                minuteColumn(at: date, portrait: false)
            } else {
                thumbnailValue(timeString(date))
            }
        case .focus:
            if let state = try? PomodoroWidgetStateStore().diagnosticLoad(at: date).get() {
                HStack {
                    Image(systemName: "timer").font(.system(size: 54))
                    thumbnailValue(durationString(state.resolvedRemainingSeconds(at: date)))
                }
            } else {
                Image(systemName: "exclamationmark.triangle").font(.largeTitle)
            }
        }
    }

    private func thumbnailValue(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 76, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(.white)
    }

    private func portraitFlip(at date: Date) -> some View {
        VStack(spacing: 12) {
            if configuration.showsDate {
                Text(dateString(date)).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            }
            VStack(spacing: 10) {
                flipGroup(twoDigit(component: .hour, from: date), stacked: true)
                    .overlay(alignment: .bottomLeading) {
                        if let period = dayPeriodString(date) {
                            Text(period).font(.caption.bold()).padding(8)
                        }
                    }
                flipGroup(twoDigit(component: .minute, from: date), stacked: true)
                if configuration.showsSeconds {
                    flipGroup(twoDigit(component: .second, from: date), stacked: true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeString(date))
            if configuration.showsCaption {
                Text(configuration.caption).lineLimit(2).multilineTextAlignment(.center)
            }
        }
    }

    private func portraitFocus(at date: Date) -> some View {
        var state = pomodoroState ?? .fallback
        state.reconcile(at: date)
        let seconds = state.resolvedRemainingSeconds(at: date)
        return VStack(spacing: 22) {
            Label(state.phase.title, systemImage: pomodoroPhaseSymbol(state.phase))
                .font(.title.bold())
            Text(durationString(seconds))
                .font(.system(size: 108, weight: .semibold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
            ProgressView(value: Double(seconds), total: Double(max(seconds, state.durationSeconds(for: state.phase))))
                .tint(configuration.theme.foregroundColor)
                .accessibilityLabel("Time remaining")
            Text(pomodoroStatusTitle(state.status)).font(.title2.bold())
            Text("Round \(state.focusRoundInCycle + 1) of \(state.focusSessionsBeforeLongBreak)")
            Text("\(state.focusMinutes)m focus · \(state.breakMinutes)m break")
                .accessibilityIdentifier("foreground-focus-intervals")
            if configuration.showsCaption { Text(configuration.caption).lineLimit(2) }
            if configuration.showsDate { Text(dateString(date)).font(.subheadline) }
        }
        .multilineTextAlignment(.center)
        .padding(.bottom, 44)
    }

    private func minuteColumn(at date: Date, portrait: Bool) -> some View {
        let minutes = configuration.minutes(at: date)
        let size: CGFloat = isPreview ? 51 : (portrait ? 98 : 114)
        let layout = portrait ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 40))
                              : AnyLayout(HStackLayout(spacing: isPreview ? 14 : 36))
        return layout {
            HStack(spacing: size * 0.14) {
                Text(twoDigit(component: .hour, from: date))
                VStack(spacing: 0) {
                    Text(minutes.previous).opacity(0.38)
                    Text(minutes.current)
                    Text(minutes.next).opacity(0.38)
                }
                if let period = dayPeriodString(date) {
                    Text(period).font(.system(size: size * 0.23, weight: .medium))
                }
            }
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.48)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeString(date))
            VStack(alignment: portrait ? .trailing : .leading, spacing: 6) {
                if configuration.showsDate { Text(dateString(date)).bold() }
                if configuration.showsCaption { Text(configuration.caption).lineLimit(2) }
            }
            .font(isPreview ? .caption : .headline)
            .frame(maxWidth: isPreview ? 130 : 250, alignment: portrait ? .trailing : .leading)
        }
    }

    private func flipClock(at date: Date) -> some View {
        VStack(spacing: isPreview ? 10 : 20) {
            HStack(spacing: isPreview ? 8 : 14) {
                flipGroup(twoDigit(component: .hour, from: date))
                flipSeparator
                flipGroup(twoDigit(component: .minute, from: date))
                if configuration.showsSeconds {
                    flipSeparator
                    flipGroup(twoDigit(component: .second, from: date))
                }

                if let dayPeriod = dayPeriodString(date) {
                    Text(dayPeriod)
                        .font(isPreview ? .subheadline.bold() : .headline.bold())
                        .foregroundStyle(.white)
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .padding(.vertical, 6)
                        .background(.black, in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeString(date))

            if configuration.showsDate {
                Text(dateString(date))
                    .font(isPreview ? .subheadline.weight(.medium) : .title3)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if configuration.showsCaption {
                Text(configuration.caption)
                    .font(isPreview ? .subheadline.weight(.medium) : .headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(isPreview ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func flipGroup(_ value: String, stacked: Bool = false) -> some View {
        HStack(spacing: isPreview ? 4 : 8) {
            ForEach(Array(value.enumerated()), id: \.offset) { _, digit in
                SplitFlapDigit(
                    value: String(digit),
                    fontSize: stacked ? (configuration.showsSeconds ? 112 : 148) : configuration.showsSeconds ? (isPreview ? 43 : 98) : (isPreview ? 68 : 154),
                    cardHeight: stacked && configuration.showsSeconds ? 145 : isPreview ? 92 : 202,
                    cornerRadius: isPreview ? 12 : 24,
                    foregroundColor: configuration.theme.foregroundColor,
                    panelColor: configuration.theme.panelColor,
                    reduceMotion: reduceMotion || sampleDate != nil
                )
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var flipSeparator: some View {
        VStack(spacing: isPreview ? 14 : 28) {
            Circle()
            Circle()
        }
        .frame(width: isPreview ? 5 : 9)
        .foregroundStyle(configuration.theme.secondaryColor)
        .accessibilityHidden(true)
    }

    private func minimalClock(at date: Date) -> some View {
        VStack(spacing: isPreview ? 8 : 18) {
            Text(timeString(date))
                .font(.system(size: isPreview ? 54 : 132, weight: .medium, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())

            if configuration.showsDate {
                Text(dateString(date))
                    .font(isPreview ? .caption : .title2)
            }

            if configuration.showsCaption {
                Text(configuration.caption)
                    .font(isPreview ? .caption2 : .headline)
                    .foregroundStyle(configuration.theme.secondaryColor)
            }
        }
    }

    private func focusScreen(at date: Date) -> some View {
        var pomodoro = pomodoroState ?? PomodoroWidgetStateStore().load(at: date)
        pomodoro.reconcile(at: date)
        let remainingSeconds = pomodoro.resolvedRemainingSeconds(at: date)
        let totalSeconds = pomodoro.durationSeconds(for: pomodoro.phase)
        let progress = totalSeconds > 0
            ? 1 - Double(remainingSeconds) / Double(totalSeconds)
            : 0

        return HStack(spacing: isPreview ? 14 : 28) {
            VStack(alignment: .leading, spacing: isPreview ? 8 : 16) {
                HStack(spacing: 8) {
                    Image(systemName: pomodoroPhaseSymbol(pomodoro.phase))
                    Text(pomodoro.phase.title.uppercased())
                }
                .font(isPreview ? .caption.bold() : .headline.bold())
                .padding(.horizontal, isPreview ? 8 : 12)
                .padding(.vertical, isPreview ? 4 : 7)
                .background(configuration.theme.foregroundColor.opacity(0.16), in: Capsule())

                Group {
                    if sampleDate == nil, pomodoro.status == .running, let endDate = pomodoro.endDate {
                        Text(endDate, style: .timer)
                    } else {
                        Text(durationString(remainingSeconds))
                    }
                }
                .font(.system(size: isPreview ? 48 : 116, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.48)
                .lineLimit(1)
                .contentTransition(.numericText())

                ProgressView(value: min(max(progress, 0), 1))
                    .tint(configuration.theme.foregroundColor)
                    .scaleEffect(x: 1, y: isPreview ? 1.1 : 1.8, anchor: .center)

                HStack(spacing: isPreview ? 8 : 14) {
                    Label("\(pomodoro.focusMinutes)m focus", systemImage: "bolt.fill")
                    Label("\(pomodoro.breakMinutes)m break", systemImage: "leaf.fill")
                }
                .font(isPreview ? .caption2.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(configuration.theme.secondaryColor)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("foreground-focus-intervals")

                if configuration.showsCaption {
                    Text(configuration.caption)
                        .font(isPreview ? .caption2 : .headline)
                        .foregroundStyle(configuration.theme.secondaryColor)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: isPreview ? 6 : 12) {
                Label(pomodoroStatusTitle(pomodoro.status), systemImage: pomodoroStatusSymbol(pomodoro.status))
                    .font(isPreview ? .caption.bold() : .headline)
                    .foregroundStyle(configuration.theme.secondaryColor)

                Label(
                    "Round \(pomodoro.focusRoundInCycle + 1) of \(pomodoro.focusSessionsBeforeLongBreak)",
                    systemImage: "circle.grid.2x2.fill"
                )
                .font(isPreview ? .caption2 : .subheadline.weight(.semibold))
                .foregroundStyle(configuration.theme.secondaryColor)

                Text("\(pomodoro.longBreakMinutes)m long break")
                    .font(isPreview ? .caption2 : .caption.weight(.semibold))
                    .foregroundStyle(configuration.theme.secondaryColor)

                Text(timeString(date))
                    .font(.system(size: isPreview ? 25 : 48, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)

                if configuration.showsDate {
                    Text(dateString(date))
                        .font(isPreview ? .caption2 : .subheadline)
                        .foregroundStyle(configuration.theme.secondaryColor)
                }
            }
            .frame(width: isPreview ? 105 : 230, alignment: .leading)
            .padding(isPreview ? 12 : 20)
            .background(configuration.theme.panelColor, in: .rect(cornerRadius: isPreview ? 16 : 24))
            .overlay {
                RoundedRectangle(cornerRadius: isPreview ? 16 : 24)
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            }
        }
        .padding(.bottom, isPreview ? 0 : 56)
    }

    private func twoDigit(component: Calendar.Component, from date: Date) -> String {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = configuration.resolvedTimeZone
        var value = calendar.component(component, from: date)
        if component == .hour, usesTwelveHourClock {
            value %= 12
            if value == 0 { value = 12 }
        }
        return String(format: "%02d", value)
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate(timeTemplate)
        return formatter.string(from: date)
    }

    private var timeTemplate: String {
        switch configuration.timeFormat {
        case .system:
            configuration.showsSeconds ? "jmmss" : "jmm"
        case .twelveHour:
            configuration.showsSeconds ? "hmmssa" : "hmma"
        case .twentyFourHour:
            configuration.showsSeconds ? "HHmmss" : "HHmm"
        }
    }

    private var usesTwelveHourClock: Bool {
        switch configuration.timeFormat {
        case .twelveHour:
            true
        case .twentyFourHour:
            false
        case .system:
            DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent)?
                .contains("a") == true
        }
    }

    private func dayPeriodString(_ date: Date) -> String? {
        guard usesTwelveHourClock else { return nil }
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = configuration.resolvedTimeZone
        formatter.setLocalizedDateFormatFromTemplate("a")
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

    private func pomodoroStatusTitle(_ status: PomodoroStatus) -> String {
        switch status {
        case .idle: "Ready"
        case .running: "In progress"
        case .paused: "Paused"
        }
    }

    private func pomodoroStatusSymbol(_ status: PomodoroStatus) -> String {
        switch status {
        case .idle: "circle"
        case .running: "waveform.path.ecg"
        case .paused: "pause.circle.fill"
        }
    }

    private func pomodoroPhaseSymbol(_ phase: PomodoroPhase) -> String {
        switch phase {
        case .work: "brain.head.profile"
        case .breakTime: "cup.and.saucer.fill"
        case .longBreak: "bed.double.fill"
        }
    }
}

enum DeskScreenBurnInProtection {
    private static let offsets: [CGSize] = [
        CGSize(width: -6, height: -4),
        CGSize(width: 0, height: -4),
        CGSize(width: 6, height: -4),
        CGSize(width: 6, height: 0),
        CGSize(width: 6, height: 4),
        CGSize(width: 0, height: 4),
        CGSize(width: -6, height: 4),
        CGSize(width: -6, height: 0)
    ]

    static func offset(at date: Date, enabled: Bool, isPreview: Bool) -> CGSize {
        guard enabled, !isPreview else { return .zero }
        let minute = Int(floor(date.timeIntervalSinceReferenceDate / 60))
        let index = ((minute % offsets.count) + offsets.count) % offsets.count
        return offsets[index]
    }
}

private struct SplitFlapDigit: View {
    let value: String
    let fontSize: CGFloat
    let cardHeight: CGFloat
    let cornerRadius: CGFloat
    let foregroundColor: Color
    let panelColor: Color
    let reduceMotion: Bool

    @State private var displayedValue: String
    @State private var previousValue: String
    @State private var topRotation = 0.0
    @State private var bottomRotation = 0.0

    init(
        value: String,
        fontSize: CGFloat,
        cardHeight: CGFloat,
        cornerRadius: CGFloat,
        foregroundColor: Color,
        panelColor: Color,
        reduceMotion: Bool
    ) {
        self.value = value
        self.fontSize = fontSize
        self.cardHeight = cardHeight
        self.cornerRadius = cornerRadius
        self.foregroundColor = foregroundColor
        self.panelColor = panelColor
        self.reduceMotion = reduceMotion
        _displayedValue = State(initialValue: value)
        _previousValue = State(initialValue: value)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                cardHalf(value: displayedValue, isTop: true)
                cardHalf(value: previousValue, isTop: false)
            }

            VStack(spacing: 0) {
                cardHalf(value: previousValue, isTop: true)
                    .rotation3DEffect(
                        .degrees(topRotation),
                        axis: (x: 1, y: 0, z: 0),
                        anchor: .bottom,
                        perspective: 0.68
                    )
                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                cardHalf(value: displayedValue, isTop: false)
                    .rotation3DEffect(
                        .degrees(bottomRotation),
                        axis: (x: 1, y: 0, z: 0),
                        anchor: .top,
                        perspective: 0.68
                    )
            }

            Rectangle()
                .fill(.black.opacity(0.42))
                .frame(height: 1)

            HStack {
                hinge
                Spacer(minLength: 0)
                hinge
            }
            .padding(.horizontal, 4)
        }
        .frame(height: cardHeight)
        .clipShape(.rect(cornerRadius: cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(.white.opacity(0.09), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.32), radius: 8, y: 5)
        .onChange(of: value) { _, newValue in
            animate(to: newValue)
        }
    }

    private func cardHalf(value: String, isTop: Bool) -> some View {
        ZStack {
            panelColor

            // Each flap draws half of the same glyph at the hinge.
            Canvas { context, size in
                let digit = Text(value)
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(foregroundColor)
                context.draw(digit, at: CGPoint(x: size.width / 2, y: isTop ? size.height : 0))
            }

            LinearGradient(
                colors: isTop
                    ? [.white.opacity(0.055), .clear, .black.opacity(0.12)]
                    : [.black.opacity(0.20), .clear, .white.opacity(0.025)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: cardHeight / 2)
        .clipped()
    }

    private var hinge: some View {
        Capsule()
            .fill(.black.opacity(0.72))
            .frame(width: 4, height: 12)
            .overlay {
                Capsule()
                    .stroke(.white.opacity(0.12), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }

    private func animate(to newValue: String) {
        guard newValue != displayedValue else { return }
        previousValue = displayedValue
        displayedValue = newValue

        guard !reduceMotion else {
            topRotation = -90
            bottomRotation = 0
            return
        }

        topRotation = 0
        bottomRotation = 90
        withAnimation(.easeIn(duration: 0.18)) {
            topRotation = -90
        }
        withAnimation(.easeOut(duration: 0.24).delay(0.18)) {
            bottomRotation = 0
        }
    }
}

struct DeskBrightnessDrag {
    let startDim: Double
    let height: CGFloat
    private(set) var vertical: Bool?

    static func percent(_ dim: Double) -> Int {
        Int((100 * (1 - min(0.75, max(0, dim)) / 0.75)).rounded())
    }

    mutating func update(dx: CGFloat, dy: CGFloat) -> Double? {
        if vertical == nil {
            guard hypot(dx, dy) >= 12 else { return nil }
            vertical = abs(dy) >= 1.35 * abs(dx)
        }
        guard vertical == true else { return nil }
        return min(0.75, max(0, startDim + 0.75 * dy / max(height, 1)))
    }
}

// The surface sits behind the controls. UIKit reports cancellation and extra fingers
// explicitly, so only a completed one-finger drag can commit a temporary level.
private struct DeskTouchSurface: UIViewRepresentable {
    let dim: Double
    let tap: () -> Void
    let preview: (Double?) -> Void
    let commit: (Double) -> Void

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.isMultipleTouchEnabled = true
        return view
    }

    func updateUIView(_ view: Surface, context: Context) { view.input = self }

    final class Surface: UIView {
        var input: DeskTouchSurface?
        private var origin = CGPoint.zero
        private var drag: DeskBrightnessDrag?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard event?.allTouches?.count == 1, let touch = touches.first, let input else {
                cancelDrag()
                return
            }
            origin = touch.location(in: self)
            guard bounds.insetBy(dx: 18, dy: 18).contains(origin) else { return }
            drag = DeskBrightnessDrag(startDim: input.dim, height: bounds.height)
        }

        private func value(_ touches: Set<UITouch>) -> Double? {
            guard let point = touches.first?.location(in: self) else { return nil }
            return drag?.update(dx: point.x - origin.x, dy: point.y - origin.y)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let level = value(touches) { input?.preview(level) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard drag != nil else { return }
            if let level = value(touches) {
                input?.commit(level)
            } else if drag?.vertical == nil {
                input?.tap()
            }
            drag = nil
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            cancelDrag()
        }

        private func cancelDrag() {
            drag = nil
            input?.preview(nil)
        }
    }
}

struct ForegroundDeskScreenView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sessionDim: Double?
    @State private var pendingDim: Double?
    @State private var showingLevel = false
    @State private var adjustingSlider = false
    @State private var feedbackGeneration = 0
    private var effectiveDim: Double { pendingDim ?? sessionDim ?? configuration.dimLevel }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityVoiceOverEnabled) private var accessibilityVoiceOverEnabled
    @Environment(\.scenePhase) private var scenePhase
    @State private var focusStorageError: String?
    @State private var timerReadError: PomodoroWidgetStateStoreError?
    @State private var isConfirmingTimerRecovery = false
    @State private var previousIdleTimerDisabled = false
    @State private var pomodoroState = PomodoroWidgetStateStore().load()
    @State private var chromeVisible = true
    @State private var chromeRevealGeneration = 0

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
                    sessionDim: effectiveDim,
                    pomodoroState: pomodoroState
                )
                    .opacity(timerReadError == nil ? 1 : 0)
                    .accessibilityIdentifier("foreground-desk-screen")
                    .contentShape(Rectangle())

                if !accessibilityVoiceOverEnabled && scenePhase == .active {
                    DeskTouchSurface(dim: sessionDim ?? configuration.dimLevel, tap: revealChrome) { dim in
                        pendingDim = dim
                        showingLevel = false
                    } commit: { dim in
                        sessionDim = dim
                        pendingDim = nil
                        if chromeVisible { chromeRevealGeneration &+= 1 }
                        showingLevel = true
                        feedbackGeneration += 1
                    }
                    .id([geometry.size.width, geometry.size.height])
                    .accessibilityHidden(true)
                }


                if let timerReadError {
                    VStack(spacing: 16) {
                        Label("Focus timer unavailable", systemImage: "exclamationmark.triangle")
                            .font(.title2.bold())
                        Text(timerReadError.localizedDescription)
                            .multilineTextAlignment(.center)
                        Button("Try Again", action: loadFocusTimer)
                            .buttonStyle(.borderedProminent)
                        if timerReadError == .corruptData {
                            Button("Reset Saved Timer", role: .destructive) {
                                isConfirmingTimerRecovery = true
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black)
                    .accessibilityIdentifier("focus-storage-error")
                }

                if configuration.style == .focus, timerReadError == nil {
                    VStack {
                        Spacer()
                        focusControls.padding(.bottom, 12)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if showsChrome || pendingDim != nil || showingLevel {
                    brightnessBar
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: showsChrome)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in cancelBrightness() }
        .task(id: feedbackGeneration) {
            guard showingLevel else { return }
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { showingLevel = false }
        }
        .onAppear {
            previousIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
            if configuration.style == .focus { loadFocusTimer() }
            revealChrome()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = previousIdleTimerDisabled
        }
        .onReceive(Timer.publish(every: configuration.style == .focus ? 1 : 60, on: .main, in: .common).autoconnect()) { date in
            reconcileFocusTimer(at: date)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { cancelBrightness() }
            if phase == .active, configuration.style == .focus {
                loadFocusTimer()
            }
        }
        .confirmationDialog("Reset saved timer data?", isPresented: $isConfirmingTimerRecovery) {
            Button("Reset Saved Timer", role: .destructive) {
                recoverFocusTimer()
                loadFocusTimer()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This replaces unreadable timer data with a new 25-minute Focus session.")
        }
        .alert("Focus Timer Couldn’t Be Saved", isPresented: Binding(
            get: { focusStorageError != nil },
            set: { if !$0 { focusStorageError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(focusStorageError ?? "Try again.")
        }
        .onChange(of: accessibilityVoiceOverEnabled) { _, isEnabled in
            cancelBrightness()
            if isEnabled {
                chromeVisible = true
            } else {
                revealChrome()
            }
        }
        .task(id: chromeRevealGeneration) {
            guard !accessibilityVoiceOverEnabled else { return }
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            chromeVisible = false
        }
    }

    private var brightnessBar: some View {
        HStack(spacing: 8) {
            if pendingDim != nil || showingLevel {
                Label("In-app brightness \(DeskBrightnessDrag.percent(effectiveDim))%", systemImage: "sun.max.fill")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("brightness-feedback")
                Spacer(minLength: 0)
            } else if timerReadError == nil {
                Image(systemName: "sun.max.fill").accessibilityHidden(true)
                Slider(value: Binding<Double>(
                    get: { 0.75 - effectiveDim },
                    set: { sessionDim = 0.75 - $0 }
                ), in: 0...0.75, step: 0.05, onEditingChanged: { editing in
                    adjustingSlider = editing
                    revealChrome()
                })
                .tint(.white)
                .accessibilityIdentifier("desk-brightness")
                .accessibilityLabel("In-app brightness")
                .accessibilityValue("\(DeskBrightnessDrag.percent(effectiveDim))%")
                Text("\(DeskBrightnessDrag.percent(effectiveDim))%")
                    .font(.subheadline.monospacedDigit())
                    .accessibilityHidden(true)
                Button {
                    sessionDim = nil
                    revealChrome()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Reset in-app brightness")
                .accessibilityIdentifier("desk-brightness-reset")
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark").frame(width: 48, height: 48)
            }
            .accessibilityLabel("Exit desk screen")
            .accessibilityIdentifier("exit-desk-screen")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.leading, 14)
        .frame(maxWidth: 420)
        .background(.black.opacity(0.9), in: Capsule())
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .transition(.opacity)
    }

    private var showsChrome: Bool {
        chromeVisible || adjustingSlider || accessibilityVoiceOverEnabled || timerReadError != nil
    }

    private func cancelBrightness() {
        pendingDim = nil
        showingLevel = false
        adjustingSlider = false
    }

    private var focusControls: some View {
        HStack(spacing: 10) {
            Button(action: toggleFocusTimer) {
                Label(focusToggleTitle, systemImage: pomodoroState.status == .running ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .padding(.horizontal, 22)
                    .frame(height: 48)
                    .background(.white, in: Capsule())
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("foreground-focus-toggle")
            .accessibilityValue(pomodoroState.status.rawValue)

            if showsChrome {
                Button(action: resetFocusTimer) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.headline)
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reset Focus")
                .accessibilityIdentifier("foreground-focus-reset")

                Button(action: skipFocusTimer) {
                    Image(systemName: "forward.end.fill")
                        .font(.headline)
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip Interval")
                .accessibilityIdentifier("foreground-focus-skip")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .stroke(.white.opacity(0.12), lineWidth: 1)
        }
        .foregroundStyle(.white)
    }

    private var focusToggleTitle: String {
        switch pomodoroState.status {
        case .idle: "Start \(pomodoroState.phase.title)"
        case .running: "Pause \(pomodoroState.phase.title)"
        case .paused: "Resume \(pomodoroState.phase.title)"
        }
    }

    private func toggleFocusTimer() {
        updateFocusTimer { $0.toggle(at: .now) }
    }

    private func resetFocusTimer() {
        updateFocusTimer { $0.reset() }
    }

    private func skipFocusTimer() {
        updateFocusTimer { $0.skip(at: .now) }
    }

    private func updateFocusTimer(_ change: (inout PomodoroWidgetState) -> Void) {
        revealChrome()
        // Widget actions may have changed canonical state while this screen was open.
        do {
            pomodoroState = try PomodoroWidgetStateStore().update(change)
            timerReadError = nil
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        } catch {
            handleFocusStorageFailure(error)
        }
    }

    private func recoverFocusTimer() {
        do {
            try PomodoroWidgetStateStore().recoverCorruptTimer()
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        } catch {
            handleFocusStorageFailure(error)
        }
    }

    private func handleFocusStorageFailure(_ error: Error) {
        timerReadError = error as? PomodoroWidgetStateStoreError ?? .appGroupUnavailable
        focusStorageError = "The timer change wasn’t saved. Your previous session is unchanged. Try again, or reopen the app."
    }

    private func loadFocusTimer() {
        switch PomodoroWidgetStateStore().diagnosticLoad() {
        case .success(let state):
            pomodoroState = state
            timerReadError = nil
        case .failure(let error):
            timerReadError = error
        }
    }

    private func revealChrome() {
        showingLevel = false
        chromeVisible = true
        chromeRevealGeneration &+= 1
    }

    private func reconcileFocusTimer(at date: Date) {
        guard configuration.style == .focus, timerReadError == nil else { return }
        do {
            let updated = try PomodoroWidgetStateStore().update { $0.reconcile(at: date) }
            guard updated != pomodoroState else { return }
            pomodoroState = updated
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.pomodoro)
        } catch {
            handleFocusStorageFailure(error)
        }
    }
}

private extension DeskScreenTheme {
    var backgroundColors: [Color] {
        switch self {
        case .midnight: [Color(red: 0.05, green: 0.16, blue: 0.34), .black]
        case .sunset: [Color(red: 0.21, green: 0.055, blue: 0.20), Color(red: 0.72, green: 0.22, blue: 0.08)]
        case .monochrome: [Color(white: 0.12), .black]
        case .aurora: [Color(red: 0.05, green: 0.22, blue: 0.26), Color(red: 0.14, green: 0.08, blue: 0.30), .black]
        case .graphite: [Color(white: 0.14), Color(white: 0.045)]
        }
    }

    var foregroundColor: Color {
        switch self {
        case .midnight: .cyan
        case .sunset: .white
        case .monochrome, .aurora, .graphite: .white
        }
    }

    var secondaryColor: Color {
        switch self {
        case .midnight: .cyan.opacity(0.9)
        case .sunset: .white.opacity(0.9)
        case .monochrome, .aurora, .graphite: .white.opacity(0.65)
        }
    }

    var panelColor: Color {
        switch self {
        case .midnight: Color(red: 0.03, green: 0.09, blue: 0.18)
        case .sunset: .black.opacity(0.28)
        case .monochrome, .graphite, .aurora: Color(white: 0.20)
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
