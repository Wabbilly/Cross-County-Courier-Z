"""The blockades on the exits nobody can use (note N25). Same kit and picture sheets as the roadside, a folder of their own:
  python3 models_exits.py <out folder> [names]   then
  godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<out folder> --to=res://assets/exits/ --index=res://data/exit_models.json
Every exit ramp has the same plan (scripts/run_ramps.gd), so a blockade is built where it will stand: x = metres across from the middle of the
highway, z = 0 where the ramp leaves the road, -z up the ramp, +z toward the traffic, which sees the +z side. The ramp's own middle is at R(s), s = -z.
Two rules, checked when it is built: nothing nearer to the road than NEAR (the car's side gets to 9.0), and nothing past FAR metres up the ramp, where it
may start to climb or drop. tinted = 1 takes the colour of the country (rock, sand, earth) or the one picked per exit (paint)."""
import models as base, models2 as more
from models import *
MODELS = {}
def model(rays=32, far=2.5, ground=True, deep=1.0, **opt):
    def deco(f): MODELS[f.__name__] = (f, dict(rays=rays, far=far, ground=ground, deep=deep), opt); return f
    return deco
NEAR, FAR, EDGE, RADIUS, WIDTH = 9.4, 57.0, 7.3, 330.0, 4.6      # (EDGE, RADIUS, WIDTH: CFG.ramps)
def L_(s): return EDGE + max(0, s) ** 2 / (2 * RADIUS)      # the ramp's left edge s metres past the nose
def R(s): return L_(s) + WIDTH / 2
FONT = json.load(open(os.path.join(HERE, "../../data/brush_font.json")))
RED, WHITE, BLACK = "a3201a", "e9e4d6", "1b1a19"

# ---------------------------------------------------------------- the things they are made of
def brush(m, words, at, right, up, high, col, wide=.15, seed=3, out=.03, drips=True, fit=0):
    """Words painted on a surface with a wide brush: at = the middle of the line, right and up = the way the line runs and stands."""
    r = random.Random(seed); right, up = unit(right), unit(up); n = unit(np.cross(right, up)); gap = .2; t = m.tinted; m.tinted = 0
    w = sum(FONT[c]["w"] + gap for c in words) - gap
    if fit and w * high > fit: high = fit / w
    k = high; x = -w / 2 * k; o = np.asarray(at, float) + n * out
    P = lambda q: o + right * q[0] + up * q[1]
    for c in words:
        g = FONT[c]; dy = r.uniform(-.05, .05); lean = r.uniform(-.05, .05)
        for s in g["s"]:
            p = [np.array([x + (a + lean * b) * k, (b - .5 + dy) * k]) for a, b in s]
            for i in range(len(p) - 1):
                a, b = p[i], p[i + 1]; d = (b - a) / max(1e-6, np.linalg.norm(b - a)); e = np.array([-d[1], d[0]]); h0, h1 = [wide * k * .5 * r.uniform(.85, 1.15) for _ in (0, 1)]; a, b = a - d * h0 * .7, b + d * h1 * .7
                m.quad([P(a - e * h0), P(b - e * h1), P(b + e * h1), P(a + e * h0)], "plaster", mul(col, r.uniform(.9, 1.08)))
            if drips and r.random() < .45:
                a = p[-1] if p[-1][1] < p[0][1] else p[0]; l = r.uniform(.15, .4) * k; h = wide * k * .16; m.quad([P(a + [-h * .4, -l]), P(a + [h * .4, -l]), P(a + [h, 0]), P(a + [-h, 0])], "plain", mul(col, .92))
        x += (g["w"] + gap) * k
    m.tinted = t
def cross(m, at, right, up, high, col, wide=.2, seed=5): brush(m, "X", at, right, up, high, col, wide, seed)

def board(m, at, w, h, words, high, turn=0, lean=-8, roll=0, col="cbbfa4", ink=RED, planks=3, legs=True, seed=1):
    """Planks nailed together and painted, standing at `at` (the middle of its foot), looking to the traffic."""
    r = random.Random(seed); t = m.tinted; m.tinted = 0
    with m.at(at, x=lean, y=turn, z=roll):
        foot = .55 if legs else 0
        for k in range(planks): hh = h / planks; m.box((r.uniform(-.05, .05), foot + k * hh, 0), (w * r.uniform(.96, 1.03), hh * .95, .05), "planks", mul(col, r.uniform(.86, 1.08)), z=r.uniform(-.7, .7))
        for s in (-1, 1): m.box((s * w * .36, 0, -.06), (.11, foot + h * 1.04, .07), "planks", "7d6c54")
        if legs:
            for s in (-1, 1): m.rod((s * w * .36, foot + h * .8, -.1), (s * w * .36, .02, -h * .75), .04, .04, 4, "planks", "7d6c54")
        brush(m, words, (0, foot + h / 2, .03), (1, 0, 0), (0, 1, 0), high, ink, .16, seed, fit=w * .9)
    m.tinted = t

def jersey(m, x, s, turn=0, y=0, roll=0, col="b4b0a6", words=None, L=3.8):
    """A concrete barrier lying across the ramp."""
    with m.at((x, y, -s), y=turn, z=roll):
        with m.at((0, 0, 0), y=90): p = [(-.3, 0), (.3, 0), (.3, .08), (.14, .33), (.1, .86), (-.1, .86), (-.14, .33), (-.3, .08)]; t = m.tinted; m.tinted = 0; m.slab(p, L, "concrete", col, "z", edge=mul(col, 1.04)); m.tinted = t
        if words: brush(m, words, (0, .6, .12), (1, 0, 0), (0, 1, -.075), .46, RED, .17, len(words), out=.012, fit=L * .86)

def sandbags(m, x, s, w, rows, turn=0, deep=1, seed=2, y=0):
    r = random.Random(seed); n = int(w / .62)
    with m.at((x, y, -s), y=turn):
        for d in range(deep):
            for row in range(rows):
                for k in range(n - row % 2): m.box(((k - (n - 1 - row % 2) / 2) * .62 + r.uniform(-.03, .03), row * .23, -d * .42 + r.uniform(-.04, .04)), (.64, .25, .42), "plaster", mul("9c8f70", r.uniform(.82, 1.1)), taper=(.86, .74), y=r.uniform(-5, 5))

