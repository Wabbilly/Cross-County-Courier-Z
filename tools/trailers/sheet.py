#!/usr/bin/env python3
"""The picture sheet of the towed trailers: worn paint, rust, tread plate, planks, canvas, signs, tires.   python3 sheet.py <source folder> <repo folder>
The source folder is what fetch.py brings (all CC0: Poly Haven and ambientCG); signs, letters, straps and lamps are drawn here with the fonts in assets/fonts.
Two pictures with the same squares, 512 points each, read by scripts/trailer.gdshader as texture arrays:
  assets/cargo/rig_color.webp   the colour. Whatever takes the trailer's own paint is light grey here
  assets/cargo/rig_shape.webp   red, green = bumps (a normal map), blue = roughness, alpha = how much of the trailer's paint a point takes; in "rust" and "mud": where it starts first
layers.json says which square is which and how many metres one is wide."""
import sys, os, json, math, random
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
N = 512
# name, metres a square is wide
LAYERS = [("paint", 2.0), ("ribbed", 2.4), ("rust", 2.0), ("steel", 1.6), ("tread", .9), ("deck", 1.8), ("lumber", 2.4), ("ends", 1), ("bark", 1.4), ("canvas", 1.8), ("trim", 2.0), ("tire", 1),
          ("signs", 1), ("bits", 1), ("props_a", 1), ("props_b", 1), ("props_c", 1), ("hide", 1.2), ("scales", .9), ("mud", 2.6), ("mesh", .8), ("corr", 1.9), ("signs2", 1), ("cast", 1.0)]
COLS, ROWS = 6, 4
SRC = REPO = ""
rs = np.random.RandomState(5)

# ---------------------------------------------------------------- tools
def rd(p, k, size=N, gray=False):
    f = os.path.join(SRC, p, k + ".jpg"); i = cv2.imread(f)
    if i is None: raise SystemExit("missing " + f)
    if i.shape[0] != i.shape[1]: s = min(i.shape[:2]); i = i[:s, :s]
    i = cv2.resize(i, (size, size), interpolation=cv2.INTER_AREA)[:, :, ::-1].astype(np.float32) / 255
    return i.mean(2) if gray else i
def nrm(p, size=N, k=1.0):      # a photo's bumps as (x, y), y up
    n = rd(p, "NormalGL", size); return (n[:, :, :2] * 2 - 1) * k
def tile(i, n): return np.tile(i, (n, n) + (1,) * (i.ndim - 2))
def lum(c): return c @ np.array([.3, .59, .11], np.float32)
def blur(i, sd):      # goes round the edges, so squares stay tiles
    q = min(i.shape[0], int(sd * 3) + 2); p = np.pad(i, ((q, q), (q, q)) + ((0, 0),) * (i.ndim - 2), mode="wrap"); return cv2.GaussianBlur(p, (0, 0), sd)[q:-q, q:-q]
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(cx, cy, octaves=4, seed=0, h=N, w=N):      # smooth noise that tiles, 0..1
    r = np.random.RandomState(seed); out = np.zeros((h, w), np.float32); amp = 1
    for o in range(octaves):
        a, b = cx * 2 ** o, cy * 2 ** o; g = np.pad(r.rand(b, a).astype(np.float32), 2, mode="wrap"); xs = (np.arange(w, dtype=np.float32) + .5) * a / w - .5 + 2; ys = (np.arange(h, dtype=np.float32) + .5) * b / h - .5 + 2; mx, my = np.meshgrid(xs, ys); out += amp * cv2.remap(g, mx, my, cv2.INTER_CUBIC); amp *= .5
    return (out - out.min()) / (out.max() - out.min())
def even(i):      # every height equally often: wear .3 then covers 30 percent
    o = np.argsort(np.argsort(i.ravel())); return (o / (i.size - 1)).reshape(i.shape).astype(np.float32)
