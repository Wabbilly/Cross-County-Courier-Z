"""Southern New Jersey (note N62): a toll plaza, Atlantic City's own casinos, the boardwalk with its shut shops, the pier with its wheel, a lighthouse, a wooden
elephant, a fire tower, and what stands in the pines, on the marsh and on the beach. Read by models.py like models2.py. All of it is made up: no real building,
name, badge or sign is copied. The casinos' names are ours."""
from models import *
from models2 import lines, windows
CREAM, WHITE, RED, RUST, TEAL, NAVY, GOLD, STEEL = "e4dac0", "ece8dc", "a83a2e", "8a5640", "5f9c98", "33475a", "c29a44", "9a9c98"

# ---------------------------------------------------------------- big plain letters, made of a few flat pieces each: rows are 5 high, a stroke is 1 wide
_R = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
_L, _RR = _R(0, 0, 1, 5), _R(2, 0, 3, 5)
LETTERS = {
    "A": (3, [_L, _RR, _R(1, 4, 2, 5), _R(1, 2, 2, 3)]), "B": (3, [_L, _R(1, 4, 2.7, 5), _R(1, 2, 2.7, 3), _R(1, 0, 2.7, 1), _R(2, 1, 3, 2), _R(2, 3, 3, 4)]), "C": (3, [_L, _R(1, 4, 3, 5), _R(1, 0, 3, 1)]),
    "D": (3, [_L, _R(1, 4, 2.6, 5), _R(1, 0, 2.6, 1), _R(2, .7, 3, 4.3)]), "E": (3, [_L, _R(1, 4, 3, 5), _R(1, 2, 2.6, 3), _R(1, 0, 3, 1)]), "F": (3, [_L, _R(1, 4, 3, 5), _R(1, 2, 2.6, 3)]),
    "G": (3, [_L, _R(1, 4, 3, 5), _R(1, 0, 3, 1), _R(2, 1, 3, 2.6)]), "H": (3, [_L, _RR, _R(1, 2, 2, 3)]), "I": (1, [_L]), "K": (3.1, [_L, [(1, 1.9), (2, 3.1), (3.1, 5), (1.9, 5)], [(1.3, 2.6), (1.95, 0), (3.1, 0), (2.1, 3.2)]]),
    "L": (3, [_L, _R(1, 0, 3, 1)]), "M": (4, [_L, _R(3, 0, 4, 5), [(1, 3.4), (2, 1.8), (2, 3.6), (1, 5)], [(2, 1.8), (3, 3.4), (3, 5), (2, 3.6)]]), "N": (3.4, [_L, _R(2.4, 0, 3.4, 5), [(1, 3.4), (2.4, 0), (2.4, 1.6), (1, 5)]]),
    "O": (3, [_L, _RR, _R(1, 4, 2, 5), _R(1, 0, 2, 1)]), "P": (3, [_L, _R(1, 4, 3, 5), _R(2, 2, 3, 4), _R(1, 2, 2, 3)]), "R": (3, [_L, _R(1, 4, 3, 5), _R(2, 2.4, 3, 4), _R(1, 2, 2.6, 3), [(1.2, 2), (2, 0), (3.1, 0), (2.3, 2)]]),
    "S": (3, [_R(0, 4, 3, 5), _R(0, 2, 1, 4), _R(1, 2, 3, 3), _R(2, 1, 3, 2), _R(0, 0, 3, 1)]), "T": (3, [_R(0, 4, 3, 5), _R(1, 0, 2, 4)]), "U": (3, [_L, _RR, _R(1, 0, 2, 1)]),
    "W": (4, [_L, _R(3, 0, 4, 5), [(1, 0), (2, 1.6), (2, 3.4), (1, 1.7)], [(2, 1.6), (3, 0), (3, 1.7), (2, 3.4)]]), "Y": (3, [[(1, 0), (2, 0), (2, 2.4), (1, 2.4)], [(1, 2.2), (1.6, 2.6), (1, 5), (0, 5)], [(1.4, 2.6), (2, 2.2), (3, 5), (2, 5)]]),
    "Z": (3, [_R(0, 4, 3, 5), _R(0, 0, 3, 1), [(0, 1), (1.2, 1), (3, 4), (1.8, 4)]]), " ": (1.6, []), "&": (3, [_L, _R(1, 0, 3, 1), _R(1, 4, 2, 5), _R(1, 2, 3, 3)])}
def wide(words, gap=.8): return sum(LETTERS[c][0] + gap for c in words) - gap
def word(m, words, at, right, high, col, deep=0.0, out=.05, fit=0, layer="plain", tilt=None, up=(0, 1, 0)):
    """Letters `high` metres tall, the middle of the line's foot at `at`, running along `right` as somebody in front of them reads. deep = how thick (0 = painted on)."""
    right, up = unit(right), unit(up); n = np.cross(right, up); k = high / 5; w = wide(words) * k
    if fit and w > fit: k *= fit / w; w = fit
    x = -w / 2; o = V(*at) + n * out; t = m.tinted; m.tinted = 0
    for i, c in enumerate(words):
        lw, parts = LETTERS[c]; a = math.radians((tilt or {}).get(i, 0)); ca, sa = math.cos(a), math.sin(a)
        for p in parts:
            q = [(px * k * ca - py * k * sa + x, px * k * sa + py * k * ca) for px, py in p]; F = [o + right * u + up * v + n * deep for u, v in q]; m.quad(F, layer, col)
            if deep:
                B = [o + right * u + up * v for u, v in q]; m.quad(B[::-1], layer, mul(col, .6))
                for j in range(4): e = (j + 1) % 4; m.quad([F[e], F[j], B[j], B[e]], layer, mul(col, .7))
        x += (lw + .8) * k
    m.tinted = t
def stacked(m, words, at, right, high, col, step=1.25, **o):      # one letter under the other, the first on top
    for i, c in enumerate(words): word(m, c, V(*at) - V(0, i * high * step, 0), right, high, col, **o)
def post(m, x, z, h, r=.12, col=STEEL, layer="rustpaint", y=0): m.box((x, y, z), (r * 2, h, r * 2), layer, col, skip="tb")
def rail(m, a, b, r, col, layer="planks"):      # a square bar from a to b (three sides are enough for something thin)
    m.rod(a, b, r, r, 3, layer, col, smooth=False)
def stripes(m, c, r, h, n, cols, over=0.0):      # a round tent roof in stripes
    c = V(*c)
    for k in range(n):
        a, b = k * TAU / n, (k + 1) * TAU / n; P = lambda g, q, y: c + V(math.cos(g) * q, y, math.sin(g) * q); col = cols[k % len(cols)]
        m.tri([P(b, r, 0), P(a, r, 0), c + V(0, h, 0)], [(0, 0), (1, 0), (.5, -1)], "plaster", col); m.quad([P(b, r, -over), P(a, r, -over), P(a, r, 0), P(b, r, 0)], "plaster", mul(col, .85), both=True) if over else None