def coil(m, a, b, rad=.42, turns=None, wire="8f928f"):
    """Razor wire: a loose coil from a to b, its loops flat ribbons (cheap, and they stay visible far off)."""
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); turns = turns or int(L / .3); d = unit(b - a); u = V(0, 1, 0); w = unit(np.cross(d, u)); n = 6; t = m.tinted; m.tinted = 0; pts = []
    for i in range(turns * n + 1): g = i / n * math.tau; pts.append(a + d * (L * i / (turns * n)) + u * (math.sin(g) * rad + rad) + w * math.cos(g) * rad)
    for p, q in zip(pts, pts[1:]): e = d * .03; m.quad([p - e, q - e, q + e, p + e], "plain", wire, both=True)
    m.tinted = t

def trestle(m, x, s, turn=0, w=2.4, seed=1, sign=None, fallen=False, lamp=True):
    """A road-closed barricade: three striped rails on two posts."""
    r = random.Random(seed); O, W = "c2531a", "d9d5c9"; t = m.tinted; m.tinted = 0
    with m.at((x, .05 if fallen else 0, -s), y=turn, x=-84 if fallen else r.uniform(-3, 1), z=r.uniform(-2, 2)):
        for q in (-1, 1): m.box((q * w * .36, 0, -.04), (.07, 1.62, .07), "paintmetal", "8c8c86"); m.box((q * w * .36, 0, -.04), (.08, .07, 1.2), "paintmetal", "77766f")
        for y in (.42, .86, 1.3):
            m.box((0, y, 0), (w, .28, .03), "plain", W); n = 6
            for k in range(n): a = -w / 2 + w * (k + .0) / n; b = w / n * .5; m.quad([(a + .0, y, .022), (a + b, y, .022), (min(w / 2, a + b + .26), y + .28, .022), (min(w / 2, a + .26), y + .28, .022)], "plain", mul(O, r.uniform(.9, 1.06)))
        if lamp:
            for q in (-1, 1): m.rod((q * w * .36, 1.73, -.05), (q * w * .36, 1.73, .05), .1, .1, 8, "plain", "d08a1c", caps=2)
        if sign: m.box((0, 1.68, .02), (1.9, .86, .03), "plain", W); m.box((0, 1.72, .036), (1.8, .78, .004), "plain", BLACK, skip="b"); m.box((0, 1.745, .042), (1.75, .73, .004), "plain", W, skip="b"); brush(m, sign[0], (0, 2.28, .05), (1, 0, 0), (0, 1, 0), .26, BLACK, .19, 4, .004, False); brush(m, sign[1], (0, 1.93, .05), (1, 0, 0), (0, 1, 0), .26, BLACK, .19, 6, .004, False, 1.6)
    m.tinted = t

def barrel(m, x, s, fallen=False, seed=1):      # an orange work-zone drum with its white bands
    r = random.Random(seed); t = m.tinted; m.tinted = 0
    with m.at((x, .28 if fallen else 0, -s), z=88 if fallen else r.uniform(-2, 2), y=r.uniform(0, 90)):
        y = 0
        for k, c in enumerate(("c2531a", "d9d5c9", "c2531a", "d9d5c9", "c2531a")): a, b = .3 - .016 * k, .3 - .016 * (k + 1); m.rod((0, y, 0), (0, y + .2, 0), a, b, 9, "plain", mul(c, r.uniform(.85, 1)), caps=k == 4); y += .2
        m.rod((0, 0, 0), (0, .06, 0), .4, .36, 9, "plain", "262422")
    m.tinted = t

def stain(m, x, s, a, b, col="2a2724", seed=1, y=.022):      # burnt or spilled on the asphalt
    r = random.Random(seed); n = 12; p = [(x + math.cos(k * TAU / n) * a * r.uniform(.75, 1.1), y, -s + math.sin(k * TAU / n) * b * r.uniform(.75, 1.1)) for k in range(n)]; p = [(max(NEAR, q[0]), q[1], q[2]) for q in p]; t = m.tinted; m.tinted = 0
    for k in range(n): q = [(x, y, -s), p[(k + 1) % n], p[k]]; m.tri(q, [(v[0] / 4, v[2] / 4) for v in q], "rock2", col, [(0, 1, 0)] * 3)
    m.tinted = t

def wreck(m, x, s, kind, col, turn=0, y=0, roll=0, pitch=0, burnt=False, seed=1):
    """A car of the roadside kit, painted and placed."""
    sub = M(seed); base.car(sub, kind, random.Random(seed)); c = rgb(col)
    with m.at((x, y, -s), y=turn, z=roll, x=pitch):
        Q, o = m.x[-1]
        for i in range(len(sub.P)):
            lay, cc = sub.L[i], [tuple(a * b for a, b in zip(q, c)) for q in sub.C[i]] if sub.T[i] else sub.C[i]
            if burnt and not sub.T[i]: cc = [tuple(v * .32 for v in q) for q in cc]
            if burnt and sub.T[i]: lay = SOLID["rust"]
            m.P.append([Q @ q + o for q in sub.P[i]]); m.N.append([unit(Q @ q) for q in sub.N[i]]); m.C.append(cc); m.U.append(sub.U[i]); m.L.append(lay); m.F.append(0); m.T.append(0)

def tyres(m, x, s, n, y=0, seed=1, r=.36):      # a stack of them
    q = random.Random(seed); t = m.tinted; m.tinted = 0
    for k in range(n):
        with m.at((x + q.uniform(-.07, .07), y + k * .22, -s + q.uniform(-.07, .07)), x=q.uniform(-3, 3)): m.lathe([(r * .56, .02), (r * .95, 0), (r, .05), (r, .17), (r * .95, .22), (r * .56, .2)], 9, "plain", mul("33302d", q.uniform(.8, 1.15)))
    m.tinted = t

# ---------------------------------------------------------------- the set
@model()
def jersey_wall(m):      # concrete barriers two deep, sandbags and wire on them, a painted board
    m.tinted = 0; stain(m, 13.2, 35, 5.2, 4.2, "3b3835", 6)
    jersey(m, 11.45, 33, 3, words="CLOSED"); jersey(m, 15.4, 33.6, -5); jersey(m, 12.6, 35.4, -4); jersey(m, 16.3, 36.2, 9)
    jersey(m, 12.1, 34.2, 2, y=.84)
    sandbags(m, 13.0, 37.4, 6.2, 5, deep=2); coil(m, (9.9, 1.12, -37.6), (16.2, 1.12, -37.8), .4)
    board(m, (14.7, 1.5, -35.4), 4.4, 1.8, "NO EXIT", 1.05, -6, -8, 2, legs=False, seed=4)
    trestle(m, 10.75, 20, 6, 2.3, 1); barrel(m, 12.9, 23, seed=2); barrel(m, 10.0, 11.5, seed=3); barrel(m, 12.4, 29.5, True, 4); barrel(m, 14.3, 28, seed=5)
    sandbags(m, 11.2, 31.6, 1.4, 2, 8, seed=8)