def slope(h, k):      # bumps from a height in points
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2; n = np.dstack([-dx * k, dy * k, np.ones_like(h)]); return (n / np.linalg.norm(n, axis=2, keepdims=True))[:, :, :2]
def mix(a, b, t): t = t[..., None] if np.ndim(t) == 2 and np.ndim(a) == 3 else t; return a * (1 - t) + b * t
def hexc(s): return np.array([int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
def toned(c, col, keep=.4, con=1.0):      # a photo's light and dark, in another colour
    l = lum(c); m = l.mean(); d = c / np.maximum(l[..., None], .02); d = d / d.reshape(-1, 3).mean(0); return np.clip(hexc(col) * (1 + (l / m - 1) * con)[..., None] * (1 + (d - 1) * keep), 0, 1)
def flat(c, sd=60, k=.8): l = blur(lum(c), sd); return np.clip(c * (1 + (l.mean() / np.maximum(l, .02) - 1) * k)[..., None], 0, 1)      # no big blotches that show where it repeats
def lay(c, n, r, m): return np.clip(c, 0, 1), np.clip(n, -1, 1), np.clip(r if np.ndim(r) == 2 else np.full((N, N), r, np.float32), 0, 1), np.clip(m if np.ndim(m) == 2 else np.full((N, N), m, np.float32), 0, 1)
def font(k, px): return ImageFont.truetype(os.path.join(REPO, "assets/fonts", {"bold": "barlow-condensed-latin-800-normal.woff", "stencil": "saira-stencil-one-latin-400-normal.woff", "brush": "kalam-latin-700-normal.woff", "road": "overpass-latin-800-normal.woff"}[k]), px)

# ---------------------------------------------------------------- the squares
def paint():      # sheet steel, painted long ago
    a = "acg/PaintedMetal012"; c = rd(a, "Color"); l = lum(c); sat = c.max(2) - c.min(2); m = step(.62, .74, l - sat * .9); m = np.minimum(m, 1); s = blur(l * m + (1 - m) * .9, 1.2)
    st = noise(38, 2, 3, 3); g = .80 + (s - s.mean()) * .55 + (noise(5, 5, 4, 8) - .5) * .10 - step(.62, .95, st) * .07; p = np.dstack([g, g * .992, g * .97])
    bare = mix(toned(c, "6a5548", .8, .8), toned(rd("acg/Metal026", "Color"), "57504a", .5), .4); sp = noise(90, 90, 2, 5); f = step(.86, .93, sp) * step(.45, .7, noise(4, 4, 3, 6)); m = m * (1 - f * .85)      # and a sprinkle of small chips
    n = nrm(a, k=1.0) * .9 + slope(blur(m, .7), 1.1) * .6; return lay(mix(bare, p, m), n, .58 + .1 * noise(6, 6, 4, 4) + (1 - m) * .24, m)
def ribbed():      # pressed sheet with ribs and screws
    a = "acg/CorrugatedSteel007A"; c = rd(a, "Color"); l = lum(c); l = l / l.mean(); hole = step(.80, .7, l); h = np.abs(nrm(a)[:, :, 0]); st = noise(60, 2, 3, 13)
    g = .79 * (1 + (l - 1) * .5) - step(.55, .95, st) * .10 * (1 - h) - h * .03; p = np.dstack([g, g * .99, g * .965]); m = 1 - hole; b = rd("acg/CorrugatedSteel007B", "Color"); rr = step(.02, .16, b[:, :, 0] - b[:, :, 2]) * step(.60, .75, noise(7, 3, 4, 21)); m = m * (1 - rr)
    return lay(mix(toned(b, "664329", .25, .8), p, m), nrm(a, k=1.05) + slope(blur(m, .6), .8) * .4, .6 + (1 - m) * .28, m)
def rust():      # what comes through the paint; alpha = where it comes through first
    c = mix(toned(flat(rd("acg/MetalPlates011", "Color")), "5f3d28", .45, .8), toned(flat(rd("acg/Rust009", "Color")), "744a2c", .45, .95), step(.35, .7, noise(5, 5, 4, 31))); c = mix(c, toned(rd("acg/Rust004", "Color"), "35281f", .4, .7), step(.52, .76, noise(9, 6, 4, 33)) * .8)
    a = lum(rd("ph/rusty_metal_04", "Color")); b = rd("acg/PaintedMetal013", "Color"); b = b.max(2) - b.min(2); first = even(.55 * even(blur(a, 2.2)) + .3 * even(blur(1 - b, 1.6)) + .35 * noise(26, 5, 4, 35) + .22 * noise(4, 4, 3, 36) + .16 * noise(120, 80, 2, 37))
    return lay(c, nrm("acg/Rust009") * 1.0 + nrm("acg/Metal026") * .4, .86 + .08 * noise(9, 9, 3, 38), first)
def steel():      # bare steel that has seen weather
    c = flat(rd("acg/Metal026", "Color")); g = toned(c, "6f6a62", .32, .95); return lay(g, nrm("acg/Metal026", k=.8), rd("acg/Metal026", "Roughness", gray=True) * .5 + .38, 0)
def tread():      # tread plate, dirt in the low places, the tips worn bright
    a = "acg/DiamondPlate008C"; n = nrm(a, k=1.3); d = 1 - np.sqrt(np.clip(1 - (n ** 2).sum(2), 0, 1)); hi = blur(rd(a, "Displacement", gray=True), .5); hi = step(.35, .75, (hi - hi.min()) / (np.ptp(hi) + 1e-6)); c = toned(flat(rd("acg/Metal024", "Color")), "68655f", .5, .7)
    ru = toned(rd("acg/Metal025", "Color"), "5f4430", .9, .8); k = step(.42, .75, noise(4, 4, 4, 41)) * (1 - hi * .7); c = mix(c, ru, k * .8); c = c * (1 - .38 * step(.03, .25, d) * (1 - hi))[..., None]; c = mix(c, np.full_like(c, .62), hi * .42); return lay(c, n, .72 - hi * .24 + k * .12, 0)
def deck():      # old boards, along the picture's height
    a = "ph/weathered_planks"; c = toned(rd(a, "Color"), "7d6a55", .8, 1.15); c = mix(c, toned(rd(a, "Color"), "8a8074", .3, 1.2), step(.4, .75, noise(9, 2, 4, 51)) * .8); c = c * (1 - .30 * step(.60, .85, noise(5, 4, 4, 53)))[..., None]; return lay(c, nrm(a, k=1.5), .86, 0)
def lumber():      # sawn boards, 14 lying one above the other, along the picture's width
    H = N / 14; out = np.zeros((N, N, 3), np.float32); hh = np.zeros((N, N), np.float32); r = random.Random(3); src = [rd("acg/Wood034", "Color", 1024), np.rot90(rd("acg/Wood096", "Color", 1024)).copy(), rd("acg/Wood098", "Color", 1024)]
    for k in range(14):
        y0, y1 = round(k * H), round((k + 1) * H); q = [0, 1, 0, 2, 1, 0, 1, 2, 0, 1, 0, 1, 2, 0][k]; s = src[q]; hsrc = 74 if q else 96; a = r.randrange(0, 1024 - hsrc); s = np.roll(s, r.randrange(1024), 1)[a:a + hsrc]; s = cv2.resize(s, (N, y1 - y0), interpolation=cv2.INTER_AREA)
        col = ["dcbd8c", "d0ab7c", "e2c89c", "bf9a6e", "d6b487"][r.randrange(5)]; out[y0:y1] = np.maximum(toned(s, col, .4, 1.25), hexc("4a3626") * .8) * r.uniform(.88, 1.06)
        e = np.minimum(np.arange(y1 - y0), np.arange(y1 - y0)[::-1]); out[y0:y1] *= (1 - .32 * (e < 1))[:, None, None]; hh[y0:y1] = lum(s)
    g = noise(6, 14, 4, 61); out = out * (1 - .22 * step(.6, .95, g))[..., None]; return lay(out, slope(blur(hh, .7), 5) * .8, .84, 0)
def ends():      # four rows of four: two rows of log ends, then the ends of sawn boards, some dipped in the mill's paint
    out = np.zeros((N, N, 3), np.float32); C = N // 4; h = np.zeros((N, N), np.float32); r = random.Random(9)
    for k in range(8):
        a = f"acg/TreeEnd00{[2, 3, 2, 3, 3, 2, 3, 2][k]}"; c = rd(a, "Color", 256); al = lum(c) > .08; ys, xs = np.where(al); c = c[ys.min():ys.max(), xs.min():xs.max()]; c = cv2.resize(c, (C, C), interpolation=cv2.INTER_AREA); c = np.rot90(c, k // 2 + k % 3); dark = lum(c)[..., None] < .1; c = np.where(dark, hexc("4a3022"), c)
        yy, xx = np.mgrid[0:C, 0:C]; rr = np.hypot(xx - C / 2, yy - C / 2) / (C / 2); heart = step(.72, .5, rr); c = toned(c, "c2a077", .15, 1.15); c = mix(c, toned(c, "96653f", .15, 1.1), heart * .8); c = mix(c, np.broadcast_to(hexc("553526"), c.shape), step(.86, .93, rr)); c = c * (1 - .12 * np.abs(np.sin(rr * 34 + np.arctan2(yy - C / 2, xx - C / 2) * .3)) * (rr < .88))[..., None]
        if k in (1, 6): im = Image.fromarray((c * 255).astype(np.uint8)); d = ImageDraw.Draw(im); w = 9; d.line([(38, 36), (92, 94)], fill=(196, 60, 34), width=w); d.line([(92, 34), (36, 92)], fill=(196, 60, 34), width=w); c = mix(c, np.asarray(im).astype(np.float32) / 255, step(.25, .55, noise(6, 6, 3, 70 + k, C, C)))
        y, x = (k // 4) * C, (k % 4) * C; out[y:y + C, x:x + C] = c; h[y:y + C, x:x + C] = lum(c)
    for k in range(8):
        a = rd(f"acg/TreeEnd00{[1, 4, 5, 1, 4, 5, 1, 4][k]}", "Color", 1024); s = 190; y0, x0 = r.randrange(380, 640), r.randrange(300, 480); c = cv2.resize(a[y0:y0 + s, x0:x0 + s], (C, C), interpolation=cv2.INTER_AREA); c = toned(c, ["cfa574", "c39866", "d6b283", "b88c5e"][k % 4], .4, 1.5); q = 12 + k * 3; yy, xx = np.mgrid[0:C, 0:C]
        ring = np.sin(np.hypot(xx - (-30 + k * 22), yy - (C + 60)) * .42); c = c * (1 - .13 * (ring > .2))[..., None]
        if k in (1, 4, 6): c = mix(c, toned(c, ["", "93402f", "", "", "3d5c74", "", "93402f", ""][k], .1, .5), step(.12, .4, noise(5, 5, 3, 80 + k, C, C)))
        e = np.minimum.reduce([yy, xx, C - 1 - yy, C - 1 - xx]); c = c * (1 - .4 * step(7, 0, e))[..., None]; y, x = (2 + k // 4) * C, (k % 4) * C; out[y:y + C, x:x + C] = c; h[y:y + C, x:x + C] = lum(c)
    return lay(out, slope(blur(h, .8), 4), .88, 0)
def bark(): a = "ph/metasequoia_bark"; c = toned(flat(rd(a, "Color")), "6b4f3f", .35, 1.35); return lay(mix(c, toned(c, "857565", .2, 1.1), step(.6, .85, noise(5, 3, 4, 91)) * .6), nrm(a, k=1.25), .92, 0)
def canvas():      # a tarpaulin: folds, stains, a mended tear; it takes a colour
    h = noise(3, 5, 4, 101) * 9 + np.abs(noise(5, 3, 3, 102) - .5) * -10 + np.abs(noise(9, 6, 3, 103) - .5) * -4; w = nrm("ph/hessian_230", 256); w = tile(w, 2) * .25; g = .78 + (noise(4, 4, 5, 104) - .5) * .2 - step(.62, .9, noise(6, 5, 4, 105)) * .16; g = g * (1 - .2 * step(.0, .5, blur(np.abs(slope(h, .8)).sum(2), 1.5)))
    c = np.dstack([g, g * .985, g * .94]); seam = np.zeros((N, N), np.float32); seam[:, 250:262] = 1; h2 = blur(seam, 1.2) * 2.4; c = c * (1 - .16 * (blur(seam, .8) * (np.sin(np.arange(N) * 1.1) > .2)[:, None]))[..., None]
    im = Image.fromarray((c * 255).astype(np.uint8)); d = ImageDraw.Draw(im); d.polygon([(70, 330), (168, 318), (176, 408), (78, 418)], fill=(150, 146, 132)); 
    for t in range(0, 100, 8): d.line([(72 + t, 326 - t * .12), (72 + t, 334 - t * .12)], fill=(60, 58, 52), width=2); d.line([(80 + t, 414 - t * .1), (80 + t, 422 - t * .1)], fill=(60, 58, 52), width=2)
    return lay(np.asarray(im).astype(np.float32) / 255, slope(h, .55) + slope(h2, 1.0) + w, .93, .94)

# strips along the picture's width, two metres long: top, height in points
TRIM = {"rail": (0, 72), "rail2": (72, 56), "hazard": (128, 48), "tape": (176, 26), "strap": (202, 26), "strap2": (228, 26), "weld": (254, 14), "gasket": (268, 16), "vent": (284, 72), "rivets": (356, 26), "rope": (382, 18), "hazard2": (400, 34), "edge": (434, 22), "wire": (456, 14), "chain": (470, 42)}
def trim():
    base = paint(); c, n, r, m = [np.array(q) for q in base]; ru = rust(); st = steel(); h = np.zeros((N, N), np.float32); X = np.arange(N); wear = even(noise(20, 20, 4, 111) + .5 * noise(6, 30, 3, 112))
    def rows(k): y, q = TRIM[k]; return y, y + q, (np.arange(q) + .5) / q
    def chip(y0, y1, amount):      # rust where the paint has gone
        k = step(0, .06, amount - wear[y0:y1]); c[y0:y1] = mix(c[y0:y1], ru[0][y0:y1], k); r[y0:y1] = r[y0:y1] * (1 - k) + .9 * k; m[y0:y1] = m[y0:y1] * (1 - k); return k
    for k, bolts in (("rail", 64), ("rail2", 0)):      # a painted beam: worn edges, bolts, dirt from below
        y0, y1, v = rows(k); e = np.minimum(v, 1 - v)[:, None]; chip(y0, y1, .10 + .75 * step(.16, 0, e) + .3 * step(.55, 1, v[:, None]))
        h[y0:y1] += 2.4 * step(0, .10, e)
        if bolts:
            for x in range(bolts // 2, N, bolts):
                for vy in (.26, .74): cy = y0 + vy * (y1 - y0); yy, xx = np.mgrid[y0:y1, 0:N]; d = np.maximum(np.abs(xx - x) * .87 + np.abs(yy - cy) * .5, np.abs(yy - cy)); h[y0:y1] += 3.0 * step(5.6, 4.0, d); q = step(6.4, 4.4, d); c[y0:y1] = mix(c[y0:y1], np.broadcast_to(hexc("5d564e"), c[y0:y1].shape), q * .8); m[y0:y1] *= 1 - q * .8; drip = step(3.4, 0, np.abs(xx - x)) * step(0, 6, yy - cy) * step(34, 8, yy - cy); c[y0:y1] = mix(c[y0:y1], np.broadcast_to(hexc("70452c"), c[y0:y1].shape), drip * .55); m[y0:y1] *= 1 - drip * .5
        c[y0:y1] *= (1 - .3 * step(.75, 1, v))[:, None, None]
    for k, a, b, w in (("hazard", "c79a2c", "26231f", 46), ("hazard2", "b8402a", "cfc7b4", 40)):
        y0, y1, v = rows(k); yy, xx = np.mgrid[y0:y1, 0:N]; w = N / round(N / w / 2) / 2; s = step(-.8, .8, np.sin((xx + (yy - y0) * .9) * math.pi / w) * w / 3); c[y0:y1] = mix(np.broadcast_to(hexc(b), (y1 - y0, N, 3)), np.broadcast_to(hexc(a), (y1 - y0, N, 3)), s) * (.8 + .3 * noise(20, 6, 3, 113)[y0:y1])[..., None]; m[y0:y1] = 0; r[y0:y1] = .74; n[y0:y1] *= .5; e = np.minimum(v, 1 - v)[:, None]; chip(y0, y1, .2 + .5 * step(.14, 0, e)); m[y0:y1] = 0
    y0, y1, v = rows("tape"); xx = (X // (N // 8)) % 2; q = np.where(xx[None, :, None] > 0, hexc("d8d2c4"), hexc("a02a1e")); lat = .88 + .12 * (np.sin(X * 1.6)[None, :] * np.sin(np.arange(y0, y1) * 1.6)[:, None] > 0); c[y0:y1] = q * lat[..., None] * (.62 + .5 * noise(14, 9, 4, 114)[y0:y1])[..., None]; m[y0:y1] = 0; r[y0:y1] = .5; n[y0:y1] *= .3; chip(y0, y1, .14); m[y0:y1] = 0
    for k, a in (("strap", "c4742a"), ("strap2", "6b6f66")): y0, y1, v = rows(k); wv = .86 + .14 * ((X[None, :] // 2 + np.arange(y0, y1)[:, None] // 2) % 2); q = hexc(a) * wv[..., None] * (.68 + .45 * noise(12, 6, 4, 115)[y0:y1])[..., None]; q *= np.where((np.abs(v - .2) < .05) | (np.abs(v - .8) < .05), .72, 1)[:, None, None]; c[y0:y1] = q; m[y0:y1] = 0; r[y0:y1] = .92; n[y0:y1] = 0; h[y0:y1] += 1.6 * step(0, .16, np.minimum(v, 1 - v))[:, None]
    y0, y1, v = rows("weld"); q = np.abs(np.sin(X * math.pi / 5.0 + np.sin(X * .21) * .7))[None, :]; c[y0:y1] = st[0][y0:y1] * (.55 + .5 * q)[..., None] * (hexc("a08a78") / .6); m[y0:y1] = 0; r[y0:y1] = .7; n[y0:y1] = 0; h[y0:y1] += (3.2 * np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)))[:, None] * (.7 + .3 * q)
    y0, y1, v = rows("gasket"); c[y0:y1] = hexc("23211f") * (.85 + .4 * noise(30, 30, 3, 116)[y0:y1])[..., None]; m[y0:y1] = 0; r[y0:y1] = .9; n[y0:y1] = 0; h[y0:y1] += (2.5 * np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)))[:, None]
    y0, y1, v = rows("vent"); q = (v * 5) % 1; open_ = step(.5, .56, q) * step(1.0, .94, q); c[y0:y1] = mix(c[y0:y1], np.broadcast_to(hexc("15130f"), c[y0:y1].shape), np.broadcast_to(open_[:, None], (y1 - y0, N)) * .95); m[y0:y1] *= (1 - open_)[:, None]; h[y0:y1] += (5 * step(0, .5, q) * step(.56, .5, q))[:, None]; chip(y0, y1, .16)
    y0, y1, v = rows("rivets"); yy, xx = np.mgrid[y0:y1, 0:N]; d = np.hypot((xx % 32) - 16, yy - (y0 + y1) / 2); h[y0:y1] += 3 * np.sqrt(np.clip(1 - (d / 5.2) ** 2, 0, 1)); q = step(9, 5, d); chip(y0, y1, .1 + .34 * q); c[y0:y1] *= (1 - .3 * step(5, 6, d) * step(8, 6, d))[..., None]
    y0, y1, v = rows("rope"); yy, xx = np.mgrid[y0:y1, 0:N]; q = np.abs(np.sin((xx + (yy - y0) * 1.1) * math.pi / 8)); c[y0:y1] = hexc("8a7552") * (.5 + .6 * q)[..., None]; m[y0:y1] = 0; r[y0:y1] = .95; n[y0:y1] = 0; h[y0:y1] += (4 * np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)))[:, None] + 1.6 * q
    y0, y1, v = rows("edge"); k = chip(y0, y1, .62); h[y0:y1] += 1.0 * noise(60, 30, 3, 117)[y0:y1]      # the raw edge of a cut plate
    y0, y1, v = rows("wire"); yy, xx = np.mgrid[y0:y1, 0:N]; c[y0:y1] = hexc("2a2825") * (.8 + .4 * noise(40, 20, 2, 118)[y0:y1])[..., None]; m[y0:y1] = 0; r[y0:y1] = .6; n[y0:y1] = 0; h[y0:y1] += (4 * np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)))[:, None]
    y0, y1, v = rows("chain"); yy, xx = np.mgrid[y0:y1, 0:N]; c[y0:y1] = st[0][y0:y1] * .9; m[y0:y1] = 0; r[y0:y1] = .55; n[y0:y1] = st[1][y0:y1] * .5
    return lay(c, n + slope(h, .75), r, m)

def tire():      # top half: the tread, a tyre's width twice; then the wall of a tyre, once round; then a pressed steel wheel, seen from the side, and a second one
    c = np.full((N, N, 3), .15, np.float32) * hexc("f0ece4") / .9; h = np.zeros((N, N), np.float32); r = np.full((N, N), .93, np.float32); m = np.zeros((N, N), np.float32); yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); nz = noise(30, 30, 4, 121)
    a = yy < 128; v = (yy / 128); z = np.abs(v - .5) * 2; x = xx + np.sin(v * math.pi * 6) * 5; groove = np.zeros((N, N), np.float32)      # four ribs with zigzag grooves, lugs at the shoulders
    for q in (.0, .42): groove = np.maximum(groove, step(.07, .035, np.abs(z - q - .012 * np.sign(np.sin(xx * math.tau / 32)))))
    lug = step(3.0, 1.6, np.abs((xx + z * 14) % 32 - 16)) * step(.55, .62, z); sipe = step(1.6, .8, np.abs((xx + v * 30) % 16 - 8)) * step(.52, .46, z); cut = np.clip(np.maximum.reduce([groove, lug, sipe * .6]), 0, 1); h += np.where(a, 6 * (1 - cut), 0); c = np.where(a[..., None], c * (1.25 - .75 * cut)[..., None] * (.85 + .35 * nz)[..., None], c); c = np.where(a[..., None], mix(c, np.broadcast_to(hexc("7a6a56"), c.shape), cut * .28), c)
    b = (yy >= 128) & (yy < 224); v = (yy - 128) / 96      # the wall: 0 at the rim, 1 at the tread
    prof = 5 * step(.10, .04, np.abs(v - .16)) + 3 * step(.05, .02, np.abs(v - .82)) + 2.5 * step(.3, .55, v) * step(.8, .6, v); h += np.where(b, prof, 0)
    im = Image.new("L", (N, N), 0); d = ImageDraw.Draw(im); [d.text((x0, 172), s, font=font("bold", 34), fill=255, anchor="mm") for x0, s in ((72, "HEAVY DUTY"), (328, "HEAVY DUTY"), (198, "7.50-16"), (454, "7.50-16"))]; t = np.asarray(im).astype(np.float32) / 255; h += t * 2.4
    c = np.where(b[..., None], c * (1.0 + .35 * nz + .55 * t * step(.3, .6, nz) + .3 * step(.05, .02, np.abs(v - .82)))[..., None], c); c = np.where(b[..., None], mix(c, np.broadcast_to(hexc("75644f"), c.shape), np.clip(step(.55, 1, v) * .28 + (nz - .6) * .5, 0, 1)), c)
    p = paint(); ru = rust(); wear = even(noise(10, 10, 4, 122))
    for k in range(2):      # the wheels: eight holes, five nuts, a hub
        cx, cy, R = 128 + k * 256, 368, 126; X, Y = (xx - cx) / R, (yy - cy) / R; q = np.hypot(X, Y); g = np.arctan2(Y, X); on = (q < 1.02) & (np.abs(xx - cx) < 128) & (yy >= 240) & (yy < 496)
        holes = np.zeros_like(q); nh = 8 if k == 0 else 5
        for j in range(nh): t0 = j * math.tau / nh + .2; d = np.hypot((X - math.cos(t0) * .56) / (1 if k == 0 else 1.55), Y - math.sin(t0) * .56) if k == 0 else np.hypot(((X * math.cos(t0) + Y * math.sin(t0)) - .56) / 1.0, (-X * math.sin(t0) + Y * math.cos(t0)) / 1.7); holes = np.maximum(holes, step(.125, .105, d))
        nuts = np.zeros_like(q)
        for j in range(5): t0 = j * math.tau / 5; d = np.hypot(X - math.cos(t0) * .30, Y - math.sin(t0) * .30); nuts = np.maximum(nuts, step(.056, .044, d))
        lip = step(.90, .94, q); hub = step(.19, .17, q); cap = step(.10, .085, q); hh = 7 * lip + 5 * step(.80, .5, q) * step(.36, .5, q) + 6 * hub + 3 * cap + 4 * nuts - 8 * holes; h = np.where(on, hh, h); col = p[0] * .96; k2 = step(0, .08, .26 + .5 * step(.03, 0, np.abs(q - .92)) + .35 * step(.1, 0, np.abs(q - .84)) + .3 * step(.17, .12, np.abs(q - .56)) * (1 - holes) - wear); mm = p[3] * (1 - k2)
        col = mix(col, ru[0], k2); col = mix(col, np.broadcast_to(hexc("6d655b"), col.shape), nuts * .9); col = mix(col, np.broadcast_to(hexc("3b332b"), col.shape), step(.04, .0, np.abs(q - .19)) * .8); col = mix(col, np.broadcast_to(hexc("100e0c"), col.shape), holes); mm = mm * (1 - holes) * (1 - nuts); c = np.where(on[..., None], col, c); m = np.where(on, mm, m); r = np.where(on, .62 + k2 * .25 + holes * .3, r)
    return lay(c, slope(blur(h, .7), .7), r, m)

