#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build dist
xcodebuild -version
swiftc Paperbound/Level.swift Paperbound/PaperGeometry.swift Tests/LevelChecks.swift -o build/level-checks
build/level-checks
plutil -lint Paperbound.xcodeproj/project.pbxproj Paperbound/PrivacyInfo.xcprivacy
xcodebuild -project Paperbound.xcodeproj -scheme Paperbound -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/Device \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= ARCHS=arm64 build
APP="build/Device/Build/Products/Release-iphoneos/Paperbound.app"
test -f "$APP/Paperbound"
test ! -d "$APP/Resources"
test -f "$APP/GameAssets/hero.png"
for n in $(seq -w 1 12); do test -f "$APP/GameAssets/impact-$n.wav"; done
test ! -e "$APP/embedded.mobileprovision"
test ! -d "$APP/_CodeSignature"
lipo "$APP/Paperbound" -verify_arch arm64
if codesign -dv "$APP" >build/signing.txt 2>&1; then echo 'Unexpected signature'; exit 1; fi
grep -q 'not signed at all' build/signing.txt
plutil -lint "$APP/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")" = com.bookwormasa.paperbound
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist")" = Paperbound
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleSupportedPlatforms:0' "$APP/Info.plist")" = iPhoneOS
/usr/libexec/PlistBuddy -c 'Print :NSCameraUsageDescription' "$APP/Info.plist"
STAGING="$(mktemp -d "$PWD/build/ipa.XXXXXX")"
trap 'rm -rf "$STAGING"' EXIT
mkdir "$STAGING/Payload"
ditto "$APP" "$STAGING/Payload/Paperbound.app"
ditto -c -k --norsrc --keepParent "$STAGING/Payload" dist/Paperbound-unsigned.ipa
unzip -t dist/Paperbound-unsigned.ipa
(cd dist && shasum -a 256 Paperbound-unsigned.ipa > SHA256SUMS.txt)
echo 'Unsigned IPA ready for Sideloadly.'
