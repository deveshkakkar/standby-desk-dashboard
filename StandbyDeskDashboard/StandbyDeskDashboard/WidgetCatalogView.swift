import SwiftUI

struct WidgetCatalogView: View {
    var body: some View {
        NavigationStack {
            List {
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

private struct WidgetCatalogRow: View {
    let widget: DeskWidgetKind

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(widget.title)
                        .font(.headline)
                    Spacer()
                    Text(widget.capability)
                        .font(.caption)
                        .foregroundStyle(.primary)
                }

                Text(widget.summary)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
        } icon: {
            Image(systemName: widget.systemImage)
                .accessibilityHidden(true)
        }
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
