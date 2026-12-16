# ADR 001: Preserve the installed SwiftData store location

Status: accepted for source remediation; runtime acceptance pending.

The application uses SwiftUI's `modelContainer(for:inMemory:)`. Its implicit
`ModelConfiguration` uses `groupContainer: .automatic`. Apple documents this as
selecting the primary App Group container. This explains the group-container
CoreData paths in hosted test logs; those paths are not proof that widgets open
SwiftData or that records were lost.

“Private to the application process” means only the app opens this database. It
has never guaranteed a private app-sandbox directory. The widget extension uses
Codable snapshots and shared interaction state, not a ModelContainer. App Group
membership technically grants the extension access to files in that container.

Preserve the existing automatic location rather than relocating a live database
without an installed-user migration. Do not delete stores or silently substitute
an empty persistent database after an initialization failure. UI tests may opt
into an in-memory library through the existing DEBUG-only launch arguments.

Before any future relocation, fixture an installed store including SQLite sidecar
files, migrate through supported persistence APIs, verify identities and records,
and retain recovery data. Clean installation, relaunch persistence, revoked App
Group access and actual resolved URL must be tested with Xcode/signed hardware;
source inspection cannot complete that gate. The observed Code=512 recovery is
historical evidence, not an independently reproduced failure here.

Reference: [Apple ModelConfiguration initializer](https://developer.apple.com/documentation/swiftdata/modelconfiguration/init(_:schema:isstoredinmemoryonly:allowssave:groupcontainer:cloudkitdatabase:)).
