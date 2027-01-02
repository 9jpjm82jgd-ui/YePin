#!/bin/bash
# Run with a disposable simulator. Never install on a developer's own device.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
device=""
cleanup() {
  if [[ -n "$device" ]]; then
    python3 -c 'import subprocess,sys; subprocess.run(["xcrun","simctl","delete",sys.argv[1]],timeout=30)' "$device" || true
  fi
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
python3 - "$device" "$app" <<'PY'
import sys, subprocess
device, app = sys.argv[1:]
# On the Intel CI image first boot runs data migration, and the first
# application install can take several minutes even after bootstatus.
def simctl(*args, timeout=600):
    print("Simulator:", args[0], flush=True)
    return subprocess.run(['xcrun', 'simctl', *args], check=True, timeout=timeout,
                          stdout=subprocess.PIPE if args[0] == 'launch' else None,
                          stderr=subprocess.STDOUT, text=True)
simctl('bootstatus', device, '-b')
simctl('install', device, app)
result = simctl('launch', '--console', device, 'org.yepin.Checks', timeout=180)
print(result.stdout)
if "YePin keyboard UI checks passed" not in result.stdout:
    sys.exit("UIKit checks failed")
PY