@model()
def wrecks(m):      # a pile-up that burnt out across the ramp
    m.tinted = 0; stain(m, 13.4, 36, 4.6, 8.5, "35302b", 3)
    wreck(m, 12.35, 33.5, "sedan", "6b4032", 82, burnt=True, seed=1); wreck(m, 12.9, 37.2, "van", "4a4542", 97, burnt=True, seed=2)
    wreck(m, 16.6, 35.2, "wagon", "75604a", 28, burnt=True, seed=3); wreck(m, 12.4, 35.2, "pickup", "5a3a30", 74, 1.2, -9, 4, True, 4)
    wreck(m, 13.5, 41.5, "sedan", "8a7a5a", 60, seed=5)
    m.box((12.0, .02, -28.6), (1.5, .06, 1.1), "rustpaint", "6a4a3c", y=24, x=2); m.box((14.4, .02, -27.5), (.9, .05, .6), "rustpaint", "77706a", y=-40)
    tyres(m, 10.1, 30.2, 2, seed=3)
    for k, (x, s) in enumerate(((13.4, 30.3), (11.2, 24.6))):
        with m.at((x, .12, -s), x=90 if k else 78, y=30 * k): m.lathe([(.2, 0), (.34, 0), (.36, .05), (.36, .17), (.34, .22), (.2, .2)], 9, "plain", "2c2a28")
    board(m, (11.7, 0, -26.5), 4.3, 1.75, "CLOSED", 1.05, 5, -7, 1.5, seed=7)

def disc(m, x, rr, layer, col, out=1, n=10):      # the flat end of something round that lies along the local x
    for k in range(n): a, b = k * TAU / n, (k + 1) * TAU / n; p = [(x, 0, 0), (x, math.cos(a) * rr, math.sin(a) * rr), (x, math.cos(b) * rr, math.sin(b) * rr)]; p = p if out > 0 else [p[0], p[2], p[1]]; m.tri(p, [(v[1], v[2]) for v in p], layer, col, [(out, 0, 0)] * 3)
def mound(m, bumps, layer, col, seed=1, rough=.12, cell=.62, t=6):
    """Earth, snow or sand lying on the ramp as one surface: bumps = [(x, s, half width, height, half length)...]; where it thins out it ends."""
    r = random.Random(seed); ph = [r.uniform(0, 9) for _ in range(6)]; x0, x1 = max(NEAR + .02, min(b[0] - b[2] for b in bumps)), max(b[0] + b[2] for b in bumps); s0, s1 = min(b[1] - b[4] for b in bumps), max(b[1] + b[4] for b in bumps); nx, ns = int((x1 - x0) / cell) + 1, int((s1 - s0) / cell / 1.3) + 1
    def h(x, s):
        y = -.1
        for bx, bs, a, hh, d in bumps: q = ((x - bx) / a) ** 2 + ((s - bs) / d) ** 2; y = max(y, hh * max(0, 1 - q) ** 1.3) if q < 1 else y
        y = y + rough * (math.sin(x * 1.9 + ph[0]) * math.sin(s * 1.6 + ph[1]) + .5 * math.sin(x * 4.1 + s * 2.7 + ph[2])) * min(1, max(0, y) * 1.5)
        return min(y, (x - NEAR) * 2.2)      # it stops short of the road
    v = [V(x0 + (x1 - x0) * i / nx, h(x0 + (x1 - x0) * i / nx, s0 + (s1 - s0) * j / ns), -(s0 + (s1 - s0) * j / ns)) for j in range(ns + 1) for i in range(nx + 1)]; fa = []
    for j in range(ns):
        for i in range(nx):
            a, b, c, d = j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i
            for f in ((a, b, c), (a, c, d)):
                if max(v[q][1] for q in f) > .0: fa.append(f)
    m.mesh(np.array(v), np.array(fa), layer, col, .15, t=t)
def place(m, sub, at, turn=0, roll=0, pitch=0, col=None, k=1.0):
    """Another model of the kit, put down somewhere (its tint becomes the paint given; None keeps it tinted)."""
    with m.at(at, y=turn, z=roll, x=pitch, k=k):
        Q, o = m.x[-1]
        for i in range(len(sub.P)): m.P.append([Q @ q + o for q in sub.P[i]]); m.N.append([unit(Q @ q) for q in sub.N[i]]); m.C.append([tuple(a * b for a, b in zip(q, rgb(col))) for q in sub.C[i]] if sub.T[i] and col else sub.C[i]); m.U.append(sub.U[i]); m.L.append(sub.L[i]); m.F.append(0); m.T.append(sub.T[i] if not col else 0)
def part(f, seed=1, *a, **k): sub = M(seed); f(sub, *a, **k); return sub

# A long thing lies slanting over the ramp, its face to the traffic: from (x0, s0), far end and nearest the road, to (x1, s1), near end and out on the verge.
def slant(x0, s0, x1, s1): return ((x0 + x1) / 2, (s0 + s1) / 2, -math.degrees(math.atan2(s0 - s1, x1 - x0)), math.hypot(x1 - x0, s0 - s1))

@model()
def semi_over(m):      # a truck on its side, the roof of its trailer to the traffic, its load spilled
    m.tinted = 0; stain(m, 13.6, 38, 4.6, 9, "383430", 2); x, s, turn, _ = slant(10.5, 42.6, 20.6, 34.6); L = 13.0
    with m.at((x, 1.3, -s), y=turn):      # along the local x: the trailer; its roof looks to +z
        W, H = 2.6, 2.75; C = "fffcf2"
        for a, b, lay, c in (((0, -W / 2, 0), (L, W, H), "container", C),): m.box(a, b, lay, c, dark=.7)
        for k in range(14): m.box((-L / 2 + .45 + k * (L - .9) / 13, -W / 2 + .06, H / 2 + .01), (.07, W - .12, .04), "paintmetal", mul(C, .86))
        m.box((0, -W / 2, -H / 2 - .12), (L - .4, W, .2), "rust", "4a4038")
        for k, xx in enumerate((-L / 2 + 1.2, -L / 2 + 2.5)):      # its wheels, in the air
            for y in (-.95, .95): m.rod((xx, y, -H / 2 - .62), (xx, y + .32 * (1 if y > 0 else -1), -H / 2 - .62), .5, .5, 10, "plain", "2a2826", caps=2)
            m.rod((xx, -1.2, -H / 2 - .62), (xx, 1.2, -H / 2 - .62), .09, .09, 5, "rust", "5a4a40")
        for y in (-.62, .62): m.box((-L / 2 - .03, y - .6, 0), (.05, 1.16, H - .2), "container", mul(C, .8))
        brush(m, "NO EXIT", (.3, .02, H / 2 + .05), (1, 0, 0), (0, 1, 0), 1.75, "e23c28", .17, 12)
    place(m, part(base.tractor, 3, "ffffff"), (14.6, 0, -47.0), 74, 0, 0, "8c3a2c")
    r = random.Random(4)
    for k in range(9): q = r.uniform(.6, .95); xx, ss = r.uniform(10.4, 13.6), r.uniform(29, 36); m.box((max(xx, NEAR + q), 0, -ss), (q, q * .8, q), "planks", mul("a58c66", r.uniform(.8, 1.15)), y=r.uniform(0, 90), z=r.choice((0, 0, 12)))
    barrel(m, 11.6, 22, seed=3); barrel(m, 10.2, 25.5, True, 5)

