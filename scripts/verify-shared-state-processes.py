#!/usr/bin/env python3
"""Exercise production file locks using independent worker processes."""
import pathlib, subprocess, tempfile

root = pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as td:
    temp = pathlib.Path(td)
    worker = temp / "main.swift"
    worker.write_text('''import Foundation
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let iterations = Int(CommandLine.arguments[2])!
let store = WidgetUtilityStateStore(directoryURL: dir)
for _ in 0..<iterations {
    try store.updateCounter(for: "shared", step: 1, operation: .increment)
    try store.updateCounter(for: CommandLine.arguments[3], step: 1, operation: .increment)
}
''')
    binary = temp / "worker"
    sources = [
        "StandbyDeskDashboard/Shared/AppGroupIdentifiers.swift",
        "StandbyDeskDashboard/Shared/SharedStateStorage.swift",
        "StandbyDeskDashboard/Shared/WidgetUtilityState.swift",
        "StandbyDeskDashboard/Shared/CompetitorGapState.swift",
        str(worker),
    ]
    subprocess.run(["swiftc", *sources, "-o", str(binary)], cwd=root, check=True)
    state_dir = temp / "state"
    workers = [subprocess.Popen([str(binary), str(state_dir), "40", f"worker-{index}"]) for index in range(4)]
    if any(p.wait() != 0 for p in workers):
        raise SystemExit("worker failed")
    reader = temp / "reader-main.swift"
    reader.write_text(r'''import Foundation
let store = WidgetUtilityStateStore(directoryURL: URL(fileURLWithPath: CommandLine.arguments[1]))
guard store.counter(for: "shared").count == 160 else { fatalError("lost shared update") }
for index in 0..<4 {
    guard store.counter(for: "worker-\(index)").count == 40 else { fatalError("lost independent record") }
}
// Mutations must preserve bytes for both malformed and future-schema envelopes.
let dir = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("checks")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let url = dir.appendingPathComponent("widget-utility-state-v2.json")
let damagedStore = WidgetUtilityStateStore(directoryURL: dir)
for bytes in [Data("broken".utf8), Data(#"{"version":99,"newPayload":true}"#.utf8)] {
    try bytes.write(to: url)
    do {
        try damagedStore.updateCounter(for: "test", step: 1, operation: .increment)
        fatalError("unreadable state was overwritten")
    } catch { }
    let persistedBytes = try Data(contentsOf: url)
    precondition(persistedBytes == bytes)
}
try FileManager.default.removeItem(at: url)
let suite = "ProcessMigration.\(UUID().uuidString)"
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
var legacy = WidgetUtilityState()
legacy.counters["water"] = WidgetCounterRecord(count: 4)
defaults.set(try JSONEncoder().encode(legacy), forKey: "widget-utility-state-v2")
let migrated = WidgetUtilityStateStore(directoryURL: dir, legacyDefaults: defaults)
try migrated.updateCounter(for: "water", step: 1, operation: .increment)
legacy.counters["water"] = WidgetCounterRecord(count: 99)
defaults.set(try JSONEncoder().encode(legacy), forKey: "widget-utility-state-v2")
try migrated.updateCounter(for: "water", step: 1, operation: .increment)
precondition(migrated.counter(for: "water").count == 6)
struct Aborted: Error { }
let bytes = try Data(contentsOf: url)
let storage = SharedStateStorage<WidgetUtilityState>(key: "widget-utility-state-v2", currentVersion: 2, directoryURL: dir)
do {
    try storage.update({ value in value.counters.removeAll(); throw Aborted() }, fallback: WidgetUtilityState(), version: { $0.version })
    fatalError("aborted mutation succeeded")
} catch is Aborted { }
let afterAbort = try Data(contentsOf: url)
precondition(afterAbort == bytes)
do {
    try WidgetUtilityStateStore(defaults: nil).updateCounter(for: "test", step: 1, operation: .increment)
    fatalError("unavailable store accepted mutation")
} catch { }
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(secondsFromGMT: 0)!
let previous = Date(timeIntervalSince1970: 1_699_920_000)
let next = previous.addingTimeInterval(32 * 86_400)
let medication = MedicationCheckStore(defaults: defaults, calendar: calendar)
try medication.update(default: MedicationCheckState(), at: previous) { $0.taken = true }
let current = try medication.update(default: MedicationCheckState(), at: next) { _ in }
precondition(!current.taken)
let expense = QuickExpenseStore(defaults: defaults, calendar: calendar)
try expense.update(default: QuickExpenseState(), at: previous) { $0.expenses.append(ExpenseRecord(amount: 5, date: previous)) }
let monthly = try expense.update(default: QuickExpenseState(), at: next) { $0.expenses.append(ExpenseRecord(amount: 3, date: next)) }
precondition(monthly.spent == 3)
print("160")
''')
    reader_binary = temp / "reader"
    reader_main = temp / "main.swift"
    reader_main.write_text(reader.read_text())
    subprocess.run(["swiftc", *sources[:-1], str(reader_main), "-o", str(reader_binary)], cwd=root, check=True)
    result = subprocess.check_output([str(reader_binary), str(state_dir)], text=True).strip()
    if result != "160":
        raise SystemExit(f"expected 160, got {result}")
print("PASS: 160 shared + 160 independent increments; corrupt/future preservation; idempotent migration; rollback; unavailable storage; day/month rollover")
