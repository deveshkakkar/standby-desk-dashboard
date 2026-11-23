# Standby Desk Dashboard

A native iOS productivity dashboard built with SwiftUI and WidgetKit.

The product combines a customizable full-screen desk display with focused widgets for iPhone StandBy. The MVP is offline-first, requires no account, and keeps all initial offline functionality free.

See the [Implementation Plan](docs/IMPLEMENTATION_PLAN.md) for architecture and scope, and the [North Star Build Prompt](docs/NORTH_STAR_PROMPT.md) for the durable execution and skill-routing contract.

## Development

Open `StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj` in Xcode 16.2 or newer. The project targets iOS 17 and uses Swift 6.0, SwiftUI, SwiftData, WidgetKit, Swift Testing, and XCTest UI tests.

The checked-in foundation was generated and verified with:

- Xcode 16.2 (build 16C5032a)
- Apple Swift 6.0.3
- iOS 17.0 minimum deployment target
- iPhone-only device family

The application and widget extension share the `group.com.deveshkakkar.StandbyDeskDashboard` App Group. The `systemSmall` gallery contains 11 differentiated widgets: Pomodoro, Countdown, Habit Check-in, Desk Note, Quick Counter, Last Done, Routine Checklist, Desk Launcher, Water Goal, Medication Check, and Quick Expense. Native-overlap clock, reminders, calendar, world-clock, and weather widgets are intentionally left to Apple. Shared interactive state crosses the process boundary through the App Group.

Foreground desk screens are configured in the Screens tab. Flip Clock uses a two-stage split-flap transition, and every clock can follow the system format or force 12/24-hour time. Focus Screen shares configurable focus, short-break, long-break, auto-start, and Skip behavior with the Pomodoro widget. Foreground screens include an app-local night dimmer, default to minute-cadence burn-in protection, and auto-hide their controls until the display is tapped. They remain native SwiftUI surfaces; they do not replace Apple’s system StandBy faces.

The Integrations tab provides Apple Reminders, HealthKit water logging, WeatherKit, five Siri/App Shortcuts, and a Desk Session Live Activity. Apple does not provide an API for a third-party app to replace the permanent StandBy clock; in StandBy, the supported full-screen path is to tap the Desk Session Live Activity and expand its Lock Screen presentation.

The Screens tab provides configurable foreground landscape experiences. Users can create Flip Clock, Minimal Clock, and Focus Screen presets; configure theme, timezone, time format, date, seconds, dimming, and caption; then launch a distraction-free display that keeps the device awake only while it is presented.

Regenerate the Xcode project after adding or moving source files:

```sh
bundle install
bundle exec ruby scripts/generate_xcode_project.rb
```

Run the focused test plans with:

```sh
xcodebuild test -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj -scheme StandbyDeskDashboard -testPlan UnitIntegration -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
xcodebuild test -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj -scheme StandbyDeskDashboard -testPlan UI -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

## Release verification

The [first-release contract](docs/FIRST_RELEASE.md) tracks acceptance and evidence gaps. Pull requests run the UnitIntegration and UI plans, Release static analysis, and screenshot capture on iPhone 16 Pro and iPhone SE simulators. The Actions artifacts include logs, xcresults, and exported screenshots for review.

Run supplementary native domain regressions without a simulator:

```sh
bash scripts/verify-domain.sh /absolute/path/to/session-scratch/domain-checks
```

This runner covers timer, minute scheduling, task/habit, and utility state. It does not replace the full iOS tests. Before release, run the [device acceptance checklist](docs/PHASE1_DEVICE_TEST.md) on Always-On and non-Always-On iPhones and the [Integrations device checklist](docs/INTEGRATIONS_DEVICE_TEST.md) on signed hardware. Automated screenshots do not establish physical StandBy acceptance.