@model()
def road_closed(m):      # what the highway crews put up, and a heap of earth behind it
    m.tinted = 0; stain(m, 12.6, 34, 4.0, 3.2, "3a3733", 4)
    trestle(m, 10.75, 10, 4, 2.4, 2); trestle(m, 11.9, 21.5, -3, 2.5, 3)
    trestle(m, 11.25, 33, 5, 2.9, 4, ("ROAD", "CLOSED")); trestle(m, 14.4, 32.6, -7, 2.9, 5); trestle(m, 13.0, 27.5, 24, 2.4, 6, fallen=True)
    for x, s, f in ((10.0, 4, 0), (12.6, 15.5, 0), (10.3, 27.5, 0), (14.9, 28.5, 0), (16.5, 31.5, 1)): barrel(m, x, s, f, int(s))
    m.tinted = 1; mound(m, [(12.2, 40.5, 3.4, 2.1, 4.6), (15.4, 41.0, 4.0, 3.0, 5.2), (18.0, 39.0, 3.0, 1.8, 4.2)], "plaster", "f0e6da", 3, .2)
    m.tinted = 0; sandbags(m, 11.2, 33.9, 2.4, 1, 5); sandbags(m, 14.4, 33.5, 2.4, 1, -7, seed=5)
    board(m, (14.9, 1.5, -39.2), 3.9, 1.7, "CLOSED", .95, -8, -12, 3, seed=9)

@model(leaf=True)
def razor_fence(m):      # chain link three metres high, wire on top, a chained gate
    m.tinted = 0; H = 3.1; P = [(9.6, 39.5), (12.1, 38.9), (14.6, 38.3), (17.1, 37.4), (19.0, 36.4)]; stain(m, 13.6, 37, 4.4, 1.6, "3a3733", 5)
    for i in range(4):
        (x0, s0), (x1, s1) = P[i], P[i + 1]; a, b = V(x0, 0, -s0), V(x1, 0, -s1); w = np.linalg.norm(b - a); m.card((a + b) / 2, b - a, (0, H, 0), "chainlink", "a8aaa6", lambda q: V(0, .2, 1), uv=(0, 0, w / 4, .8))
        for y in (.06, H / 2, H): m.rod((x0, y, -s0), (x1, y, -s1), .03, .03, 4, "plain", "8f918d")
    for i, (x, s) in enumerate(P): m.rod((x, 0, -s), (x, H + .1, -s), .06, .06, 5, "plain", "83857f"); m.rod((x, H, -s), (x, H + .5, -s + .4), .03, .03, 4, "plain", "83857f"); m.rod((x, H * .7, -s), (x, 0, -s - 1.7), .035, .035, 4, "plain", "77786f")
    coil(m, (9.95, H + .0, -39.2), (18.8, H + .0, -36.4), .36); coil(m, (10.0, 0, -35.2), (16.4, 0, -33.6), .46)
    with m.at((12.1, 0, -38.6), y=-13):      # sheet iron wired to it
        m.box((.95, .95, .06), (4.7, 1.85, .05), "rustpaint", "d8d0bc"); brush(m, "INFECTED", (.95, 1.9, .1), (1, 0, 0), (0, 1, 0), 1.15, RED, .16, 21, fit=4.4)
    with m.at((16.5, .9, -37.3), y=-18, z=-4): m.box((0, 0, .06), (1.4, 1.4, .04), "plain", "d9b23c"); brush(m, "X", (0, .7, .09), (1, 0, 0), (0, 1, 0), 1.0, BLACK, .22, 4, drips=False)
    for k in range(4): m.rod((14.45 + .08 * k, 1.3 + .05 * (k % 2), -38.2), (14.6 + .08 * k, 1.35 - .05 * (k % 2), -38.2), .035, .035, 4, "rust", "8a8278")
    trestle(m, 11.1, 22, 4, 2.4, 8); tyres(m, 13.7, 25.5, 2, seed=6); barrel(m, 10.2, 12, seed=8)
    with m.at((0, 0, 0)): wreck(m, 14.4, 42.2, "van", "75807a", 80, burnt=False, seed=11)

@model()
def rubble(m):      # a piece of an overpass came down on the ramp
    r = random.Random(5); m.tinted = 0; stain(m, 13.8, 37, 4.6, 6.4, "57534c", 7); C = "b3aea2"
    with m.at((13.5, .5, -40.2), y=9, x=38, z=-4):      # the slab, its road side to the traffic: it leans on what is under it
        m.box((0, -.3, 0), (7.4, .55, 6.6), "concrete", C, top="plain", topc="4a4a48"); m.box((-3.55, .25, 0), (.35, .75, 6.6), "concrete", mul(C, 1.06)); m.box((0, .26, 0), (.18, .012, 6.4), "plain", "c9a23a")
        for k in range(11): a = -3.4 + k * .68; m.rod((a, -.05 + .04 * (k % 2), 3.2), (a + r.uniform(-.25, .25), .1 + r.uniform(-.2, .35), 3.3 + r.uniform(.5, 1.1)), .022, .018, 3, "rust", "8a5a40")
        brush(m, "CLOSED", (.25, .29, -1.15), (1, 0, 0), (0, 0, -1), 1.7, "e8e2d2", .18, 31, fit=5.6)
        for k in (-2.4, 0, 2.4): m.box((k, -1.25, -.2), (.5, .95, 6.2), "concrete", mul(C, .8))
    for k, (x, s, a) in enumerate(((11.0, 35.2, 1.6), (16.9, 35.6, 1.9), (10.7, 41.5, 1.5), (17.4, 39.5, 2.3), (12.6, 32.4, 1.0), (14.6, 33.4, 1.3), (16.2, 31.6, .8), (10.4, 30.5, .7), (13.7, 29.2, .6), (11.6, 27.2, .45), (15.4, 28.2, .5), (12.8, 24.5, .35))): m.rock((x, 0, -s), (a * 1.25, a * .85, a), "concrete", mul(C, r.uniform(.86, 1.04)), 1, rough=.1, cuts=12, flat=.9, seed=60 + k)
    for x, s, t in ((11.8, 30.5, 25), (15.2, 31.0, -50)): m.rod((x, .25, -s), (x + math.cos(math.radians(t)) * 1.6, .75, -s - 1.2), .03, .025, 3, "rust", "8a5a40")
    wreck(m, 17.0, 32.4, "sedan", "8f8a78", 40, -.1, 5, seed=8); barrel(m, 10.6, 18, seed=9); barrel(m, 12.0, 21.5, True, 10)