# ---------------------------------------------------------------- the toll plaza: over both roadways, the booths of our side pushed out of the way
def booth(m, x, z, y=0, turn=0, roll=0, col=TEAL, lit=True):
    with m.at((x, y, z), y=turn, z=roll):
        m.box((0, 0, 0), (1.25, 1.15, 2.5), "paintmetal", col, skip="t"); m.box((0, 1.15, 0), (1.12, 1.1, 2.36), "plain", "3a4446", skip="tb"); m.box((0, 2.25, 0), (1.7, .22, 3.0), "paintmetal", CREAM)
        for s, d in ((-1, "-x"), (1, "+x")): put(m, d, (s * .56, 1.2, 0), 2.2, .95, SIDEGL)
def island(m, x, long=9.0, y=.0):
    m.box((x, y, 0), (1.5, .28, long), "concrete", "aaa598"); m.box((x, y + .28, long / 2 - .55), (1.1, .85, .9), "concrete", "b4ae9e", taper=(.8, .7)); m.cell([(x - .5, y + .4, long / 2 - .02), (x + .5, y + .4, long / 2 - .02), (x + .42, y + 1.1, long / 2 - .2), (x - .42, y + 1.1, long / 2 - .2)], *HAZ)
@model(rays=40, far=7, rigid=True)
def toll_plaza(m):      # x = across the road, our lanes in the middle; nothing lower than 10.6 m over them, nothing on them
    m.tinted = 0; HI, D = 11.0, 5.2; X = [-12.4, -6.2, 0, 6.2, 12.4]; Y = [HI, HI + 1.9, HI, HI + 1.9, HI]
    for i in range(4):      # the high roof: a folded plate, one fold has lost its cover
        a, b, ya, yb = X[i], X[i + 1], Y[i], Y[i + 1]
        if i != 2: m.quad([(a, ya + .3, D), (b, yb + .3, D), (b, yb + .3, -D), (a, ya + .3, -D)], "corrugated", "c8bfa8"); m.quad([(a, ya, -D), (b, yb, -D), (b, yb, D), (a, ya, D)], "plaster", "a8a08c")
        else: [rail(m, (a, ya + .15, z), (b, yb + .15, z), .13, "7a5a48", "rust") for z in (-2.6, 0, 2.6)]; m.quad([(a, ya + .3, D), (a + 2.0, ya + .92, D), (a + 1.2, ya + .67, D - 3.4), (a, ya + .3, D - 4.6)], "corrugated", "a89a84", both=True)
        for s in (-1, 1): p = [(a, ya - .1, s * D), (b, yb - .1, s * D), (b, yb + .75, s * D), (a, ya + .75, s * D)]; m.quad(p if s > 0 else p[::-1], "paintmetal", RED if i != 2 else mul(RED, .75)); m.quad((p if s > 0 else p[::-1])[::-1], "paintmetal", "7a4438")
    for s in (-1, 1):      # its raked legs, on the two islands that are left
        for z in (-3.6, 3.6): m.rod((s * 12.9, .2, z), (s * 12.0, HI + .2, z), .34, .22, 6, "paintmetal", CREAM); m.rod((s * 12.9, .2, z), (s * 9.4, HI + 1.0, z), .16, .12, 5, "paintmetal", CREAM)
        island(m, s * 12.9, 11.0)
    word(m, "TOLL", (0, HI + 2.5, D - .2), (1, 0, 0), 2.7, "c8402e", .35, tilt={3: -13}); [rail(m, (x, HI + .6, D - .3), (x, HI + 3.4, D - .3), .07, "6a5a4c", "rust") for x in (-3.9, -1.3, 1.3, 3.9)]
    for x, on in ((-9.0, 0), (-3.1, 1), (9.0, 1)):      # a dead signal for each lane
        m.box((x, HI - .25, D - .1), (1.15, 1.15, .25), "plain", "24262a"); c = "6a2a22" if on else "3a4a3a"
        for s in (-1, 1): e = V(.32, .32 * s, 0); f = V(-.07 * s, .07, 0); o = V(x, HI + .32, D + .17 - .1); m.quad([o - e - f, o + e - f, o + e + f, o - e + f][::1 if s > 0 else 1], "plain", c, both=True)
    # the low roof: a short one on the right, the long one over the other roadway, with its booths still standing and its lanes full
    for a, b in ((12.6, 16.6), (-41.0, -12.6)):
        w = b - a; c = (a + b) / 2; m.box((c, 5.3, 0), (w, .3, 8.0), "plaster", "b4ac98", skip="t"); m.quad([(a + .3, 5.95, 3.7), (b - .3, 5.95, 3.7), (b - .3, 5.95, -3.7), (a + .3, 5.95, -3.7)], "plaster", "9a9482"); [m.box((c, 5.05, s * 4.0), (w + .1, .8, .16), "paintmetal", TEAL) for s in (-1, 1)]
        [m.box((c, 5.85, s * 4.0), (w + .1, .14, .2), "paintmetal", CREAM) for s in (-1, 1)]
    for x in (-19.6, -26.3, -33.7, -40.2): island(m, x); booth(m, x, .6, .28); [post(m, x, z, 5.1, .13, CREAM, "paintmetal", .28) for z in (-3.3, 3.3)]
    post(m, 16.2, 3.4, 5.3, .14, CREAM, "paintmetal"); post(m, 16.2, -3.4, 5.3, .14, CREAM, "paintmetal"); post(m, -14.4, 3.4, 5.3, .14, CREAM, "paintmetal")
    booth(m, 14.9, -1.4, .72, turn=24, roll=-84, col="c8a24a"); booth(m, -16.4, 5.8, .0, turn=-38, col="c8a24a")      # ours: thrown aside
    for x, z, s in ((11.2, 5.9, 1.0), (13.8, 6.6, .75), (-11.3, -4.8, 1.1)): m.rock((x, 0, z), (s * 1.5, s, s * 1.3), "concrete", "a8a294", 0, seed=int(x * 7) % 97, flat=.9)
    for x, z, a in ((12.9, 1.8, 38), (-22.9, 1.0, 12), (-30.2, 1.0, 71)):      # broken arms
        with m.at((x, 1.35, z), z=a): [m.box((.45 + k * .9, 0, 0), (.9, .14, .06), "plain", "b8382c" if k % 2 else WHITE) for k in range(3 if x < 0 else 2)]

