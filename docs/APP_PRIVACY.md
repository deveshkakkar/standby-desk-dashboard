# App Store privacy answers — first release

Source review: December 6, 2026. Applies to the iPhone app and widget extension on
`release/first-release-readiness`. Recheck these answers when integrations or SDKs
change. This is the submission worksheet, not a record of an App Store submission.

## Nutrition label answers

- **Do you or your third-party partners collect data from this app? No.** Select
  **Data Not Collected** for this implementation.
- **Data linked to the user: None collected.** Local personal records can identify
  their owner on the device; that does not mean the developer receives them.
- **Data used to track the user: No.** No advertising, cross-app tracking, data
  broker, account system, analytics SDK, remote crash reporter, or developer backend
  appears in the code. No tracking permission or advertising identifier is used.

These answers distinguish access from collection. Apple defines collection as
transmission with retention beyond servicing a real-time request; on-device-only
processing is excluded. Its guidance also says developers need not disclose data
collected by Apple itself through Apple frameworks/services. See
[Apple's App Privacy Details guidance](https://developer.apple.com/app-store/app-privacy-details/).
Optional permission alone is not a reason to omit collected data from a label.

## Data inventory and destinations

| Data type / feature | What the code accesses or stores | Off-device handling | Linked / tracking for this app's label |
| --- | --- | --- | --- |
| Health | Today's dietary-water sum; water amounts explicitly logged; local water goals and medication check-ins | HealthKit reads/writes the user's Apple Health store only after authorization; no developer upload. Apple's Health/iCloud settings govern any Apple sync. | Not collected by developer; neither linked nor tracked off device by this app |
| Other User Content | Calendar event title, start/end time, location, URL; incomplete reminder title, due date, priority, identifier; chosen reminder completion | EventKit accesses system stores; the app does not upload these records. Calendar/reminder accounts may sync independently through the user's configured providers. | Not collected; no tracking |
| Other User Content / app preferences | Screen names/captions, notes, tasks, habits, countdowns, routines, counters, launcher destinations, favorites, timer state, time zone and display settings | SwiftData, standard UserDefaults, App Group UserDefaults/JSON files; shared locally with widgets, App Intents and Live Activities. No developer upload. | Not collected; no tracking |
| Other Financial Info | Manually logged quick-expense amounts and monthly budget; no payment credentials, bank connection, or purchase processing | Local App Group storage only | Not collected; no tracking |
| Location | A one-shot Core Location fix when the user refreshes weather | Passed to Apple WeatherKit to service the weather request; no coordinate cache or developer endpoint | Apple service handling; not linked to an identity or tracked between requests according to Apple |
| Search History / Usage Data | Catalog search and UI state; local favorites and widget diagnostics | Search is local; diagnostics report local storage/refresh status, with no telemetry upload | Not collected; no tracking |
| Identifiers / contact / media / diagnostics | Local record UUIDs support storage; no account ID, advertising ID, contact-book, photo, microphone, or camera access; no custom remote diagnostics | No developer transmission | Not collected; no tracking |

## Network calls and weather precision

`WeatherIntegration.swift` calls `WeatherService.shared.weather(for:)` and
`WeatherService.shared.attribution`. It downloads Apple's supplied dark/light
attribution marks with `URLSession.shared.data(from:)`, caches those images and
Apple's legal URL, and stores a forecast snapshot (conditions, temperatures, hours,
update time, and the generic name “Current Location”). No raw coordinates are
written into that snapshot. HTTP requests still reach Apple and its delivery
infrastructure; “Data Not Collected” does not mean this optional feature is offline.

Approximate/coarse location is sent to Apple when the user grants approximate
location. **The app currently passes the Core Location result unchanged and does
not enforce coarse precision**; a precise-location grant can supply precise
coordinates. Do not describe this build as always sending only coarse location.
Apple states that WeatherKit uses location only for forecasts, does not associate
it with personally identifiable information, and does not track it between requests:
[WeatherKit privacy](https://developer.apple.com/weatherkit/).

User-selected launcher URLs, calendar-event URLs, and the weather attribution link
can open another app or a website. The selected destination handles those requests
under its own policies; this app does not add tracking parameters. Siri/Shortcuts
and Live Activities use Apple's system frameworks, with no custom push server or
remote activity token registration in this code.

## Permissions and manifest consistency

`Info.plist` retains only the protected-resource keys used by the shipped code:

- `NSHealthShareUsageDescription` / `NSHealthUpdateUsageDescription`:
  `HealthKitWaterService.requestAccess`, water sum query, and explicitly logged saves.
- `NSLocationWhenInUseUsageDescription`: `OneShotLocationProvider` calls
  `requestWhenInUseAuthorization` and `requestLocation`; no Always/background grant.
- `NSCalendarsFullAccessUsageDescription`: `CalendarAccessCard.requestAccess` calls
  `requestFullAccessToEvents`; Next Event and Day Agenda read events. No calendar
  event writes are implemented.
- `NSRemindersFullAccessUsageDescription`: `EventKitRemindersService` requests full
  access, reads incomplete reminders, and saves the selected completion.

WeatherKit has no usage-description key. The app's
`StandbyDeskDashboard.entitlements` enables `com.apple.developer.weatherkit` and
`com.apple.developer.healthkit`, and the project references that file in both app
configurations. The weather service actually calls the WeatherKit APIs. Provisioned
entitlement approval and live service behavior still require signed-device checks.

Both app and widget `PrivacyInfo.xcprivacy` files declare an empty
`NSPrivacyCollectedDataTypes` array and `NSPrivacyTracking = false`, matching the
answers above. Their required-reason API declarations cover UserDefaults: `CA92.1`
for the app's own settings and `1C8F.1` for app/extension shared settings (the widget
uses `1C8F.1`). These API reasons explain local storage access, not data collection.
The manifests are unchanged by this task.

## Public-source hardening follow-up (December 7, 2026)

The ordinary-user policy is now [PRIVACY.md](../PRIVACY.md). Sensitive Health,
Reminders, water, medication and expense mutation intents declare authentication;
selected sensitive display surfaces are marked privacy-sensitive for system
redaction. These declarations still need locked-device verification and do not
promise that displayed labels or existing Live Activity content are always hidden.
Permission revocation does not erase saved state. There is no complete erase-all
control; the public policy documents per-surface deletion and shared-container
retention limitations. See [the release receipt](PUBLIC_RELEASE_READINESS.md).