def board(w, h, bg, seed, draw, wear=.09, rusty=True):      # a sign: painted plate, sun-bleached, scratched, rust at its edges
    im = Image.new("RGB", (w * 2, h * 2), "#" + bg); d = ImageDraw.Draw(im); draw(d, w * 2, h * 2); c = np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255; g = lum(c)[..., None]; c = c * .84 + g * .16; c = c * (.80 + .3 * noise(5, 5, 4, seed, h, w))[..., None]; yy, xx = np.mgrid[0:h, 0:w]; e = np.minimum.reduce([yy, xx, h - 1 - yy, w - 1 - xx]).astype(np.float32)
    k = step(0, .05, wear + .5 * step(5, 0, e) - even(noise(7, 7, 4, seed + 1, h, w) + .3 * noise(24, 24, 2, seed + 2, h, w))); ru = cv2.resize(RUST[0][:max(h, w), :max(h, w)], (max(h, w), max(h, w)))[:h, :w]; return mix(c, ru if rusty else c * .7, k), k
def letters(d, xy, s, f, px, col, wide=None, rot=0):
    ft = font(f, px)
    while wide and d.textlength(s, font=ft) > wide and px > 8: px -= 2; ft = font(f, px)
    d.text(xy, s, font=ft, fill=col, anchor="mm")