# ---------------------------------------------------------------- casinos: white and gold, old brick, dark glass
def gull(m, c, s, col, n=(0, 0, 1)):      # a bird out of four flat pieces
    c = V(*c); n = unit(n); r = unit(np.cross(V(0, 1, 0), n)); u = V(0, 1, 0); P = lambda x, y: c + r * x * s + u * y * s
    for k in (-1, 1): m.quad([P(0, 0), P(k * 1.4, 1.0), P(k * 1.3, 1.45), P(0, .7)][::k], "plain", col, both=True); m.quad([P(k * 1.4, 1.0), P(k * 3.1, .45), P(k * 1.3, 1.45), P(k * 1.35, 1.3)][::k], "plain", col, both=True)
@model(rays=32, far=16, rigid=True)
def casino_gull(m):      # LUCKY GULL: two white slabs and a gold crown
    m.tinted = 0
    m.box((13, 0, 0), (26, 8.5, 54), "plaster", "d8d0bc", dark=.75, top="plain", topc="6a655c"); m.box((-.2, 6.3, 0), (.7, 1.5, 54.4), "paintmetal", GOLD); [put(m, "-x", (0, .2, z), 6.0, 4.6, SHOP) for z in (-21, -14, 14, 21)]
    m.box((-4.2, 4.6, 0), (9, 1.3, 17), "paintmetal", GOLD, topc="8a7a5a"); [post(m, x, z, 4.6, .4, CREAM, "plaster") for x in (-7.6,) for z in (-6.5, 0, 6.5)]
    m.box((17, 8.5, -10), (13, 47, 34), "fac_bands", "b4b2aa", top="plain", topc="6a655c", dark=.85); m.box((19, 8.5, 15), (17, 38, 16), "fac_bands", "aeaca4", top="plain", topc="6a655c", dark=.85)
    m.box((17, 55.5, -10), (13.8, 5.6, 34.8), "paintmetal", GOLD); m.box((19, 46.5, 15), (17.8, 1.6, 16.8), "paintmetal", GOLD)
    word(m, "LUCKY GULL", (10.1, 56.6, -10), (0, 0, 1), 3.4, WHITE, out=.3, fit=32); word(m, "LUCKY", (17, 58.4, 7.4), (1, 0, 0), 2.1, WHITE, out=.25, fit=12.4); word(m, "GULL", (17, 55.9, 7.4), (1, 0, 0), 2.1, WHITE, out=.25, fit=10); word(m, "LUCKY GULL", (17, 57.2, -27.4), (-1, 0, 0), 2.2, WHITE, out=.25, fit=12.4)
    m.box((-8.5, 0, 23), (1.2, 13, 2.2), "paintmetal", GOLD); gull(m, (-8.5, 13.4, 23), 1.7, WHITE)
@model(rays=32, far=16, rigid=True)
def casino_crown(m):      # SEA CROWN: old brick, stepped, under a green dome
    m.tinted = 0
    m.box((13, 0, 0), (26, 10, 44), "fac_brick", "a08c78", dark=.75, top="plain", topc="5f5a52"); m.box((-.2, 0, 0), (1.2, 5.6, 44.4), "concrete", "b4a890"); [put(m, "-x", (-.82, .3, -18 + k * 7.2), 5.4, 4.0, SHOP if k % 2 else ROLL) for k in range(6)]
    for z, s, h in ((-13, 14, 27), (13, 14, 27), (0, 17, 38)): m.box((15, 10, z), (17, h - 10 if z else h, s), "fac_brick", "a68e78", dark=.85, top="plain", topc="5f5a52"); m.box((15, h if z else h + 10, z), (17.8, 1.0, s + .8), "plaster", "d4c8ac")
    m.box((15, 49, 0), (11, 7, 11), "fac_brick", "a68e78", top="plain", topc="5f5a52"); m.lathe([(6.4, 56), (6.6, 57), (5.6, 60.5), (3.4, 63.2), (.7, 64.6), (.5, 66.6), (0, 69)], 10, "rustpaint", "6f9c88", (15, 0, 0))
    for x, z in ((8.4, -6.6), (21.6, -6.6), (8.4, 6.6), (21.6, 6.6)): m.lathe([(1.5, 49), (1.5, 52), (0, 54.4)], 6, "rustpaint", "6f9c88", (x, 0, z))
    word(m, "SEA CROWN", (5.9, 43.2, 0), (0, 0, 1), 2.6, "d8b45c", out=.25, fit=15.6); m.box((.6, 12, 21), (2.0, 21, .7), "paintmetal", NAVY); [stacked(m, "SEACROWN", (.6, 30.2, 21 + s * .36), (s, 0, 0), 1.7, "e0c070", fit=1.5) for s in (-1, 1)]
@model(rays=32, far=16, rigid=True)
def casino_moon(m):      # MOONTIDE: dark glass, cut at a slant
    m.tinted = 0
    m.box((13, 0, 0), (26, 9.5, 50), "concrete", "7c7f84", dark=.75, top="plain", topc="55565a"); m.box((-.3, 0, 0), (.8, 5.2, 50.2), "plain", "2a2f38")
    for k in range(3): m.box((-.5, 5.6 + k * 1.15, 0), (.5, .55, 50.4), "paintmetal", ("d8703a", "c84a5a", "7a4a8a")[k])
    a, b, h0, h1 = 8.0, 23.0, 72.0, 52.0; z0, z1 = -15.0, 15.0; P = lambda x, y, z: V(x, y, z); G = "fac_dark"; c = "9aa0ac"
    m.quad([P(a, 9.5, z0), P(a, 9.5, z1), P(a, h1, z1), P(a, h0, z0)], G, c); m.quad([P(b, 9.5, z1), P(b, 9.5, z0), P(b, h0, z0), P(b, h1, z1)], G, c); m.quad([P(a, 9.5, z1), P(b, 9.5, z1), P(b, h1, z1), P(a, h1, z1)], G, c); m.quad([P(b, 9.5, z0), P(a, 9.5, z0), P(a, h0, z0), P(b, h0, z0)], G, c); m.quad([P(a, h1, z1), P(b, h1, z1), P(b, h0, z0), P(a, h0, z0)], "plain", "3a3f48")
    m.quad([P(a - .1, h1 - 1.6, z1), P(a - .1, h1 + .4, z1), P(a - .1, h0 + .4, z0), P(a - .1, h0 - 1.6, z0)][::-1], "paintmetal", "d8703a"); m.quad([P(a, h1 - 1.6, z1 + .1), P(b, h1 - 1.6, z1 + .1), P(b, h1 + .4, z1 + .1), P(a, h1 + .4, z1 + .1)], "paintmetal", "d8703a")
    word(m, "MOONTIDE", (a - .1, 41, 1), (0, 0, 1), 3.6, "f0e8d0", out=.25, fit=26); [stacked(m, "MOONTIDE", (15.5, 47.4, z1 + .1), (1, 0, 0), 3.0, "f0e8d0")]
    ring = lambda r, x0, a0, a1, n: [(x0 + math.cos(a0 + (a1 - a0) * k / n) * r, math.sin(a0 + (a1 - a0) * k / n) * r) for k in range(n + 1)]; O = ring(4.4, 0, .85, TAU - .85, 12); I = ring(3.8, 1.8, 1.05, TAU - 1.05, 12); mx, my = 15.5, h0 + 5.6
    for k in range(12): m.quad([(mx + q[0], my + q[1], z0 + 1.0) for q in (O[k], O[k + 1], I[k + 1], I[k])], "plain", "ece4c4", both=True)
    m.box((mx - 3.4, h0 - 1, z0 + 1.0), (.4, 6, .4), "rust", "6a625a")
