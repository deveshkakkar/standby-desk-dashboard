#!/bin/bash
# Supplementary production-domain tests; the complete iOS plans remain required.
set -euo pipefail
cd "$(dirname "$0")/.."
output="${1:?Usage: bash scripts/verify-domain.sh ABSOLUTE_OUTPUT_DIRECTORY}"
case "$output" in /*) ;; *) echo "Output directory must be absolute" >&2; exit 2 ;; esac
mkdir -p "$output"
git rev-parse HEAD > "$output/tested-head.txt"
swift --version | tee "$output/toolchain.txt"
python3 scripts/verify-shared-state-processes.py 2>&1 | tee "$output/processes.log"
# Command Line Tools distribute Swift Testing as a developer framework. Full
# Xcode toolchains also support this documented framework search path.
developer="${DEVELOPER_DIR:-$(xcode-select -p)}"
flags=()
for frameworks in "$developer/Platforms/MacOSX.platform/Developer/Library/Frameworks"                   "$developer/Library/Developer/Frameworks"; do
  if [[ -d "$frameworks/Testing.framework" ]]; then
    flags=(-Xswiftc -F -Xswiftc "$frameworks" -Xlinker -F -Xlinker "$frameworks"
           -Xlinker -rpath -Xlinker "$frameworks")
    break
  fi
done
swift test --scratch-path "$output/build" "${flags[@]}" 2>&1 | tee "$output/domain.log"
