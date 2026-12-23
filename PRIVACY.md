# Widehour privacy policy

Updated December 23, 2026. This policy covers Widehour, its widgets and its Desk Session Live Activity. Earlier builds used the name StandBy Desk Dashboard.

There is no account, advertising, tracking, analytics SDK, remote crash reporter,
or developer-operated server in this app. The developer does not receive your
screen configurations or personal records. Optional Apple integrations make
network requests and are not entirely offline.

## What stays on your device

Clock designs, display settings, captions, notes, habits, counters, routines, focus timers, water goals,
medication check-ins and manually entered expenses are stored locally. SwiftData
stores screen records. App Group files and preferences share selected state with
the widget extension and App Intents. These are local shared storage, not a separate
encrypted vault. Device backups may include app data according to your settings.

Quick Expense has no bank connection or payment processing. Medication Check is
a personal checklist, not medical advice or a verified medication-adherence record.

## Optional permissions

- **Calendar** — If you choose Next event, Widehour reads calendar events on the device to find the next timed event in the coming 24 hours. The clock shows “Busy” and the start time. Widehour does not edit your calendar or send events to the developer.
- **Reminders** — reads incomplete reminders and can complete a reminder you select.
- **Health** — reads today's dietary water and saves water entries when requested
  and authorized. Local widget water records and Apple Health records are distinct.
- **Location and weather** — Widehour requests a location fix for Apple Weather when you choose or refresh weather. While weather is selected, Widehour can refresh a stale forecast when the app is open.
  If you allow Precise Location, precise coordinates can be sent. The app does not
  force approximate precision. Cached forecasts contain a generic location name,
  not raw coordinates. Apple's attribution images are downloaded and cached too.

Your calendar, reminders and Health data may sync through Apple or your configured
account providers independently of this app. Weather requests are handled under
[Apple's WeatherKit policies](https://developer.apple.com/weatherkit/). Links and
launcher destinations open apps or websites governed by their own policies.

## Locked displays

Widget labels, medication check-ins, water and expense information may be visible
on the Home Screen, Lock Screen or StandBy. Desk Session Live Activities can show
a reminder title and water summary. Do not configure sensitive labels on a shared
desk. Remove sensitive widgets and end Live Activities before leaving the device
visible to others. System privacy settings and authentication behavior vary by
surface; current locked-device behavior still needs signed-device verification.

## Control, retention and deletion

Revoke Calendar, Reminders, Health and Location access in iOS Settings (Health
permissions can also be managed in Health). Revocation stops future authorized
access; it does not erase previously saved local records or already displayed
Live Activity content. End a Desk Session to dismiss its activity. Removing a
widget does not promise deletion of its stored state.

Delete a screen in the Screens library to remove that screen and its published
snapshot. Widget controls reset individual supported records, but there is no
complete in-app erase-all control. Uninstalling removes the app container; shared
App Group data can remain while another group member is installed. Backups and
system calendar/Health/Reminders records have their own retention. Delete Health
entries in Apple Health and manage reminders in Reminders; deleting this app does
not erase those system records. There is no server-side copy for the developer
to delete.

For privacy questions, email [atlas.kakkar@gmail.com](mailto:atlas.kakkar@gmail.com). If you contact support, your email address and message reach the support inbox. Please leave out private notes, calendar entries, health records, expense details and identifying screenshots.
