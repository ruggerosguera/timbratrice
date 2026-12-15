#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
xcodegen generate

simulator_id="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
runtimes = json.load(sys.stdin)["devices"]
for runtime in reversed(list(runtimes)):
    for device in runtimes[runtime]:
        if ".iOS-" in runtime and device.get("isAvailable") and device["name"].startswith("iPhone"):
            print(device["udid"])
            raise SystemExit(0)
raise SystemExit("No iPhone simulator available")
')"
xcodebuild test -project TimbratriceRS.xcodeproj -scheme TimbratriceRS \
  -destination "platform=iOS Simulator,id=$simulator_id" \
  -resultBundlePath "${RUNNER_TEMP:-/tmp}/TimbratriceRS.xcresult" \
  CODE_SIGNING_ALLOWED=NO

store_build="${RUNNER_TEMP:-/tmp}/TimbratriceRSAppStore"
xcodebuild build -project TimbratriceRS.xcodeproj -scheme TimbratriceRSAppStore \
  -configuration Release -destination "platform=iOS Simulator,id=$simulator_id" \
  -derivedDataPath "$store_build" CODE_SIGNING_ALLOWED=NO
bash ci/check-appstore-archive.sh "$store_build/Build/Products/Release-iphonesimulator/TimbratriceRS.app"
