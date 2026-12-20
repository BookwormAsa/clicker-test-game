#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="$(xcrun simctl list devices available -j | python3 -c 'import sys,json; d=json.load(sys.stdin); print(next(v["udid"] for group in d["devices"].values() for v in group if "iPhone" in v["name"]))')"
echo "Using iPhone simulator: $DEVICE"
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
mkdir -p dist/screenshots
export_results() {
  if test -d build/UITests.xcresult; then
    xcrun xcresulttool export attachments --path build/UITests.xcresult --output-path dist/screenshots || true
    xcrun xcresulttool get test-results summary --path build/UITests.xcresult || true
  fi
}
trap export_results EXIT
xcodebuild test -project Paperbound.xcodeproj -scheme Paperbound -configuration Debug \
  -sdk iphonesimulator -destination "platform=iOS Simulator,id=$DEVICE" \
  -derivedDataPath build/Simulator -resultBundlePath build/UITests.xcresult \
  -parallel-testing-enabled NO ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=YES CODE_SIGN_IDENTITY=-