@model(rays=24, far=9, rigid=True)
def casino_back(m):      # what stands behind those: a pair of plain slabs, no name
    m.tinted = 1
    m.box((8, 0, -9), (13, 50, 30), "fac_bands", "b4b2aa", top="plain", topc="6a655c", dark=.85); m.box((20, 0, 12), (14, 64, 24), "fac_brick", "a8957f", top="plain", topc="5f5a52", dark=.85)
    m.box((8, 50, -9), (13.8, 2.2, 30.8), "plaster", "d4c8ac"); m.box((20, 64, 12), (9, 5, 12), "plaster", "bdb29a", top="plain", topc="5f5a52")

# ---------------------------------------------------------------- the boardwalk and what stands on it. Front (-x) to the road, the sea behind (+x)
@model(rays=32)
def boardwalk(m):      # 12 m of deck: whole, with a hole in it, and with a lamp and a bench
    m.tinted = 0; W, H = 2.7, .85; c = "b0a08a"
    m.box((-W, 0, 0), (.14, H - .02, 12), "planks", "85765f", skip="tb"); m.box((W, 0, 0), (.14, H - .02, 12), "planks", "85765f", skip="tb"); [post(m, W - .1, z, 1.95, .08, "a8987e", "planks", 0) for z in (-5.9, -2.0, 2.0)]
    m.variant = 1; m.quad([(-W, H, 6), (W, H, 6), (W, H, -6), (-W, H, -6)], "planks", c); [rail(m, (W - .1, y, -6), (W - .1, y, 6), .07, "b8a88e") for y in (1.42, 1.9)]
    m.variant = 2; m.quad([(-W, H, 6), (W, H, 6), (W, H, 1.8), (-W, H, 1.8)], "planks", c); m.quad([(-W, H, -1.0), (W, H, -1.0), (W, H, -6), (-W, H, -6)], "planks", mul(c, .93)); m.quad([(-W, .1, 1.8), (W, .1, 1.8), (W, .1, -1.0), (-W, .1, -1.0)], "plain", "3a332a")
    m.box((-.6, .35, 1.2), (4.2, .07, .26), "planks", "9a8a72", y=14, z=9); m.box((.9, .5, -.3), (3.4, .07, .26), "planks", "a8987e", y=-20, z=-12); rail(m, (W - .1, 1.9, -6), (W - .1, 1.9, -2), .07, "b8a88e"); rail(m, (W - .1, 1.9, -2), (W + .2, .6, 1.4), .07, "b8a88e"); rail(m, (W - .1, 1.9, 2.2), (W - .1, 1.9, 6), .07, "b8a88e")
    m.variant = 3; m.quad([(-W, H, 6), (W, H, 6), (W, H, -6), (-W, H, -6)], "planks", mul(c, 1.05)); [rail(m, (W - .1, y, -6), (W - .1, y, 6), .07, "b8a88e") for y in (1.42, 1.9)]
    m.rod((-2.3, H, -3), (-2.3, H + 4.2, -3), .11, .07, 5, "plain", "2f4a48"); [m.rod((-2.3, H + 4.0, -3), (-2.3 + s * .62, H + 4.25, -3), .04, .04, 3, "plain", "2f4a48") for s in (-1, 1)]; [m.lathe([(0, 0), (.24, .12), (.26, .32), (0, .52)], 6, "plain", "e4dcc4", (-2.3 + s * .62, H + 4.25, -3)) for s in (-1, 1)]
    m.box((1.7, H + .4, 2.4), (.5, .07, 2.2), "planks", "7a8a84"); m.box((1.98, H + .55, 2.4), (.07, .55, 2.2), "planks", "7a8a84"); [m.box((1.7, H, 2.4 + s * .9), (.46, .4, .08), "plain", "3a3f40") for s in (-1, 1)]
@model(rays=36, far=3)
def boardwalk_shops(m):      # four shut shops on the boards
    m.tinted = 0; S = [(-9.2, 5.6, 4.1, "d88a7a", "TAFFY", TEAL, WHITE, 0), (-3.2, 6.0, 5.2, "7fb0ac", "ARCADE", "c84a3a", "f0d890", 1), (3.0, 6.0, 4.4, "e0c878", "PIZZA", "b8382c", WHITE, 0), (9.1, 5.8, 3.9, "c8a8b8", "PALM READER", NAVY, "e8d8a8", 1)]
    for z, w, h, c, says, fascia, ink, k in S:
        m.box((3.6, 0, z), (7.0, h, w), "siding", c, dark=.7, top="roof", topc="6a655e"); m.box((-.05, h - .3, z), (.5, 1.5, w + .1), "paintmetal", fascia); word(m, says, (-.3, h - .02, z), (0, 0, 1), .95, ink, fit=w - .8)
        put(m, "-x", (.1, .1, z - w * .2 * (1 if k else -1)), w * .5, h * .62, ROLL); put(m, "-x", (.1, .1, z + w * .28 * (1 if k else -1)), 1.1, 2.3, DOOR if k else WINX)
        n = 5
        for j in range(n):      # the awning, striped, one of them hanging down
            a = z - w / 2 + .15 + (w - .3) * j / n; b = a + (w - .3) / n; drop = .95 if not (k and says == "ARCADE" and j > 2) else 2.0; o = -1.5 if drop < 1 else -.5
            m.quad([(o, h - .3 - drop, a), (o, h - .3 - drop, b), (.05, h - .3, b), (.05, h - .3, a)], "plaster", (fascia if j % 2 else WHITE), both=True)
    m.box((-2.4, 0, 6.2), (.5, 1.1, 1.6), "planks", "8a7a62", y=20, z=70); m.box((-1.6, 0, -6.0), (.9, 1.0, .9), "paintmetal", "6a7a70", y=15); word(m, "CLOSED", (.02, 1.4, 3.6), (0, 0, 1), .5, "8a2a20", out=.12, fit=2.4, tilt={0: 4, 3: -5})
