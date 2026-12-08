# Development and signing

The project uses Ruby 3.3.6 and the locked Bundler version (2.5.23) for the
Xcode project generator. Install the declared gems before regenerating:

```sh
mise install # or another Ruby version manager that reads .ruby-version
gem install bundler -v 2.5.23
bundle install
bundle exec ruby scripts/generate_xcode_project.rb
bundle exec bundle-audit check --update
```

`Config/Base.xcconfig` is checked in and supplies the stable App Group identifier.
For a physical-device build, copy `Config/Local.xcconfig.example` to
`Config/Local.xcconfig` and replace the placeholder with the Team ID from your
Apple Developer account. The local file is ignored and must not be committed.

Simulator builds do not require a signing certificate. Use the checked-in
simulator override when invoking `xcodebuild`:

```sh
xcodebuild -xcconfig StandbyDeskDashboard/Config/Simulator.xcconfig \
  -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj \
  -scheme StandbyDeskDashboard \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test
```

The simulator override disables code signing only; it keeps the App Group build
setting and Info.plist substitution active so shared-storage paths are exercised.
Distribution signing and entitlement approval still require a signed physical
device, as documented in the release checklists.
