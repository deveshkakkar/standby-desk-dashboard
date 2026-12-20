import EventKit
import SwiftUI

// Desk Note is a per-widget AppIntent parameter, not an app-readable store.
enum WidehourDetail: String, CaseIterable, Identifiable, Codable, Sendable {
    case date, weather, event
    var id: Self { self }
    var title: String {
        switch self {
        case .date: "Date only"
        case .weather: "Weather"
        case .event: "Next event"
        }
    }
}

struct WidehourDetailPicker: View {
    @Binding var selection: WidehourDetail
    @State private var loading = false
    @State private var unavailable = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if loading { ProgressView() }
                if unavailable {
                    Text("Unavailable. Using your date setting. Check access in Settings.")
                        .font(.footnote).foregroundStyle(.white)
                }
                ForEach(WidehourDetail.allCases) { source in
                    Button { choose(source) } label: {
                        HStack {
                            Text(source.title)
                            Spacer()
                            if selection == source { Image(systemName: "checkmark") }
                        }
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .disabled(loading)
                    .accessibilityAddTraits(selection == source ? .isSelected : [])
                    Divider()
                }
                Text("Visible from across the room. Weather uses your location. Calendar shows Busy and the next start time, never the title.")
                    .font(.footnote).foregroundStyle(HorizonPalette.secondary)
                if !loading && !unavailable && selection == .weather, let assets = DeskWeatherAttributionStore().load(),
                   let mark = UIImage(data: assets.darkMark) {
                    Link(destination: assets.legalURL) {
                        HStack {
                            Image(uiImage: mark).renderingMode(.template).resizable().scaledToFit().frame(width: 98, height: 24).foregroundStyle(.white)
                            Text("Data sources")
                        }.frame(minHeight: 44)
                    }.accessibilityLabel("Apple Weather data sources")
                }

            }
            .padding(.horizontal)
        }
        .background(HorizonPalette.shell)
        .navigationTitle("Above the time")
    }

    private func choose(_ source: WidehourDetail) {
        loading = true
        unavailable = false
        Task {
            defer { loading = false }
            switch source {
            case .weather:
                let service = LiveDeskWeatherService()
                if service.authorizationState != .authorized || service.cachedSummary()?.isStale != false {
                    unavailable = (try? await service.refresh()) == nil
                }
            case .event:
                if EKEventStore.authorizationStatus(for: .event) == .notDetermined {
                    _ = try? await EKEventStore().requestFullAccessToEvents()
                }
                unavailable = EKEventStore.authorizationStatus(for: .event) != .fullAccess
            case .date: break
            }
            selection = source
        }
    }
}

struct WidehourDetailReader<Content: View>: View {
    let selection: WidehourDetail
    @ViewBuilder let content: (String?) -> Content
    @State private var value: String?
    @State private var source: WidehourDetail = .date

    var body: some View {
        content(source == selection && selection != .date ? value : nil)
            .task(id: selection) {
                value = nil
                source = selection
                guard selection != .date else { return }
                let service = LiveDeskWeatherService()
                while !Task.isCancelled {
                    if selection == .weather {
                        var summary = service.cachedSummary()
                        if service.authorizationState == .authorized && summary?.isStale != false {
                            summary = try? await service.refresh()
                        }
                        guard !Task.isCancelled else { return }
                        if service.authorizationState == .authorized, DeskWeatherAttributionStore().load() != nil,
                           let summary, !summary.isStale {
                            let temp = Measurement(value: summary.temperatureCelsius, unit: UnitTemperature.celsius)
                            value = temp.formatted(.measurement(width: .abbreviated, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0)))) + " · " + summary.condition
                        } else { value = nil }
                    } else {
                        value = nextEvent()
                    }
                    do { try await Task.sleep(for: .seconds(60)) } catch { return }
                }
            }
    }

    private func nextEvent() -> String? {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
        let store = EKEventStore()
        let now = Date()
        let query = store.predicateForEvents(withStart: now, end: now.addingTimeInterval(86400), calendars: nil)
        guard let start = store.events(matching: query).filter({ !$0.isAllDay && $0.startDate >= now && $0.status != .canceled })
            .compactMap({ $0.startDate }).min() else { return nil }
        let time = start.formatted(date: .omitted, time: .shortened)
        return Calendar.current.isDateInToday(start) ? "Busy \(time)" : "Busy tomorrow \(time)"
    }
}
