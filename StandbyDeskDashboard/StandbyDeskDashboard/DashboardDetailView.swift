import SwiftUI

struct DashboardDetailView: View {
    private enum WidgetStatus {
        case publishing
        case ready
        case failed
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isConfirmingDeletion = false
    @State private var deletionErrorMessage: String?
    @State private var widgetStatus = WidgetStatus.publishing
    @State private var draftName: String
    @State private var selectedTimeZone: DashboardClockTimeZone
    @State private var operationMessage: String?

    let dashboard: Dashboard
    private let widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing

    init(
        dashboard: Dashboard,
        widgetSnapshotPublisher: any ClockWidgetSnapshotPublishing = AppClockWidgetSnapshotPublisher()
    ) {
        self.dashboard = dashboard
        self.widgetSnapshotPublisher = widgetSnapshotPublisher
        _draftName = State(initialValue: dashboard.name)
        _selectedTimeZone = State(initialValue: dashboard.clockTimeZone)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                clockPreview
                widgetStatusCard
                dashboardControls
                standbyInstructions
            }
            .padding()
        }
        .navigationTitle(dashboard.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .destructiveAction) {
                Button("Delete Dashboard", systemImage: "trash", role: .destructive) {
                    isConfirmingDeletion = true
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: dismiss.callAsFunction)
            }
        }
        .confirmationDialog(
            "Delete this dashboard?",
            isPresented: $isConfirmingDeletion,
            titleVisibility: .visible
        ) {
            Button("Delete Dashboard", role: .destructive, action: deleteDashboard)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the dashboard and its saved widget snapshot.")
        }
        .alert("Couldn’t Delete Dashboard", isPresented: deletionErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deletionErrorMessage ?? "Try again.")
        }
        .task(id: dashboard.id) {
            publishWidgetSnapshot()
        }
    }

    private var clockPreview: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            VStack(alignment: .leading, spacing: 8) {
                Label("Desk clock", systemImage: "clock")
                    .font(.headline)

                Text(context.date, format: previewTimeFormatStyle)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .contentTransition(reduceMotion ? .identity : .numericText())

                Text(context.date, format: previewDateFormatStyle)
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, minHeight: 180, alignment: .leading)
            .padding(24)
            .background(.indigo.gradient, in: .rect(cornerRadius: 24))
            .foregroundStyle(.white)
            .accessibilityElement(children: .combine)
        }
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
            Text("Add to StandBy")
                .font(.title2.bold())

            instruction(number: 1, text: "While your iPhone is in StandBy, press and hold a widget.")
            instruction(number: 2, text: "Tap Add, then choose a Standby Desk widget.")
            instruction(number: 3, text: "Edit the widget to configure any available options.")

            Label(
                "iOS controls widget placement and refresh timing. This app prepares the data but cannot add the widget automatically.",
                systemImage: "info.circle"
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private var dashboardControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Dashboard Settings")
                .font(.title2.bold())

            TextField("Dashboard Name", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words)

            Picker("Clock Time Zone", selection: $selectedTimeZone) {
                ForEach(DashboardClockTimeZone.allCases) { timeZone in
                    Text(timeZone.title).tag(timeZone)
                }
            }
            .pickerStyle(.segmented)

            Button("Save Changes", systemImage: "checkmark", action: saveDashboardSettings)
                .buttonStyle(.borderedProminent)
                .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            HStack {
                Button(
                    dashboard.pinned ? "Unpin Dashboard" : "Pin Dashboard",
                    systemImage: dashboard.pinned ? "pin.slash" : "pin",
                    action: togglePin
                )
                .buttonStyle(.bordered)

                Button("Duplicate", systemImage: "plus.square.on.square", action: duplicateDashboard)
                    .buttonStyle(.bordered)
            }

            Label(dashboard.templateKind.summary, systemImage: dashboard.templateKind.systemImage)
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
            "Desk Clock can now show this dashboard after you add and configure it in StandBy."
        case .failed:
            "The dashboard is saved, but the shared widget snapshot could not be updated. Check the App Group capability and try opening this dashboard again."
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

        do {
            try modelContext.save()
            operationMessage = "Dashboard settings saved."
        } catch {
            modelContext.rollback()
            operationMessage = "Settings could not be saved."
            return
        }

        do {
            try widgetSnapshotPublisher.publish(dashboard: dashboard)
            widgetStatus = .ready
            operationMessage = "Dashboard and widget settings saved."
        } catch {
            widgetStatus = .failed
            operationMessage = "Dashboard saved. Widget data needs attention."
        }
    }

    private func togglePin() {
        dashboard.isPinned = !dashboard.pinned

        do {
            try modelContext.save()
            operationMessage = dashboard.pinned
                ? "Dashboard pinned to the top."
                : "Dashboard unpinned."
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
            operationMessage = "The dashboard could not be duplicated."
            return
        }

        do {
            try widgetSnapshotPublisher.publish(dashboard: duplicate)
        } catch {
            widgetStatus = .failed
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
        try? widgetSnapshotPublisher.remove(dashboard: dashboard)
        modelContext.delete(dashboard)

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            deletionErrorMessage = "The dashboard is still available. Try deleting it again."
            return
        }
        dismiss()
    }

    private var previewTimeZone: TimeZone {
        switch selectedTimeZone {
        case .local: .autoupdatingCurrent
        case .utc: TimeZone(secondsFromGMT: 0) ?? .gmt
        }
    }

    private var previewTimeFormatStyle: Date.FormatStyle {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = previewTimeZone
        return style
    }

    private var previewDateFormatStyle: Date.FormatStyle {
        var style = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day()
        style.timeZone = previewTimeZone
        return style
    }
}

struct DashboardDetailView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            DashboardDetailView(dashboard: Dashboard(name: "Deep Work"))
        }
    }
}
