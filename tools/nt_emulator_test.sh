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
# Real package install: apt passes a --recursive directory of .deb files;
# the dpkg wrapper must rewrite every one to the new.termux prefix.
# gdbm+libcrypt are the exact packages that failed on Aqeel's phone.
# Release APK is not debuggable, so run-as cannot enter it. Use emulator
# root, then drop to the app uid so permission behaviour matches a phone.
adb root || true
sleep 5
APP_UID=$(adb shell dumpsys package new.termux | grep -m1 'userId=' | tr -dc '0-9')
echo "APP_UID=$APP_UID"
[ -n "$APP_UID" ] || exit 1
for i in $(seq 1 36); do
  if adb shell "su $APP_UID -c 'ls /data/data/new.termux/files/usr/bin/bash'" >/dev/null 2>&1; then echo BOOTSTRAP-READY; break; fi
  sleep 5
done
adb shell "su $APP_UID -c 'ls /data/data/new.termux/files/usr/bin/dpkg.real'" || exit 1
adb shell "su $APP_UID -c 'export HOME=/data/data/new.termux/files/home; export PREFIX=/data/data/new.termux/files/usr; export PATH=\$PREFIX/bin:\$PATH; export LD_LIBRARY_PATH=\$PREFIX/lib; cd \$HOME; timeout 180 \$PREFIX/bin/apt -o Dir::Bin::gpgv=\$PREFIX/bin/gpgv update > \$HOME/apt-test.log 2>&1; timeout 300 \$PREFIX/bin/apt -o Dir::Bin::gpgv=\$PREFIX/bin/gpgv install -y gdbm libcrypt >> \$HOME/apt-test.log 2>&1; echo APT-EXIT=\$? >> \$HOME/apt-test.log; ls -l \$PREFIX/lib/libgdbm.so \$PREFIX/lib/libcrypt.so >> \$HOME/apt-test.log 2>&1; cat \$HOME/apt-test.log'" | tee /tmp/nt-apt-test.log
grep -q "Permission denied" /tmp/nt-apt-test.log && { echo NT-APT-FAIL; exit 1; }
grep -q "libgdbm.so" /tmp/nt-apt-test.log || { echo NT-APT-FAIL; exit 1; }
echo NT-APT-OK
