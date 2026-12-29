#!/bin/bash
# Pull the saved runs (JSON files under app_flutter/runs) and summarise them.
# The debug app is debuggable, so run-as can read its private storage.
set -u
PKG=com.gymmane.app
OUT=${1:-/tmp/gymmane-runs}
rm -rf "$OUT"; mkdir -p "$OUT"

adb exec-out run-as "$PKG" sh -c 'cd app_flutter 2>/dev/null && tar -cf - runs checkpoint.json 2>/dev/null' > "$OUT/runs.tar" 2>/dev/null
if [ -s "$OUT/runs.tar" ]; then tar -xf "$OUT/runs.tar" -C "$OUT" 2>/dev/null; fi
rm -f "$OUT/runs.tar"

if [ ! -d "$OUT/runs" ]; then
  echo "no runs directory yet (nothing saved since install)"
  exit 0
fi

python3 - "$OUT" <<'PY'
import json, os, sys, glob
root = sys.argv[1]
files = sorted(glob.glob(os.path.join(root, "runs", "*.json")))
files = [f for f in files if os.path.basename(f) not in ("index.json", "checkpoint.json")]
print(f"{len(files)} run file(s) in {root}/runs")
for f in files:
    try:
        r = json.load(open(f))
    except Exception as e:
        print(f"  {os.path.basename(f)}: unreadable ({e})")
        continue
    route = r.get("route") or []
    splits = r.get("splits") or []
    laps = r.get("laps") or []
    hr = r.get("hrSamples") or []
    print(f"  {r.get('id')}  sport={r.get('sport')} type={r.get('type')} source={r.get('source')}")
    print(f"    start={r.get('start')} distance={r.get('distanceM')} movingSec={r.get('movingSec')}")
    print(f"    route_points={len(route)} splits={len(splits)} laps={len(laps)} hr_samples={len(hr)} avgHr={r.get('avgHr')}")
    if splits:
        print("    split times:", [s.get("durSec") for s in splits])
ck = os.path.join(root, "runs", "checkpoint.json")
if not os.path.exists(ck):
    ck = os.path.join(root, "checkpoint.json")
if os.path.exists(ck):
    try:
        c = json.load(open(ck))
        print(f"checkpoint present: distance={c.get('distanceM')} route_points={len(c.get('route') or [])}")
    except Exception as e:
        print(f"checkpoint unreadable: {e}")
PY
