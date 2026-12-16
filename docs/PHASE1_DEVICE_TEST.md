# First-release device acceptance

Record candidate commit, date, iPhone model, iOS version, and pass/fail for each check. Run on an Always-On and a non-Always-On iPhone. Historical checks of the removed Desk Clock widget do not establish acceptance of this release.

## Clean install and offline use
1. Install the signed candidate. Verify Clock opens immediately, shows local time, and enters full screen in one tap. Exit, change style and color, then relaunch. Verify both choices persist. Open Help and check the distinction between full screen and StandBy widgets.
2. Open the Screens tab. Create each style: Flip Clock, Minimal Clock, Focus Screen.
3. Save a distinct name, theme, 12/24-hour format, seconds/date setting, and caption. Relaunch and confirm persistence.
4. Duplicate, pin/unpin, and delete a screen. Confirm the original survives duplication and deleted screens stay deleted after relaunch.
5. Disable network access. Repeat creation and launch; core functionality must remain available.

## Foreground Screens
1. Launch each style in landscape on compact and large displays. Check seconds, AM/PM, long captions, and all three themes for clipping and legibility.
2. Start, pause, resume, reset, and skip a Focus interval. Relaunch and confirm the countdown follows wall-clock time.
3. Edit the Pomodoro widget while a Focus Screen is open; return to the app and verify actions use the latest shared state.
4. Check manual and automatic interval starts, long-break cadence, and a 30-minute powered session.
   - Start a default 25-minute Focus timer with auto-start off. Background the app, check the widget before and after the deadline, then reopen the screen. Expect one completed round and an idle five-minute break. Record any widget refresh delay. The expired countdown must never count upward.
   - Start the break from the widget, pause in the app, then relaunch. Confirm both surfaces agree after refresh. Repeat with auto-start on and check that the next interval uses the original deadline.
5. Confirm chrome hides after eight seconds and a tap reveals it. VoiceOver keeps controls available; Reduce Motion removes flip rotation.
6. Confirm minute-only clocks change at the minute boundary. Check 75% dimming and minute-cadence content shifting.
7. Exit and confirm normal auto-lock resumes. Background/foreground the app and repeat.
8. Confirm the portrait rotation hint never covers Focus controls.

## StandBy Widgets
1. Enable StandBy in Settings. Charge the iPhone, turn it landscape, and lock it.
2. Hold a widget stack, tap Add, choose Desk Dashboard, and install each of the 11 shipped widgets: Pomodoro, Countdown, Habit Check-in, Desk Note, Quick Counter, Last Done, Routine Checklist, Desk Launcher, Water Goal, Medication Check, Quick Expense.
3. Configure widgets in Edit Widget. Verify preview, normal StandBy, reduced luminance, and tap actions after wake.
4. Force-quit and reboot; confirm stored state remains available. Check first-run fallbacks before configuration.
5. Check day/month rollover and two profiles of the same configurable widget. No blank, clipped, stale-success, or unreadable state is acceptable.
6. Verify reload messaging remains best-effort; no claim promises exact refresh timing or control over Apple’s clock faces.

## Automation and connected features
1. Create a Charger automation that opens the app or standbydesk://screens. Verify locked-device behavior and permission recovery without promising automatic unlock.
2. Complete INTEGRATIONS_DEVICE_TEST.md on the same candidate.

## Evidence
Capture normal/reduced-luminance screenshots, landscape screenshots for each style, and pass/fail notes for persistence, reboot, fallback, controls, permissions, and automation. Simulator screenshots supplement this matrix; they do not replace it.
