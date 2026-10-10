import SwiftUI

struct WidgetDetailView: View {
    let widget: DeskWidgetKind

    var body: some View {
        List {
            Section {
                DetailHeading("What it does")
                Text(widget.metadata.purpose).accessibilityIdentifier("widget-detail-purpose")
            }
            Section {
                DetailHeading("Capabilities")
                Text(widget.capability)
                Text(widget.metadata.actionSummary)
            }
            Section {
                DetailHeading("Add it to StandBy")
                ForEach(Array(widget.metadata.setupSteps.enumerated()), id: \.offset) { index, step in
                    Label(step, systemImage: "\(index + 1).circle")
                }
                Text("iOS controls widget placement, rotation, and refresh timing. Reloading is best-effort.")
                    .font(.footnote)
                    .foregroundStyle(.primary)
            }
            Section { DetailHeading("Caveat"); Text(widget.metadata.caveat) }
        }
        .navigationTitle(widget.title)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("widget-detail-\(widget.rawValue)")
    }
}

private struct DetailHeading: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View { Text(title).font(.headline).foregroundStyle(.primary).accessibilityAddTraits(.isHeader) }
}