@model(rays=20)
def dune_fence(m):      # 8 m of slatted fence, half blown down
    r = random.Random(5); m.tinted = 0
    for k in range(17):
        z = -3.95 + k * .49; h = r.uniform(1.0, 1.25); lean = r.uniform(-.05, .05) + (.5 if 9 < k < 13 else 0); a = V(0, -.2, z); b = V(lean, h * (1 if lean < .4 else .8), z + r.uniform(-.05, .05)); e = V(0, 0, .05); m.quad([a - e, a + e, b + e, b - e], "planks", mul("a8886c", r.uniform(.8, 1.15)), both=True)
    for y in (.35, .85): m.rod((0, y, -4), (.05, y, .4), .012, .012, 3, "plain", "7a7468"); m.rod((.05, y, .4), (0, y, 4), .012, .012, 3, "plain", "7a7468")
@model(rays=40, far=9, rigid=True)
def pier(m):      # 92 m out over the water: a hall at the shore, a round tent, the wheel, and the end of it gone
    m.tinted = 0; Y, B = 1.5, 10.0; m.quad([(0, Y, B), (78, Y, B), (78, Y, -B), (0, Y, -B)], "planks", "9c8e78")
    for s in (-1, 1): m.box((39, Y - .7, s * B), (78, .75, .3), "planks", "7a6c58", skip="b"); [m.box((4 + k * 8.2, -7, s * (B - 1)), (.55, 8.4, .55), "planks", "5f5446", skip="tb") for k in range(10)]; [rail(m, (31, Y + 1.05, s * (B - .3)), (78, Y + 1.05, s * (B - .3)), .06, "c8c0ac")]; [post(m, 31 + k * 7.8, s * (B - .3), 1.1, .07, "c8c0ac", "planks", Y) for k in range(7)]
    m.box((-3.4, 0, 0), (6.6, .86, 26), "planks", "8a7b64", topc="b0a08a"); m.box((-.4, .86, 0), (1.0, .34, 12), "planks", "a09078"); m.box((0, Y - .8, 0), (.3, .8, 20), "planks", "7a6c58"); m.quad([(78, Y, B), (90, Y - 5.4, B - 1), (90, Y - 4.0, -B + 2), (78, Y, -B)], "planks", "84765f", both=True); [m.box((86 + k * 5, -7, -6 + k * 7), (.55, 6.4 + k, .55), "planks", "5f5446", z=6 - k * 9, skip="b") for k in range(2)]
    # the hall: a round roof behind a painted front
    N = 8; R = 8.6; A = [(-R + 2 * R * k / N, Y + 5.0 + math.sin(math.pi * k / N) * 4.2) for k in range(N + 1)]
    for s in (-1, 1): m.box((17, Y, s * R), (25, 5.0, .3), "siding", "b8c4bc", skip="t", dark=.75); windows(m, "+z" if s > 0 else "-z", s * (R + .16), 6, 28, Y + 1.6, 6, 2.0, 2.0, (WINX, WINB, WIN))
    for k in range(N): (z0, y0), (z1, y1) = A[k], A[k + 1]; m.quad([(4.5, y0, z0), (4.5, y1, z1), (29.5, y1, z1), (29.5, y0, z0)], "corrugated", "8a9a94" if k % 2 else "7e8e8a")
    for x, d in ((29.5, 1),): m.box((x, Y, 0), (.3, 5.0, 2 * R), "siding", "b0bcb4", skip="t"); [m.tri([(x, A[k][1], A[k][0]), (x, A[k + 1][1], A[k + 1][0]), (x, Y + 5, 0)][::-1], [(0, 0), (1, 0), (.5, 1)], "siding", "b0bcb4") for k in range(N)]
    m.box((3.4, Y, 0), (1.6, 7.4, 20), "plaster", "e0d2ae", dark=.75); m.box((3.2, Y + 7.4, 0), (1.5, 3.8, 11), "plaster", "e0d2ae"); [m.box((3.2, Y + a, 0), (1.9, .5, w), "paintmetal", TEAL) for a, w in ((7.1, 20.4), (11.1, 11.4))]
    word(m, "PIER", (2.4, Y + 7.9, 0), (0, 0, 1), 2.9, "c8402e", .3); [put(m, "-x", (2.6, Y + .1, z), 4.2, 4.4, ROLL) for z in (-3.0, 3.0)]; [put(m, "-x", (2.6, Y + 1.4, z), 2.0, 2.4, POST) for z in (-7.8, 7.8)]
    for s in (-1, 1): m.box((3.0, Y, s * 10.4), (3.4, 11.5, 3.4), "plaster", "d8c8a4", dark=.75); m.lathe([(2.6, 0), (1.9, 1.6), (.35, 4.4), (0, 6.0)], 8, "rustpaint", RED, (3.0, Y + 11.5, s * 10.4))
    stripes(m, (40, Y + 4.2, 1.5), 5.6, 3.4, 12, (RED, WHITE), .7); [post(m, 40 + math.cos(a) * 5.0, 1.5 + math.sin(a) * 5.0, 4.2, .12, GOLD, "plain", Y) for a in [k * TAU / 6 for k in range(6)]]; m.rod((40, Y, 1.5), (40, Y + 7, 1.5), .7, .5, 6, "paintmetal", TEAL)
    # the wheel: its axle runs along the road, so it is seen round from the car
    c = V(62, Y + 21.0, 0); R = 17.5; n = 20; P = lambda k, r, z: c + V(math.cos(k * TAU / n) * r, math.sin(k * TAU / n) * r, z); W = "d8d4c8"
    for z in (-1.5, 1.5):
        for k in range(n): m.rod(P(k, R, z), P(k + 1, R, z), .16, .16, 3, "plain", W, smooth=False); m.rod(P(k, 1.2, z), P(k, R, z), .09, .07, 3, "plain", mul(W, .92), smooth=False) if k % 2 == 0 or z > 0 else None
        for k in range(0, n, 2): m.rod(P(k, R * .58, z), P(k + 2, R * .58, z), .08, .08, 3, "plain", mul(W, .9), smooth=False)
        for s in (-1, 1): m.rod((62 + s * 9.5, Y, z * 2.6), tuple(c + V(0, 0, z * 1.5)), .38, .26, 5, "paintmetal", CREAM)
    m.rod(tuple(c + V(0, 0, -2.6)), tuple(c + V(0, 0, 2.6)), 1.1, 1.1, 8, "paintmetal", RED, caps=2)
    for k in range(n):
        if k in (3, 8, 9, 15): continue      # some are gone
        q = P(k, R, 0) + V(0, -.5, 0); col = (RED, "e0b84a", TEAL, WHITE)[k % 4]; m.box((q[0], q[1] - 2.3, 0), (1.9, 1.15, 2.4), "paintmetal", col, skip="t"); m.box((q[0], q[1] - .25, 0), (2.1, .25, 2.6), "paintmetal", mul(col, .85)); m.rod((q[0], q[1] - 1.2, -1.1), (q[0], q[1], -1.1), .05, .05, 3, "plain", W); m.rod((q[0], q[1] - 1.2, 1.1), (q[0], q[1], 1.1), .05, .05, 3, "plain", W)
    m.box((55.5, Y, -7.0), (1.9, 1.15, 2.4), "paintmetal", "e0b84a", y=30, z=62); m.box((62, Y, 0), (9, 1.0, 5.5), "planks", "a8987e"); m.box((71.5, Y, 6.6), (3, 2.8, 3), "siding", "c8b8a0", top="roof", topc="7a6a5c")

