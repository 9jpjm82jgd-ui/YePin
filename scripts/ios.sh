#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcrun swiftc KeyboardMetrics.swift scripts/TestKeyboardMetrics.swift -o "$work/test-metrics"
"$work/test-metrics"
xcrun swift scripts/TestTouchBridge.swift
if [[ "${CI:-}" == true ]]; then bash scripts/test-ui.sh; fi
mkdir -p out "$work/Payload"
xcodebuild -version
xcodebuild -project Leaf.xcodeproj -target Leaf -configuration Release -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  SYMROOT="$work/products" OBJROOT="$work/intermediates" \
  CONFIGURATION_BUILD_DIR="$work/products/Release-iphoneos" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO build
app="$work/products/Release-iphoneos/Leaf.app"
ext="$app/PlugIns/LeafKeyboard.appex"
test -s "$app/Leaf"
test -s "$ext/LeafKeyboard"
plutil -lint "$app/Info.plist" "$ext/Info.plist"
test "$(plutil -extract NSExtension.NSExtensionPointIdentifier raw "$ext/Info.plist")" = com.apple.keyboard-service
cmp engine.js "$ext/engine.js"
cmp touch.js "$ext/touch.js"
cmp lex.js "$ext/lex.js"
for bin in "$app/Leaf" "$ext/LeafKeyboard"; do xcrun lipo "$bin" -verify_arch arm64; done
ditto "$app" "$work/Payload/Leaf.app"
# Keep the IPA simple for mobile importers: ZIP 1.0, no compression or
# data descriptors, explicit directories, executable permissions intact.
python3 - "$work/Payload" "$PWD/out" <<'PY'
from pathlib import Path
import sys
import zipfile

payload, out = map(Path, sys.argv[1:])
ipa = out / "YP18.ipa"
bundle = out / "YePin-1.0.18-Store.zip"

def entries(folder):
    yield folder
    for item in sorted(folder.iterdir(), key=lambda p: (p.is_dir(), p.name != "Info.plist", p.name)):
        if item.is_symlink():
            raise ValueError(f"Unexpected link in app: {item.name}")
        if item.is_dir():
            yield from entries(item)
        else:
            yield item

with zipfile.ZipFile(ipa, "w", allowZip64=False) as package:
    for path in entries(payload):
        name = path.relative_to(payload.parent).as_posix()
        info = zipfile.ZipInfo.from_file(path, name)
        info.create_version = info.extract_version = 10
        package.writestr(info, b"" if path.is_dir() else path.read_bytes())

with zipfile.ZipFile(ipa) as package:
    assert package.testzip() is None
    for entry in package.infolist():
        assert entry.compress_type == zipfile.ZIP_STORED and not entry.flag_bits and not entry.extra
        if not entry.is_dir():
            assert package.read(entry) == (payload.parent / entry.filename).read_bytes()
    for name in ("Leaf", "PlugIns/LeafKeyboard.appex/LeafKeyboard"):
        assert (package.getinfo("Payload/Leaf.app/" + name).external_attr >> 16) & 0o111
with zipfile.ZipFile(bundle, "w", zipfile.ZIP_DEFLATED, allowZip64=False, compresslevel=6) as wrapper:
    wrapper.write(ipa, ipa.name)
PY
(
  cd out
  unzip -tq YP18.ipa
  unzip -tq YePin-1.0.18-Store.zip
  unzip -p YePin-1.0.18-Store.zip YP18.ipa | cmp - YP18.ipa
  shasum -a 256 YP18.ipa YePin-1.0.18-Store.zip > SHA256SUMS.txt
)
