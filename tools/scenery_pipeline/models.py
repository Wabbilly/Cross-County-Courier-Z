"""Every model beside the road, built with kit.py.   python3 models.py <out folder> [names]
Writes one <name>.bin per model and index.json; pack_models.gd turns them into the .res files the game loads.
A model's front looks to -x (the road). Colours are what you see times the picture (mid grey leaves it alone) times the tint it is placed with;
m.tinted = 0 keeps a part out of the tint. A model may hold several variants (m.variant = 1..); one of them shows per instance."""
import sys, os, json, math, random, time
import numpy as np, cv2
from kit import *
MODELS = {}
def model(rays=40, far=None, ground=True, deep=1.0, **opt):      # opt goes into the index: rigid, lod ...
    def deco(f): MODELS[f.__name__] = (f, dict(rays=rays, far=far, ground=ground, deep=deep), opt); return f
    return deco
TAU = math.tau

def put(m, side, at, w, h, cell, flag=0, col="808080", out=.02):      # a window, door or sign on a wall: side it looks to, middle of its bottom edge
    x, y, z = at; sheet, c, r, cw, ch = cell; a = w / 2
    P = {"-x": [(x - out, y, z - a), (x - out, y, z + a), (x - out, y + h, z + a), (x - out, y + h, z - a)], "+x": [(x + out, y, z + a), (x + out, y, z - a), (x + out, y + h, z - a), (x + out, y + h, z + a)],
         "+z": [(x - a, y, z + out), (x + a, y, z + out), (x + a, y + h, z + out), (x - a, y + h, z + out)], "-z": [(x + a, y, z - out), (x - a, y, z - out), (x - a, y + h, z - out), (x + a, y + h, z - out)]}[side]
    m.cell(P, sheet, c, r, cw, ch, col, flag)
A, B = "trim_a", "trim_b"
WIN, WINB, WINX, DOOR, SHOP, ROLL, MDOOR = (A, 0, 0, 1, 1), (A, 1, 0, 1, 1), (A, 2, 0, 1, 1), (A, 3, 0, 1, 1), (A, 0, 1, 2, 1), (A, 2, 1, 1, 1), (A, 3, 1, 1, 1)
SHIELD, SIDEGL, WHEEL, NOSE, TAIL = (A, 0, 2, 2, 1), (A, 2, 2, 2, 1), (A, 0, 3, 1, 1), (A, 1, 3, 2, 1), (A, 3, 3, 1, 1)
MOTEL, NOVAC, S66, EAT, GAS, HAZ, PUMP, POST, CLOSED, KEEP, ICE, CASH = (B, 0, 0, 1, 2), (B, 1, 0, 2, 1), (B, 3, 0, 1, 1), (B, 1, 1, 1, 1), (B, 2, 1, 1, 1), (B, 3, 1, 1, 1), (B, 0, 2, 1, 1), (B, 1, 2, 2, 1), (B, 3, 2, 1, 1), (B, 0, 3, 2, 1), (B, 2, 3, 1, 1), (B, 3, 3, 1, 1)

# ---------------------------------------------------------------- rock
@model(rays=32)
def rocks(m):      # four groups of stones, tinted to the country
    for v in range(1, 5):
        m.variant = v; r = random.Random(v * 11)
        s = [1.5, 1.9, 1.2, 2.2][v - 1]; m.rock((0, 0, 0), (s, s * .75, s * 1.15), "rock2", "ffffff", 1, seed=v, flat=.7)
        for k in range(2 + v % 2): a = r.uniform(0, 6.3); d = s * r.uniform(.55, .95); q = s * r.uniform(.25, .5); m.rock((math.cos(a) * d, 0, math.sin(a) * d), (q, q * .7, q * 1.2), "rock2", "f0f0f0", 0, seed=v * 7 + k, flat=.8)
@model(rays=48)
def boulders(m):      # a tumbled heap, taller than a man
    r = random.Random(3)
    for v in (1, 2):
        m.variant = v
        for k, (x, z, s) in enumerate([(0, 0, 5.2), (3.4, 2.2, 3.4), (-2.8, 2.9, 2.8), (1.0, -3.6, 3.2), (-3.4, -1.6, 2.0)][: 5 if v == 1 else 4]):
            m.rock((x * (1 if v == 1 else -1), 0, z), (s, s * r.uniform(.65, .95), s * r.uniform(.8, 1.2)), "rock", "ffffff", 2 if k < 2 else 1, seed=v * 30 + k, flat=.5, cuts=9)
        if v == 1: m.rock((1.2, 3.1, .8), (2.6, 1.9, 2.2), "rock", "f4f4f4", 1, seed=77, sink=.1)

def strata_wall(m, pts, prof, closed, seed, layer="strata", bands=("ffffff",), rough=.06, cap=None, flat=.45, tile=11):
    """A cliff: an outline (x, z) carried up through a profile [(inset, height, band)...]. Rough in and out, the same at every height, like real gullies."""
    r = random.Random(seed); n = len(pts); P = np.array(pts, float); c = P.mean(0) if closed else None; v = []; col = []
    g = [r.uniform(-1, 1) for _ in range(n)]
    for i, (ins, h, b) in enumerate(prof):
        for k in range(n):
            p = P[k]
            if closed: d = c - p; L = np.linalg.norm(d); out = d / max(L, 1e-6)
            else: q = P[min(k + 1, n - 1)] - P[max(k - 1, 0)]; out = unit([-q[1], q[0]]); L = 40.0
            jag = rough * (14 if not closed else L) * (g[k] * .8 + .35 * r.uniform(-1, 1)) * (1 if h > 0 else 1.2)
            q = p + out * (ins + jag) if not closed else p + out * min(L * .92, ins + jag)
            v.append((q[0], h + (r.uniform(-.3, .3) if 0 < h else 0), q[1])); col.append(bands[b % len(bands)])
    fa = []; m2 = n if closed else n - 1
    for i in range(len(prof) - 1):
        for k in range(m2): a, b, c2, d = i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k; fa += [(a, d, c2), (a, c2, b)] if (i + k) % 2 else [(a, d, b), (b, d, c2)]
    v = np.array(v); fa = np.array(fa)
    s = sum(P[k][0] * P[(k + 1) % n][1] - P[(k + 1) % n][0] * P[k][1] for k in range(n)) if closed else -1
    if s < 0: fa = fa[:, ::-1]
    cc = [rgb(x) for x in col]
    def cf(p, nn): return cc[int(np.argmin(((v - p) ** 2).sum(1)))]
    m.mesh(v, fa, layer, "ffffff", flat, t=tile, cf=cf)
    if closed and cap:
        top = v[(len(prof) - 1) * n:]; mid = top.mean(0) + V(0, .4, 0)
        for k in range(n): a, b = top[k], top[(k + 1) % n]; t = [mid, b, a] if s >= 0 else [mid, a, b]; m.tri(t, [(q[0] / 12, q[2] / 12) for q in t], "rock2", cap, [(0, 1, 0)] * 3)

def oval(a, b, n, seed, wob=.22):
    r = random.Random(seed); return [(math.cos(k * TAU / n) * a * (1 + r.uniform(-wob, wob)), math.sin(k * TAU / n) * b * (1 + r.uniform(-wob, wob))) for k in range(n)]
RED = ("b0755a", "c48c6c", "a56a50", "d2ab8c", "9c6049")
@model(rays=24, far=14, rigid=True)
def mesa(m): strata_wall(m, oval(58, 92, 26, 1), [(0, -1, 0), (13, 8, 1), (20, 14, 2), (21, 22, 3), (24, 23.5, 0), (25, 33, 2), (27.5, 34.5, 1), (28.5, 41, 4)], True, 1, bands=RED, cap="b98a62")
@model(rays=24, far=12, rigid=True)
def butte(m): strata_wall(m, oval(27, 31, 17, 5), [(0, -1, 0), (9, 8, 1), (14, 15, 2), (14.6, 27, 3), (16, 28, 0), (16.4, 41, 2), (18, 46, 4)], True, 5, bands=RED, cap="b98a62")
@model(rays=24, far=10, rigid=True)
def spires(m):
    for k, (x, z, a, h) in enumerate([(0, 0, 8, 38), (12, 9, 6, 27), (-9, 13, 5, 21)]):
        with m.at((x, 0, z)): strata_wall(m, oval(a, a * 1.15, 9, 20 + k, .16), [(0, -1, 0), (a * .3, h * .2, 1), (a * .46, h * .3, 2), (a * .42, h * .62, 3), (a * .56, h * .66, 0), (a * .5, h * .93, 2), (a * .75, h, 4)], True, 30 + k, bands=RED, cap="b98a62", tile=8)
