#!/usr/bin/env python3
"""The far country round the horizon and the clouds.   python3 far.py <source folder> <repo folder>
far.webp: one strip per kind, 2048 x 128, half the circle, from 1.5 degrees under the horizon to 11.3 over it. Clear where the sky shows; haze is clearness too, so it
takes on the colour of the air. (python3 far.py - <repo folder> makes only far.webp, which needs no sources.) Made by walking outwards over a small made-up landscape. clouds.webp: brightness (R) and cover (G), 1024 x 256, the whole sky."""
import sys, os, json, math, numpy as np, cv2
from PIL import Image
SRC, REPO = sys.argv[1:3]; OUT = REPO + "/assets/scenery"; HERE = os.path.dirname(os.path.abspath(__file__))
W, H, LO, HI = 2048, 128, -1.5, 11.3
KINDS = ["none", "mesas", "peaks", "range", "ridges", "hills", "plains", "woods", "conifers", "skyline", "coast", "swamp", "farms", "works"]
def fbm(n, cells, octv, seed, ridged=False, gain=.5):
    r = np.random.RandomState(seed); o = np.zeros((n, n), np.float32); a = 1.0; t = 0
    for i in range(octv):
        c = cells * 2 ** i; g = np.pad(r.rand(c, c).astype(np.float32), 2, mode="wrap"); x = (np.arange(n, dtype=np.float32) + .5) * c / n + 1.5; mx, my = np.meshgrid(x, x); k = cv2.remap(g, mx, my, cv2.INTER_CUBIC)
        if ridged: k = 1 - np.abs(k * 2 - 1); k = k * k
        o += a * k; t += a; a *= gain
    return o / t
def walk(hf, size, paint, eye=.004, r0=.6, r1=30.0, steps=900, haze=14.0, near=(0, .001), zoom=1.0, sun=(-.55, .62, -.56), ss=3):
    """hf: heights (km) over a tile of size km. Walks out from the middle in every direction and paints what rises above what came before."""
    n = hf.shape[0]; gy, gx = np.gradient(hf, size / n); L = np.array(sun) / np.linalg.norm(sun); N = np.dstack([-gx, np.ones_like(hf), -gy]); N /= np.linalg.norm(N, axis=2, keepdims=True); lit = np.clip(N @ L, 0, 1)
    W, H = globals()["W"] * ss, globals()["H"] * ss      # painted ss times as fine and brought down, so that the edges are smooth: on a phone one point of this picture is three on the screen
    az = (np.arange(W) + .5) / W * math.pi; img = np.zeros((H, W, 3), np.float32); al = np.zeros((H, W), np.float32); top = np.full(W, LO, np.float32); el = HI - (np.arange(H) + .5) / H * (HI - LO)
    rs = r0 * (r1 / r0) ** (np.arange(steps) / (steps - 1))
    for r in rs:
        # half the circle, its two ends brought together so that it tiles
        x, y = np.sin(az * 2) * r, np.cos(az * 2) * r; px, py = (x / size * n) % n, (y / size * n) % n; ix, iy = px.astype(int) % n, py.astype(int) % n; fx, fy = px - np.floor(px), py - np.floor(py); ix1, iy1 = (ix + 1) % n, (iy + 1) % n
        s = lambda a: (a[iy, ix] * (1 - fx) * (1 - fy) + a[iy, ix1] * fx * (1 - fy) + a[iy1, ix] * (1 - fx) * fy + a[iy1, ix1] * fx * fy)
        h = s(hf) * float(np.clip((r - near[0]) / (near[1] - near[0]), 0, 1)) ** 1.5; e = np.degrees(np.arctan2(h - eye, r)) * zoom; new = e > top
        if not new.any(): continue
        c = paint(h, s(lit), s(N[:, :, 1]), az, r); hz = 1 - math.exp(-r / haze)
        m = (el[:, None] <= e[None]) & (el[:, None] > top[None]) & new[None]; img = np.where(m[..., None], c[None], img); al = np.where(m, 1 - hz, al); top = np.where(new, e, top)
    w, h = W // ss, H // ss; a = cv2.resize(al, (w, h), interpolation=cv2.INTER_AREA); c = cv2.resize(img * al[..., None], (w, h), interpolation=cv2.INTER_AREA) / np.maximum(a, 1e-4)[..., None]
    return c, a
