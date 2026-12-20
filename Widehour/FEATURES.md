# Making the controls work on Crossing

## Clock

The clock is already full size when the app opens. The only required information is local time. The first launch shows the controls once, with a visible Hide controls action. Tap the face to bring them back. Restore the last deliberate visibility choice on relaunch. Retain accessible Help through Display and keep a clear way to exit a launched saved screen.

The resting view is time, date and the scene. In Cobalt the time is ice blue, secondary information is muted blue, and the warm accent marks Focus and selected choices. No branding on a resting clock. The boat spans roughly 6.8% of a 2.16:1 landscape viewport and 11.4% of portrait width. Its position changes with the minute. The current time carries the whole composition even when the boat passes into a reflection.

| Shown state | Placement and behavior |
| --- | --- |
| Portrait | Hide controls and Save at opposite safe edges. A 30 pt decorative mark can sit between them. Customize, Focus and Display occupy the first bottom row. Retain Clock, Screens, Widgets and Integrations below. |
| Landscape | Omit the mark. Center the date above the time. Keep the same upper corners and combine the lower actions in one strip. Clock is implicit on this page. Separate clock actions from the three other destinations with a thin divider. |
| Controls hidden | Remove both strips. Keep the date, digit baselines and waterline fixed to within one display pixel during a normal show/hide. The buttons must leave the accessibility tree when hidden. |
| Compact or enlarged text | Maintain at least 44 × 44 pt hit areas and stay inside safe areas. Let actions wrap or move secondary destinations into a labeled More menu. Preserve Hide, Exit, Save and Focus. Never truncate a running or paused value. |
| Sheet open | Adjust the preview to the space above a portrait sheet or beside a landscape sheet. Keep all the digits visible. Allow scrolling for long lists. Return to the original framing on dismissal. A tab destination can use an existing native page. |

## Above the time

This is the only new control for extra information on Crossing. Customize → Above the time gives Date only, Weather, Next event or Desk Note. Date is the starting selection. Allow one optional detail. Keep an existing date toggle working independently. Preserve AM or PM in 12-hour mode, including with the date hidden.

- Weather can sit beside the date. Use the actual unit preference and an accessible spoken condition. If space is tight, drop the date before dropping the temperature or clock period.
- The next event uses one short line. Prefer a privacy-safe “Busy 11:30 AM” with a distinct current clock period. Offer event titles only through explicit consent. A note is also private. A note or event takes the place of the date. Use localized full times when needed to distinguish the next event from the current day period.
- Fit the line without moving the time. Drop decorative icons and the optional date first. Truncate a long title before its time, keeping an accessible full value when permitted. If still too wide, place the detail on a separate line only where space permits. Never squeeze the clock.
- Use existing data providers. Ask for access only when the person selects the corresponding integration. Explain what will be visible from across the room. Canceled, denied, unavailable or stale sources fall back to the date or the user's date-off choice. Do not prompt on launch. Do not show sample values in the live app. Store only the chosen source and relevant safe preferences. Exclude private content from saved thumbnails, app-switcher snapshots, logs and previews by default.
- If the actual app lacks a provider, retain the working controls, hide the unsupported choice and list the gap. Keep the core clock usable offline.

## Focus

Clock and Focus use the same session. An idle shortcut reads Focus. While paused the visible control reads “Focus” and “Paused · 24:46” on separate lines. Running shows time remaining. Keep this detail on the controls so that the resting wall clock stays clean.

Opening the timer never starts or resumes it. On Crossing the countdown replaces the time in the same position. Show minutes in ice and seconds in amber, including the reflection. The header states phase, round and status. Use a single Start Focus, Pause Focus or Resume Focus action near the bottom. Keep Clock for return and Options for the existing session commands. Do not change durations or reset a session on entry, exit, rotation, customization, backgrounding or a saved-screen launch. Continue to support breaks and saved timer layouts.

When the timer runs, update only the changed digits, reflection and timer label each second. The ferry follows wall time. Cache the scenery. A paused interval must hold its exact value. Preserve meaningful phase names with VoiceOver and avoid announcing every second. Keep the other faces' existing Focus behavior and always return to the original face.

## Display and saved screens

Swipe down to dim or up to brighten the foreground display only. Show a percentage for roughly 0.75 seconds, replacing the date temporarily if space is tight. Respect the native minimum and restore the saved baseline on Reset. Keep the accessible slider reachable and exclude controls, sheet scrolling and screen edges from gesture recognition. Preserve dimming through rotation and restore prior brightness on exit. Prevent flashes. The example time selector belongs only to the HTML study.

Customize shows named miniature renderings and a checkmark. Preserve the legacy faces, colors, captions, time zones, date, seconds and other controls in the existing native experience. Avoid a second setup journey. Save opens a prefilled, renameable sheet and does not focus the keyboard automatically. Keep edit details collapsed on a quick save. A successful write shows the actual saved name. Clear confirmation on a different look or navigation. Preserve dirty-edit safeguards, in-place identity and retry behavior.

Open a saved screen directly from Screens. Limit its revealed actions to Exit, Hide controls, Focus and Display. Keep its snapshot separate from the quick clock. Exit restores the original quick look and brightness even after adjusting display settings or opening Focus. The active Focus session is shared across these actions.

## Widgets

Use representative, accurate previews and plain descriptions. The illustrations show four examples. Retain the full actual WidgetKit catalog, search, favorites and setup instructions. Keep the preview clock visible when space permits. In landscape a scrolling list can sit beside it. In portrait a smaller full-width landscape preview above the list avoids cutting through the large hour. Omit the preview if it compromises navigation or large type. Preserve all native integrations. Never imply that adding a system widget embeds it over Crossing.

## Acceptance checks

| Start | Input | Expected |
| --- | --- | --- |
| Clean install, offline | Launch | Clock reads immediately. No grants, accounts or setup. |
| Clock, controls visible | Hide controls, tap the face | Same pixels for the digits and coast before and after. |
| Clock | Customize → Above the time → Weather | One optional detail. Denied access returns safely. Check a long event and a missing note. |
| Clock with chosen face | Save → Save | Two taps and one record. A subsequent live change leaves the copy intact. |
| Clock | Screens → saved card | Two taps. Enter Display, reset, open Focus, return, then Exit. Previous quick face and dim level return. |
| Screens | Edit → another palette → Save | Same record ID. Cancel a dirty edit and verify protection. |
| Clock with paused session | Focus → Resume Focus | First tap still shows 24:46. Only the second starts the countdown. |
| Clock with hidden controls | Downward swipe, upward swipe | One adjustment each. No accidental tap, permanent HUD or device brightness change. |

Check both orientations on a compact and large phone, maximum text, VoiceOver, Reduce Motion, high contrast and light/dark appearances. Use real captures for final comparison. Include an uncut return from paused Focus, a saved design relaunch and a device widget update when hardware is available. Report measured taps, scrolling and typing separately. No automated check substitutes for a first-use trial.