@model(rays=24, far=9)
def cliff(m):      # a run of red cliff beside the road, 72 m long, its ends running into the ground
    n = 19; pts = [(0 + 5 * math.sin(k * .9) + 3 * math.sin(k * 2.3), -36 + 72 * k / (n - 1)) for k in range(n)]; e = [min(1, min(k, n - 1 - k) / 3.2) ** .7 for k in range(n)]
    prof = [(0, -1, 0), (4, 4, 1), (7, 7, 2), (7.6, 14, 3), (9.5, 15, 0), (10.2, 22, 2), (13, 24, 4), (30, 25, 1)]; r = random.Random(4); v = []; col = []; g = [r.uniform(-1.6, 1.6) for _ in range(n)]
    for ins, h, b in prof:
        for k in range(n): v.append((pts[k][0] + ins + g[k] * (h > 0) + r.uniform(-.5, .5), (h + r.uniform(-.4, .4)) * e[k] - (1 - e[k]) * 1.5, pts[k][1])); col.append(rgb(RED[b]))
    v = np.array(v); fa = []
    for i in range(len(prof) - 1):
        for k in range(n - 1): a, b, c, d = i * n + k, i * n + k + 1, (i + 1) * n + k + 1, (i + 1) * n + k; fa += [(a, b, d), (b, c, d)] if (i + k) % 2 else [(a, b, c), (a, c, d)]
    m.mesh(v, np.array(fa), "strata", "ffffff", .45, t=10, cf=lambda p, nn: col[int(np.argmin(((v - p) ** 2).sum(1)))])
    for k in range(7): z = r.uniform(-30, 30); s = r.uniform(1.6, 3.6); m.rock((-2.5 + r.uniform(-2, 2), 0, z), (s, s * .8, s), "rock2", RED[k % 4], 1, seed=50 + k)
@model(rays=24)
def lava(m):      # a tongue of black lava rock
    r = random.Random(8)
    for k in range(9): a = r.uniform(0, 6.3); d = r.uniform(0, 4.6); s = r.uniform(2.0, 4.6); m.rock((math.cos(a) * d, 0, math.sin(a) * d * 1.7), (s, s * .42, s * 1.3), "rock", "ffffff", 1, seed=90 + k, flat=.8, cuts=10, sink=.35)

# ---------------------------------------------------------------- plants
def dome(q, c=(0, 0, 0), up=.35): d = np.asarray(q, float) - np.asarray(c, float); d[1] += up; return unit(d)
def crossed(m, w, h, layer, col, n=3, dark=.55, turn=0, lean=0.0, c=(0, 0, 0)):      # cut-outs standing round a middle
    for k in range(n):
        a = math.pi * k / n + turn; right = V(math.cos(a) * w, 0, math.sin(a) * w); up = V(math.sin(a) * lean, h, -math.cos(a) * lean); m.card(c, right, up, layer, col, lambda q: dome(q, c, h * .7), dark=dark)
@model(rays=16, deep=.6, leaf=True)
def sage(m):
    for v, (w, h) in enumerate([(1.7, 1.05), (1.2, .8), (2.1, 1.25)], 1): m.variant = v; crossed(m, w, h, "sage", "ffffff", 3, .7, v * .4)
@model(rays=16, deep=.6, leaf=True)
def creosote(m):
    for v, (w, h) in enumerate([(2.4, 1.9), (1.8, 1.5)], 1): m.variant = v; crossed(m, w, h, "creosote", "ffffff", 3, .7, v * .5)
def tuft(name, layer, sizes, n=2):
    def f(m):
        for v, (w, h) in enumerate(sizes, 1): m.variant = v; crossed(m, w, h, layer, "ffffff", n, .62, v * .7)
    f.__name__ = name; model(rays=12, deep=.5, leaf=True)(f)
tuft("grass_dry", "grass_dry", [(1.0, .7), (1.5, .95), (.8, .5)]); tuft("grass_green", "grass_green", [(1.1, .65), (1.6, .9), (.9, .5)]); tuft("weeds", "weeds", [(1.0, .75), (1.5, 1.0)]); tuft("reeds", "reeds", [(1.8, 2.0), (2.6, 2.5)], 3); tuft("wheat", "wheat", [(2.2, 1.0), (2.8, 1.1)], 3)
@model(rays=24, leaf=True)
def yucca(m):
    for v in (1, 2):
        m.variant = v; s = 1.3 if v == 1 else 1.0; m.card((0, 0, 0), (s * 1.5, 0, 0), (0, s * 1.2, 0), "spike", "ffffff", lambda q: dome(q), dark=.6); m.card((0, 0, 0), (0, 0, s * 1.5), (0, s * 1.2, 0), "spike", "ffffff", lambda q: dome(q), dark=.6)
        m.card((0, .25, -s * .7), (s * 1.4, 0, 0), (0, .25, s * 1.4), "spike", "f0f0f0", lambda q: V(0, 1, 0))
        if v == 1: m.tinted = 0; m.rod((0, .5, 0), (.12, 2.5, .05), .035, .02, 4, "plain", "7a6a48"); m.tinted = 1
@model(rays=24, leaf=True)
def juniper(m):      # the round dark bush-tree of the high desert
    m.tinted = 0; r = random.Random(6); m.path([(0, -.2, 0), (.15, .7, .1), (-.1, 1.5, .2)], .2, .1, 5, "bark", "8a7a68"); m.path([(.1, .6, 0), (.7, 1.3, -.4)], .11, .06, 4, "bark", "8a7a68"); m.tinted = 1
    for k in range(13):
        a = k * 2.4; y = .5 + 1.9 * (k / 13); R = 1.15 * math.sin(math.pi * min(1, (k + 2.5) / 14)) ; c = V(math.cos(a) * R, y, math.sin(a) * R); s = r.uniform(1.5, 2.0); b = a + math.pi / 2 + r.uniform(-.4, .4)
        m.card(c - V(0, .4, 0), (math.cos(b) * s, r.uniform(-.3, .3), math.sin(b) * s), (r.uniform(-.2, .2), s * .95, r.uniform(-.2, .2)), "fine", "ffffff", lambda q: dome(q, (0, 1.4, 0), .5), dark=.62)
def conifer(m, h, r0, skirts, boughs, col, trunk="8a7560", layer="fir", base=.16, droop=.42, r=None):
    r = r or random.Random(int(h * 10)); m.tinted = 0; m.rod((0, -.3, 0), (0, h * .9, 0), h * .022, h * .006, 6, "bark", trunk); m.tinted = 1
    for k in range(skirts):
        t = k / (skirts - 1); y = h * (base + (1 - base) * .9 * t ** .92); R = r0 * (1 - t) ** .85 + .35; nb = max(3, boughs - (t > .55) - (t > .8))
        for i in range(nb):
            a = (i + (k % 2) * .5 + r.uniform(-.15, .15)) * TAU / nb; d = V(math.cos(a), 0, math.sin(a)); s = V(-d[2], 0, d[0]); L = R * r.uniform(.88, 1.12); w = L * .95 if t < .8 else L * 1.2; tip = d * L + V(0, -L * droop * (1 - t * .6), 0); p0 = V(0, y, 0)
            p = [p0 - s * w / 2, p0 + s * w / 2, p0 + tip + s * w / 2, p0 + tip - s * w / 2]; n = [unit(d * .5 + V(0, .8, 0))] * 2 + [unit(d + V(0, .45, 0))] * 2; m.quad(p, layer, [mul(col, .42), mul(col, .42), rgb(col), rgb(col)], [(0, 1), (1, 1), (1, 0), (0, 0)], n)
    for a in (0, math.pi / 2): w = r0 * .34; m.card((0, h * .84, 0), (math.cos(a) * w, 0, math.sin(a) * w), (0, h * .17, 0), layer, col, lambda q: dome(q, (0, h * .85, 0)))
@model(rays=24, leaf=True, thin="fir_far")
def fir(m): conifer(m, 15, 3.3, 8, 6, "ffffff")
@model(rays=24, leaf=True, thin="fir_far")
def spruce(m): conifer(m, 19, 2.7, 10, 5, "ffffff", droop=.6)
@model(rays=12, deep=.5, leaf=True)
def fir_far(m):
    for k in range(2):      # narrowed to the top: far off the gaps between the twigs close up, and it has to stay a fir
        a = k * math.pi / 2 + .25; R = V(math.cos(a), 0, math.sin(a)) * 7.4; U = V(0, 15, 0); c = V(0, .2, 0); p = [c - R / 2, c + R / 2, c + R * .16 + U, c - R * .16 + U]; m.quad(p, "fir", ["8a8a8a", "8a8a8a", "e4e4e4", "e4e4e4"], [(0, 1), (1, 1), (1, 0), (0, 0)], [dome(q, (0, 2, 0), 2) for q in p])