@model()
def raider_wall(m):      # scrap, tires and spikes: somebody's border
    r = random.Random(8); m.tinted = 0; stain(m, 13.4, 36, 4.4, 2.6, "38342f", 8); sheets = ["8a5f46", "6a7a7c", "a05a34", "7a7466", "94623a", "5a6a58", "b0a894", "7c3a28"]
    for k in range(9):
        x = 10.05 + k * 1.02; h = r.uniform(2.5, 3.7); m.box((x, 0, -38.4 + .05 * k + r.uniform(-.08, .08)), (1.16, h, .06), r.choice(("corrugated", "rustpaint", "corrugated")), sheets[k % 8], y=-4 + r.uniform(-5, 5), z=r.uniform(-4, 4), x=r.uniform(-5, 2))
    for k in range(6): x = 10.2 + k * 1.6; m.rod((x, 0, -38.9 + .08 * k), (x + r.uniform(-.2, .2), r.uniform(3.3, 4.4), -38.8), .07, .06, 5, "bark", "6a5a4a")
    for y in (1.0, 2.3): m.box((14.1, y, -38.75), (8.8, .16, .12), "planks", "7a664e", y=-2.4, z=r.uniform(-1.5, 1.5))
    for k in range(11): x = 9.95 + k * .82; m.rod((x, .55 + r.uniform(0, .5), -38.1), (max(NEAR + .05, x + r.uniform(-.5, .4)), 1.35 + r.uniform(-.2, .5), -36.3 + r.uniform(-.3, .3)), .055, .008, 5, "bark" if k % 3 else "rust", "8a7358" if k % 3 else "9a8f80")
    for x, s, n in ((10.0, 34.8, 4), (10.75, 34.4, 3), (11.5, 34.7, 4), (12.3, 34.2, 2), (15.0, 33.6, 3), (15.8, 33.9, 5), (16.6, 33.5, 3), (13.6, 33.2, 1)): tyres(m, x, s, n, seed=int(x * 10))
    with m.at((13.3, 1.0, -37.6), y=-3, z=2): m.box((0, 0, 0), (5.6, 1.75, .06), "siding", "cfc6b2"); brush(m, "KEEP OUT", (0, .88, .05), (1, 0, 0), (0, 1, 0), 1.2, RED, .16, 41, fit=5.2)
    wreck(m, 17.2, 36.0, "pickup", "6a4a38", 24, seed=12)
    for x, h, c in ((10.1, 5.2, "a3201a"), (16.0, 5.6, "1d1b1a")):      # rags on poles
        m.rod((x, 0, -39.0), (x + .1, h, -39.0), .05, .035, 5, "bark", "5a4c3e"); m.quad([(x + .1, h - 1.2, -38.97), (x + 1.35, h - 1.05, -38.8), (x + 1.5, h - .25, -38.75), (x + .1, h - .05, -38.97)], "plaster", c, both=True)
    with m.at((11.0, .02, -24), y=20): m.box((0, 0, 0), (1.6, .05, .5), "rustpaint", "77706a")
    tyres(m, 10.3, 20, 2, seed=14); tyres(m, 12.2, 23.0, 1, seed=15)

@model(leaf=True)
def army_post(m):      # the army's checkpoint, long empty
    r = random.Random(9); m.tinted = 0; stain(m, 13.4, 35, 4.2, 3.0, "3a3733", 9); O = "6b6f50"
    for k, (x, s, y) in enumerate(((11.0, 39.2, 0), (12.5, 39.0, 0), (14.0, 38.7, 0), (15.5, 38.4, 0), (17.0, 38.0, 0), (11.75, 39.1, 1.4), (13.25, 38.9, 1.4), (16.25, 38.2, 1.4))):      # sand in wire baskets
        m.box((x, y, -s), (1.42, 1.38, 1.4), "plaster", mul("a8997a", r.uniform(.88, 1.06)), topc="8f8060", y=r.uniform(-3, 3))
        for q in (-.45, 0, .45): m.box((x + q, y + .02, -s + .705), (.03, 1.32, .02), "plain", "77756a")
    for x, s, t in ((10.2, 31.6, 0),): m.box((x, 0, -s), (.34, 1.2, .34), "paintmetal", O)
    with m.at((10.2, 1.1, -31.4), y=-2, z=1.5):      # the boom, down across the ramp
        for k in range(8): m.box((.35 + k * .66, 0, 0), (.66, .18, .12), "plain", "b3271d" if k % 2 else "ddd8cb")
        m.box((-.35, -.08, 0), (.5, .36, .3), "rust", "5f5a50")
    m.box((15.4, 0, -31.2), (.2, 1.15, .2), "paintmetal", O); sandbags(m, 15.9, 30.6, 2.4, 4, -14, 2, 4); sandbags(m, 10.9, 34.0, 1.8, 3, 6, 1, 6)
    with m.at((13.0, 2.0, -38.1), y=-2): m.box((.1, 0, .12), (5.2, 1.7, .05), "plain", "cfa832"); m.box((.1, .06, .15), (5.0, 1.58, .01), "plain", "d9b23c", skip="b"); brush(m, "INFECTED", (.1, .86, .18), (1, 0, 0), (0, 1, 0), 1.12, BLACK, .17, 51, out=.01, fit=4.6)
    for a, b in ((-.9, -.9), (.9, -.9), (-.9, .9), (.9, .9)): m.rod((17.6 + a * 1.1, 0, -43.4 + b * 1.1), (17.6 + a, 5.2, -43.4 + b), .09, .09, 4, "paintmetal", O)      # a lookout behind it
    m.box((17.6, 4.2, -43.4), (2.6, .14, 2.6), "planks", "7a6c58"); m.box((17.6, 4.3, -42.15), (2.5, .95, .08), "corrugated", O); m.box((16.35, 4.3, -43.4), (.08, .95, 2.5), "corrugated", O); m.box((17.6, 6.0, -43.4), (3.0, .1, 3.0), "corrugated", "7a7c62", z=4, x=3); [m.rod((17.6 + a, 5.1, -43.4 + b), (17.6 + a, 6.1, -43.4 + b), .05, .05, 4, "paintmetal", O) for a in (-1.1, 1.1) for b in (-1.1, 1.1)]
    coil(m, (9.95, 0, -36.6), (15.6, 0, -35.2), .45); trestle(m, 11.0, 19, 5, 2.4, 11); barrel(m, 12.9, 23.5, seed=12); barrel(m, 10.2, 8, seed=13)

