#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcrun swiftc KeyboardMetrics.swift scripts/TestKeyboardMetrics.swift -o "$work/test-metrics"
"$work/test-metrics"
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
cmp lex.js "$ext/lex.js"
for bin in "$app/Leaf" "$ext/LeafKeyboard"; do xcrun lipo "$bin" -verify_arch arm64; done
ditto "$app" "$work/Payload/Leaf.app"
ipa="$PWD/out/YePin-1.0.15-unsigned.ipa"
rm -f "$ipa"
(cd "$work" && /usr/bin/zip -qXry "$ipa" Payload)
unzip -tq "$ipa"
(
  cd out
  rm -f YePin-1.0.15-compat.zip
  /usr/bin/zip -qX0 YePin-1.0.15-compat.zip YePin-1.0.15-unsigned.ipa
  unzip -tq YePin-1.0.15-compat.zip
  unzip -p YePin-1.0.15-compat.zip YePin-1.0.15-unsigned.ipa | cmp - YePin-1.0.15-unsigned.ipa
  shasum -a 256 YePin-1.0.15-unsigned.ipa YePin-1.0.15-compat.zip > SHA256SUMS.txt
)
