# Code and asset provenance

December 7, 2026: the owner confirmed redistribution rights for all included code
and the app icon, and explicitly approved MIT licensing. See LICENSE.

| Material | Repository evidence | Distribution basis |
| --- | --- | --- |
| Swift application and widget source | Native source tracked in project history; no vendored application framework | Owner rights confirmation; MIT |
| AppIcon.png | Introduced in `aaf439f4ddf7cfd1ea256d9d5c722e4b732dbb6a`; commit describes clock/productivity mark | Owner rights confirmation; MIT. Creation-tool provenance is not established by Git alone |
| Apple SF Symbols and system UI | Referenced by system image names, not bundled third-party image downloads | Apple platform assets remain subject to Apple's terms; MIT does not transfer Apple trademarks |
| WeatherKit attribution | Downloaded at runtime from Apple's attribution response | Display under WeatherKit requirements; not relicensed as original project art |
| README screenshots | Actual seeded simulator output from the workflow, with revision/run identified in screenshots/README.md | Owner application imagery; synthetic demo records |
| Ruby build tooling | Gemfile.lock; no vendored gems | Upstream gem licenses apply independently of this project's MIT license |

The name describes compatibility with Apple's StandBy feature. This project is
independent and is not affiliated with or endorsed by Apple. No legal trademark
clearance is claimed. Newly imported assets require their own rights review.
