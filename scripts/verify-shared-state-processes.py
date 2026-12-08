#!/usr/bin/env python3
import pathlib, subprocess, sys, tempfile

root = pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as td:
    temp = pathlib.Path(td)
    worker = temp / "main.swift"
    worker.write_text('''import Foundation
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let iterations = Int(CommandLine.arguments[2])!
let store = WidgetUtilityStateStore(directoryURL: dir)
for _ in 0..<iterations { try store.updateCounter(for: "shared", step: 1, operation: .increment) }
''')
    binary = temp / "worker"
    sources = [
        "StandbyDeskDashboard/Shared/AppGroupIdentifiers.swift",
        "StandbyDeskDashboard/Shared/SharedStateStorage.swift",
        "StandbyDeskDashboard/Shared/WidgetUtilityState.swift",
        str(worker),
    ]
    subprocess.run(["swiftc", *sources, "-o", str(binary)], cwd=root, check=True)
    state_dir = temp / "state"
    workers = [subprocess.Popen([str(binary), str(state_dir), "40"]) for _ in range(4)]
    if any(p.wait() != 0 for p in workers):
        raise SystemExit("worker failed")
    reader = temp / "reader-main.swift"
    reader.write_text('''import Foundation
let store = WidgetUtilityStateStore(directoryURL: URL(fileURLWithPath: CommandLine.arguments[1]))
print(store.counter(for: "shared").count)
''')
    reader_binary = temp / "reader"
    reader_main = temp / "main.swift"
    reader_main.write_text(reader.read_text())
    subprocess.run(["swiftc", *sources[:-1], str(reader_main), "-o", str(reader_binary)], cwd=root, check=True)
    result = subprocess.check_output([str(reader_binary), str(state_dir)], text=True).strip()
    if result != "160":
        raise SystemExit(f"expected 160, got {result}")
print("shared-state process test passed: 160 increments")
