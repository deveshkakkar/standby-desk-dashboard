import SwiftUI

struct WidgetDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    let widget: DeskWidgetKind

    var body: some View {
        let surface = HorizonSurface(scheme: colorScheme)
        List {
            Section {
                VStack(spacing: 10) {
                    WidgetRepresentativePreview(widget: widget)
                    Text("Example · \(widget.capability)").font(.subheadline)
                }.frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                Text(widget.metadata.purpose)
                    .foregroundStyle(surface.text)
                    .accessibilityIdentifier("widget-detail-purpose")
            }
            Section {
                DetailHeading("What you can do", color: surface.text)
                Label(widget.actionLanguage, systemImage: widget.systemImage)
                    .foregroundStyle(surface.accent)
                Text(widget.metadata.actionSummary)
                    .foregroundStyle(surface.secondary)
            }
            Section {
                DetailHeading("Place it in StandBy", color: surface.text)
                ForEach(Array(widget.metadata.setupSteps.enumerated()), id: \.offset) { index, step in
                    Label(step, systemImage: "\(index + 1).circle")
                }
                Text("Add the widget to a StandBy stack on your iPhone. A favorite only moves it to the top of this list.")
                    .font(.footnote)
                    .foregroundStyle(surface.secondary)
            }
            Section {
                DetailHeading("Good to know", color: surface.text)
                Text(widget.metadata.caveat).foregroundStyle(surface.secondary)
            }
        }
        .navigationTitle(widget.title)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("widget-detail-\(widget.rawValue)")
    }
}

private struct DetailHeading: View {
    let title: String
    let color: Color
    init(_ title: String, color: Color = .primary) { self.title = title; self.color = color }
    var body: some View { Text(title).font(.headline).foregroundStyle(color).accessibilityAddTraits(.isHeader) }
}