SIGNS = {"keepout": (0, 0, 256, 128), "diesel": (256, 0, 256, 96), "live": (256, 96, 256, 96), "flame": (0, 128, 128, 128), "stop": (128, 128, 128, 128), "water": (256, 192, 256, 96), "route": (0, 256, 128, 128), "speed": (128, 256, 96, 128), "food": (224, 288, 288, 80), "movers": (0, 384, 512, 128), "none": (0, 0, 0, 0)}
def signs():
    out = np.full((N, N, 3), .3, np.float32); k0 = np.zeros((N, N), np.float32)
    def add(key, bg, seed, draw, wear=.09): x, y, w, h = SIGNS[key]; c, k = board(w, h, bg, seed, draw, wear); out[y:y + h, x:x + w] = c; k0[y:y + h, x:x + w] = k
    def frame(d, w, h, col, t=8, g=8): d.rectangle([g, g, w - g, h - g], outline=col, width=t)
    add("keepout", "cfc6ae", 201, lambda d, w, h: (letters(d, (w / 2, h * .40), "KEEP OUT", "brush", 150, "#8f2417", w * .92), d.line([(w * .12, h * .80), (w * .55, h * .76), (w * .9, h * .81)], fill="#8f2417", width=12)), .11)
    add("diesel", "b5522a", 204, lambda d, w, h: (frame(d, w, h, "#e6dcc2"), letters(d, (w / 2, h * .53), "DIESEL", "stencil", 150, "#efe6cf", w * .84)))
    add("live", "c9a233", 207, lambda d, w, h: (frame(d, w, h, "#231d15", 10, 6), letters(d, (w / 2, h * .36), "LIVE ANIMALS", "bold", 110, "#231d15", w * .86), letters(d, (w / 2, h * .74), "KEEP CLEAR", "bold", 72, "#8f2417", w * .8)), .1)
    def flame(d, w, h):
        d.rectangle([0, 0, w, h], fill="#57524a"); d.polygon([(w / 2, 6), (w - 6, h / 2), (w / 2, h - 6), (6, h / 2)], fill="#b23322"); d.polygon([(w / 2, 20), (w - 20, h / 2), (w / 2, h - 20), (20, h / 2)], outline="#e9dfc8", width=5); q = [(0, -86), (26, -44), (44, -58), (50, -8), (30, 30), (-30, 30), (-50, -10), (-34, -40), (-20, -28)]; d.polygon([(w / 2 + x, h / 2 + y - 2) for x, y in q], fill="#efe6cf"); d.polygon([(w / 2 + x * .45, h / 2 + y * .5 + 14) for x, y in q], fill="#b23322"); d.rectangle([w / 2 - 50, h / 2 + 38, w / 2 + 50, h / 2 + 46], fill="#efe6cf")
    add("flame", "57524a", 210, flame)
    def stop(d, w, h): r = w / 2 - 6; o = lambda q: [(w / 2 + q * math.cos(math.pi / 8 + k * math.pi / 4), h / 2 + q * math.sin(math.pi / 8 + k * math.pi / 4)) for k in range(8)]; d.rectangle([0, 0, w, h], fill="#8a2a1e"); d.polygon(o(r + 8), fill="#ddd3bd"); d.polygon(o(r - 4), fill="#a62c1f"); letters(d, (w / 2, h / 2), "STOP", "road", 92, "#e8dfca", w * .72)
    add("stop", "8a2a1e", 213, stop, .12)
    add("water", "35566c", 216, lambda d, w, h: (letters(d, (w * .5, h * .40), "DRINKING", "stencil", 84, "#e3dac3", w * .8), letters(d, (w * .5, h * .74), "WATER", "stencil", 84, "#e3dac3", w * .8)), .1)
    def route(d, w, h): d.rectangle([0, 0, w, h], fill="#26241f"); d.polygon([(w * .5, h * .05), (w * .68, h * .12), (w * .84, h * .07), (w * .95, h * .24), (w * .88, h * .42), (w * .93, h * .62), (w * .76, h * .82), (w * .5, h * .96), (w * .24, h * .82), (w * .07, h * .62), (w * .12, h * .42), (w * .05, h * .24), (w * .16, h * .07), (w * .32, h * .12)], fill="#ddd5c0"); letters(d, (w / 2, h * .52), "66", "road", 130, "#26241f")
    add("route", "26241f", 219, route)
    add("speed", "d6cdb6", 222, lambda d, w, h: (frame(d, w, h, "#26241f", 6, 6), letters(d, (w / 2, h * .20), "SPEED", "road", 44, "#26241f"), letters(d, (w / 2, h * .37), "LIMIT", "road", 44, "#26241f"), letters(d, (w / 2, h * .70), "55", "road", 120, "#26241f")), .1)
    add("food", "4c5a3c", 225, lambda d, w, h: (letters(d, (w * .5, h * .5), "CANNED GOODS", "stencil", 96, "#ded4b8", w * .9),), .1)
    def movers(d, w, h): d.rectangle([0, 0, w, h], fill="#c9bfa4"); d.rectangle([0, h * .80, w, h * .9], fill="#a3472c"); d.ellipse([w * .05, h * .10, w * .19, h * .66], fill="#c4872f"); d.rectangle([w * .03, h * .56, w * .21, h * .72], fill="#a3472c"); letters(d, (w * .60, h * .32), "MOVING & STORAGE", "bold", 150, "#7c2f1e", w * .72); letters(d, (w * .60, h * .64), "LOCAL AND LONG DISTANCE", "bold", 70, "#4a3a2c", w * .66)
    add("movers", "c9bfa4", 228, movers, .15)
    return signlay(out, k0, SIGNS)
