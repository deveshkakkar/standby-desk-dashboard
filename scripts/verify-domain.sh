#!/bin/bash
# Supplementary native domain tests; not a replacement for the iOS test plans.
set -euo pipefail
cd "$(dirname "$0")/.."
output="${1:?Usage: bash scripts/verify-domain.sh ABSOLUTE_OUTPUT_DIRECTORY}"
case "$output" in /*) ;; *) echo "Output directory must be absolute" >&2; exit 2 ;; esac
mkdir -p "$output/tmp"
export TMPDIR="$output/tmp/"
developer="${DEVELOPER_DIR:-$(xcode-select -p)}"
compiler="$developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
sdk="$developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
frameworks="$developer/Platforms/MacOSX.platform/Developer/Library/Frameworks"
plugin_flags=()
if [[ "${SWIFT_MACRO_SANDBOX_DISABLED:-0}" == 1 ]]; then
  plugin_flags=(-Xfrontend -disable-sandbox)
fi
sources=(
  AppGroupIdentifiers ClockWidgetTimelineSchedule PomodoroWidgetState
  WidgetInteractionState WidgetUtilityState
)
source_paths=()
for name in "${sources[@]}"; do source_paths+=("StandbyDeskDashboard/Shared/$name.swift"); done
"$compiler" "${plugin_flags[@]}" -sdk "$sdk" -swift-version 6 \
  -emit-library -emit-module -enable-testing -module-name StandbyDeskDashboard \
  -emit-module-path "$output/StandbyDeskDashboard.swiftmodule" \
  -o "$output/libStandbyDeskDashboard.dylib" "${source_paths[@]}"
cat > "$output/DomainTestMain.swift" <<'SWIFT'
import Testing
import Darwin
@main enum DomainTestMain {
    static func main() async {
        let status: CInt = await Testing.__swiftPMEntryPoint()
        exit(status)
    }
}
SWIFT
"$compiler" "${plugin_flags[@]}" -sdk "$sdk" -swift-version 6 -parse-as-library \
  -F "$frameworks" -I "$output" -L "$output" -lStandbyDeskDashboard \
  -Xlinker -rpath -Xlinker "$frameworks" -Xlinker -rpath -Xlinker "$output" \
  "$output/DomainTestMain.swift" \
  StandbyDeskDashboard/StandbyDeskDashboardTests/{PomodoroWidgetState,ClockWidgetTimelineSchedule,WidgetInteractionState,WidgetUtilityState}Tests.swift \
  -o "$output/domain-tests"
"$output/domain-tests"
