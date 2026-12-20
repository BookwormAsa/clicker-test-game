#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

xcodebuild -version
mkdir -p build dist
swiftc PocketClicker/GameState.swift Tests/GameStateChecks.swift -o build/game-checks
build/game-checks
plutil -lint PocketClicker.xcodeproj/project.pbxproj PocketClicker/PrivacyInfo.xcprivacy

xcodebuild \
  -project PocketClicker.xcodeproj \
  -scheme PocketClicker \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY= \
  ARCHS=arm64 \
  build

APP="build/DerivedData/Build/Products/Release-iphoneos/PocketClicker.app"
test -f "$APP/PocketClicker"
test -f "$APP/Info.plist"
test -f "$APP/PrivacyInfo.xcprivacy"
test ! -e "$APP/embedded.mobileprovision"
test ! -d "$APP/_CodeSignature"
plutil -lint "$APP/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleSupportedPlatforms:0' "$APP/Info.plist")" = iPhoneOS
lipo "$APP/PocketClicker" -verify_arch arm64
if codesign -dv "$APP" >build/signing-status.txt 2>&1; then
  echo "Expected an unsigned app, but a signature was found."
  exit 1
fi
grep -q 'not signed at all' build/signing-status.txt

# mktemp prevents stale files from earlier builds entering the IPA.
STAGING="$(mktemp -d "$PWD/build/ipa.XXXXXX")"
trap 'rm -rf "$STAGING"' EXIT
mkdir "$STAGING/Payload"
ditto "$APP" "$STAGING/Payload/PocketClicker.app"
ditto -c -k --norsrc --keepParent "$STAGING/Payload" dist/PocketClicker-unsigned.ipa
unzip -t dist/PocketClicker-unsigned.ipa
(cd dist && shasum -a 256 PocketClicker-unsigned.ipa > SHA256SUMS.txt)
echo "Unsigned device IPA ready: dist/PocketClicker-unsigned.ipa"