@model(rays=24, leaf=True, thin="ponderosa_far")
def ponderosa(m):      # tall, orange-barked, its crown high up
    h = 17; r = random.Random(4); m.tinted = 0; m.rod((0, -.3, 0), (.1, 7.5, 0), .42, .32, 7, "bark", "a87c5c"); m.rod((.1, 7.5, 0), (0, h * .95, 0), .32, .08, 5, "bark", "a07a60")
    for k in range(4): a = k * 2.1; y = 4.2 + k * .8; m.rod((0, y, 0), (math.cos(a) * 1.4, y + .3, math.sin(a) * 1.4), .07, .03, 3, "bark", "6e6258")
    m.tinted = 1
    for k in range(30):
        t = k / 29; y = h * (.34 + .58 * t); R = 3.3 * math.sin(math.pi * (.12 + .80 * (1 - t))) ** .8; a = k * 2.4; d = V(math.cos(a), 0, math.sin(a)); s = V(-d[2], 0, d[0]) * 3.5 * (1 - t * .35); c = V(0, y, 0) + d * (R * .1); up = d * R * 1.12 + V(0, 1.5 - .9 * (1 - t), 0)
        m.card(c, s, up, "pine", "ffffff", lambda q: dome(q, (0, y - .8, 0), .6), dark=.6)
    for a in (.3, 1.9): m.card((0, h * .84, 0), (math.cos(a) * 3.0, 0, math.sin(a) * 3.0), (0, 3.6, 0), "pine", "ffffff", lambda q: dome(q, (0, h * .8, 0)), dark=.75)