# ---------------------------------------------------------------- sights: a lighthouse, a wooden elephant, a fire tower
@model(rays=36, far=8, rigid=True)
def lighthouse(m):
    m.tinted = 0; n = 12; P = [(0, 5.0), (7, 4.35), (13, 3.85), (20, 3.4), (26.5, 3.05), (33, 2.8)]; C = [WHITE, "9c4434", WHITE, "9c4434", WHITE]
    for i in range(5): m.lathe([(P[i][1], P[i][0]), (P[i + 1][1], P[i + 1][0])], n, "brick" if i % 2 == 0 else "concrete", C[i])
    m.lathe([(2.8, 32.4), (4.0, 33.4), (4.0, 33.8), (0, 33.85)], n, "concrete", "4a4a4a"); m.lathe([(1.95, 33.8), (1.95, 36.6)], 8, "plain", "2f4448"); m.lathe([(2.5, 36.6), (2.1, 37.6), (.4, 39.2), (.12, 41)], 8, "rustpaint", "4a4440"); m.lathe([(.8, 34.2), (.95, 35.2), (.8, 36.2)], 6, "plain", "c8c49a")
    for k in range(8): a, b = k * TAU / 8, (k + 1) * TAU / 8; m.rod((math.cos(a) * 3.9, 33.8, math.sin(a) * 3.9), (math.cos(a) * 3.9, 35.0, math.sin(a) * 3.9), .05, .05, 3, "plain", "3a3a3a"); m.rod((math.cos(a) * 3.9, 35.0, math.sin(a) * 3.9), (math.cos(b) * 3.9, 35.0, math.sin(b) * 3.9), .05, .05, 3, "plain", "3a3a3a"); m.rod((math.cos(a) * 1.98, 33.8, math.sin(a) * 1.98), (math.cos(a) * 1.98, 36.6, math.sin(a) * 1.98), .07, .07, 3, "plain", "3a3a3a")
    for k, y in enumerate((5, 12, 19, 26)): r = np.interp(y + .9, [p[0] for p in P], [p[1] for p in P]); put(m, "-x" if k % 2 else "+z", (-r + .05, y, 0) if k % 2 else (0, y, r - .05), 1.0, 1.8, WINB, out=.1)
    m.box((1, 0, 11.5), (9, 4.2, 8), "siding", "e4dfd0", skip="t", dark=.8); m.gable((1, 4.2, 11.5), (9, 0, 8), .6, .8, "roof", "8a4436", "siding", "e4dfd0", axis="x"); put(m, "-x", (-3.5, .1, 11.5), 1.1, 2.2, DOOR); [put(m, "-x", (-3.5, 1.1, 11.5 + s * 2.5), 1.2, 1.5, WINX) for s in (-1, 1)]; windows(m, "+z", 15.5, -2.4, 4.4, 1.1, 3, 1.1, 1.5); m.box((2.5, 6, 13), (.8, 3.4, .8), "brick", "9a5a48"); m.box((0, 0, 6.6), (2.4, 2.8, 3), "siding", "e4dfd0", top="roof", topc="8a4436")
def skin(m, c, s, col, sub=2, seed=1, squash=None):      # a wooden belly: a ball of boards, painted once
    v, fa = ico(sub); v = v * np.array(s) / 2
    if squash: v = np.array([squash(p) for p in v])
    r = random.Random(seed); T = {}
    def paint(p, n):
        k = (int(math.floor(p[1] / .55)), int(math.floor(p[2] / 2.6))); T.setdefault(k, r.uniform(.78, 1.1)); return mul(col, T[k])
    m.mesh(v + np.array(c), fa, "planks", col, .35, t=2.0, cf=paint)
