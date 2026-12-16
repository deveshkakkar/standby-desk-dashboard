import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct EndDeskSessionLiveActivityIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "End Desk Session"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        for activity in Activity<DeskSessionAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}

private extension ActivityViewContext where Attributes == DeskSessionAttributes {
    var countdown: Text {
        let start = attributes.startedAt
        return Text(timerInterval: start...max(start, state.endsAt), countsDown: true)
    }
}

struct DeskSessionLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DeskSessionAttributes.self) { context in
            DeskSessionStandByView(context: context)
                .privacySensitive()
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "standbydesk://integrations/desk-session"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Desk", systemImage: "desktopcomputer")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    context.countdown
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.nextReminderTitle)
                            .privacySensitive()
                            .lineLimit(1)
                        Spacer()
                        Button(intent: EndDeskSessionLiveActivityIntent()) {
                            Image(systemName: "stop.fill")
                        }
                        .buttonStyle(.plain)
                    }
                }
            } compactLeading: {
                Image(systemName: "desktopcomputer")
            } compactTrailing: {
                context.countdown
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "desktopcomputer")
            }
            .keylineTint(.cyan)
            .widgetURL(URL(string: "standbydesk://integrations/desk-session"))
        }
    }
}

private struct DeskSessionStandByView: View {
    @Environment(\.isActivityFullscreen) private var isActivityFullscreen
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let context: ActivityViewContext<DeskSessionAttributes>

    var body: some View {
        if isActivityFullscreen {
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(context.attributes.title)
                        .font(.title2.bold())
                    context.countdown
                        .font(.system(size: 54, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("Remaining")
                        .font(.headline)
                }
                Spacer(minLength: 8)
                VStack(alignment: .leading, spacing: 12) {
                    deskMetric("cloud.sun.fill", context.state.weatherSummary)
                    deskMetric("checklist", context.state.nextReminderTitle)
                    deskMetric("drop.fill", context.state.waterSummary)
                    Button(intent: EndDeskSessionLiveActivityIntent()) {
                        Label("End Session", systemImage: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: 260, alignment: .leading)
            }
            .padding(24)
            .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.72 : 1))
        } else {
            HStack(spacing: 14) {
                Image(systemName: "desktopcomputer")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.attributes.title).font(.headline)
                    context.countdown.monospacedDigit()
                    Text(context.state.nextReminderTitle)
                        .font(.caption)
                        .lineLimit(1)
                }
                Spacer()
                Button(intent: EndDeskSessionLiveActivityIntent()) {
                    Image(systemName: "stop.fill")
                }
                .buttonStyle(.plain)
            }
            .padding()
            .foregroundStyle(.white)
        }
    }

    private func deskMetric(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).lineLimit(2)
        } icon: {
            Image(systemName: symbol)
        }
    }
}