@model(rays=12, deep=.5, leaf=True)
def ponderosa_far(m):
    m.tinted = 0; m.rod((0, 0, 0), (0, 13, 0), .4, .2, 3, "bark", "a07a60"); m.tinted = 1
    for k in range(9): t = (k % 3) / 2; a = k * 2.4; w = 6.4 - 2.6 * t; m.card((math.cos(a) * .5, 5.2 + 5.0 * t + (k // 3) * .7, math.sin(a) * .5), (math.cos(a) * w, 0, math.sin(a) * w), (math.sin(a * 1.7) * .8, 5.4 - t, math.cos(a * 1.3) * .8), "pine", "e8e8e8", lambda q: dome(q, (0, 8.5, 0), 1), dark=.65)
@model(rays=24, leaf=True)
def snag(m):      # a dead tree
    r = random.Random(5); m.path([(0, -.2, 0), (.1, 2.4, .1), (-.15, 4.6, 0), (.1, 6.8, .15)], .3, .08, 6, "bark", "a49a8c")
    for k in range(6):
        a = k * 2.3; y = 2.6 + k * .65; l = 2.2 - k * .2; p = V(math.cos(a), .55, math.sin(a)); m.path([(0, y, 0), p * l * .5 + V(0, y, 0), p * l + V(0, y + .3, 0)], .1, .03, 4, "bark", "a49a8c"); b = a + .5
        m.card(p * l * .45 + V(0, y, 0), (math.cos(b) * 2.0, 0, math.sin(b) * 2.0), p * 2.0 + V(0, .8, 0), "bare", "a49a8c", lambda q: dome(q, (0, 3, 0)))
@model(rays=20, leaf=True)
def tumble(m):
    for a in (0, 1.05, 2.1): m.card((0, -.05, 0), (math.cos(a) * 1.0, 0, math.sin(a) * 1.0), (0, .95, 0), "tumble", "ffffff", lambda q: dome(q), dark=.6)
    m.card((0, .45, -.5), (1.0, 0, 0), (0, 0, 1.0), "tumble", "ffffff", lambda q: V(0, 1, 0))

# ---------------------------------------------------------------- along the road
@model(rays=24)
def guardrail(m):      # 8 m of it, W-shaped, rusty
    for z in (-3, 1): m.box((.16, 0, z), (.14, .78, .1), "planks", "8a7c68")
    y = [(0, .42), (-.07, .5), (-.02, .58), (-.02, .62), (-.07, .7), (0, .78)]
    for i in range(5): a, b = y[i], y[i + 1]; m.quad([(a[0], a[1], -4), (a[0], a[1], 4), (b[0], b[1], 4), (b[0], b[1], -4)], "rustpaint", "c4c2bc" if i % 2 else "a8a6a0", both=True)
@model(rays=16, leaf=True)
def fence(m):      # 16 m of ranch fence: crooked posts, barbed wire
    r = random.Random(2)
    for k in range(4): z = -6 + 4 * k; h = r.uniform(1.15, 1.35); m.rod((0, -.1, z), (r.uniform(-.1, .1), h, z + r.uniform(-.1, .1)), .06, .05, 4, "bark", "9a8a74")
    for y in (.45, .78, 1.1):
        for k in range(4): z = -8 + 4 * k; s = r.uniform(.03, .1); m.quad([(0, y, z), (0, y - s, z + 4), (0, y - s + .016, z + 4), (0, y + .016, z)], "plain", "6a6258", both=True)
def wires(m, z0, z1, y, xs, sag=1.1, n=5, w=.035):
    for x in xs:
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n; f = lambda t: y - sag * 4 * t * (1 - t); a, b = z0 + (z1 - z0) * t0, z0 + (z1 - z0) * t1; m.quad([(x, f(t0), a), (x, f(t1), b), (x, f(t1) + w, b), (x, f(t0) + w, a)], "plain", "3a3836", both=True)
def polebody(m, lean=0.0, arms=1, col="8a7a66", hh=9.2):
    m.rod((0, -.4, 0), (lean * hh, hh, 0), .17, .12, 7, "bark", col, caps=True)
    for k in range(arms):
        y = hh - .55 - k * .8; m.box((lean * y, y, 0), (2.6, .14, .11), "planks", col)
        for x in (-1.15, -.6, .6, 1.15): m.rod((lean * y + x, y + .14, 0), (lean * y + x, y + .32, 0), .045, .03, 4, "plain", "5c7068")
@model(rays=20, ground=False)
def pole(m):      # a power pole with the wires to the next one, 40 m on
    polebody(m, 0, 2); wires(m, 0, 40, 8.95, (-1.15, -.6, .6, 1.15)); m.rod((.28, 7.2, 0), (.28, 8.0, 0), .2, .2, 7, "plain", "7a7a76", caps=2)
@model(rays=20)
def pole_down(m):      # snapped, its wires on the ground
    m.rod((0, -.3, 0), (.2, 2.0, .2), .17, .16, 7, "bark", "8a7a66", caps=True)
    with m.at((.3, 1.9, .3), x=64, z=-12): polebody(m, 0, 2, hh=7.0)
    r = random.Random(3)
    for k in range(3):
        p = V(1.5 + k * .4, .5, 5.5)
        for i in range(7): q = p + V(r.uniform(-.3, 1.4), 0, r.uniform(1.6, 3.4)); q[1] = .05; m.quad([p, q, q + V(0, .05, 0), p + V(0, .05, 0)], "plain", "3a3836", both=True); p = q
@model(rays=32)
def billboard(m):      # tall steel posts, a big board; which ad is picked per instance
    for z in (-3.4, 0, 3.4): m.box((.35, 0, z), (.3, 4.4, .34), "rust", "8a7a6c"); m.rod((2.6, 0, z), (.5, 4.0, z), .08, .08, 4, "rust", "8a7a6c")
    m.box((.2, 4.2, 0), (.3, 5.1, 10.3), "planks", "8a8074"); m.box((-.3, 4.0, 0), (.7, .08, 10.3), "planks", "7a7066", dark=.8)
    m.quad([(.04, 4.35, -5.0), (.04, 4.35, 5.0), (.04, 9.2, 5.0), (.04, 9.2, -5.0)], "ads_0", "808080", [(.002, .497), (.998, .497), (.998, .003), (.002, .003)], flag=1, tint=0)
    for z in (-3, 0, 3): m.rod((-.3, 4.1, z), (-1.1, 4.5, z), .03, .03, 3, "plain", "55524c"); m.box((-1.15, 4.45, z), (.25, .2, .5), "plain", "4a4844")
@model(rays=32)
def billboard_old(m):      # a low wooden one, one end sagging
    for z in (-3, -1, 1, 3): m.rod((.2, -.2, z), (.2, 4.6 + z * .06, z), .11, .1, 5, "bark", "8f8272"); m.rod((1.8, 0, z), (.3, 3.0, z), .07, .07, 4, "bark", "8f8272")
    with m.at((0, 1.35, 0), x=-3.0):
        for k in range(6): m.box((0, k * .56, 0), (.06, .52, 7.0 if k != 4 else 5.6), "siding", "a09684")
        m.quad([(-.05, 0.02, -3.45), (-.05, .02, 3.45), (-.05, 3.3, 3.45), (-.05, 3.3, -3.45)], "ads_0", "808080", [(.002, .497), (.998, .497), (.998, .003), (.002, .003)], flag=1, tint=0)

# ---------------------------------------------------------------- wrecks
def wheel(m, x, y, z, r=.34, w=.24, flat=False):      # its face looks to -x or +x by the sign of x
    s = -1 if x < 0 else 1; t = m.tinted; m.tinted = 0; y *= .72 if flat else 1; n = 9; sh, c, q, cw, ch = WHEEL
    m.rod((x - s * w, y, z), (x, y, z), r, r, n, "plain", "2a2826"); f = lambda k: ((x + s * .012, y + math.sin(k * TAU / n) * r, z - s * math.cos(k * TAU / n) * r), ((c + cw / 2 + cw * .48 * math.cos(k * TAU / n)) / 4, (q + ch / 2 - ch * .48 * math.sin(k * TAU / n)) / 4))
    for k in range(n): (p0, u0), (p1, u1) = f(k), f(k + 1); m.tri([(x + s * .012, y, z), p0, p1], [((c + cw / 2) / 4, (q + ch / 2) / 4), u0, u1], sh, "808080")      # round: on the picture's square it was a black box in the arch, a few metres from the gunner
    m.tinted = t
def car(m, kind, r):
    w = 1.78; y0 = .3; m.tinted = 1; P = "ffffff"
    L, hood, deck, belt, roof = {"sedan": (4.9, .92, .95, .98, 1.42), "wagon": (4.9, .92, 1.0, 1.0, 1.48), "pickup": (5.3, 1.06, 1.12, 1.12, 1.78), "van": (4.9, 1.15, 1.2, 1.15, 2.05)}[kind]; h = L / 2; ax = h * .62
    a = [(-h, y0 + .1), (-ax - .46, y0), (-ax - .4, y0 + .3), (-ax, y0 + .46), (-ax + .4, y0 + .3), (-ax + .46, y0 - .05), (ax - .46, y0 - .05), (ax - .4, y0 + .3), (ax, y0 + .46), (ax + .4, y0 + .3), (ax + .46, y0), (h, y0 + .1), (h, deck - .06), (h - .12, deck), (.1, belt), (-h + .1, hood), (-h, hood - .12)]      # (z, y); the nose is at -z
    m.slab(a, w, "carpaint", P, "x", edge="f2f2f2")
    m.tinted = 0
    for s in (-1, 1):
        for z in (-ax, ax):
            wheel(m, s * w / 2, .34, z, flat=r.random() < .5); q = s * (w / 2 - .32)
            m.quad([(q, y0 - .05, z - s * -.46), (q, y0 - .05, z + s * -.46), (q, y0 + .47, z + s * -.46), (q, y0 + .47, z - s * -.46)], "plain", "1a1816")      # the dark inside of the arch: without it you look through the car from one side to the other
    put(m, "-z", (0, y0 + .14, -h), w * .96, .36, NOSE); [put(m, "+z", (s * (w / 2 - .26), deck - .42, h), .42, .2, TAIL) for s in (-1, 1)]
    m.box((0, y0 + .02, -h - .06), (w * 1.02, .16, .12), "rustpaint", "a8a49a"); m.box((0, y0 + .02, h + .06), (w * 1.02, .16, .12), "rustpaint", "a8a49a")
    def cab(z0, z1, zr0, zr1, y, top, sides=True):      # glass house: bottom from z0 to z1, roof from zr0 to zr1
        b, t = w / 2 - .06, w / 2 - .24; m.tinted = 1; m.quad([(-t, top, zr1), (t, top, zr1), (t, top, zr0), (-t, top, zr0)], "carpaint", P)
        m.tinted = 0; m.cell([(b, y, z0), (-b, y, z0), (-t, top, zr0), (t, top, zr0)], *SHIELD); m.cell([(-b, y, z1), (b, y, z1), (t, top, zr1), (-t, top, zr1)], *SIDEGL)
        for s in (-1, 1):
            q = [(s * b, y, z0), (s * b, y, z1), (s * t, top, zr1), (s * t, top, zr0)]; q = q if s < 0 else [q[1], q[0], q[3], q[2]]; m.tinted = 1; m.quad(q, "carpaint", mul(P, .9)); m.tinted = 0
            if sides:
                c = sum(V(*v) for v in q) / 4; o = V(s * .015, 0, 0); m.cell([c + (V(*v) - c) * V(1, .74, .86) + o for v in q], *SIDEGL)
                zc = (zr0 + zr1) / 2 + .05; m.tinted = 1; m.quad([(s * (b + .012), y, zc - s * -.04), (s * (b + .012), y, zc + s * -.04), (s * (t + .02), top, zc + s * -.04), (s * (t + .02), top, zc - s * -.04)][:: 1 if s < 0 else 1], "carpaint", mul(P, .85), both=True); m.tinted = 0
    if kind == "sedan": cab(-.95, 1.55, -.3, .85, belt, roof)
    if kind == "wagon": cab(-.95, 2.3, -.3, 2.05, belt, roof)
    if kind == "van": cab(-1.75, 2.36, -1.3, 2.3, belt, roof)
    if kind == "pickup":
        cab(-1.05, .5, -.5, .4, belt, roof); m.tinted = 1
        for s in (-1, 1): m.box((s * .82, belt - .02, 1.6), (.12, .18, 2.05), "carpaint", P)
        m.box((0, belt - .02, 2.56), (w * .96, .18, .1), "carpaint", P); m.tinted = 0; m.quad([(-.78, belt + .015, 2.5), (.78, belt + .015, 2.5), (.78, belt + .015, .6), (-.78, belt + .015, .6)], "rust", "3a3430")
        m.tinted = 1; m.box((.1, belt, 1.4), (.9, .55, .8), "planks", "8a7a60"); 
@model(rays=40)
def dead_car(m):
    for v, k in enumerate(("sedan", "wagon", "pickup", "van"), 1):
        m.variant = v; r = random.Random(v)
        with m.at((0, -.06, 0), z=r.uniform(-2.0, 2.0), x=r.uniform(-1.2, 1.2)): car(m, k, r)
@model(rays=32)
def car_pile(m):      # cars shoved together and stacked: a barricade
    r = random.Random(9); c = ["9a5a3c", "6a7478", "a89a6a", "7a3a2c"]
    for k, (x, y, z, ry, rz, kind) in enumerate([(0, 0, -2.6, 84, 0, "sedan"), (.4, 0, 2.6, 96, 2, "van"), (.1, 1.25, -1.4, 70, -8, "wagon"), (.2, .9, 4.6, 30, 24, "pickup")]):
        m2 = M(k + 1); car(m2, kind, r); n0 = len(m.P)
        with m.at((x, y, z), y=ry, z=rz):
            for i in range(len(m2.P)): m.P.append([m.x[-1][0] @ q + m.x[-1][1] for q in m2.P[i]]); m.N.append([m.x[-1][0] @ q for q in m2.N[i]]); m.C.append([tuple(a * b for a, b in zip(q, rgb(c[k]))) for q in m2.C[i]] if m2.T[i] else m2.C[i]); m.U.append(m2.U[i]); m.L.append(m2.L[i]); m.F.append(0); m.T.append(0)
def tractor(m, col="ffffff"):      # the truck of a semi; nose at -z, its fifth wheel round z = +2
    m.tinted = 1; m.box((0, .95, -1.9), (2.0, 1.15, 2.0), "carpaint", col, taper=(.94, 1), shift=(0, .02)); m.box((0, .8, .35), (2.35, 2.4, 2.5), "carpaint", col, taper=(.95, .9), shift=(0, .08))
    m.tinted = 0; put(m, "-z", (0, 1.0, -2.9), 1.8, 1.0, NOSE); m.cell([(1.02, 2.2, -.93), (-1.02, 2.2, -.93), (-.98, 3.0, -.83), (.98, 3.0, -.83)], *SHIELD)
    for s in (-1, 1):
        put(m, "-x" if s < 0 else "+x", (s * 1.16, 2.15, -.25), 1.0, .8, SIDEGL, out=.03); m.rod((s * 1.25, .9, 1.9), (s * 1.25, 4.1, 1.9), .09, .09, 6, "rustpaint", "b8b4aa", caps=True); m.box((s * .95, .45, -2.0), (.5, .5, 1.4), "carpaint", "8a8a86")
        wheel(m, s * 1.22, .5, -2.1, .5, .3)
        for z in (2.0, 3.2): wheel(m, s * 1.22, .5, z, .5, .5)
    m.box((0, .55, .9), (1.0, .35, 6.2), "rust", "5a4a40"); m.box((0, .5, -3.0), (2.3, .4, .2), "rustpaint", "b0aca0")
def trailer_box(m, L=13.0, col="ffffff", split=False):      # a box trailer, its front at z = 0
    m.tinted = 1; m.box((0, 1.15, L / 2), (2.55, 2.85, L), "container", col, topc=mul(col, .9)); m.tinted = 0
    m.box((0, .9, L / 2), (2.4, .25, L), "rust", "4a4038"); [put(m, "+z", (s * .62, 1.2, L), 1.2, 2.7, ROLL if not split else MDOOR) for s in (-1, 1)]
    for s in (-1, 1):
        for z in (L - 2.6, L - 1.3): wheel(m, s * 1.22, .5, z, .5, .5)
        m.box((s * .8, 0, 2.6), (.16, 1.0, .16), "rust", "5a4a40")
@model(rays=32)
def semi(m):      # run off the road: the truck turned across, the trailer behind it
    with m.at((0, 0, 0), y=-28):
        tractor(m, "d8d4cc")
    with m.at((-1.4, 0, 2.6), y=-6): trailer_box(m, 12.5, "e8e4da")
@model(rays=32)
def rig_over(m):      # on its side, its load spilled
    with m.at((0, 1.25, 0), z=90, y=8): 
        with m.at((0, -1.2, 0)): tractor(m, "d0c8bc")
    with m.at((1.2, 1.3, 3.6), z=90, y=-10):
        with m.at((0, -2.4, 0)): trailer_box(m, 12.5, "e4ded2", True)
    r = random.Random(12); m.tinted = 0
    for k in range(13): s = r.uniform(.7, 1.1); m.box((-2.6 - r.uniform(0, 2.6), 0, 13 + r.uniform(-4, 5)), (s, s * .85, s), "planks", mul("a58c66", r.uniform(.8, 1.15)), y=r.uniform(0, 90), z=r.choice((0, 0, 14)))

# ---------------------------------------------------------------- barricades
@model(rays=32)
def barrier(m):      # 4 m of concrete barrier
    p = [(-.3, 0), (.3, 0), (.3, .08), (.12, .33), (.09, .81), (-.09, .81), (-.12, .33), (-.3, .08)]; m.slab(p, 3.9, "concrete", "b4b0a6", "z", edge="b8b4aa")
    m.quad([(-.215, .2, -1.2), (-.215, .2, 1.2), (-.1, .72, 1.2), (-.1, .72, -1.2)], "trim_b", "707070", [(.755, .497), (.995, .497), (.995, .40), (.755, .40)], tint=0)
@model(rays=32, leaf=True)
def checkpoint(m):      # what the army left: barriers, sandbags, wire, a tower
    r = random.Random(2); m.tinted = 0
    for z in (-6, -2, 2, 6):
        with m.at((0, 0, z), y=r.uniform(-6, 6)): p = [(-.3, 0), (.3, 0), (.3, .08), (.12, .33), (.09, .81), (-.09, .81), (-.12, .33), (-.3, .08)]; m.slab(p, 3.6, "concrete", "b4b0a6", "z", edge="b8b4aa")
    for row in range(4):
        for k in range(7 - row): a = -1.1 + (k + row * .5) * .36; m.box((2.2 + math.cos(a) * 2.0, row * .24, 3 + math.sin(a) * 2.0), (.36, .25, .62), "plaster", mul("8f8466", r.uniform(.85, 1.1)), taper=(.8, .85), y=-math.degrees(a))
    for s in ((4, -5), (6.2, -5), (4, -2.8), (6.2, -2.8)): m.box((s[0], 0, s[1]), (.16, 5.4, .16), "rust", "7a6c5c")
    m.box((5.1, 4.2, -3.9), (2.9, .15, 2.9), "planks", "7a6c58"); [m.box((5.1 + d[0] * 1.4, 4.3, -3.9 + d[1] * 1.4), (.06 if d[0] else 2.8, 1.0, .06 if d[1] else 2.8), "planks", "6f6a50") for d in ((1, 0), (-1, 0), (0, 1), (0, -1))]; m.box((5.1, 6.4, -3.9), (3.3, .1, 3.3), "corrugated", "8a8478", z=5)
    for a in (-1, 1): m.rod((5.1 + a * .95, 5.2, -5.0), (5.1 + a * .95, 6.4, -5.0), .04, .04, 3, "rust", "6a5c50"); m.rod((5.1 + a * .95, 5.2, -2.8), (5.1 + a * .95, 6.4, -2.8), .04, .04, 3, "rust", "6a5c50")
    put(m, "-x", (-.35, .9, 0), 1.6, 1.0, CLOSED); m.box((-.32, 0, 0), (.06, 1.0, .06), "rust", "6a5c50")
    for k in range(5): m.card((1.1, 0, -7.5 + k * 1.6), (0, 0, 1.7), (0, 1.0, 0), "tumble", "6a6460", tint=0)
@model(rays=24)
def drums(m):
    r = random.Random(5)
    for k in range(6):
        x, z = r.uniform(-1.3, 1.3), r.uniform(-1.6, 1.6); c = ["b0542c", "5a7a6c", "c08a30", "6a5c50"][k % 4]
        if k < 4: m.rod((x, 0, z), (x, .9, z), .3, .3, 9, "rustpaint", c, caps=True)
        else: m.rod((x - .4, .3, z), (x + .4, .3, z + .3), .3, .3, 9, "rustpaint", c, caps=2)
@model(rays=20)
def litter(m):      # what blows about at the edge of the road: tyres, boxes, shreds of tread, planks
    for v in range(1, 5):
        m.variant = v; r = random.Random(v + 40)
        if v == 1: m.lathe([(.2, .02), (.36, .0), (.36, .2), (.2, .2)], 10, "plain", "3a3836"); m.box((.6, 0, .5), (.5, .05, .14), "plain", "2c2a28", y=30)
        if v == 2: m.box((0, 0, 0), (.6, .4, .5), "planks", "b09a74", y=20); m.box((.6, 0, .3), (.45, .3, .4), "planks", "a08a66", y=60, z=10)
        if v == 3: [m.box((r.uniform(-.8, .8), 0, r.uniform(-.8, .8)), (r.uniform(.5, 1.2), .05, r.uniform(.12, .2)), "plain", "2e2c2a", y=r.uniform(0, 180)) for _ in range(5)]
        if v == 4: [m.box((r.uniform(-.6, .6), 0, r.uniform(-.8, .8)), (r.uniform(.9, 1.8), .06, .16), "planks", "9a8a70", y=r.uniform(0, 180)) for _ in range(4)]

# ---------------------------------------------------------------- buildings of the old road
def canopy(m, c, s, h, col, posts=2):
    m.box((c[0], h, c[2]), (s[0], .7, s[1]), "paintmetal", col, topc="8a8478"); m.box((c[0], h - .06, c[2]), (s[0] - .3, .06, s[1] - .3), "plaster", "a8a294")
    for k in range(posts): z = c[2] + (k - (posts - 1) / 2) * s[1] * .6; m.box((c[0], 0, z), (.3, h, .3), "rustpaint", "c8c0b0")
def pumps(m, x, zs):
    for z in zs: m.box((x, 0, z), (1.1, .18, 2.2), "concrete", "a8a498"); m.box((x, .18, z), (.5, 1.55, .85), "rustpaint", "b8a890"); put(m, "-x", (x - .25, .25, z), .78, 1.4, PUMP); put(m, "+x", (x + .25, .25, z), .78, 1.4, PUMP)
def tallsign(m, x, z, h, cells, w=2.6, col="8a8478"):      # a sign on a pole that looks up and down the road
    m.box((x, 0, z), (.32, h, .32), "rust", col); y = h
    for cell, hh, ww in cells:
        y -= hh + .12; m.box((x, y, z), (ww, hh, .3), "rustpaint", "9a9488"); put(m, "+z", (x, y, z + .15), ww, hh, cell); put(m, "-z", (x, y, z - .15), ww, hh, cell)
@model(rays=48)
def gas_old(m):      # a desert filling station, long dry
    m.tinted = 1; m.box((4, 0, 0), (7, 3.4, 12), "plaster", "e6dcc6", top="rust", topc="6a5c50", dark=.75); m.box((.6, 3.1, 0), (.5, .9, 12.4), "paintmetal", "c05a3c"); m.tinted = 0
    put(m, "-x", (.5, .5, -2.6), 4.4, 2.2, SHOP); put(m, "-x", (.5, 0, .9), 1.1, 2.3, DOOR); [put(m, "-x", (.5, 0, 3.8), 2.8, 2.7, ROLL)]; put(m, "+z", (4, 1.1, 6), 1.5, 1.2, WINX); put(m, "-z", (4, 1.1, -6), 1.5, 1.2, WINB); put(m, "-z", (1.6, 0, -6), .9, 2.1, MDOOR)
    canopy(m, (-5, 0, 0), (6.4, 9), 4.4, "c05a3c"); pumps(m, -5, (-2, 2)); tallsign(m, -10.5, -7.5, 7.2, [(GAS, 1.9, 1.9), (EAT, 1.2, 1.9)])
    m.box((-.2, 0, -5.0), (.8, 1.5, 1.0), "rustpaint", "c8ccd0"); put(m, "-x", (-.6, .5, -5), .9, .8, ICE); [m.lathe([(.2, .0), (.36, .0), (.36, .2), (.2, .2)], 9, "plain", "3a3836", (-.9, k * .2, 5.6)) for k in range(4)]
@model(rays=48)
def gas_burnt(m):      # the same trade, after the fire
    m.tinted = 0; r = random.Random(4)
    m.box((4, 0, -3.4), (7, 3.2, .3), "plaster", "6a625a"); m.box((4, 0, 5.6), (7, 2.3, .3), "plaster", "5a544e"); m.box((7.4, 0, 1), (.3, 2.8, 9), "block", "6a645c"); m.box((.6, 0, -1.6), (.3, 3.2, 3.4), "plaster", "5c564e"); m.box((.6, 0, 4.6), (.3, 1.6, 2.0), "plaster", "5c564e")
    for k in range(5): m.box((4, 2.9 - k * .2, -2.4 + k * 1.9), (7, .16, .2), "planks", "2e2a28", z=r.uniform(-9, 14), y=r.uniform(-14, 14))
    for k in range(16): s = r.uniform(.4, 1.1); m.box((r.uniform(1, 7), 0, r.uniform(-3, 5.4)), (s, s * .45, s * .8), "block", mul("6a645e", r.uniform(.6, 1.1)), y=r.uniform(0, 90), z=r.uniform(-10, 10))
    with m.at((-5, 1.5, 0), z=17, x=6): m.box((0, 0, 0), (6.4, .6, 9), "paintmetal", "6a4a3c", topc="3a3430")
    m.box((-4.2, 0, 3), (.28, 3.4, .28), "rust", "5a4438"); m.box((-5, 0, -2), (.5, 1.1, .8), "rust", "4a3a32", z=8); tallsign(m, -10.5, -7.5, 6.6, [(GAS, 1.9, 1.9)])
@model(rays=48)
def trading_post(m):      # a long adobe shop with poles through its walls and a false front
    m.tinted = 0; m.box((5, 0, 0), (9, 3.7, 19), "plaster", "c89a6c", topc="8a6a4c", dark=.72); m.box((.55, 3.4, 0), (.5, 1.4, 12), "siding", "a8593a"); m.quad([(.26, 3.5, -5.6), (.26, 3.5, 5.6), (.26, 4.7, 5.6), (.26, 4.7, -5.6)], "trim_b", "808080", [(.254, .746), (.746, .746), (.746, .504), (.254, .504)])
    for k in range(9): m.rod((.5, 3.1, -8.4 + k * 2.1), (-.35, 3.1, -8.4 + k * 2.1), .1, .1, 5, "bark", "8a6a4c", caps=True)
    m.box((-1.2, 2.75, 0), (3.0, .12, 17), "planks", "8a745a", z=-3); [m.rod((-2.5, 0, -8 + k * 4), (-2.5, 2.75, -8 + k * 4), .12, .1, 6, "bark", "9a7c5c") for k in range(5)]; m.box((-1, 0, 0), (3.2, .14, 17), "planks", "8a7a62")
    put(m, "-x", (.5, .8, -5.8), 3.6, 1.8, SHOP); put(m, "-x", (.5, .8, 5.4), 3.6, 1.8, SHOP); put(m, "-x", (.5, .1, -1), 1.2, 2.3, DOOR); put(m, "-x", (.5, .1, .9), 1.2, 2.3, DOOR); put(m, "+z", (5, 1.1, 9.5), 1.5, 1.2, WINX); put(m, "-z", (5, 1.1, -9.5), 1.5, 1.2, WINB)
    tallsign(m, -8, -11, 8.6, [(S66, 2.4, 2.4), (EAT, 1.2, 2.4)])
    for k, z in enumerate((-13.5, 12.5)):      # two giant arrows stuck in the ground
        with m.at((-5.5, 0, z), z=-24, x=8 * (1 - 2 * k)):
            m.rod((0, -.5, 0), (0, 8.6, 0), .17, .17, 7, "planks", "c9b48a"); [m.quad([(a * .17, 6.4, b * .17), (a * .95, 7.0, b * .95), (a * .95, 8.7, b * .95), (a * .17, 8.4, b * .17)], "planks", c, both=True) for a, b, c in ((1, 0, "b8452c"), (-.5, .86, "d8cdb0"), (-.5, -.86, "b8452c"))]
@model(rays=48)
def wigwams(m):      # a motel of concrete tents
    m.tinted = 0
    for k, (x, z) in enumerate([(4, -11), (1.5, -3.8), (1.5, 3.8), (4, 11)]):
        with m.at((x, 0, z)):
            m.lathe([(2.9, 0), (2.35, 1.7), (2.3, 1.7), (1.55, 3.9), (.28, 7.2)], 12, "plaster", "d8cfba"); m.lathe([(2.37, 1.66), (2.24, 2.1)], 12, "plaster", "a8452c"); m.lathe([(1.0, 5.2), (.82, 5.7)], 12, "plaster", "a8452c")
            [m.rod((math.cos(a) * .2, 6.9, math.sin(a) * .2), (math.cos(a) * .75, 8.2, math.sin(a) * .75), .06, .05, 4, "bark", "7a6450") for a in (0, 1.6, 3.1, 4.7)]
            with m.at((-2.36, 0, 0), z=-16): put(m, "-x", (0, .05, 0), 1.0, 2.1, DOOR, out=.1)
            for s in (-1, 1):
                with m.at((0, 0, 0), y=s * 62): put(m, "-x", (-2.35, 1.0, 0), .8, .8, WINB if (k + s) % 2 else WIN, out=.06)
    tallsign(m, -6, -15, 8.4, [(MOTEL, 5.2, 2.0), (NOVAC, 1.1, 3.2)])
@model(rays=48)
def motel(m):      # an L-shaped motor court
    m.tinted = 1; m.box((7, 0, 2), (7, 3.0, 26), "plaster", "e2d6bc", top="roof", topc="6a6058", dark=.75); m.box((1.2, 2.85, 2), (5.0, .22, 26.6), "paintmetal", "b86a4a"); m.box((0, 0, -13), (12, 3.6, 6), "plaster", "d8c8a8", top="roof", topc="6a6058", dark=.75); m.tinted = 0
    for k in range(7): z = -9 + k * 3.6; put(m, "-x", (3.5, .05, z), 1.0, 2.2, DOOR); put(m, "-x", (3.5, .8, z + 1.5), 1.5, 1.2, (WIN, WINB, WINX)[k % 3]); m.rod((-1.1, 0, z - .8), (-1.1, 2.9, z - .8), .07, .07, 5, "rustpaint", "c8c0b0")
    put(m, "-x", (-6, .5, -13), 3.8, 2.2, SHOP); put(m, "+z", (-3, .05, -10), 1.1, 2.2, DOOR); tallsign(m, -10, -18, 9.4, [(MOTEL, 5.2, 2.2), (NOVAC, 1.2, 3.4)]); m.box((-1, 0, 2), (5, .1, 26), "concrete", "a8a294")
@model(rays=48)
def diner(m):
    m.tinted = 0; m.box((3, 0, 0), (5.2, .7, 15), "block", "8a8278"); m.box((3, .7, 0), (5.2, 2.6, 15), "rustpaint", "c8ccca", taper=(.96, .98), topc="9a9a94"); m.box((3, 3.3, 0), (4.2, .55, 14), "corrugated", "b0b0aa", taper=(.6, .95)); m.box((.36, 2.75, 0), (.1, .35, 14.8), "paintmetal", "b04030")
    for k in range(4): put(m, "-x", (.42, 1.25, -5.4 + k * 3.6), 2.9, 1.4, SHOP)
    put(m, "+z", (3, .7, 7.45), 1.1, 2.2, DOOR); m.box((3, 3.8, 0), (.25, 1.8, 5.2), "rustpaint", "a8a298"); put(m, "-x", (2.87, 3.85, 0), 2.4, 1.7, EAT); tallsign(m, -5, 10, 7.5, [(EAT, 2.2, 2.2)])
@model(rays=40)
def shack(m):      # a leaning wooden house
    m.tinted = 1
    with m.at((0, 0, 0), x=2.5, z=-1.5):
        m.box((0, 0, 0), (5, 2.9, 6.4), "siding", "c8bca8", skip="t", dark=.7); m.gable((0, 2.9, 0), (5, 0, 6.4), .4, .62, "corrugated", "b09a86", "siding", "c0b4a0"); m.tinted = 0
        put(m, "-x", (-2.5, .05, .4), .95, 2.1, DOOR); put(m, "-x", (-2.5, .9, 2.2), 1.0, 1.1, WINB); put(m, "-x", (-2.5, .9, -1.8), 1.0, 1.1, WINX); put(m, "+z", (0, .9, 3.2), 1.1, 1.1, WINB); put(m, "-z", (0, .9, -3.2), 1.1, 1.1, WIN)
        m.box((-3.4, 2.2, 0), (2.0, .1, 6.2), "corrugated", "a08a78", z=10); [m.box((-4.2, 0, z), (.1, 2.1, .1), "planks", "8a7c6a") for z in (-2.9, 0, 2.9)]; m.box((-3.3, 0, 0), (1.8, .2, 6.2), "planks", "8a7c6a"); m.box((1.2, 3.6, 1.6), (.6, 1.6, .6), "brick", "9a6a58")
@model(rays=40)
def trailer_home(m):
    m.tinted = 1; m.box((0, .6, 0), (3.3, 2.6, 12.5), "container", "e0dccc", topc="a8a498"); m.box((-1.67, 1.5, 0), (.02, .5, 12.5), "paintmetal", "7a9490"); m.tinted = 0; m.box((0, 0, 0), (3.1, .6, 12.2), "block", "7a746a")
    put(m, "-x", (-1.66, .65, 1.0), .95, 2.1, MDOOR); put(m, "-x", (-1.66, 1.5, -3.2), 1.8, 1.1, WINB); put(m, "-x", (-1.66, 1.5, 4.0), 1.5, 1.1, WINX); put(m, "+z", (0, 1.5, 6.25), 1.6, 1.0, WIN); put(m, "-z", (0, 1.5, -6.25), 1.6, 1.0, WINB)
    m.box((-2.4, 0, 1), (1.5, .6, 1.6), "planks", "8a7a66"); m.rod((1.0, 3.2, 4), (1.0, 5.2, 4), .04, .04, 4, "rust", "8a8478"); m.box((-.9, 3.2, -3), (1.2, .5, 1.4), "corrugated", "8a8478")
@model(rays=40)
def adobe_ruin(m):
    m.tinted = 1; r = random.Random(3)
    for (x, z, w, d, h) in [(0, -4, 7, .5, 2.8), (3.3, -1, .5, 6, 3.2), (-3.3, -2.4, .5, 3.4, 1.9), (-.8, 2, 4.6, .5, 2.2), (2.6, 3.4, .5, 3, 1.2)]:
        n = max(2, int(max(w, d) / 1.3))
        for k in range(n): t = (k + .5) / n - .5; hh = h * r.uniform(.55, 1.05); m.box((x + (w * t if w > d else 0), 0, z + (d * t if d > w else 0)), (w / n if w > d else w, hh, d / n if d > w else d), "plaster", "c2966c", taper=(.96, .96), dark=.8)
    for k in range(12): s = r.uniform(.3, .9); m.rock((r.uniform(-4, 4), 0, r.uniform(-4, 5)), (s, s * .5, s), "plaster", "b88c64", 0, seed=k)
    for k in range(3): m.rod((-3.6 + k * 2, 2.5, -4.6), (-2.8 + k * 2.1, .2, -.6), .1, .09, 5, "bark", "8a745c")
@model(rays=40, leaf=True)
def water_tank(m):      # a railroad water tank on steel legs
    m.tinted = 1; m.lathe([(.1, 7.6), (2.6, 8.6), (2.6, 12.8), (2.75, 12.85), (.2, 14.4)], 14, "rustpaint", "d8d0c0")
    for a in (.785, 2.356, 3.927, 5.498): c, s = math.cos(a), math.sin(a); m.rod((c * 3.0, 0, s * 3.0), (c * 2.3, 8.8, s * 2.3), .13, .12, 5, "rust", "8a7868")
    for k in range(4):
        a, b = .785 + k * 1.571, .785 + (k + 1) * 1.571
        for y0, y1 in ((.4, 4.0), (4.0, 8.2)): f = lambda t, y: (math.cos(t) * (3.0 - .7 * y / 8.8), y, math.sin(t) * (3.0 - .7 * y / 8.8)); m.rod(f(a, y0), f(b, y1), .04, .04, 3, "rust", "7a6a5c"); m.rod(f(a, y1), f(b, y1), .06, .06, 4, "rust", "7a6a5c")
    m.rod((0, 0, 0), (0, 7.8, 0), .2, .2, 6, "rust", "7a6a5c")
@model(rays=32, leaf=True)
def windpump(m):
    m.tinted = 1
    for k in range(3):
        a = k * TAU / 3 + .5; b = a + TAU / 3; h = 8.5; f = lambda t, y: V(math.cos(t) * 1.15 * (1 - y / h * .85), y, math.sin(t) * 1.15 * (1 - y / h * .85)); m.rod(f(a, 0), f(a, h), .05, .04, 4, "rust", "a89c8c")
        for y in (0, 2.8, 5.6): m.rod(f(a, y), f(b, y + 2.8), .025, .025, 3, "rust", "a89c8c"); m.rod(f(a, y + 2.8), f(b, y + 2.8), .025, .025, 3, "rust", "a89c8c")
    for k in range(11):
        if k in (3, 7): continue
        a = k * TAU / 11; c, s = math.cos(a), math.sin(a); p = lambda r, t: (-.55 + t * .12, 8.6 + c * r - s * t * .3, s * r + c * t * .3); m.quad([p(.35, -.5), p(1.5, -1), p(1.5, 1), p(.35, .5)], "corrugated", "b8b0a4", both=True)
    m.quad([(.2, 8.55, 0), (1.5, 8.2, 0), (2.4, 9.3, 0), (1.5, 9.0, 0)], "rustpaint", "b8674a", both=True); m.rod((-.6, 8.6, 0), (1.5, 8.6, 0), .04, .04, 4, "rust", "8a7868"); m.lathe([(1.6, 0), (1.6, .7), (1.45, .7), (1.45, .5), (0, .5)], 12, "corrugated", "a8a296", (3, 0, 1))
@model(rays=48)
def dinosaur(m):      # roadside giant of plaster, one for every rock shop
    m.tinted = 1; c = "8fae6e"; r = [1.0, 1.25, 1.3, 1.1, .8, .6, .48, .42, .5]; p = [(0, 2.9, 4.2), (0, 3.2, 2.6), (0, 3.4, .8), (0, 3.6, -1.2), (0, 4.6, -2.8), (0, 6.3, -3.8), (0, 8.0, -4.5), (0, 9.4, -4.9), (0, 9.9, -5.4)]
    for i in range(8): m.rod(p[i], p[i + 1], r[i], r[i + 1], 9, "plaster", c)
    t = [(0, 2.9, 4.2), (0, 2.2, 6.2), (.4, 1.4, 8.4), (1.2, .9, 10.6)]; q = [1.0, .62, .32, .05]; [m.rod(t[i], t[i + 1], q[i], q[i + 1], 8, "plaster", c) for i in range(3)]
    for x, z in ((-.95, -1.0), (.95, -.7), (-.95, 3.0), (.95, 3.4)): m.rod((x, 3.0, z), (x * 1.1, -.1, z), .62, .5, 8, "plaster", mul(c, .95))
    m.rod((0, 10.0, -5.2), (0, 9.8, -6.7), .5, .3, 8, "plaster", c, caps=True); m.tinted = 0; [m.rock((s * .42, 9.95, -5.75), (.16, .22, .22), "plain", "202020", 0, seed=1) for s in (-1, 1)]; m.box((0, 0, 1), (5, .25, 10), "concrete", "a8a294")
@model(rays=20)
def track(m):      # 20 m of railway on its bank
    m.slab([(-3.2, 0), (3.2, 0), (1.9, .75), (-1.9, .75)], 20, "rock2", "9a9288", "z", edge="9a9288")
    for k in range(20): m.box((0, .74, -9.5 + k), (2.5, .12, .26), "planks", "6a5c4e", skip="bfk")
    for s in (-1, 1): m.box((s * .72, .84, 0), (.08, .14, 20), "rust", "9a7a62", skip="fk")
def bogie(m, z):
    m.box((0, .95, z), (2.1, .35, 2.2), "rust", "3a322c")
    for s in (-1, 1):
        for d in (-.75, .75): m.rod((s * .78, 1.36, z + d), (s * .66, 1.36, z + d), .45, .45, 9, "rust", "5a4a40", caps=2)
@model(rays=32)
def boxcar(m):      # stands on the track's bank
    m.tinted = 1; m.box((0, 1.75, 0), (3.0, 3.3, 14.2), "paintmetal", "ffffff", topc="a09a90"); m.tinted = 0; m.box((0, 1.5, 0), (2.5, .3, 14.6), "rust", "4a4038")
    for s, d in ((-1, "-x"), (1, "+x")): put(m, d, (s * 1.5, 1.85, 0), 2.8, 3.0, ROLL if s > 0 else MDOOR, col="746a60")
    bogie(m, -5); bogie(m, 5)
@model(rays=32)
def hopper(m):
    m.tinted = 1; p = [(-4.4, 1.9), (4.4, 1.9), (6.6, 3.2), (6.6, 5.0), (-6.6, 5.0), (-6.6, 3.2)]; m.slab(p, 3.0, "paintmetal", "e8e8e8", "x", edge="d0d0d0")
    for k in range(9): [m.box((s * 1.54, 2.2 if abs(k - 4) < 4 else 3.3, -6 + k * 1.5), (.12, 2.8 if abs(k - 4) < 4 else 1.7, .12), "rust", "b0a498") for s in (-1, 1)]
    m.tinted = 0; m.quad([(-1.4, 5.03, 6.5), (1.4, 5.03, 6.5), (1.4, 5.03, -6.5), (-1.4, 5.03, -6.5)], "rock", "3a3630"); m.box((0, 1.5, 0), (2.2, .3, 14), "rust", "4a4038"); bogie(m, -5); bogie(m, 5)
@model(rays=40)
def locomotive(m):
    m.tinted = 1; m.box((0, 1.9, 1.2), (2.2, 2.8, 12.5), "paintmetal", "ffffff", topc="b0a89a"); m.box((0, 1.9, -5.6), (3.0, 3.3, 3.0), "paintmetal", "ffffff", topc="b0a89a"); m.box((0, 1.9, -8.2), (2.4, 1.9, 2.4), "paintmetal", "ffffff", taper=(.9, .9), topc="b0a89a"); m.tinted = 0
    m.box((0, 1.5, -.4), (3.05, .4, 18.4), "rust", "4a4038"); put(m, "-z", (0, 3.85, -7.1), 2.4, 1.0, SHIELD); [put(m, d, (s * 1.5, 3.5, -5.6), 2.0, 1.1, SIDEGL) for s, d in ((-1, "-x"), (1, "+x"))]; put(m, "-z", (0, 1.9, -9.6), 2.6, 1.1, HAZ)
    for k in range(5): m.box((0, 4.65, -2.5 + k * 2.1), (1.5, .4, 1.3), "corrugated", "5a5248"); [m.quad([(s * 1.12, 2.4, -3.2 + k * 2.1 + s * .8), (s * 1.12, 2.4, -3.2 + k * 2.1 - s * .8), (s * 1.12, 4.1, -3.2 + k * 2.1 - s * .8), (s * 1.12, 4.1, -3.2 + k * 2.1 + s * .8)][::-1], "corrugated", "4a443c", both=True) for s in (-1, 1)]
    bogie(m, -6); bogie(m, 5.5); m.box((0, .7, -.3), (2.4, .8, 5), "rust", "3a322c")
@model(rays=32, far=6)
def overpass(m):      # a road over the road, high enough for the highest chase camera to pass under; earth banks at its ends (scripts/run_land.gd raises them)
    m.tinted = 1; C = "c0bcb0"; H = 10.2
    m.box((0, H + 1.2, 0), (84, .5, 11), "concrete", C); [m.box((0, H, z), (84, 1.2, .5), "concrete", mul(C, .9)) for z in (-4.6, -1.6, 1.6, 4.6)]
    for s in (-1, 1): m.box((0, H + 1.7, s * 5.35), (84, .95, .3), "concrete", mul(C, 1.04))
    for x in (-18.2, 18.2): m.box((x, H - .7, 0), (1.5, .8, 10.6), "concrete", C); [m.rod((x, 0, z), (x, H - .6, z), .55, .55, 8, "concrete", mul(C, .95)) for z in (-3.6, 0, 3.6)]
    for s in (-1, 1): m.box((s * 41.5, H - 4, 0), (1.6, 4, 10.6), "concrete", C); [m.rod((-33 + k * 6, H + 2.6, s * 5.35), (-33 + k * 6, H + 4.5, s * 5.35), .04, .04, 3, "rust", "8a8478") for k in range(12)]

# ---------------------------------------------------------------- writing them out
def outline(p):      # what a solid model takes up on the ground: the corners round everything on it that is lower than 4.5 m, seen from above (run_scenery.gd keeps the road clear with it)
    low = p[p[:, 1] < 4.5][:, [0, 2]].astype(np.float32); h = cv2.approxPolyDP(cv2.convexHull(low), 0.1, True)[:, 0]
    if len(h) < 3: (x0, z0), (x1, z1) = low.min(0), low.max(0); h = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]      # a wire fence: too thin for that
    return [[round(float(x), 2), round(float(z), 2)] for x, z in h]
def build(name):
    f, bake, opt = MODELS[name]; m = M(abs(hash(name)) % 1000 if False else sum(map(ord, name))); f(m); m.bake(**bake); a = m.arrays(); lo, hi = a["p"].min(0), a["p"].max(0)
    if max(m.L) < 100 or name in ("chainfence", "camp", "fire_tower"): opt = dict(opt, out=outline(a["p"]))      # (no green things. These three have wire or slats, and are solid all the same)
    return a, dict(opt, tris=len(a["i"]), verts=len(a["p"]), variants=max(1, int((np.array(m.F) % 16).max())), art=bool((np.array(m.F) >= 16).any()), lo=[round(float(v), 2) for v in lo], hi=[round(float(v), 2) for v in hi], leaf=bool(max(m.L) >= 100))
def write(args):
    out, name = args; t = time.time(); a, info = build(name)
    with open(f"{out}/{name}.bin", "wb") as f:
        f.write(struct.pack("<2I", len(a["p"]), a["i"].size)); [f.write(a[k].tobytes()) for k in ("p", "n", "u", "w")]; f.write(a["c"].tobytes()); f.write(a["i"].tobytes())
    return name, info, time.time() - t
if __name__ == "__main__":
    import multiprocessing as mp, models, models2, models_jersey; MODELS = models.MODELS      # (models2.py adds the second half to the same table, models_jersey.py southern New Jersey)
    write, build = models.write, models.build
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); names = sys.argv[2:] or list(MODELS); idx = json.load(open(f"{out}/index.json")) if os.path.exists(f"{out}/index.json") else {}
    with mp.Pool(2) as p:
        for n, i, t in p.imap_unordered(write, [(out, n) for n in names]): idx[n] = i; print(f"{n:16s} {i['tris']:5d} tris {i['verts']:5d} verts v{i['variants']} {'leaf' if i['leaf'] else ''} {t:.1f}s")
    json.dump({k: idx[k] for k in MODELS if k in idx}, open(f"{out}/index.json", "w"), indent=0); print(len(idx), "models", sum(i["tris"] for i in idx.values()), "triangles")