@model()
def bus_across(m):      # a school bus, boarded up
    m.tinted = 0; stain(m, 13.6, 37, 4.8, 7, "383531", 10); x, s, turn, _ = slant(11.0, 41.6, 19.6, 35.8); Y = "c9962c"
    with m.at((x, 0, -s), y=turn - 90): place(m, part(more.bus, 3), (0, 0, 0), 0, -3, 0, Y)
    with m.at((x, 0, -s), y=turn):      # its side looks to the traffic: planks over the windows, and the word under them
        r = random.Random(3)
        for k in range(6): m.box((-3.9 + k * 1.35, 1.72 + r.uniform(-.1, .12), 1.2), (1.5, .26, .05), "planks", mul("b09a76", r.uniform(.85, 1.1)), z=r.uniform(-9, 9)); m.box((-3.8 + k * 1.35, 2.12 + r.uniform(-.1, .1), 1.2), (1.5, .24, .05), "planks", mul("b09a76", r.uniform(.85, 1.1)), z=r.uniform(-9, 9))
        m.box((-.5, .5, 1.24), (6.6, 1.18, .05), "plain", "fffaf0", z=-1.5); brush(m, "INFECTED", (-.5, 1.1, 1.28), (1, -.026, 0), (.026, 1, 0), .98, "cc2a1e", .18, 61, fit=6.1)
    wreck(m, 17.9, 31.2, "sedan", "7c8a88", 50, seed=14); tyres(m, 12.2, 33.5, 2, seed=16); barrel(m, 11.0, 22, seed=14); barrel(m, 13.2, 25.5, True, 15); trestle(m, 10.8, 14, 5, 2.4, 12)

# ---------------------------------------------------------------- what the country itself puts in the way
@model()
def hay_bales(m):      # round bales, a cattle gate, a dead tractor
    r = random.Random(4); m.tinted = 0; stain(m, 13.4, 36, 4.6, 3.6, "8a7a50", 11)
    def bale(x, y, s, turn=0, R_=.85, w=1.5):
        with m.at((x, y + R_ * .97, -s), y=turn): c = mul("cdb274", r.uniform(.86, 1.08)); m.rod((-w / 2, 0, 0), (w / 2, 0, 0), R_, R_, 12, "thatch", c); [disc(m, q * w / 2, R_, "thatch", mul(c, .86), q, 12) for q in (-1, 1)]; [disc(m, q * (w / 2 + .01), R_ * .5, "thatch", mul(c, .68), q, 12) for q in (-1, 1)]; [m.rod((q, 0, 0), (q + .05, 0, 0), R_ + .012, R_ + .012, 12, "plain", "8a7448") for q in (-.45, 0, .4)]
    for k in range(5): bale(10.75 + k * 1.62, 0, 37.6 - k * .18, r.uniform(-6, 6))
    for k in range(3): bale(11.6 + k * 1.62, 1.46, 37.5 - k * .18, r.uniform(-6, 6))
    for k in range(3): bale(11.4 + k * 1.9, 0, 40.2, r.uniform(-20, 20))
    bale(13.6, 0, 30.8, 62, .8)
    for x, s, w, t in ((11.15, 33.2, 3.2, 4), (14.6, 32.7, 3.3, -8)):      # pipe gates
        with m.at((x, 0, -s), y=t):
            for y in (.28, .55, .82, 1.09, 1.36): m.rod((-w / 2, y, 0), (w / 2, y, 0), .028, .028, 4, "plain", "a8aca8")
            for q in (-w / 2, 0, w / 2): m.rod((q, .05, 0), (q, 1.42, 0), .035, .035, 4, "plain", "969a96")
    for x, s in ((9.6, 33.3), (12.85, 33.0), (16.4, 32.4)): m.rod((x, 0, -s), (x, 1.75, -s), .1, .09, 6, "bark", "8f7d66", caps=True)
    board(m, (12.9, 1.62, -36.4), 4.3, 1.5, "CLOSED", 1.0, -3, -5, 1.5, legs=False, seed=13); place(m, part(more.tractor_old, 2), (17.6, 0, -34.0), 60, 0, 0, "9a4a30")

@model(leaf=True)
def boat_ashore(m):      # the storm put a shrimp boat on the ramp
    m.tinted = 0; stain(m, 13.8, 38, 4.4, 7.5, "6a6250", 12); x, s, turn, _ = slant(11.2, 43.4, 20.0, 35.4); P = "ffffff"
    with m.at((x, .95, -s), y=turn, z=0, x=-16):      # along the local x; its deck leans away, its side with the word looks to the traffic
        S = [(-6.6, .35, 2.5), (-5.2, 1.6, 1.75), (-2, 2.15, 1.15), (2, 2.15, 1.0), (6.0, 1.75, 1.25)]; m.tinted = 1
        for i in range(4):
            (z0, w0, t0), (z1, w1, t1) = S[i], S[i + 1]
            for q in (-1, 1):
                top, low = [(z0, t0, q * w0), (z1, t1, q * w1)], [(z0, -.95 if i else .2, q * w0 * .35), (z1, -.95, q * w1 * .35)]; p = [low[0], low[1], top[1], top[0]]; m.quad(p if q > 0 else p[::-1], "rustpaint", P); m.tinted = 0; m.quad((p if q > 0 else p[::-1])[::-1], "rust", "5a4e44"); g = [(z0, t0 - .16, q * (w0 + .03)), (z1, t1 - .16, q * (w1 + .03)), (z1, t1 + .04, q * (w1 + .03)), (z0, t0 + .04, q * (w0 + .03))]; m.quad(g if q > 0 else g[::-1], "plain", "8c2f24", both=True); m.tinted = 1
            m.tinted = 0; m.quad([(z0, t0 - .4, w0), (z1, t1 - .4, w1), (z1, t1 - .4, -w1), (z0, t0 - .4, -w0)], "planks", "9a8c78"); m.tinted = 1
        m.quad([(6, -.95, .6), (6, -.95, -.6), (6, 1.25, -1.75), (6, 1.25, 1.75)], "rustpaint", P); m.tinted = 0
        m.box((-1.6, .7, 0), (3.2, 2.4, 2.5), "siding", "d8d4c8"); [put(m, d, (-1.6, 1.9, z), 2.4, .85, SIDEGL) for d, z in (("+z", 1.25), ("-z", -1.25))]; put(m, "-x", (-3.2, 1.9, 0), 2.1, .85, SIDEGL); m.box((-1.6, 3.1, 0), (3.6, .12, 2.9), "planks", "b8b09c")
        m.rod((.5, .8, 0), (.5, 7.6, 0), .1, .06, 5, "rust", "8a8478"); [m.rod((.5, 1.4, 0), (1.6, 5.6, q * 4.2), .07, .05, 4, "rust", "8a8478") for q in (-1, 1)]
        m.card((3.4, .7, 1.7), (3.6, 0, 0), (0, 1.6, -.5), "chainlink", "6a7a68", lambda q: V(0, .4, 1), uv=(0, 0, 1, .5))      # its net
    for k, (xx, ss) in enumerate(((11.2, 32.8), (12.2, 32.0), (11.8, 33.8), (13.3, 30.4))): m.box((xx, 0 if k != 2 else .5, -ss), (.8, .5, .8), "planks" if k % 2 else "rust", "8a8478" if k % 2 else "9a8460", y=20 * k)
    barrel(m, 10.8, 20, seed=15); trestle(m, 11.2, 13, 4, 2.4, 13); board(m, (13.6, 0, -29.6), 4.2, 1.6, "NO EXIT", 1.0, -3, -8, 2, seed=15)

