import EventKit
import SwiftUI

struct WidgetCatalogView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    CalendarAccessCard()
                }

                Section {
                    Text("Available Widgets")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(.isHeader)

                    ForEach(DeskWidgetKind.allCases) { widget in
                        WidgetCatalogRow(widget: widget)
                    }
                }

                Section {
                    WidgetSetupStep(number: 1, text: "Place your iPhone on its side while charging.")
                    WidgetSetupStep(number: 2, text: "Press and hold either widget stack, then tap Add.")
                    WidgetSetupStep(number: 3, text: "Choose Desk Dashboard, add a widget, then edit its options.")
                }

                Section {
                    Label(
                        "iOS controls placement, rotation, refresh timing, and display timeout.",
                        systemImage: "info.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(.primary)
                }
            }
            .navigationTitle("StandBy Widgets")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("widget-catalog")
        }
    }
}

private struct CalendarAccessCard: View {
    @State private var status = EKEventStore.authorizationStatus(for: .event)
    @State private var isRequesting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Next Event access")
                .font(.headline)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Text(statusText)
                .font(.subheadline)
                .foregroundStyle(.primary)
            if status == .notDetermined {
                Button("Allow Calendar Access") { requestAccess() }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
                    .disabled(isRequesting)
            } else if status == .denied || status == .restricted {
                Text("Enable Calendar access in Settings to show your next event.")
                    .font(.footnote)
                    .foregroundStyle(.primary)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var statusText: String {
        switch status {
        case .fullAccess, .authorized: "Calendar access is enabled."
        case .notDetermined: "The widget never asks for permission. Allow access here first."
        case .denied, .restricted, .writeOnly: "Calendar access is unavailable."
        @unknown default: "Calendar access status is unavailable."
        }
    }

    private func requestAccess() {
        isRequesting = true
        Task {
            let eventStore = EKEventStore()
            _ = try? await eventStore.requestFullAccessToEvents()
            await MainActor.run {
                status = EKEventStore.authorizationStatus(for: .event)
                isRequesting = false
            }
        }
    }
}

private struct WidgetCatalogRow: View {
    let widget: DeskWidgetKind

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(widget.title)
                    .font(.headline)
                    .foregroundStyle(.primary)

                Text(widget.capability)
                    .font(.caption)
                    .foregroundStyle(.primary)

                Text(widget.summary)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
        } icon: {
            Image(systemName: widget.systemImage)
                .accessibilityHidden(true)
        }
        .foregroundStyle(.primary)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(widget.title), \(widget.capability)")
        .accessibilityValue(widget.summary)
        .accessibilityIdentifier("widget-catalog-row-\(widget.rawValue)")
    }
}

private struct WidgetSetupStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(number, format: .number)
                .bold()
                .foregroundStyle(.primary)
                .accessibilityHidden(true)

            Text(text)
                .multilineTextAlignment(.leading)
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(number). \(text)")
    }
}

struct WidgetCatalogView_Previews: PreviewProvider {
    static var previews: some View {
        WidgetCatalogView()
    }
}
