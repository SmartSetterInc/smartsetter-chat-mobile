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
# Chrome (used for "Continue with Google") must not show its first-run screens on the emulator
adb shell 'echo "_ --disable-fre --no-default-browser-check --no-first-run" > /data/local/tmp/chrome-command-line'
adb shell am set-debug-app --persistent com.android.chrome || true
# A freshly booted CI emulator often shows "Pixel Launcher isn't responding" over the app: hide
# system error dialogs and give the launcher time to settle before opening the app
adb shell settings put global hide_error_dialogs 1 || true
adb shell settings put secure anr_show_background 0 || true
sleep 45
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
adb install -r -g "$APK" || exit 1
adb shell dumpsys package $PKG | grep -E "versionName|versionCode|minSdk" | head -3 | tee "$OUT/android-package.txt"
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1
sleep 8
# Close an ANR dialog ("... isn't responding") if one is up: tap "Wait" so nothing gets killed
close_anr() {
  for i in 1 2 3; do
    adb shell uiautomator dump /sdcard/anr.xml >/dev/null 2>&1 && adb pull /sdcard/anr.xml /tmp/anr.xml >/dev/null 2>&1 || return 0
    grep -q "isn't responding" /tmp/anr.xml || return 0
    python3 - /tmp/anr.xml > /tmp/anr-xy <<'EOF' || return 0
import re, sys
xml = open(sys.argv[1], encoding='utf-8').read()
for m in re.finditer(r'<node [^>]*>', xml):
    n = m.group(0)
    if 'text="Wait"' in n:
        x1, y1, x2, y2 = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n).groups())
        print((x1 + x2) // 2, (y1 + y2) // 2)
        sys.exit(0)
sys.exit(1)
EOF
    read -r WX WY < /tmp/anr-xy && adb shell input tap "$WX" "$WY" && echo "closed an ANR dialog (Wait)"
    sleep 3
  done
}
close_anr
adb exec-out screencap -p > "$OUT/android-1-start.png"
ok=0
for i in $(seq 1 24); do
  sleep 5
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || continue
  adb pull /sdcard/ui.xml "$OUT/android-ui.xml" >/dev/null 2>&1 || continue
  if grep -q "Log in to SmartSetter Chat" "$OUT/android-ui.xml"; then ok=1; break; fi
done
sleep 3
close_anr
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
# If Chrome still shows a first-run screen, get past it without signing in to anything
tap_text() {
  adb shell uiautomator dump /sdcard/ui2.xml >/dev/null 2>&1 && adb pull /sdcard/ui2.xml /tmp/ui2.xml >/dev/null 2>&1 || return 1
  python3 - "$1" /tmp/ui2.xml > /tmp/tap-xy <<'EOF' || return 1
import re, sys
want, xml = sys.argv[1], open(sys.argv[2], encoding='utf-8').read()
for m in re.finditer(r'<node [^>]*>', xml):
    n = m.group(0)
    if f'text="{want}"' in n:
        x1, y1, x2, y2 = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n).groups())
        print((x1 + x2) // 2, (y1 + y2) // 2)
        sys.exit(0)
sys.exit(1)
EOF
  read -r TX TY < /tmp/tap-xy && adb shell input tap "$TX" "$TY" && echo "tapped $1"
}
for i in 1 2 3 4; do
  sleep 6
  tap_text "Use without an account" || tap_text "Accept & continue" || tap_text "No thanks" || tap_text "Got it" || true
done
sleep 8
adb exec-out screencap -p > "$OUT/android-3-google.png"
adb shell uiautomator dump /sdcard/ui3.xml >/dev/null 2>&1; adb pull /sdcard/ui3.xml "$OUT/android-google-ui.xml" >/dev/null 2>&1 || true
adb shell dumpsys activity activities | grep -iE "mResumedActivity|topResumedActivity" > "$OUT/android-google-activity.txt" || true
if grep -qiE "accounts.google.com|Sign in with Google|Choose an account|Email or phone" "$OUT/android-google-ui.xml"; then
  echo "Google sign-in page opened from the app"
else
  echo "::warning::Google sign-in page not detected after tapping Continue with Google (see android-3-google.png)"
fi
echo "login screen OK"
