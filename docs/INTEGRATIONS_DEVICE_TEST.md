# Connected Integrations Device Test

Run this checklist on a signed physical iPhone after enabling the HealthKit and WeatherKit capabilities for the app identifier. Use an iPhone that supports StandBy; repeat the reduced-luminance checks on an Always-On model when available.

## 1. Desk Session Live Activity

1. Open **Integrations**, select 2 hours, and tap **Start Desk Session**.
2. Lock the iPhone, place it landscape on a charger, and enter StandBy.
3. Tap the Desk Session Live Activity to expand it.
4. Confirm the countdown updates without app-driven per-second refreshes.
5. Confirm weather, next reminder, and water summary remain legible in normal and reduced-luminance modes.
6. Tap **End Session** from the Live Activity and confirm it disappears.
7. Start another session, force-quit the app, reopen it, and confirm the active state is reconciled.

Expected: the Live Activity expands to the supported full-screen StandBy presentation. It is not a permanent replacement for Apple’s StandBy clock and cannot exceed eight hours.

## 2. Apple Reminders

1. Tap **Connect Reminders** and grant full access.
2. Confirm incomplete reminders appear in deterministic due-date/priority order.
3. Complete one reminder in the app and verify it is completed in Apple Reminders.
4. Revoke access in Settings, return to the app, and confirm the fallback state does not show stale reminder data.

## 3. Siri and App Shortcuts

1. Open Shortcuts and confirm these actions exist: **Start Desk Session**, **End Desk Session**, **Log Water**, **Complete Next Reminder**, and **Refresh Desk Widgets**.
2. Run each action once from Shortcuts.
3. Run **Start Desk Session** and **Log Water** through Siri.
4. If the iPhone has an Action Button, assign one action and run it while locked.

## 4. HealthKit Water Sync

1. Tap **Connect Health** and grant dietary-water read/write access.
2. Tap **Log 250 mL** and verify the local Water Goal increases.
3. Open Health and verify a 250 mL dietary-water sample from Desk Dashboard exists.
4. Run **Log Water** from Shortcuts and verify both local and Health totals increase.
5. Revoke Health write access and log again; confirm the local Water Goal still increases and the app does not claim Health was updated.

## 5. WeatherKit and Weather Widget

1. Tap **Connect Weather**, grant location access, and verify current plus hourly conditions appear.
2. Start a Desk Session and confirm its weather summary matches the app snapshot. Weather is not a separate entry in the shipped widget catalog.
3. Disable network access and confirm the last valid snapshot remains visible rather than fabricated data.
4. Wait beyond one hour and confirm the cached weather state is treated as stale when refreshed; do not interpret a cached Live Activity summary as live weather.
5. Deny location access and confirm the app shows a recovery message without deleting the last valid snapshot.

## Evidence to send back

- iPhone model and iOS version.
- Screenshot of the expanded Desk Session in StandBy.
- Screenshot of the weather summary in the Desk Session Live Activity.
- Pass/fail for Reminders completion, all five Shortcuts, Health water write, and Weather refresh.
- Any permission, entitlement, locked-device, reduced-luminance, or expiry failure.