@model(leaf=True)
def tree_down(m):      # a cypress fell across the ramp, roots and all
    r = random.Random(6); m.tinted = 0; stain(m, 13.6, 38, 4.4, 7, "4a4634", 13); x, s, turn, L = slant(11.75, 43.0, 20.7, 34.4); B = "9c8a78"
    with m.at((x, 0, -s), y=turn):
        pts = [(-7.0, 1.5, 0), (-5.6, 1.25, 0), (-3, 1.0, .1), (1, .95, 0), (5, 1.0, -.2), (8.6, 1.25, -.1)]; rad = [1.55, 1.0, .78, .68, .55, .35]
        for i in range(5): m.rod(pts[i], pts[i + 1], rad[i], rad[i + 1], 10, "bark", B, vt=2.2)
        for k in range(11):      # the plate of roots
            g = k * TAU / 11 + r.uniform(-.2, .2); q = r.uniform(1.5, 2.3); m.path([(-6.8, 1.5, 0), (-7.3, 1.5 + math.sin(g) * q * .6, math.cos(g) * q * .6), (-7.1 + r.uniform(-.5, .3), max(.05, 1.5 + math.sin(g) * q), math.cos(g) * q)], .3, .05, 5, "bark", mul(B, .8))
        m.rock((-7.1, .2, 0), (1.0, 2.4, 3.0), "rock2", "6e5c46", 1, seed=4, flat=.4)
        for k in range(7):
            z = -1.5 + k * 1.5; g = r.choice((35, 70, 110, 150)); d = V(.6, math.sin(math.radians(g)), math.cos(math.radians(g))); p = V(z, 1.0, 0); e = p + d * r.uniform(1.6, 2.8); e[1] = max(.15, e[1]); m.path([p, (p + e) / 2 + V(0, .15, 0), e], .17, .05, 5, "bark", B)
        for k in range(6): g = r.uniform(-.5, .5); m.card((5.2 + k * .65, -.2, r.uniform(-.7, .9)), (3.0, r.uniform(-.8, .8), g), (r.uniform(-.8, .8), 3.0 - .25 * k, r.uniform(-.6, .6)), "cypress", "7a8a60", lambda v: V(0, .6, 1))
    board(m, (13.4, 0, -33.0), 4.3, 1.6, "CLOSED", 1.02, -2, -8, -2, seed=20)
    with m.at((13.0, 0, -29.4), y=-22): m.rod((-3.0, .34, 0), (3.1, .3, 0), .34, .24, 8, "bark", mul(B, .85), caps=2, vt=2.2); m.path([(1, .4, 0), (1.5, 1.3, .3), (1.6, 2.0, .2)], .1, .03, 4, "bark", B)
    for k in range(7): xx, ss = r.uniform(10.4, 15.5), r.uniform(26, 34); m.rod((xx, .08, -ss), (xx + r.uniform(.4, 1.2), .1, -ss + r.uniform(-.6, .6)), .05, .02, 4, "bark", mul(B, .8))
    barrel(m, 10.7, 19, seed=17); trestle(m, 11.1, 12, 3, 2.4, 14)

@model()
def snow_bank(m):      # the plough's last wall, a car inside it
    r = random.Random(7); S = "eef2f6"; m.tinted = 0
    mound(m, [(11.8, 38.0, 3.0, 2.1, 4.0), (14.4, 37.4, 3.6, 2.9, 4.4), (17.2, 36.4, 3.4, 2.3, 4.4), (13.0, 32.4, 4.0, .9, 4.0), (16.0, 31.8, 3.4, .8, 3.6), (11.4, 25.0, 2.0, .4, 3.4)], "plaster", S, 4, .16)
    wreck(m, 12.2, 34.6, "wagon", "8c4a3a", 64, -.15, 8, seed=15)
    for x, s in ((10.0, 30.0), (12.9, 29.2), (15.8, 28.4)): m.rod((x, 0, -s), (x + r.uniform(-.1, .1), 2.4, -s), .045, .045, 5, "plain", "d0581c"); m.rod((x, 1.7, -s), (x, 2.0, -s), .05, .05, 5, "plain", "eae6da")
    with m.at((15.4, 0, -33.4), y=-14):      # the plough's blade, and what is left of the truck behind it
        n = 6; P = [(0, 0, .5), (0, .25, .18), (0, .65, .02), (0, 1.1, .1), (0, 1.35, .35)]
        for p, q in zip(P, P[1:]): m.quad([(-1.9, p[1], p[2]), (1.9, p[1], p[2]), (1.9, q[1], q[2]), (-1.9, q[1], q[2])], "rustpaint", "c87a24", both=True)
    board(m, (13.9, 2.55, -36.2), 4.3, 1.7, "CLOSED", 1.05, -4, -8, 2, legs=False, seed=16); barrel(m, 10.5, 16, seed=18); trestle(m, 11.2, 21.5, 4, 2.4, 15)

