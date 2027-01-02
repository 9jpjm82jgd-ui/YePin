#!/bin/bash
# Run with a disposable simulator. Never install on a developer's own device.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
device=""
cleanup() {
  if [[ -n "$device" ]]; then xcrun simctl delete "$device" || true; fi
  rm -rf "$work"
}
trap cleanup EXIT
app="$work/Checks.app"
mkdir "$app"
cp lex.js engine.js touch.js "$app/"
xcrun --sdk iphonesimulator swiftc -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  -target "$(uname -m)-apple-ios16.0-simulator" -parse-as-library \
  KeyboardMetrics.swift Keyboard.swift scripts/TestKeyboardUI.swift -o "$app/Checks"
python3 - "$app/Info.plist" <<'PY'
import sys, plistlib
with open(sys.argv[1], 'wb') as out:
    plistlib.dump(dict(CFBundleIdentifier='org.yepin.Checks', CFBundleExecutable='Checks',
                       CFBundlePackageType='APPL', CFBundleName='Checks', CFBundleVersion='1',
                       CFBundleShortVersionString='1.0', MinimumOSVersion='16.0',
                       UIDeviceFamily=[1], UILaunchScreen={}), out)
PY
codesign --force --sign - "$app"
runtime=$(xcrun simctl list runtimes -j | python3 -c '
import sys,json
items = [r for r in json.load(sys.stdin)["runtimes"] if r["isAvailable"] and ".iOS-" in r["identifier"]]
print(items[-1]["identifier"] if items else "")')
if [[ -z "$runtime" ]]; then
  echo "No local iOS simulator runtime. UI harness compiled only."
  exit 0
fi
device=$(xcrun simctl create "YePin Checks" com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro "$runtime")
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device"
xcrun simctl install "$device" "$app"
python3 - "$device" <<'PY'
import sys, subprocess
result = subprocess.run(['xcrun', 'simctl', 'launch', '--console', sys.argv[1], 'org.yepin.Checks'],
                        timeout=90, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
print(result.stdout)
if "YePin keyboard UI checks passed" not in result.stdout:
    sys.exit("UIKit checks failed")
PY
