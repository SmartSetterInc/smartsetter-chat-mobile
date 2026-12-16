#!/usr/bin/env bash
# CI only (workflow store-shots.yml): App Store screenshots of the real SmartSetter Chat app.
# Usage: smartsetter/store-shots/run.sh <SmartSetter Chat .app> <out dir> <iphone|ipad>
# Env: SHOTS_USER, SHOTS_PASSWORD (temporary demo account, made-up people only).
set -euo pipefail
APP=$1; OUT=$2; KIND=$3
BUNDLE=io.smartsetter.chat
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

# newest runtime; iPhone 6.9" (Pro Max) or iPad Pro 13-inch
UDID=$(python3 - "$KIND" <<'EOF'
import json, subprocess, sys
kind = sys.argv[1]
data = json.loads(subprocess.check_output(['xcrun', 'simctl', 'list', 'devices', 'available', '-j']))['devices']
best = None
for runtime, devices in data.items():
    if 'iOS' not in runtime:
        continue
    ver = tuple(int(x) for x in runtime.split('iOS-')[-1].split('-') if x.isdigit())
    for d in devices:
        n = d['name']
        ok = ('Pro Max' in n) if kind == 'iphone' else ('iPad Pro' in n and '13' in n)
        if ok:
            key = (ver, n)
            if best is None or key > best[0]:
                best = (key, d['udid'], n)
if not best:
    sys.exit('no simulator for ' + kind)
print(best[1]); print(best[2], best[0][0], file=sys.stderr)
EOF
)
echo "simulator: $UDID"
# software keyboard (XCUITest typeText needs keyboard focus; the hardware keyboard hides it)
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false || true
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl ui "$UDID" appearance light || true
# 9:58 AM on today's New York date (the demo posts are this morning, New York time)
SB_TIME=$(TZ=America/New_York python3 -c 'import datetime; print(datetime.datetime.now().astimezone().replace(hour=9, minute=58, second=0, microsecond=0).isoformat())')
SB="--dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100"
# shellcheck disable=SC2086
xcrun simctl status_bar "$UDID" override --time "$SB_TIME" $SB || xcrun simctl status_bar "$UDID" override --time 9:58 $SB || true
xcrun simctl install "$UDID" "$APP"
if command -v applesimutils >/dev/null; then
  applesimutils --byId "$UDID" --bundle "$BUNDLE" --setPermissions notifications=YES,photos=YES,camera=YES,microphone=YES || true
fi

# warm-up launch (the first launch on a fresh simulator can exceed XCUITest's launch timeout)
SIMCTL_CHILD_TZ=America/New_York xcrun simctl launch "$UDID" "$BUNDLE" || true
sleep 45

cd "$HERE"
xcodegen generate --quiet
set +e
TEST_RUNNER_SHOTS_USER="$SHOTS_USER" TEST_RUNNER_SHOTS_PASSWORD="$SHOTS_PASSWORD" \
TEST_RUNNER_SHOTS_OUT="$OUT" TEST_RUNNER_SHOTS_PREFIX="$KIND" \
  xcodebuild test -project StoreShots.xcodeproj -scheme StoreShots -destination "id=$UDID" \
  -resultBundlePath "$OUT/$KIND.xcresult" CODE_SIGNING_ALLOWED=NO 2>&1 \
  | grep -vE "^\s*$" | grep -E "Test Case|error|failed|passed|XCTAssert|\*\*" | grep -v "SHOTS_PASSWORD"
rc=${PIPESTATUS[0]}
set -e
# also pull the attachments out of the result bundle (in case the runner could not write to $OUT)
mkdir -p "$OUT/attachments-$KIND"
xcrun xcresulttool export attachments --path "$OUT/$KIND.xcresult" --output-path "$OUT/attachments-$KIND" >/dev/null 2>&1 || true
rm -rf "$OUT/$KIND.xcresult"
ls -la "$OUT" "$OUT/attachments-$KIND" | head -n 60
echo "xcodebuild test exit: $rc"