@model(rays=36, far=6, rigid=True)
def elephant(m):      # a circus elephant built of boards, as tall as a house: trunk up, one foot on a drum, a striped pavilion on its back. Its head is toward -z ... +z sees its side
    m.tinted = 0; c = "a8b0b8"; d = "98a0aa"; L = []
    skin(m, (0, 8.0, .8), (7.4, 7.6, 11.4), c, 2, 3, lambda p: V(p[0], p[1] - (.7 if p[1] > 0 else 0) * (1 - (p[2] / 6) ** 2), p[2]))
    with m.at((0, 10.3, -6.6), x=-10): skin(m, (0, 0, 0), (5.2, 5.6, 5.0), c, 2, 5)
    for x, z, lift in ((-2.1, 4.2, 0), (2.1, 4.2, 0), (2.1, -2.6, 0), (-2.1, -3.0, 2.0)):
        q = [(1.55, lift), (1.35, lift + 1.0), (1.45, 4.4), (1.9, 6.6)]; m.lathe(q, 9, "planks", d, (x, 0, z)); [m.box((x + math.cos(a) * 1.4, lift, z + math.sin(a) * 1.4), (.5, .55, .5), "plain", "d8d0bc", y=-math.degrees(a)) for a in (-2.4, -1.57, -.74)]
    m.lathe([(2.5, 0), (2.3, 1.9), (0, 2.0)], 12, "paintmetal", "c8a040", (-2.1, 0, -3.0)); m.lathe([(2.56, .25), (2.5, .7)], 12, "paintmetal", RED, (-2.1, 0, -3.0)); m.lathe([(2.42, 1.25), (2.38, 1.65)], 12, "paintmetal", RED, (-2.1, 0, -3.0))
    T = [(0, 9.6, -8.8), (0, 8.2, -10.6), (0, 8.4, -12.4), (0, 10.2, -13.6), (0, 12.4, -13.3), (0, 13.8, -12.4)]; R = [1.05, .9, .78, .68, .58, .5]
    for i in range(5): m.rod(T[i], T[i + 1], R[i], R[i + 1], 7, "planks", mul(c, .95 + .05 * (i % 2)), caps=i == 4)
    for s in (-1, 1):
        m.path([(s * 1.3, 9.0, -8.6), (s * 1.7, 8.0, -10.2), (s * 1.5, 8.2, -11.6)], .34, .1, 5, "plain", "e8e0c8")
        E = [(0, 1.6), (-1.2, 2.3), (-3.0, 1.8), (-3.6, -.2), (-2.6, -2.3), (-1.0, -2.4), (0, -.9)]      # an ear, standing off
        with m.at((s * 2.2, 10.8, -6.2), y=s * 38): p = [V(0, y, -x * 1.0) for x, y in E]; mid = V(s * .35, 0, 1.7); [m.tri([mid, p[k], p[(k + 1) % 7]][:: -s], [(0, 0), (1, 0), (1, 1)], "planks", mul(d, .92 + .06 * (k % 2))) for k in range(7)]; [m.tri([mid - V(s * .3, 0, 0), p[k], p[(k + 1) % 7]][:: s], [(0, 0), (1, 0), (1, 1)], "planks", "b88a86") for k in range(7)]
        m.box((s * 2.3, 11.3, -8.3), (.3, .55, .5), "plain", "2a2624", y=s * 14)
        m.box((s * 3.78, 6.0, .9), (.2, 4.6, 5.6), "plaster", "b89438", z=s * 6); m.box((s * 3.86, 5.7, .9), (.2, .7, 5.9), "plaster", RED, z=s * 6); [m.box((s * 3.9, 7.4, .9 + k * 1.8), (.15, 1.2, 1.0), "plain", "33302c", z=s * 6) for k in (-1, 0, 1)]
    m.box((0, 10.9, .9), (5.8, .5, 5.8), "planks", "b89438"); m.box((0, 11.4, .9), (4.6, .25, 4.6), "planks", CREAM); [post(m, a * 2.0, .9 + b * 2.0, 3.0, .12, CREAM, "plain", 11.6) for a in (-1, 1) for b in (-1, 1)]; [rail(m, (a * 2.0, 12.5, -1.1), (a * 2.0, 12.5, 2.9), .07, CREAM) for a in (-1, 1)]; [rail(m, (-2.0, 12.5, .9 + b * 2.0), (2.0, 12.5, .9 + b * 2.0), .07, CREAM) for b in (-1, 1)]
    stripes(m, (0, 14.6, .9), 3.3, 2.5, 12, (TEAL, WHITE), .6); m.rod((0, 17.0, .9), (0, 19.0, .9), .07, .05, 4, "plain", "4a4a48"); m.tri([(0, 19.0, .9), (0, 18.1, .9), (0, 18.6, 2.6)], [(0, 0), (1, 0), (.5, 1)], "plaster", RED); m.tri([(0, 18.1, .9), (0, 19.0, .9), (0, 18.6, 2.6)], [(0, 0), (1, 0), (.5, 1)], "plaster", RED)
    put(m, "+z", (2.1, .1, 5.75), 1.1, 2.2, DOOR); [m.box((x, y, z), (.9, .8, .2), "plain", "332c26", y=ry) for x, y, z, ry in ((-3.55, 7.0, 4.2, 70), (1.2, 9.2, 6.0, 8), (-2.9, 9.6, -2.2, 80))]; m.path([(0, 8.8, 6.4), (.2, 7.0, 7.4), (.1, 5.2, 7.2)], .2, .12, 4, "planks", d)
@model(rays=24, leaf=True)
def fire_tower(m):      # four legs of angle iron, stairs that turn and turn, a cabin on top
    m.tinted = 0; c = "a8aca8"; Y = [0, 7, 14, 21]; W = [3.0, 2.45, 1.95, 1.5]
    for i in range(3):
        for a in range(4):
            g = a * math.pi / 2 + math.pi / 4; p = lambda w, y, q: V(math.cos(q) * w * 1.41, y, math.sin(q) * w * 1.41); h = g + math.pi / 2; P = [p(W[i], Y[i], g), p(W[i], Y[i], h), p(W[i + 1], Y[i + 1], h), p(W[i + 1], Y[i + 1], g)]; nn = unit(np.cross(P[1] - P[0], P[3] - P[0])); m.quad(P, "lattice", c, [(0, 1), (1, 1), (1, 0), (0, 0)], [nn] * 4); m.rod(P[0], P[3], .1, .1, 4, "rustpaint", c if i < 2 else "b84a3a")
    for k in range(6): y = k * 3.5; s = 1 if k % 2 else -1; w = np.interp(y, Y, W) - .5; m.quad([(-.45, y, -s * w), (.45, y, -s * w), (.45, y + 3.5, s * w), (-.45, y + 3.5, s * w)], "planks", "8a8478", both=True)
    m.box((0, 21, 0), (3.9, .2, 3.9), "planks", "8a8478"); m.box((0, 21.2, 0), (3.3, 1.1, 3.3), "siding", "b84a3a", skip="t"); m.box((0, 22.3, 0), (3.2, 1.2, 3.2), "plain", "39464a", skip="tb"); [put(m, d, at, 3.0, 1.15, SIDEGL) for d, at in (("-x", (-1.62, 22.3, 0)), ("+x", (1.62, 22.3, 0)), ("+z", (0, 22.3, 1.62)), ("-z", (0, 22.3, -1.62)))]
    for k in range(4): a = k * math.pi / 2 + math.pi / 4; q = lambda g: V(math.cos(g) * 2.9, 23.5, math.sin(g) * 2.9); m.tri([q(a + math.pi / 2), q(a), (0, 25.0, 0)], [(0, 0), (1, 0), (.5, -1)], "corrugated", "9a3f32")
    m.rod((0, 25, 0), (0, 28.5, 0), .05, .03, 4, "plain", c); m.box((4.2, 0, 2.2), (3, 2.6, 3.6), "siding", "6f7a62", top="roof", topc="5a5650")

# ---------------------------------------------------------------- the pines and the marsh
def crooked(m, pts, r, tufts, size, seed):      # a pitch pine: a bent trunk, arms at odd heights, a tuft of needles at the end of each
    q = random.Random(seed); m.tinted = 0
    m.path(pts, r, r * .3, 4, "bark", "7c6a5a")
    top = V(*pts[-1])
    for k in range(tufts):
        t = k / max(1, tufts - 1); y = 2.6 + (top[1] - 2.4) * t ** .8; a = k * 2.4 + q.uniform(-.5, .5); R = (2.15 - 1.45 * t) * q.uniform(.6, 1.15) if k < tufts - 1 else .1; b = V(np.interp(y, [p[1] for p in pts], [p[0] for p in pts]), y, np.interp(y, [p[1] for p in pts], [p[2] for p in pts])); d = V(math.cos(a), 0, math.sin(a)); c = b + d * R + V(0, .5, 0); s = size * q.uniform(.8, 1.15)
        if k % 3 == 0: m.tinted = 0; m.rod(tuple(b), tuple(c), .075, .035, 3, "bark", "6e5e50"); m.tinted = 1
        m.tinted = 1
        for g in ((a, a + 1.5) if k % 2 else (a,)): m.card(c - V(0, s * .42, 0), (math.cos(g) * s, q.uniform(-.25, .25) * s, math.sin(g) * s), d * .3 * s + V(0, s * .88, 0), "pine", "ffffff", lambda p: dome(p, tuple(b - V(0, .8, 0)), .7), dark=.55)
