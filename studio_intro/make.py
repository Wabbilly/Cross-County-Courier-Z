#!/usr/bin/env python3
"""A new version of the intro: python3 studio_intro/make.py <portrait master.mp4> [--width=1080] [--quality=5] [--check]
Looks at the video first (shape, length, first and last picture, light and dark flashes), then writes intro.ogv and logo.png beside this file.
--check only looks. Needs ffmpeg with libtheora, and Python with opencv and numpy."""
import os, subprocess, sys
import cv2, numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
args = [a for a in sys.argv[1:] if not a.startswith("--")]
opts = dict((a[2:].split("=") + ["1"])[:2] for a in sys.argv[1:] if a.startswith("--"))
if len(args) != 1: sys.exit(__doc__)
cap = cv2.VideoCapture(args[0])
fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
first = last = None
grid = []
while True:
    ok, f = cap.read()
    if not ok: break
    if first is None: first = f
    last = f
    s = cv2.resize(f, (270, 480), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    c = np.where(s <= .04045, s / 12.92, ((s + .055) / 1.055) ** 2.4)
    grid.append(cv2.resize(.0722 * c[..., 0] + .7152 * c[..., 1] + .2126 * c[..., 2], (6, 10), interpolation=cv2.INTER_AREA))
if first is None: sys.exit("Cannot read " + args[0])
grid = np.array(grid); n = len(grid); sec = int(round(fps))
hexa = lambda p: "#%02X%02X%02X" % tuple(int(v) for v in p[::-1])
h, w = first.shape[:2]
print("%d x %d, %.2f s, %.0f pictures a second" % (w, h, n / fps, fps))
print("first picture: %s in the corner, %s in the middle. Last: %s in the corner" % (hexa(first[4, 4]), hexa(first[h // 2, w // 2]), hexa(last[4, 4])))
if abs(w / h - 9 / 16) > .01: print("NOT PORTRAIT 9:16. SHAPE in studio_intro.gd has to change with it")

# Flashes, after WCAG 2.3.1: a swing is a change in brightness of a tenth or more where the darker side is under 0.8, a flash is a pair of them.
# Counted in 60 blocks. More than three in a second over a quarter of the screen can set off seizures. A guide, not a certified test.
def swings(v):
    out, lo, hi, way = [], v[0], v[0], 0
    for t in range(1, len(v)):
        a = v[t]; lo = min(lo, a); hi = max(hi, a)
        if way != 1 and a - lo >= .1 and lo < .8: out.append(t); way = 1; hi = a
        elif way != -1 and hi - a >= .1 and a < .8: out.append(t); way = -1; lo = a
        if way == 1: lo = a
        if way == -1: hi = a
    return out
count = np.zeros((n + 1, 10, 6), int)
for y in range(10):
    for x in range(6):
        for t in swings(grid[:, y, x]): count[t + 1, y, x] += 1
count = count.cumsum(0)
share = [(((count[min(n, t + sec)] - count[t]) // 2) > 3).mean() for t in range(n)]
bad = [t for t in range(n) if share[t] >= .25]
runs = []
for t in bad:
    if runs and t - runs[-1][1] == 1: runs[-1][1] = t
    else: runs.append([t, t])
for r in runs: print("FLASHES TOO FAST: any second that starts between %.2f and %.2f s, over up to %.0f%% of the screen" % (r[0] / fps, r[1] / fps, max(share[r[0]:r[1] + 1]) * 100))
if not bad: print("flashes: fine (at most %.0f%% of the screen goes over three in a second, a quarter is the limit)" % (max(share) * 100))
if "check" in opts: sys.exit(1 if bad else 0)

out = os.path.join(HERE, "intro.ogv")
subprocess.check_call(["ffmpeg", "-v", "error", "-y", "-i", args[0], "-vf",      # (Godot reads these files as BT.601, whatever the master is)
    "scale=%s:-2:flags=lanczos:in_color_matrix=bt709:out_color_matrix=bt601,format=yuv420p" % opts.get("width", "1080"),
    "-c:v", "libtheora", "-q:v", opts.get("quality", "5"), "-g", "30", "-c:a", "libvorbis", "-q:a", "5", out])
cv2.imwrite(os.path.join(HERE, "logo.png"), last)      # (without colour information in the file, or it comes out lighter than the video)
print("intro.ogv %.1f MB, logo.png %.1f MB" % tuple(os.path.getsize(os.path.join(HERE, f)) / 1e6 for f in ("intro.ogv", "logo.png")))
print("Now look at the times at the top of studio_intro.gd (OPEN, PULL_TALL, PULL_WIDE, WHOLE, TOP): they belong to one cut of the video")
