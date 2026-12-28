#!/bin/bash
# Dump the on-screen accessibility tree as text (no screenshots: this model is text-only).
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
adb shell cat /sdcard/ui.xml 2>/dev/null > /tmp/gymmane-ui.xml
python3 - /tmp/gymmane-ui.xml <<'PY'
import re, sys
x = open(sys.argv[1]).read()
for m in re.finditer(r"<node\b[^>]*>", x):
    n = m.group(0)
    def g(k):
        v = re.search(k + r'="([^"]*)"', n)
        return v.group(1) if v else ""
    t, d, c, clk = g("text"), g("content-desc"), g("class"), g("clickable")
    if not (t or d):
        continue
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n)
    if b:
        x1, y1, x2, y2 = map(int, b.groups())
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
    else:
        cx = cy = "?"
    kind = c.rsplit(".", 1)[-1]
    print("%s,%s\t%s\tclick=%s\t%s" % (cx, cy, kind, clk, t or d))
PY
