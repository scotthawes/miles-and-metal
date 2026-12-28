#!/bin/bash
# Post-install check for the running feature: what the app saved, and whether
# the recorder is protected by a foreground service.
set -u
PKG=com.gymmane.app

echo "== saved runs =="
./scripts/pull-runs.sh
echo
echo "== RunService =="
adb shell dumpsys activity services "$PKG" 2>/dev/null |
  grep -E "ServiceRecord|startForegroundCount|isForeground" | sed 's/^ *//' | head -6
echo
echo "== permissions =="
for p in ACCESS_FINE_LOCATION POST_NOTIFICATIONS; do
  printf "%-22s %s\n" "$p" \
    "$(adb shell dumpsys package "$PKG" | grep -m1 "$p: granted=" | sed 's/^ *//;s/.*granted=/granted=/;s/,.*//')"
done
echo
echo "== notification =="
adb shell dumpsys notification --noredact 2>/dev/null |
  grep -A40 "pkg=$PKG" | grep -E "android.title|android.text|actions=" | head -6
echo
echo "== crashes since boot of the app =="
adb logcat -d -v brief 2>/dev/null |
  grep -E "FATAL EXCEPTION|E/flutter|AndroidRuntime.*$PKG" | tail -5