@model(rays=18, leaf=True, thin="pitch_pine_far")
def pitch_pine(m): crooked(m, [(0, -.3, 0), (.5, 2.6, .2), (-.2, 5.2, .5), (.4, 8.8, -.1)], .26, 12, 3.6, 7)      # (one shape only: a second one would be carried along by every tree, and there are hundreds)
@model(rays=8, deep=.4, leaf=True)
def pitch_pine_far(m):
    h, w = 8.8, 5.6; m.tinted = 0; m.rod((0, 0, 0), (.1, h * .8, 0), .28, .15, 3, "bark", "7c6a5a"); m.tinted = 1
    for k, (y, s) in enumerate(((h * .24, 1.0), (h * .42, .92), (h * .5, .7))): a = k * 1.05 + 1; m.card((.1, y, 0), (math.cos(a) * w * s, (k - 1) * .5, math.sin(a) * w * s), (0, h * (.62 if k < 2 else .6), 0), "pine", "e6e6e6", lambda p: dome(p, (0, h * .5, 0), 1), dark=.55)
@model(rays=20, leaf=True)
def berry_field(m):      # a field of blueberry bushes in rows, red twigs in the cold, and the sign that sold them
    r = random.Random(12)
    for i in range(8):
        for k in range(17):
            x, z = 2.5 + i * 3.1 + r.uniform(-.12, .12), -21.0 + k * 2.62 + r.uniform(-.2, .2)
            if r.random() < .07: continue
            m.tinted = 1; a = r.uniform(-.35, .35) + 1.57; h = r.uniform(1.0, 1.4); m.card((x, -.08, z), (math.cos(a) * 2.5, 0, math.sin(a) * 2.5), (r.uniform(-.2, .2), h, 0), "sage" if (i + k) % 3 else "fine", mul("ffffff", r.uniform(.8, 1.05)), lambda p: V(-.3, 1, 0), dark=.6)
            if i < 3: a -= 1.4; m.card((x, -.08, z), (math.cos(a) * 1.7, 0, math.sin(a) * 1.7), (0, h * .9, 0), "sage", "f0f0f0", lambda p: V(-.3, 1, 0), dark=.6)
    m.tinted = 0
    with m.at((.6, 0, 15.5), y=-32): m.box((0, 1.1, 0), (.08, 1.9, 4.6), "planks", "d8d0b8"); [m.box((.1, 0, s * 1.9), (.14, 3.2, .14), "planks", "8a7a64") for s in (-1, 1)]; word(m, "BERRIES", (-.05, 2.05, 0), (0, 0, 1), .72, "3f4f8a", fit=4.0); word(m, "U PICK", (-.05, 1.25, 0), (0, 0, 1), .55, "a03a2e", fit=3.0)
    [m.box((x, 0, z), (.7, .45, 1.1), "planks", "a8906c", y=y) for x, z, y in ((1.2, 11.6, 14), (1.5, 11.4, 60), (.8, -12.0, 5))]
@model(rays=20, leaf=True)
def marsh_island(m):      # a mat of marsh grass with water all round it, 19 m long: mud at its rim, higher grass along the edges, as it grows
    r = random.Random(21); n = 10; rim = [(math.cos(k * TAU / n) * 5.4 * r.uniform(.8, 1.15), math.sin(k * TAU / n) * 9.2 * r.uniform(.82, 1.1)) for k in range(n)]
    for k in range(n):
        (x0, z0), (x1, z1) = rim[k], rim[(k + 1) % n]; m.tinted = 1; m.tri([(0, .5, 0), (x1 * .93, .4, z1 * .93), (x0 * .93, .4, z0 * .93)], [(.5, .5), (0, 0), (1, 0)], "plain", "a09a6a")
        m.tinted = 0; m.quad([(x0, -.5, z0), (x1, -.5, z1), (x1 * .93, .4, z1 * .93), (x0 * .93, .4, z0 * .93)][::-1], "plain", "5e4f3a"); m.tinted = 1
        d = V(x1 - x0, 0, z1 - z0); m.card((x0 * .45 + x1 * .45, .3, z0 * .45 + z1 * .45), d * 1.12, (0, r.uniform(1.0, 1.4), 0), "wheat", "ffffff", lambda p: V(-.2, 1, .1), dark=.6)
    for k in range(6): a = k * 1.7; m.card((math.cos(a) * 2.0 * (k % 3) * .6, .4, -6.0 + k * 2.4), (3.0, 0, r.uniform(-.8, .8)), (0, r.uniform(.8, 1.1), 0), "wheat" if k % 2 else "reeds", "ffffff", lambda p: V(-.2, 1, .1), dark=.62)
@model(rays=24)
def osprey(m):      # a pole in the marsh with a nest of sticks on it, and the bird that keeps it
    r = random.Random(4); m.tinted = 0; m.rod((0, -2.5, 0), (0, 6.0, 0), .15, .12, 5, "planks", "8a7c68"); m.box((0, 6.0, 0), (1.5, .12, 1.5), "planks", "7f705a"); [m.rod((s * .7, 6.0, 0), (0, 4.7, 0), .05, .05, 3, "planks", "7f705a") for s in (-1, 1)]
    m.rock((0, 6.1, 0), (1.7, .75, 1.7), "thatch", "8f7a5c", 1, rough=.4, cuts=2, flat=.7, sink=.1)
    for k in range(9): a = r.uniform(0, 6.3); d = V(math.cos(a), r.uniform(-.1, .35), math.sin(a)); p = V(0, 6.35 + r.uniform(-.1, .2), 0); m.rod(p + d * .5, p + d * r.uniform(1.1, 1.5), .025, .015, 3, "planks", "7a6850")
    m.box((.1, 6.75, 0), (.24, .5, .3), "plain", "e4ddd0", taper=(.7, .7)); m.box((.1, 6.8, .1), (.3, .45, .34), "plain", "4a3a2e", taper=(.6, .6), x=14); m.box((.1, 7.22, -.08), (.17, .18, .22), "plain", "e8e2d6")
