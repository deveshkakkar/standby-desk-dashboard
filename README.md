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

The application and widget extension share the `group.com.deveshkakkar.StandbyDeskDashboard` App Group. The `systemSmall` gallery includes Desk Clock, Pomodoro, Countdown, Today Tasks, Habit Check-in, and Desk Note widgets. Clock snapshots and interactive state cross the process boundary through the App Group; task, habit, note, and countdown content is configured directly on each widget without requiring another dashboard.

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

Before completing the physical clock-widget gate, run the [Phase 1 device checklist](docs/PHASE1_DEVICE_TEST.md) on Always-On and non-Always-On iPhones.
