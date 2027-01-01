#!/bin/bash
set -x
ls apks
# Official stock Termux first, then our new.termux build: both must coexist.
curl -fsSL -o /tmp/stock-termux.apk \
  "https://github.com/termux/termux-app/releases/download/v0.118.3/termux-app_v0.118.3+github-debug_x86_64.apk" || exit 1
adb install /tmp/stock-termux.apk || exit 1
adb install apks/termux-app_apt-android-7-release_x86_64.apk || exit 1
adb shell pm list packages | grep -E 'package:(com|new)\.termux$' || exit 1
echo COEXIST-OK
adb shell am start -n new.termux/com.termux.app.TermuxActivity
sleep 45
adb shell pidof new.termux || { adb logcat -d | tail -120; exit 1; }
adb shell uiautomator dump /sdcard/nt-ui.xml >/dev/null 2>&1 || true
adb shell cat /sdcard/nt-ui.xml | head -c 3000; echo
if adb logcat -d | grep -A5 'FATAL EXCEPTION' | grep -q 'new.termux'; then
  adb logcat -d | tail -120; exit 1
fi
echo NT-SMOKE-OK