SIGNS2 = {"oversize": (0, 0, 512, 104), "exit": (0, 104, 256, 152), "detour": (256, 104, 256, 88), "un1993": (384, 192, 128, 128), "chevron": (256, 192, 128, 128), "waterbig": (0, 256, 256, 104), "nosmoke": (256, 320, 256, 72), "one": (0, 360, 256, 72), "crosswalk": (256, 392, 120, 120), "arrow": (376, 392, 136, 60), "stripes": (376, 452, 136, 60), "blank": (0, 432, 256, 80)}
def signs2():
    out = np.full((N, N, 3), .3, np.float32); k0 = np.zeros((N, N), np.float32)
    def add(key, bg, seed, draw, wear=.09): x, y, w, h = SIGNS2[key]; c, k = board(w, h, bg, seed, draw, wear); out[y:y + h, x:x + w] = c; k0[y:y + h, x:x + w] = k
    frame = lambda d, w, h, col, t=8, g=8: d.rectangle([g, g, w - g, h - g], outline=col, width=t)
    add("oversize", "d0a02c", 241, lambda d, w, h: letters(d, (w / 2, h * .5), "OVERSIZE LOAD", "road", 170, "#1f1b15", w * .93)); add("exit", "2f5a41", 244, lambda d, w, h: (frame(d, w, h, "#e6e0cf", 7, 9), letters(d, (w * .5, h * .33), "NEXT EXIT", "road", 92, "#e6e0cf", w * .82), letters(d, (w * .5, h * .70), "12 MILES", "road", 92, "#e6e0cf", w * .7)))
    add("detour", "c4702a", 247, lambda d, w, h: (frame(d, w, h, "#1f1b15", 7, 8), letters(d, (w * .5, h * .5), "DETOUR", "road", 120, "#1f1b15", w * .8)))
    def un(d, w, h): d.rectangle([0, 0, w, h], fill="#5d584f"); d.polygon([(w / 2, 6), (w - 6, h / 2), (w / 2, h - 6), (6, h / 2)], fill="#b03322"); d.polygon([(w / 2, 20), (w - 20, h / 2), (w / 2, h - 20), (20, h / 2)], outline="#e9dfc8", width=5); d.rectangle([w * .2, h * .38, w * .8, h * .62], fill="#e9dfc8"); letters(d, (w / 2, h * .5), "1993", "road", 60, "#1f1b15"); letters(d, (w / 2, h * .76), "3", "road", 44, "#e9dfc8")
    add("un1993", "5d584f", 250, un)
    def chev(d, w, h): d.rectangle([0, 0, w, h], fill="#d0a02c"); [d.polygon([(w * .16 + k * w * .28, h * .12), (w * .32 + k * w * .28, h * .12), (w * .52 + k * w * .28, h * .5), (w * .32 + k * w * .28, h * .88), (w * .16 + k * w * .28, h * .88), (w * .36 + k * w * .28, h * .5)], fill="#1f1b15") for k in (0, 1)]
    add("chevron", "d0a02c", 253, chev); add("waterbig", "c9c0a8", 256, lambda d, w, h: letters(d, (w * .5, h * .55), "WATER", "brush", 200, "#2d5470", w * .86), .12); add("nosmoke", "cfc7b2", 259, lambda d, w, h: (frame(d, w, h, "#a02a1c", 8, 5), letters(d, (w * .5, h * .5), "NO SMOKING", "bold", 100, "#a02a1c", w * .82)))
    add("one", "26241f", 262, lambda d, w, h: (d.polygon([(w * .06, h * .3), (w * .74, h * .3), (w * .74, h * .1), (w * .96, h * .5), (w * .74, h * .9), (w * .74, h * .7), (w * .06, h * .7)], fill="#ddd5c0"), letters(d, (w * .42, h * .5), "ONE WAY", "road", 50, "#26241f")))
    add("crosswalk", "c9982c", 265, lambda d, w, h: (d.rectangle([0, 0, w, h], fill="#5d584f"), d.polygon([(w / 2, 6), (w - 6, h / 2), (w / 2, h - 6), (6, h / 2)], fill="#c9982c"), d.line([(w * .5, h * .78), (w * .5, h * .42)], fill="#1f1b15", width=18), d.polygon([(w * .5, h * .18), (w * .66, h * .44), (w * .34, h * .44)], fill="#1f1b15")))
    add("arrow", "26241f", 268, lambda d, w, h: d.polygon([(w * .08, h * .36), (w * .6, h * .36), (w * .6, h * .1), (w * .94, h * .5), (w * .6, h * .9), (w * .6, h * .64), (w * .08, h * .64)], fill="#c9982c")); add("stripes", "d8d0bc", 271, lambda d, w, h: [d.polygon([(x, h), (x + 40, h), (x + 40 + h, 0), (x + h, 0)], fill="#a83022") for x in range(-160, 400, 80)])
    add("blank", "8a8272", 274, lambda d, w, h: None, .3); return signlay(out, k0, SIGNS2)
