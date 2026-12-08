# Development and signing

The project uses Ruby 3.3.6 and the locked Bundler version (2.5.23) for the
Xcode project generator. Install the declared gems before regenerating:

```sh
mise install # or another Ruby version manager that reads .ruby-version
gem install bundler -v 2.5.23
bundle install
bundle exec ruby scripts/generate_xcode_project.rb
bundle exec bundler-audit check --update
```

`StandbyDeskDashboard/Config/Base.xcconfig` is checked in and supplies stable
App Group and bundle identifier defaults. For a physical-device build, copy
`StandbyDeskDashboard/Config/Local.xcconfig.example` to
`StandbyDeskDashboard/Config/Local.xcconfig` and replace all example values with
your Team ID, App Group, and app/widget bundle identifiers. The local file is
ignored and must not be committed.

Simulator builds do not require a developer certificate. Use the checked-in
ad-hoc simulator override when invoking `xcodebuild`:

```sh
xcodebuild -xcconfig StandbyDeskDashboard/Config/Simulator.xcconfig \
  -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj \
  -scheme StandbyDeskDashboard \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test
```

The simulator override uses ad-hoc identity `-`; it keeps signing enabled and
the App Group build setting and Info.plist substitution active so shared-storage
paths are exercised. Distribution signing and entitlement approval still require
a signed physical device, as documented in the release checklists.

Project files, shared schemes and test plans are generated outputs. Put source-list
or build-setting changes in the generator, and personal signing in Local.xcconfig.
Regeneration replaces those generated outputs; it does not preserve arbitrary
manual edits inside the project. Commit or back up such edits and port the intended
changes into the generator first. The release remediation uses a separate worktree
and leaves the owner's original uncommitted project untouched.

Local remediation verification used Ruby 3.2.2 with Bundler 2.5.23; the pinned CI
Ruby 3.3.6 job still needs hosted execution. Command Line Tools 6.3.3 on the audit
machine compiles the SwiftPM test bundle but lacks `lib_TestingInterop.dylib`, so
Swift Testing cannot execute there. The independent process harness below executes
Foundation persistence checks without Swift Testing; it does not replace either
complete Xcode plan:

```sh
python3 scripts/verify-shared-state-processes.py
```
