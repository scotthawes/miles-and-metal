#!/usr/bin/env bash
# Prototype rasteriser. Requires a Chrome/Chromium binary; set CHROME if the
# Playwright cache path below does not exist.
set -euo pipefail
cd "$(dirname "$0")"

CHROME="${CHROME:-$HOME/Library/Caches/ms-playwright/chromium_headless_shell-1248/chrome-headless-shell-mac-arm64/chrome-headless-shell}"
if [ ! -x "$CHROME" ]; then
  echo "Chrome not found at $CHROME" >&2
  echo "Set CHROME=/path/to/chrome and re-run." >&2
  exit 1
fi

node --check prototype.js
mkdir -p shots

shoot() {
  local name="$1" query="$2" height="${3:-844}"
  "$CHROME" \
    --headless \
    --disable-gpu \
    --hide-scrollbars \
    --allow-file-access-from-files \
    --force-device-scale-factor=2 \
    --window-size=390,"$height" \
    --virtual-time-budget=1800 \
    --screenshot="shots/$name.png" \
    "file://$PWD/index.html$query" >/dev/null 2>&1
  printf '%-16s %s\n' "$name" "$(sips -g pixelWidth -g pixelHeight "shots/$name.png" | awk '/pixel/{printf "%s ", $2}')"
}

shoot a-all "?variant=A&kind=all"
shoot b-all "?variant=B&kind=all"
shoot c-all "?variant=C&kind=all"
shoot b-strength "?variant=B&kind=strength"
shoot b-cardio "?variant=B&kind=cardio"

python3 - <<'PY'
from PIL import Image, ImageStat
import glob, os, sys
bad = 0
for path in sorted(glob.glob('shots/*.png')):
    im = Image.open(path).convert('RGB')
    std = ImageStat.Stat(im).stddev[0]
    flag = '  <-- looks blank' if std < 5 else ''
    if std < 5:
        bad += 1
    print(f"{os.path.basename(path):18} {im.size[0]}x{im.size[1]} luma-std={std:.1f}{flag}")
sys.exit(1 if bad else 0)
PY