def signlay(out, k0, boards):      # a sign stands out a little and is pressed at its rim
    h = np.zeros((N, N), np.float32)
    for key, (x, y, w, q) in boards.items():
        if w: h[y:y + q, x:x + w] = 1.2; h[y + 2:y + q - 2, x + 2:x + w - 2] = 2.4
    return lay(out, slope(h - k0 * .8, .6), .62 + .26 * k0, 0)

BITS = {"lamp": (0, 0, 128, 128), "amber": (128, 0, 64, 64), "white": (192, 0, 64, 64), "plate": (256, 0, 160, 80), "glass": (0, 128, 256, 128), "glass2": (256, 128, 256, 128), "grille": (0, 256, 256, 96), "tail": (256, 256, 128, 64), "radiator": (384, 256, 128, 128), "gauge": (416, 0, 64, 64), "black": (480, 0, 32, 32), "bores": (256, 80, 160, 48), "bore": (128, 64, 64, 64), "headlamp": (192, 64, 64, 64), "eye": (480, 32, 32, 32), "nose": (416, 64, 64, 64), "duffel": (0, 352, 128, 160), "pond": (128, 352, 256, 160), "teeth": (384, 384, 128, 32), "cardboard": (384, 416, 128, 96)}
def bits():
    out = np.full((N, N, 3), .2, np.float32); h = np.zeros((N, N), np.float32); r = np.full((N, N), .7, np.float32); yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); nz = noise(12, 12, 4, 301)
    def lens(key, col, rows):      # a lamp's glass, with its ribs and its dirt
        x, y, w, q = BITS[key]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); d = np.hypot((X - w / 2 + .5) / (w / 2), (Y - q / 2 + .5) / (q / 2)); rib = .5 + .5 * np.cos(X * math.tau / w * rows); c = hexc(col) * (.55 + .5 * rib + .5 * step(.6, 0, d))[..., None]; c = mix(c, np.broadcast_to(hexc("2b2723"), c.shape), step(.86, .93, d)); out[y:y + q, x:x + w] = c * (.75 + .4 * nz[y:y + q, x:x + w])[..., None]; h[y:y + q, x:x + w] = rib * 1.4 + 3 * step(.86, .93, d); r[y:y + q, x:x + w] = .3
    lens("lamp", "9c1d14", 9); lens("amber", "c46a18", 6); lens("white", "cfc9ba", 6)
    x, y, w, q = BITS["plate"]; c, k = board(w, q, "c9b27a", 303, lambda d, W, H: (d.rectangle([6, 6, W - 6, H - 6], outline="#3a2c1e", width=5), letters(d, (W / 2, H * .2), "TRAILER", "bold", 30, "#7c2f1e", W * .8), letters(d, (W / 2, H * .62), "TR 48213", "road", 84, "#33261a", W * .86)), .14); out[y:y + q, x:x + w] = c; h[y:y + q, x:x + w] = lum(c) * -2
    for key, seed in (("glass", 304), ("glass2", 305)):      # a car's window: dirt, a wiped arc, cracks
        x, y, w, q = BITS[key]; g = noise(4, 3, 4, seed, q, w); c = np.broadcast_to(hexc("1c2223"), (q, w, 3)) * (.8 + .5 * g)[..., None]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); c = mix(c, np.broadcast_to(hexc("6b6354"), c.shape), .30 * step(.35, .8, noise(9, 6, 4, seed + 9, q, w)) + .34 * step(q * .6, q, Y)); im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)); d = ImageDraw.Draw(im, "RGBA"); rr = random.Random(seed); cx, cy = w * (.32 if key == "glass" else .66), q * .45
        for a in range(17): t = a * math.tau / 17 + rr.uniform(-.15, .15); L = rr.uniform(26, 120); p = [(cx + math.cos(t + rr.uniform(-.1, .1)) * L * s, cy + math.sin(t + rr.uniform(-.1, .1)) * L * s) for s in (.0, .35, .7, 1)]; d.line(p, fill=(196, 204, 200, 150), width=1)
        for R in (9, 19, 33): p = [(cx + math.cos(a * .4) * R * rr.uniform(.85, 1.1), cy + math.sin(a * .4) * R * rr.uniform(.85, 1.1)) for a in range(17)]; d.line(p, fill=(196, 204, 200, 120), width=1)
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(8, 8, 8, 255)); out[y:y + q, x:x + w] = np.asarray(im).astype(np.float32) / 255; r[y:y + q, x:x + w] = .22 + .4 * g
    x, y, w, q = BITS["bores"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); c = np.broadcast_to(hexc("8b867c"), (q, w, 3)) * (.78 + .4 * nz[y:y + q, x:x + w])[..., None]; b = np.zeros((q, w), np.float32)      # the top of a cylinder bank: four bores with their pistons, bolt holes, water holes
    for k in range(4):
        cx = 20 + k * 40; d = np.hypot(X - cx, Y - 24); c = mix(c, np.broadcast_to(hexc("c9c3b6"), c.shape), step(17.6, 16.8, d) * .8); wall = np.clip(.18 + (24 - Y) / 60, .05, .6); c = mix(c, hexc("6f6a62") * wall[..., None], step(16.2, 15.4, d)); deep = np.hypot(X - cx, Y - (19 if k % 3 else 25)); c = mix(c, np.broadcast_to(hexc("5a554c") * (.9 if k % 3 else .5), c.shape), step(15.4, 14.6, d) * step(13.4, 12.4, deep)); b -= 7 * step(16.4, 15.2, d)
        for ax, ay in ((cx - 20, 4), (cx - 20, 44), (cx + 20, 4), (cx + 20, 44), (cx, 3), (cx, 45)): h2 = np.hypot(X - ax, Y - ay); c = c * (1 - .85 * step(2.6, 1.8, h2))[..., None]; b -= 3 * step(2.6, 1.8, h2)
    out[y:y + q, x:x + w] = c; h[y:y + q, x:x + w] = b; r[y:y + q, x:x + w] = .5
    lens("headlamp", "d8d2c2", 7); x, y, w, q = BITS["bore"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); d = np.hypot(X - 32, Y - 32); c = np.broadcast_to(hexc("6b655b"), (q, w, 3)) * (.7 + .5 * nz[y:y + q, x:x + w])[..., None]; out[y:y + q, x:x + w] = c * (1 - .93 * step(27, 23, d))[..., None]; h[y:y + q, x:x + w] = -8 * step(27, 22, d)      # any open pipe's end
    x, y, w, q = BITS["grille"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); s = (Y / q * 9) % 1; bar = step(.25, .4, s) * step(1, .85, s); c = mix(np.broadcast_to(hexc("0f0e0d"), (q, w, 3)), np.broadcast_to(hexc("8d877b"), (q, w, 3)), bar * (.55 + .5 * nz[y:y + q, x:x + w])); out[y:y + q, x:x + w] = c; h[y:y + q, x:x + w] = bar * 4
    x, y, w, q = BITS["tail"]; c = np.broadcast_to(hexc("7d1a12"), (q, w, 3)) * (.7 + .5 * nz[y:y + q, x:x + w])[..., None]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); c = mix(c, np.broadcast_to(hexc("8a8478"), c.shape), ((Y < 6) | (Y > q - 7) | (X < 6) | (X > w - 7)).astype(np.float32)); out[y:y + q, x:x + w] = c; h[y:y + q, x:x + w] = np.cos(X * .8); r[y:y + q, x:x + w] = .35
    x, y, w, q = BITS["radiator"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); f = .5 + .5 * np.sin(Y * 1.9); t = step(.3, .1, np.abs(X % 9 - 4.5) / 4.5); c = hexc("4a4038") * (.45 + .4 * f + .7 * t)[..., None] * (.8 + .5 * nz[y:y + q, x:x + w])[..., None]; e = np.minimum.reduce([Y, X, q - 1 - Y, w - 1 - X]); out[y:y + q, x:x + w] = mix(c, np.broadcast_to(hexc("6b5139"), c.shape), step(12, 8, e)); h[y:y + q, x:x + w] = f + t * 2 + 5 * step(12, 8, e)
    x, y, w, q = BITS["gauge"]; im = Image.new("RGB", (w * 4, q * 4), "#2b2824"); d = ImageDraw.Draw(im); d.ellipse([8, 8, w * 4 - 8, q * 4 - 8], fill="#d5ccb4", outline="#7d766a", width=18); [d.line([(w * 2 + math.cos(a) * 76, q * 2 + math.sin(a) * 76), (w * 2 + math.cos(a) * 96, q * 2 + math.sin(a) * 96)], fill="#26221c", width=7) for a in np.linspace(2.4, 7.0, 9)]; d.line([(w * 2, q * 2), (w * 2 + 58, q * 2 - 56)], fill="#a02a1e", width=11); out[y:y + q, x:x + w] = np.asarray(im.resize((w, q), Image.LANCZOS)) / 255.
    x, y, w, q = BITS["black"]; out[y:y + q, x:x + w] = .05
    x, y, w, q = BITS["eye"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); d = np.hypot(X - 16, Y - 16); out[y:y + q, x:x + w] = np.where((np.abs(X - 16) < 3 + 0 * d)[..., None], .03, hexc("b08a24") * (1.1 - d / 40)[..., None]); r[y:y + q, x:x + w] = .15
    x, y, w, q = BITS["nose"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); c = np.broadcast_to(hexc("6a4d42"), (q, w, 3)) * (.8 + .4 * nz[y:y + q, x:x + w])[..., None]; hole = np.maximum(step(1, .7, np.hypot((X - 18) / 8, (Y - 28) / 6)), step(1, .7, np.hypot((X - 46) / 8, (Y - 28) / 6))); out[y:y + q, x:x + w] = mix(c, np.zeros_like(c) + .04, hole); r[y:y + q, x:x + w] = .4
    x, y, w, q = BITS["duffel"]; c = np.broadcast_to(hexc("6a6248"), (q, w, 3)) * (.75 + .5 * noise(4, 5, 4, 306, q, w))[..., None]; out[y:y + q, x:x + w] = c; h[y:y + q, x:x + w] = noise(3, 5, 3, 307, q, w) * 10; r[y:y + q, x:x + w] = .95
    x, y, w, q = BITS["pond"]; g = noise(5, 3, 4, 308, q, w); c = mix(np.broadcast_to(hexc("222b24"), (q, w, 3)), np.broadcast_to(hexc("34402a"), (q, w, 3)), step(.55, .8, g)); out[y:y + q, x:x + w] = mix(c, np.broadcast_to(hexc("6d7444"), c.shape), step(.80, .85, noise(16, 10, 3, 309, q, w)) * .6); h[y:y + q, x:x + w] = noise(9, 6, 3, 310, q, w) * 7; r[y:y + q, x:x + w] = .12 + .5 * step(.55, .8, g)
    x, y, w, q = BITS["teeth"]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); t = np.abs((X / w * 12) % 1 - .5) * 2; c = np.where((Y / q < 1 - t * .95)[..., None], hexc("d8ccaa"), hexc("4a2c26")); out[y:y + q, x:x + w] = c
    x, y, w, q = BITS["cardboard"]; c = np.broadcast_to(hexc("9c7a50"), (q, w, 3)) * (.8 + .35 * noise(5, 5, 4, 311, q, w))[..., None]; Y, X = np.mgrid[0:q, 0:w].astype(np.float32); c = mix(c, np.broadcast_to(hexc("b9a071"), c.shape), step(9, 7, np.abs(Y - q / 2)) * .8); out[y:y + q, x:x + w] = c; r[y:y + q, x:x + w] = .95
    return lay(out, slope(h, .6), r, 0)
