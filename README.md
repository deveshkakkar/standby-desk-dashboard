# Standby Desk Dashboard

A native iOS productivity dashboard built with SwiftUI and WidgetKit.

The product combines a customizable full-screen desk display with focused widgets for iPhone StandBy. The MVP is offline-first, requires no account, and keeps all initial offline functionality free.

See [Implementation Plan](docs/IMPLEMENTATION_PLAN.md) for architecture, delivery phases, acceptance criteria, and verification requirements.

## Development

Open `StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj` in Xcode 16.2 or newer. The project targets iOS 17 and uses SwiftUI, SwiftData, Swift Testing, and XCTest UI tests.

Regenerate the Xcode project after adding or moving source files:

```sh
bundle install
bundle exec ruby scripts/generate_xcode_project.rb
```
