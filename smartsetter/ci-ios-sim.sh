#!/usr/bin/env bash
# CI: boots an iPhone simulator, installs the SmartSetter Chat simulator build, opens it and takes
# screenshots of the first screens (connecting -> login). Never signs in.
# Usage: smartsetter/ci-ios-sim.sh <path to SmartSetter Chat .app> <screenshot dir>
set -euo pipefail
APP=$1
OUT=$2
BUNDLE=io.smartsetter.chat
mkdir -p "$OUT"

DEVICE_JSON=$(xcrun simctl list devices available -j)
UDID=$(python3 - "$DEVICE_JSON" <<'EOF'
import json, sys
data = json.loads(sys.argv[1])['devices']
best = None
for runtime, devices in data.items():
    if 'iOS' not in runtime:
        continue
    ver = tuple(int(x) for x in runtime.split('iOS-')[-1].split('-') if x.isdigit())
    for d in devices:
        name = d['name']
        if name.startswith('iPhone') and 'Pro Max' not in name and 'Plus' not in name and 'SE' not in name:
            key = (ver, name)
            if best is None or key > best[0]:
                best = (key, d['udid'], name, runtime)
print(best[1])
print(best[2], best[3], file=sys.stderr)
EOF
)
echo "simulator: $UDID"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
# Status bar like the store screenshots (9:41, full battery)
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$UDID" "$APP"
# Allow notifications up front so the system prompt doesn't cover the login screen (applesimutils from Detox)
if command -v applesimutils >/dev/null; then
  applesimutils --byId "$UDID" --bundle "$BUNDLE" --setPermissions notifications=YES || true
fi
xcrun simctl launch "$UDID" "$BUNDLE"
sleep 6
xcrun simctl io "$UDID" screenshot "$OUT/ios-1-start.png"
# Wait for the login screen (the app connects to chat.smartsetter.io by itself)
sleep 40
xcrun simctl io "$UDID" screenshot "$OUT/ios-2-login.png"
# Is the app still running (no crash)?
xcrun simctl spawn "$UDID" launchctl list | grep -i "$BUNDLE" || { echo "::error::app is not running"; exit 1; }
# App container log for the record (no secrets in it before sign-in)
xcrun simctl spawn "$UDID" log show --last 2m --predicate 'process == "Mattermost"' --style compact 2>/dev/null | tail -n 200 > "$OUT/ios-app-log.txt" || true
echo "screenshots in $OUT"