@model()
def rockfall(m):      # the hillside came down
    r = random.Random(11); m.tinted = 1
    for k, (x, s, a) in enumerate(((11.5, 39.4, 3.4), (14.6, 38.2, 4.4), (17.6, 36.8, 3.9), (12.9, 42.6, 3.2), (16.2, 42.0, 4.2), (13.1, 35.0, 1.9), (10.7, 35.6, 1.7), (16.0, 34.0, 1.6), (11.6, 31.9, 1.0), (14.2, 32.0, 1.2), (12.7, 28.8, .7), (10.4, 28.4, .6), (15.4, 29.6, .8), (11.4, 24.0, .45), (13.4, 25.2, .5), (10.6, 19.4, .35))): m.rock((max(x, NEAR + a * .62), 0, -s), (a * 1.15, a * .9, a * 1.05), "rock", mul("ffffff", r.uniform(.86, 1.0)), 2 if a > 3 else 1, seed=80 + k, flat=.65, cuts=10)
    m.tinted = 0; wreck(m, 12.6, 36.9, "sedan", "a89a7a", 78, .1, 7, seed=16)
    for k in range(3):      # a torn length of guardrail
        with m.at((15.3 + k * .9, .25 + k * .35, -30.6 - k * .5), y=-30 + k * 14, z=12 + k * 8): m.box((0, 0, 0), (1.9, .3, .05), "corrugated", "9a9c98")
    board(m, (12.6, 0, -30.6), 4.0, 1.6, "CLOSED", 1.0, 4, -9, -1.5, seed=17); trestle(m, 11.0, 15, 4, 2.4, 16); barrel(m, 12.6, 20.5, seed=19)

@model()
def log_spill(m):      # a log truck lost its load
    r = random.Random(12); m.tinted = 0; stain(m, 13.4, 37, 4.6, 5.6, "4a4438", 14); B = "a5907a"
    def log(x, y, s, t, L, R_, pitch=0):
        with m.at((x, y + R_, -s), y=t, z=pitch):
            c = mul(B, r.uniform(.85, 1.1)); m.rod((-L / 2, 0, 0), (L / 2, 0, 0), R_, R_ * .9, 9, "bark", c, vt=2.0)
            for q, rr in ((-1, R_), (1, R_ * .9)): disc(m, q * L / 2, rr, "plain", "d8b88a", q, 9); disc(m, q * (L / 2 + .012), rr * .55, "plain", "b98a5a", q, 9)
    for k in range(4): log(13.9 + .1 * k, 0, 36.2 + k * .98, 5 - 3 * k, 8.4, .46)
    for k in range(3): log(13.7, .84, 36.75 + k * .98, 8 - 6 * k, 8.2, .45)
    for k in range(2): log(14.1, 1.64, 37.3 + k * .95, -4 + 9 * k, 7.8, .43)
    log(14.6, 0, 33.4, -34, 6.6, .42); log(12.4, 0, 31.0, 16, 5.2, .38); log(13.4, .6, 34.2, 24, 6.4, .36, 5)
    place(m, part(base.tractor, 4, "ffffff"), (17.8, .1, -31.4), 30, 6, 0, "3f6a54")
    board(m, (12.2, 0, -28.2), 4.2, 1.6, "NO EXIT", 1.0, 5, -7, 1.5, seed=19)
    barrel(m, 10.6, 18, seed=20); barrel(m, 12.4, 23.5, seed=21); trestle(m, 11.0, 11, 4, 2.4, 17)

@model(leaf=True)
def sand_drift(m):      # the desert has taken the ramp back
    r = random.Random(13); m.tinted = 1
    mound(m, [(12.6, 39.5, 4.6, 1.6, 7.5), (15.8, 38.0, 5.6, 2.5, 8.5), (19.0, 36.0, 4.0, 1.6, 7.0), (12.6, 31.0, 4.2, .75, 5.6), (16.0, 29.0, 3.6, .6, 5.6), (11.4, 22.0, 2.0, .35, 5.0)], "plaster", "ffffff", 5, .1, t=9)
    m.tinted = 0; wreck(m, 12.3, 34.4, "van", "8fa09a", 58, -.5, -9, 5, seed=17)
    for k, (x, s, h) in enumerate(((10.2, 30.2, 1.5), (12.0, 29.8, 1.2), (13.8, 29.2, 1.5), (15.7, 28.6, 1.1))): m.rod((x, -.2, -s), (x + r.uniform(-.2, .2), h, -s), .07, .06, 5, "bark", "a08c72", caps=True)
    for y in (.5, .95): m.rod((10.2, y, -30.2), (12.0, y - .1, -29.8), .012, .012, 3, "plain", "6a6258"); m.rod((12.0, y - .1, -29.8), (13.8, y, -29.2), .012, .012, 3, "plain", "6a6258")
    for x, s, k in ((11.2, 30.6, 1.1), (14.4, 30.0, 1.4), (16.2, 30.8, 1.0)): [m.card((x, 0, -s), (k * math.cos(g), 0, k * math.sin(g)), (0, k, 0), "tumble", "9a7a54") for g in (.3, 1.9)]
    board(m, (14.2, 2.1, -36.4), 4.3, 1.7, "CLOSED", 1.05, -5, -8, -3, legs=False, seed=18); trestle(m, 11.1, 17, 5, 2.4, 18); barrel(m, 12.8, 21, True, 22); barrel(m, 10.3, 10, seed=23)

if __name__ == "__main__":
    import multiprocessing as mp, models_exits as me
    base.MODELS.clear(); base.MODELS.update(me.MODELS); out = sys.argv[1]; os.makedirs(out, exist_ok=True); names = sys.argv[2:] or list(me.MODELS); idx = json.load(open(f"{out}/index.json")) if os.path.exists(f"{out}/index.json") else {}
    with mp.Pool(2) as p:
        for n, i, t in p.imap_unordered(base.write, [(out, n) for n in names]):
            idx[n] = i; print(f"{n:16s} {i['tris']:5d} tris {i['verts']:5d} verts {'leaf' if i['leaf'] else '    '} x {i['lo'][0]} to {i['hi'][0]}  high {i['hi'][1]}  s {-i['hi'][2]} to {-i['lo'][2]}  {t:.1f}s")
            if i["lo"][0] < NEAR: print(f"  !! {n} comes to {i['lo'][0]}, nearer to the road than {NEAR}")
            if -i["lo"][2] > FAR: print(f"  !! {n} reaches {-i['lo'][2]} m up the ramp, past {FAR}")
            if i["tris"] > 4800: print(f"  !! {n} is heavy")
    json.dump({k: idx[k] for k in me.MODELS if k in idx}, open(f"{out}/index.json", "w"), indent=0)
