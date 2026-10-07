# Phase 1 Device Test — Desk Clock Widget

Run this checklist on an Always-On iPhone and a non-Always-On iPhone before marking Phase 1 complete.

## Install and seed

1. Install the current `feature/clock-widget-slice` build.
2. Launch the app and tap **Add Dashboard** once.
3. Confirm the dashboard remains after force-quitting and reopening the app.

## Widget gallery and configuration

1. Add the **Desk Clock** widget in the `systemSmall` family.
2. Confirm its gallery snapshot is populated and contains no loading indicator.
3. Edit the widget and switch **Time Zone** between **Dashboard Time Zone** and **UTC**.
4. Toggle **Show Dashboard Name** and confirm the name appears and disappears.

## StandBy

1. Place the Desk Clock widget in StandBy while the phone is landscape, charging, and locked.
2. Confirm the time remains legible at desk distance and advances across at least two minute boundaries.
3. Confirm reduced-luminance mode uses a black background with readable content and no numeric transition.
4. Confirm the app does not imply control over StandBy page selection, Smart Rotate, refresh timing, or display timeout.

## Resilience

1. Force-quit the app and confirm the last clock presentation remains available.
2. Reboot the phone and confirm the last clock presentation remains available.
3. Remove and reinstall the app, add the widget before creating a dashboard, and confirm the bundled fallback renders safely.
4. Launch the app, add a dashboard, and confirm the widget eventually replaces the fallback after the reload request.

## Evidence to capture

- Widget gallery screenshot.
- Normal StandBy screenshot on each hardware class.
- Reduced-luminance StandBy screenshot.
- Notes for force-quit, reboot, fallback, and propagation behavior, including observed reload delay without treating it as guaranteed timing.
