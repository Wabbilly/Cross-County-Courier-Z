#!/usr/bin/env python3
"""The two pictures of a wood seen from far off, "grove" and "pinewall" in leaf.webp: a group of whole trees with sky round it, painted from the sheet's own leaves and firs.
   python3 walls.py <repo folder>      paints the two again in the sheet that is there (no source pictures needed). textures.py takes them from here too.
Until Dec 28 they were tiles full of leaves on cut-outs that narrowed to the top: from the gunner's seat, which looks at a wood from the side, slabs with straight edges."""
import math, os, random, sys
import numpy as np, cv2
from PIL import Image
N = 512
COLS, AT = 6, {"fir": 0, "broad": 2, "fine": 3, "grove": 21, "pinewall": 22}      # where they lie in leaf.webp (LEAF in textures.py)

class Card:      # what one cut-out shows, painted in metres: w wide, h high; its foot stands 1.5 m in the ground
    def __init__(s, w, h, k=2): s.w, s.h = w, h; s.W, s.H = int(N * k * w / h), N * k; s.q = s.H / h; s.c = np.zeros((s.H, s.W, 3), np.float32); s.a = np.zeros((s.H, s.W), np.float32)
    def put(s, t, x, y, wide, high, turn=0, tone=1.0, foot=False):      # t = a picture; x, y = its middle, or its foot
        a, c = t[..., 3], t[..., :3] * tone; sx, sy = wide * s.q / N, high * s.q / N; r = math.radians(turn); X, Y = (x + s.w / 2) * s.q, (s.h - y) * s.q; ay = N if foot else N / 2
        M = np.array([[math.cos(r) * sx, -math.sin(r) * sy, 0], [math.sin(r) * sx, math.cos(r) * sy, 0]], np.float32); M[:, 2] = [X - (M[0, 0] * N / 2 + M[0, 1] * ay), Y - (M[1, 0] * N / 2 + M[1, 1] * ay)]
        k = max(1, int(1 / max(sx, sy)))      # shrink first, or thin things break up
        if k > 1: a, c = (cv2.resize(i, None, fx=1 / k, fy=1 / k, interpolation=cv2.INTER_AREA) for i in (a, c)); M[:, :2] *= k
        A = cv2.warpAffine(a, M, (s.W, s.H), flags=cv2.INTER_LINEAR)[..., None]; C = cv2.warpAffine(c, M, (s.W, s.H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        s.c = s.c * (1 - A) + C * A; s.a = np.maximum(s.a, A[..., 0])
    def fill(s, dark, low, half):      # between the trees shows the dark inside of the wood, not the sky: wherever there are leaves to the left, to the right and above
        q = s.a > .4; m = np.maximum.accumulate(q, 1) & np.maximum.accumulate(q[:, ::-1], 1)[:, ::-1] & np.maximum.accumulate(q, 0)
        y = s.h - (np.arange(s.H) + .5) / s.q; x = (np.arange(s.W) + .5) / s.q - s.w / 2; m |= (y < low)[:, None] & (np.abs(x) < half)[None]      # and at its foot
        a = s.a[..., None]; s.c = s.c * a + np.array(dark, np.float32) * (1 - a); s.a = np.maximum(s.a, m.astype(np.float32))
    def done(s):
        s.a = s.a * np.clip(np.minimum(np.arange(s.W), np.arange(s.W)[::-1]) / (.02 * s.W), 0, 1)[None]      # nothing touches the picture's sides
        a = cv2.resize(s.a, (N, N), interpolation=cv2.INTER_AREA); c = cv2.resize(s.c * s.a[..., None], (N, N), interpolation=cv2.INTER_AREA) / np.maximum(a, 1e-3)[..., None]; a = np.clip(a * 1.3, 0, 1); on = a > .3
        c = np.clip(c * .5 / c[on].mean(), 0, 1)      # mid grey: the tint of the look decides
        f = c * on[..., None].astype(np.float32); w = on.astype(np.float32); out = f.copy(); aw = w.copy()      # colour runs out under the clear parts, so no dark rim shows
        for k in (2, 5, 12, 40):
            b = cv2.GaussianBlur(f, (0, 0), k); bw = cv2.GaussianBlur(w, (0, 0), k); q = (aw < .5) & (bw > .004); out[q] = b[q] / bw[q][..., None]; aw[q] = 1
        out[aw < .5] = .45
        return np.dstack([np.where(on[..., None], c, out), a])

def grove(L, seed=4):      # leaf trees: crowns made of rounds of leaves, light from above, the ones at the back darker
    r = random.Random(seed); U = r.uniform; s = Card(10, 14)
    def ball(x, y, R, tone, n=26):
        for k in range(n):
            t = U(0, math.tau); d = math.sqrt(U(0, 1)); up = math.cos(t) * d; z = R * U(.6, 1.0); s.put(L["broad" if k % 2 else "fine"], x + math.sin(t) * d * R * .8, y + up * R * .75, z, z, U(0, 360), tone * (.86 + .4 * up) * U(.9, 1.1))
    def tree(x, top, wide, tone):
        h = wide * U(1.0, 1.2); y = top - h / 2
        for k in range(5): t = k * 2.51 + U(-.3, .3); ball(x + math.sin(t) * wide * .27, y - math.cos(t) * h * .24 - .05 * h, wide * .27, tone * U(.86, 1.0))
        ball(x + U(-.3, .3), top - wide * .27, wide * .27, tone * 1.08)
    for x, t, w, c in ((-2.3, 11.9, 3.9, .52), (2.4, 12.6, 3.8, .55), (.2, 13.4, 4.2, .6), (-3.0, 9.1, 3.4, .8), (3.1, 9.6, 3.3, .78), (.9, 9.9, 3.7, .86), (-1.2, 8.0, 3.6, 1.0), (2.3, 7.2, 3.4, .98), (-3.3, 6.1, 2.9, .92), (.4, 5.6, 3.0, 1.0), (3.6, 5.0, 2.6, .85)): tree(x + U(-.2, .2), t + U(-.2, .2), w, c)
    for k in range(9): ball(-3.9 + k * .98 + U(-.2, .2), U(1.9, 3.0), U(.75, 1.15), U(.6, .9), 12)
    s.fill((.13, .14, .13), 1.9, 4.2); return s.done()

def pinewall(L, seed=5):
    r = random.Random(seed); U = r.uniform; s = Card(10, 17)
    def fir(x, top, tone): h = top - 1.2; s.put(L["fir"], x + U(-.2, .2), 1.2, h * U(.5, .6), h, U(-2, 2), tone, foot=True)
    for x, t in ((-1.9, 15.6), (1.7, 16.2), (-.1, 14.6), (3.0, 13.6), (-3.2, 13.9)): fir(x, t, .5)
    for x, t in ((-2.7, 12.4), (.8, 13.0), (2.6, 11.4), (-.9, 11.8)): fir(x, t, .74)
    for x, t in ((-3.4, 9.0), (-1.6, 9.8), (.3, 8.8), (1.9, 9.9), (3.5, 8.6)): fir(x, t, 1.0)
    for k in range(8): x = -3.8 + k * 1.09 + U(-.2, .2); s.put(L["fir"], x, 1.0, U(2.2, 3.0), U(3.0, 4.6), 0, U(.7, .95), foot=True)
    s.fill((.12, .13, .12), 1.9, 4.3); return s.done()

if __name__ == "__main__":
    path = os.path.join(sys.argv[1], "assets/scenery/leaf.webp"); sheet = np.asarray(Image.open(path).convert("RGBA")).copy(); at = lambda i: (slice(i // COLS * N, (i // COLS + 1) * N), slice(i % COLS * N, (i % COLS + 1) * N))
    L = {k: sheet[at(AT[k])].astype(np.float32) / 255 for k in ("fir", "broad", "fine")}
    for k, f in (("grove", grove), ("pinewall", pinewall)): sheet[at(AT[k])] = (np.clip(f(L), 0, 1) * 255 + .5).astype(np.uint8)
    Image.fromarray(sheet, "RGBA").save(path, quality=90, method=5, exact=True); print("leaf.webp", os.path.getsize(path) // 1024, "KB")