def mixc(a, b, t): t = np.asarray(t)[..., None]; return np.array(a, np.float32) * (1 - t) + np.array(b, np.float32) * t
def ramp(x, a, b): return np.clip((x - a) / (b - a), 0, 1)
def strip(kind):
    n = 1024
    if kind == "none": return np.zeros((H, W, 3), np.float32), np.zeros((H, W), np.float32)
    if kind == "mesas":
        b = fbm(n, 5, 6, 3); f = ramp(b, .53, .545) * .34 + ramp(b, .50, .53) * .10 + ramp(b, .605, .615) * .22 + fbm(n, 20, 4, 5) * .05; st = fbm(n, 3, 2, 9)
        def p(h, l, ny, a, r): q = .5 + .5 * np.sin(h * 95 + 2 * np.sin(h * 31)); return mixc((.66, .36, .24), (.80, .52, .36), q) * (.42 + .75 * l)[..., None] * (1 - .22 * (ny < .55))[..., None]
        return walk(f, 26, p, haze=22, near=(2.5, 7))
    if kind in ("peaks", "range"):
        snow = kind == "peaks"; f = fbm(n, 4, 8, 12 if snow else 31, True, .52); f = np.clip(f - .33, 0, 1) * (2.6 if snow else 1.25) + fbm(n, 30, 4, 4) * .05; cen = np.hypot(*np.meshgrid(*(np.linspace(-1, 1, n),) * 2)); 
        wob = fbm(n, 24, 4, 8)
        def p(h, l, ny, a, r):
            rock = mixc((.40, .38, .37), (.52, .49, .46), ramp(h, .2, 1.2)) if snow else mixc((.50, .40, .31), (.62, .50, .40), ramp(h, .1, .7)); wood = np.array((.16, .22, .15), np.float32) if snow else np.array((.42, .37, .26), np.float32); c = mixc((0, 0, 0), (1, 1, 1), ramp(h + .12 * np.sin(a * 60), .42, .62)) ; c = wood * (1 - c) + rock * c
            if snow: s = ramp(h + .1 * np.sin(a * 37) + .25 * (ny - .6), .72, .98)[..., None]; c = c * (1 - s) + np.array((.93, .95, .99), np.float32) * s
            return c * (.35 + .85 * l)[..., None]
        return walk(f, 34, p, r0=2.2, haze=26, r1=46, near=(5, 19) if snow else (3, 12), zoom=2.2 if snow else 1.8)
    if kind in ("ridges", "hills"):
        f = fbm(n, 5 if kind == "ridges" else 7, 5, 41 if kind == "ridges" else 47, kind == "ridges", .42); f = (f - f.min()) * (.95 if kind == "ridges" else .5); tx = fbm(n, 120, 2, 3); f += tx * .012
        base, hi = ((.17, .25, .14), (.29, .37, .20)) if kind == "ridges" else ((.30, .33, .17), (.50, .47, .27))
        def p(h, l, ny, a, r): return mixc(base, hi, ramp(h, .05, .6)) * (.45 + .75 * l)[..., None] * (.9 + .2 * np.sin(a * 900 + h * 400) * .5)[..., None]
        return walk(f, 22, p, r0=1.6, haze=10, near=(2.5, 10) if kind == "ridges" else (1.5, 7))
    if kind in ("plains", "farms", "coast", "swamp"):
        amp = {"plains": .05, "farms": .06, "coast": .30, "swamp": .0}[kind]; f = fbm(n, 6, 4, 60) * amp + (fbm(n, 90, 2, 61) > .62) * (.012 if kind != "plains" else .003) + (fbm(n, 16, 3, 62) > .6) * (.016 if kind in ("farms", "swamp") else 0)
        c0, c1 = {"plains": ((.52, .46, .28), (.62, .56, .36)), "farms": ((.26, .31, .16), (.42, .42, .22)), "coast": ((.33, .34, .20), (.52, .48, .30)), "swamp": ((.17, .22, .13), (.26, .30, .18))}[kind]
        def p(h, l, ny, a, r): return mixc(c0, c1, ramp(h, 0, amp + .01)) * (.5 + .7 * l)[..., None]
        i, a = walk(f, 20, p, r0=.5, haze=7, eye=.006, near=(1, 5))
        if kind in ("plains", "farms"):      # specks on the skyline: silos, elevators, a water tower
            r = np.random.RandomState(8); y0 = int((HI - .15) / (HI - LO) * H)
            for k in range(26 if kind == "farms" else 12):
                x = r.randint(20, W - 20); h = r.randint(5, 16); w = r.randint(2, 7); i[y0 - h:y0 + 2, x:x + w] = (.48, .46, .42); a[y0 - h:y0 + 2, x:x + w] = .42
                if r.rand() < .5: i[y0 - h // 2:y0 + 2, x + w + 1:x + w * 4] = (.40, .30, .25); a[y0 - h // 2:y0 + 2, x + w + 1:x + w * 4] = .42
        return i, a
    if kind in ("woods", "conifers"):
        f = fbm(n, 5, 4, 70) * .28; az = np.arange(W); r = np.random.RandomState(5); img, al = walk(f, 18, lambda h, l, ny, a, r: mixc((.17, .24, .13), (.27, .34, .18), ramp(h, .02, .25)) * (.5 + .7 * l)[..., None], r0=1.2, haze=7, near=(1.5, 6))
        y = np.arange(H)[:, None]
        for q, (hz, c) in enumerate([(.52, (.22, .29, .17)), (.28, (.16, .22, .12))]):      # two rows of treetops in front
            t = np.zeros(W)
            for k in range(700 if kind == "woods" else 900):
                x = r.randint(0, W); hh = r.uniform(.5, 1.0) * (1.1 + 1.0 * q) * (1.3 if kind == "conifers" else 1); w = r.uniform(5, 14) * (1 + q * .6) * (.55 if kind == "conifers" else 1); d = np.abs((az - x + W // 2) % W - W // 2) / w; t = np.maximum(t, hh * (np.clip(1 - d, 0, 1) if kind == "conifers" else np.sqrt(np.clip(1 - d * d, 0, 1))))
            yy = (HI - t) / (HI - LO) * H; m = np.clip(y - yy + .5, 0, 1); nz = .8 + .4 * r.rand(H, W); cc = np.array(c, np.float32) * cv2.GaussianBlur(nz.astype(np.float32), (0, 0), 1.2)[..., None] * (1.15 - .25 * np.clip((y - yy) / 14, 0, 1))[..., None]; img = img * (1 - m[..., None]) + cc * m[..., None]; al = al * (1 - m) + (1 - hz) * m
        return img, al
    if kind in ("skyline", "works"):
        img, al = strip("hills" if kind == "works" else "none"); r = np.random.RandomState(14 if kind == "skyline" else 18); base = int(HI / (HI - LO) * H) + 4
        for q in range(3):
            for k in range(60 if kind == "skyline" else 34):
                cen = r.choice((.25, .5, .75)) if r.rand() < .6 else r.rand(); x = int(((cen + r.normal(0, .035)) % 1) * W); near = math.exp(-((x / W - cen) / .04) ** 2); w = r.randint(7, 20)
                h = int(r.uniform(6, 26) + (r.uniform(10, 72) * near if kind == "skyline" else 0)) ; c = np.array(r.uniform(.30, .46) * np.array((1, .98, .95)), np.float32); a0 = .34 + .2 * q
                if kind == "works":
                    t = r.rand()
                    if t < .35: w = r.randint(2, 4); h = r.randint(22, 52)      # stacks
                    elif t < .6: h = r.randint(7, 14); w = r.randint(22, 60)      # long sheds
                for xx in range(x, x + w):
                    u = xx % W; hh = h - (r.randint(0, 4) if r.rand() < .25 else 0) - (int((xx - x) * .8) if (k % 7 == 0 and kind == "skyline") else 0); hh = max(3, hh); shade = .82 if xx - x < w * .4 else 1.12
                    ys = np.arange(base - hh, base); win = np.where((ys % 4 < 2) & ((xx - x) % 3 < 2) & (w > 5), .62, 1.0)[:, None]; img[base - hh:base, u] = c * shade * win; al[base - hh:base, u] = np.maximum(a0, al[base - hh:base, u])
        al[base:] = np.maximum(al[base:], .5); img[base:] = np.where(img[base:].sum(2, keepdims=True) > .02, img[base:], np.array((.33, .32, .29), np.float32)); return img, al
def far():
    s = []
    for k in KINDS:
        i, a = strip(k); cov = (a > .01).astype(np.float32); ic, w = i * cov[..., None], cov      # carry the colour up a little, so edges stay clean
        b, bw = cv2.GaussianBlur(ic, (0, 0), 3), cv2.GaussianBlur(w, (0, 0), 3); i = np.where(cov[..., None] > 0, i, b / np.maximum(bw, 1e-3)[..., None]); s.append(np.dstack([i, cv2.GaussianBlur(a.astype(np.float32), (0, 0), .55)]))
    im = Image.fromarray((np.clip(np.vstack(s), 0, 1) * 255 + .5).astype(np.uint8), "RGBA"); im.save(OUT + "/far.webp", quality=88, method=5, exact=True); print("far", im.size, os.path.getsize(OUT + "/far.webp") // 1024, "KB")
CLOUDS = ["kloofendal_48d_partly_cloudy_puresky", "wasteland_clouds_puresky", "kloppenheim_06_puresky", "qwantani_sunset_puresky"]
def clouds():
    s = []
    for nm in CLOUDS:
        i = cv2.imread(f"{SRC}/ph/hdri/{nm}.hdr", cv2.IMREAD_UNCHANGED)[:, :, ::-1]; h, w = i.shape[:2]; i = i[:h // 2]; lum = i.mean(2); blue = i[:, :, 2] / np.maximum(i[:, :, 0], 1e-4); sky = np.percentile(blue, 92, axis=1)[:, None]; cov = np.clip((sky - blue) / np.maximum(sky - 1.05, .12), 0, 1)
        x = int(np.argmax(cv2.GaussianBlur(np.minimum(lum, np.percentile(lum, 99.97)), (0, 0), 6).max(0))); q = cv2.GaussianBlur(lum, (0, 0), w / 14); sh = np.clip(.5 + .33 * np.log2(np.maximum(lum, 1e-4) / np.maximum(q, 1e-4)), 0, 1) * .75 + .25 * np.clip(lum / np.percentile(lum, 97), 0, 1)
        roll = int(w * .5 + w * .087 * 0) - x; cov, sh = np.roll(cov, roll, 1), np.roll(sh, roll, 1); s.append(cv2.resize(np.dstack([sh, cov, cov * 0]), (1024, 256), interpolation=cv2.INTER_AREA))
    im = Image.fromarray((np.clip(np.vstack(s), 0, 1) * 255 + .5).astype(np.uint8)); im.save(OUT + "/clouds.webp", quality=90, method=5); print("clouds", im.size, os.path.getsize(OUT + "/clouds.webp") // 1024, "KB")
L = json.load(open(HERE + "/layers.json")); L["far"] = KINDS; L["clouds"] = ["scattered", "streaks", "overcast", "evening"]; json.dump(L, open(HERE + "/layers.json", "w"))
far()
if SRC != "-": clouds()