def hide():      # a cow's coat: alpha says where it takes its own colour, the rest stays pale
    f = noise(120, 14, 3, 401); p = noise(3, 3, 4, 402); m = step(.40, .47, p + (f - .5) * .06); g = .78 + (f - .5) * .26 + (noise(5, 5, 4, 403) - .5) * .16; c = mix(np.dstack([g * 1.02, g * .96, g * .86]), np.dstack([g, g * .97, g * .93]), m); return lay(c, slope(f, 1.6), .88, m)
def scales(): a = "acg/Leather008"; n = nrm(a, k=1.1); c = rd(a, "Color"); l = lum(c); crease = step(.12, .30, l); g = noise(5, 5, 4, 411); c = mix(np.broadcast_to(hexc("7b8052"), (N, N, 3)), np.broadcast_to(hexc("555c3c"), (N, N, 3)), g) * (.8 + .4 * noise(30, 30, 3, 412))[..., None]; return lay(mix(c, np.broadcast_to(hexc("23241a"), c.shape), crease * .8), n, .46 + .3 * crease, .25)
def mud():      # road dirt; alpha = where it sticks first
    g = noise(8, 8, 5, 421); c = mix(np.broadcast_to(hexc("7a6650"), (N, N, 3)), np.broadcast_to(hexc("5a4735"), (N, N, 3)), g); first = even(.6 * noise(7, 7, 5, 422) + .35 * noise(40, 40, 3, 423) + .3 * step(.5, .9, noise(90, 90, 2, 424))); return lay(c * (.85 + .3 * noise(60, 60, 2, 425))[..., None], slope(noise(30, 30, 4, 426) * 5, .7), .97, first)
