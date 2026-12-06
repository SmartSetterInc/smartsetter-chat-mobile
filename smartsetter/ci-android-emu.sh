#!/usr/bin/env bash
# CI: runs inside the Android emulator job. Installs the SmartSetter Chat APK, opens it, takes
# screenshots and checks the login screen text (server preset, no server prompt). Never signs in.
# Usage: smartsetter/ci-android-emu.sh <apk> <screenshot dir>
set -uo pipefail
APK=$1
OUT=$2
PKG=io.smartsetter.chat
mkdir -p "$OUT"
adb wait-for-device
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb install -r -g "$APK" || exit 1
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
sleep 8
adb exec-out screencap -p > "$OUT/android-1-start.png"
ok=0
for i in $(seq 1 24); do
  sleep 5
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || continue
  adb pull /sdcard/ui.xml "$OUT/android-ui.xml" >/dev/null 2>&1 || continue
  if grep -q "Log in to SmartSetter Chat" "$OUT/android-ui.xml"; then ok=1; break; fi
done
sleep 3
adb exec-out screencap -p > "$OUT/android-2-login.png"
adb logcat -d -t 400 '*:W' > "$OUT/android-logcat.txt" 2>/dev/null || true
if [ "$ok" != 1 ]; then
  echo "::error::login screen text not found"
  exit 1
fi
if grep -qiE "Enter Server URL|server URL|Display Name" "$OUT/android-ui.xml"; then
  echo "::error::a server prompt is visible"
  exit 1
fi
grep -q "Continue with Google" "$OUT/android-ui.xml" || { echo "::error::Google button missing"; exit 1; }
grep -q "chat.smartsetter.io" "$OUT/android-ui.xml" || { echo "::error::server address missing"; exit 1; }
# Tap "Continue with Google" and check that our gateway opens Google's sign-in (never signs in)
python3 - "$OUT/android-ui.xml" > /tmp/google-xy <<'EOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8').read()
m = re.search(r'text="Continue with Google"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml)
if not m:
    m = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"[^>]*text="Continue with Google"', xml)
x1, y1, x2, y2 = map(int, m.groups())
print((x1 + x2) // 2, (y1 + y2) // 2)
EOF
read -r GX GY < /tmp/google-xy
adb shell input tap "$GX" "$GY"
sleep 20
adb exec-out screencap -p > "$OUT/android-3-google.png"
adb shell dumpsys activity activities | grep -iE "mResumedActivity|topResumedActivity" > "$OUT/android-google-activity.txt" || true
echo "login screen OK"
