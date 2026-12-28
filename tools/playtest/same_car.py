#!/usr/bin/env python3
"""Compares two folders written by same_car.tscn: every number and every picture. Called by same_car.sh.

    python3 same_car.py <before> <after> [--sheet=out.jpg] [--again=<before, a second time>]

--again is the old build once more. What differs there already (smoke, for one, never looks the same twice) is not the new build's doing: a picture only
counts as different where it is further from the old one than the old one is from itself. Exit code 1 if anything differs.
"""
import json, os, sys
import cv2
import numpy as np

args = [a for a in sys.argv[1:] if not a.startswith("--")]
opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
old, new = args[0], args[1]
again = opts.get("again")
SLACK = 0.0011      # metres (and shares): what counts as the same place


def numbers(folder):
    p = os.path.join(folder, "numbers.json")
    return json.load(open(p)) if os.path.exists(p) else {}


def differs(a, b):
    if type(a) != type(b) and not (isinstance(a, (int, float)) and isinstance(b, (int, float))): return True
    if isinstance(a, list): return len(a) != len(b) or any(differs(x, y) for x, y in zip(a, b))
    if isinstance(a, (int, float)): return abs(a - b) > SLACK
    return a != b


bad = 0
A, B, C = numbers(old), numbers(new), numbers(again) if again else {}
moments = sorted(set(A) | set(B))
rows = 0
for m in moments:
    if m not in A or m not in B:
        print("NUMBERS %s: only in the %s build" % (m, "old" if m in A else "new")); bad += 1; continue
    out = []
    for k in sorted(set(A[m]) | set(B[m])):
        rows += 1
        if k in ("draws", "triangles"): continue
        a, b = A[m].get(k), B[m].get(k)
        if a is None or b is None or differs(a, b):
            c = C.get(m, {}).get(k)
            if again and m in C and (c is None) != (a is None) or (c is not None and a is not None and differs(a, c)): continue      # (it moves by itself)
            out.append((k, a, b))
    if out:
        bad += 1
        print("NUMBERS %s: %d differ, for one %s\n    %s\n    %s" % (m, len(out), out[0][0], out[0][1], out[0][2]))
print("NUMBERS: %d moments, %d numbers of parts compared" % (len(moments), rows))

for what in ("draws", "triangles"):
    a = [A[m][what] for m in moments if m in A and m in B and what in A[m] and what in B[m]]
    b = [B[m][what] for m in moments if m in A and m in B and what in A[m] and what in B[m]]
    if a: print("COST %s: %.1f before, %.1f after (middle of %d pictures); most %d and %d" % (what, np.median(a), np.median(b), len(a), max(a), max(b)))

pics = sorted(f for f in set(os.listdir(old)) | set(os.listdir(new)) if f.endswith((".png", ".jpg")))
worst = []
same = 0
for f in pics:
    pa, pb = os.path.join(old, f), os.path.join(new, f)
    if not (os.path.exists(pa) and os.path.exists(pb)):
        print("PICTURE %s: only in the %s build" % (f, "old" if os.path.exists(pa) else "new")); bad += 1; continue
    a, b = cv2.imread(pa), cv2.imread(pb)
    if a.shape != b.shape:
        print("PICTURE %s: another size" % f); bad += 1; continue
    d = cv2.absdiff(a, b).max(axis=2)
    if d.max() == 0:
        same += 1; continue
    noise = np.zeros_like(d)
    if again and os.path.exists(os.path.join(again, f)):
        c = cv2.imread(os.path.join(again, f))
        noise = cv2.dilate(cv2.absdiff(a, c).max(axis=2), np.ones((9, 9), np.uint8))      # what moves by itself, and a little round it
    off = (d > 10) & (d > noise + 6)
    n = int(cv2.morphologyEx(off.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)).sum())
    worst.append((n, int(d.max()), f))
worst.sort(reverse=True)
odd = [w for w in worst if w[0] > 12]
for n, m, f in odd[:40]: print("PICTURE %s: %d pixels differ, by up to %d" % (f, n, m))
bad += len(odd)
print("PICTURES: %d compared, %d the same to the last pixel, %d within what the old build does by itself, %d different" % (len(pics), same, len(worst) - len(odd), len(odd)))
if odd and "sheet" in opts:
    tiles = []
    for n, m, f in odd[:12]:
        a, b = cv2.imread(os.path.join(old, f)), cv2.imread(os.path.join(new, f))
        d = cv2.convertScaleAbs(cv2.absdiff(a, b), alpha=4)
        t = np.hstack([a, b, d])
        cv2.putText(t, f, (8, 22), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (255, 255, 255), 2)
        tiles.append(t)
    w = max(t.shape[1] for t in tiles)
    tiles = [cv2.copyMakeBorder(t, 0, 6, 0, w - t.shape[1], cv2.BORDER_CONSTANT) for t in tiles]
    cv2.imwrite(opts["sheet"], np.vstack(tiles), [cv2.IMWRITE_JPEG_QUALITY, 85])
    print("the first of them side by side: %s" % opts["sheet"])
sys.exit(1 if bad else 0)