def mesh():      # punched plate: the holes are dark, not open
    a = "acg/MetalWalkway014"; c = rd(a, "Color"); d = step(.20, .10, lum(blur(c, .6))); g = toned(c, "6d5f50", .5, .8); return lay(mix(g, np.zeros_like(g) + .035, d), nrm(a, k=1.2), .84, 0)
def corr(): a = "acg/CorrugatedSteel005"; n = nrm(a, k=1.1); c = toned(rd(a, "Color"), "8b8a84", .5, .9); k = step(.55, .8, noise(16, 3, 4, 431) * .7 + noise(4, 4, 3, 432) * .4); c = mix(c, toned(rd("acg/Rust009", "Color"), "7c4a2a", .8, .8), k * .85); return lay(c * (1 - .18 * np.abs(n[:, :, 0]))[..., None], n, .62 + .25 * k, 0)
def cast(): a = "acg/Rust004"; g = .74 + (noise(26, 26, 4, 441) - .5) * .22 - step(.6, .9, noise(5, 5, 4, 442)) * .2; return lay(np.dstack([g, g * .97, g * .93]), nrm(a, k=1.3), .74, .92)      # cast iron with paint, oil and dust on it

# the props that come from Poly Haven's models (props.py): which model's picture goes into which cell of 256 points
PROPS = {"props_a": ["metal_jerrycan", "metal_jerrycan_green", "barrel_03", "Barrel_02"], "props_b": ["wooden_crate_01", "cardboard_box_01", "old_military_crate", "covered_car"], "props_c": ["old_tyre", "small_lpg_tank", "hay", "sack"]}
def props(key):
    import glob
    out = np.full((N, N, 3), .3, np.float32); n = np.zeros((N, N, 2), np.float32); r = np.full((N, N), .8, np.float32); H = N // 2
    for k, name in enumerate(PROPS[key]):
        if name in ("hay", "sack"): y, x = (k // 2) * H, (k % 2) * H; c, b, ro = globals()[name](H); out[y:y + H, x:x + H] = c; n[y:y + H, x:x + H] = b; r[y:y + H, x:x + H] = ro; continue
        d = os.path.join(SRC, "models", name, "textures"); f = {q: next((p for p in sorted(glob.glob(d + "/*")) if q in os.path.basename(p).lower()), None) for q in ("diff", "nor_gl", "rough", "arm")}; y, x = (k // 2) * H, (k % 2) * H
        rd8 = lambda p: cv2.resize(cv2.imread(p), (H, H), interpolation=cv2.INTER_AREA)[:, :, ::-1].astype(np.float32) / 255; c = rd8(f["diff"]); g = lum(c)[..., None]; c = np.clip((c * .8 + g * .2) * 1.02, 0, 1); c = np.clip(toned(c, "6f654f", .5, 1.0), 0, 1) if name == "covered_car" else c
        if f["arm"]: a = rd8(f["arm"]); c = c * (.45 + .55 * a[:, :, :1]); r[y:y + H, x:x + H] = np.clip(a[:, :, 1] * .7 + .3, 0, 1)
        elif f["rough"]: r[y:y + H, x:x + H] = np.clip(rd8(f["rough"])[:, :, 0] * .7 + .3, 0, 1)
        if f["nor_gl"]: n[y:y + H, x:x + H] = rd8(f["nor_gl"])[:, :, :2] * 2 - 1
        out[y:y + H, x:x + H] = c
    return lay(out, n, r, 0)

def hay(H):      # straw, stalk by stalk
    im = np.full((H, H, 3), (64, 88, 108), np.uint8); hh = np.zeros((H, H), np.float32); r = random.Random(12)
    for k in range(5200): a = r.gauss(0, .9); L = r.uniform(10, 42); x, y = r.uniform(-10, H + 10), r.uniform(-10, H + 10); q = k / 5200; c = [int(v * (.45 + .6 * q) * r.uniform(.85, 1.15)) for v in r.choice(((92, 158, 190), (78, 138, 172), (110, 172, 200), (70, 112, 138)))]; p0, p1 = (int(x), int(y)), (int(x + math.cos(a) * L), int(y + math.sin(a) * L)); cv2.line(im, p0, p1, c, 1, cv2.LINE_AA); cv2.line(hh, p0, p1, q * 6 + 1, 1, cv2.LINE_AA)
    return im[:, :, ::-1].astype(np.float32) / 255, slope(hh, .5), .95
def sack(H): w = nrm("ph/hessian_230", H); c = toned(rd("ph/hessian_230", "Color", H), "8d7b5c", .3, 1.0); f = noise(3, 3, 4, 451, H, H); return c * (.75 + .4 * noise(4, 4, 4, 452, H, H))[..., None], w * .6 + slope(f * 14, .5), .96
RUST = None
def main():
    global SRC, REPO, RUST
    SRC, REPO = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); RUST = rust(); got = {}
    for name, _ in LAYERS: got[name] = RUST if name == "rust" else (props(name) if name in PROPS else globals()[name]()); print(name, end=" ", flush=True)
    C = np.zeros((ROWS * N, COLS * N, 3), np.uint8); S = np.zeros((ROWS * N, COLS * N, 4), np.uint8)
    for k, (name, _) in enumerate(LAYERS):
        y, x = (k // COLS) * N, (k % COLS) * N; c, n, r, m = got[name]; C[y:y + N, x:x + N] = np.round(c * 255); S[y:y + N, x:x + N] = np.round(np.dstack([n * .5 + .5, r[..., None], np.clip(m, .012, 1)[..., None]]) * 255)
    out = os.path.join(REPO, "assets/cargo"); Image.fromarray(C).save(out + "/rig_color.webp", quality=90, method=6); Image.fromarray(S, "RGBA").save(out + "/rig_shape.webp", quality=92, method=6, exact=True)
    here = os.path.dirname(os.path.abspath(__file__)); json.dump({"layers": {n: [k, t] for k, (n, t) in enumerate(LAYERS)}, "trim": TRIM, "signs": SIGNS, "signs2": SIGNS2, "bits": BITS, "props": PROPS}, open(here + "/layers.json", "w"), indent=0)
    print("\n%.1f and %.1f MB" % tuple(os.path.getsize(f"{out}/rig_{k}.webp") / 1e6 for k in ("color", "shape")))
if __name__ == "__main__": main()
