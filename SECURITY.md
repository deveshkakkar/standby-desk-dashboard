# Security

This project is preparing its first public source preview. There is no supported
stable release yet. Security fixes target the current default branch and release
candidate; older snapshots do not have a maintenance guarantee.

Please report suspected vulnerabilities privately using GitHub's **Report a
vulnerability** on this repository's Security tab when available. If private
reporting is unavailable, use the contact on the owner's GitHub profile to request
a private channel. Do not put credentials, personal records or exploit details
in a public issue. A minimal reproduction, affected revision and impact help.
There is no promised response SLA or paid bounty.

No signing keys, profiles, local xcconfig files, personal device exports or real
Health/Reminders data belong in commits or test artifacts. Use synthetic demo data.
Rotate any exposed credential; removing its current file does not clear history.

The app has no developer-operated backend or analytics SDK. Shared App Group files
are accessible to the app and its entitled extension, and are not an independent
encryption boundary. Widgets/Live Activities can appear on locked displays. See
[privacy](PRIVACY.md) and the [release evidence](docs/PUBLIC_RELEASE_READINESS.md).

Automated checks supplement, rather than replace, full history, binary asset,
hosted artifact and dependency review before publication. Keep workflow tokens
read-only and never execute fork code in a privileged pull_request_target workflow.
