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
            for q in (-1, 1): m.box((q * w * .36, 1.62, 0), (.2, .22, .12), "plain", "6a4a1c")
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
    board(m, (14.6, .9, -35.0), 4.4, 1.9, "NO EXIT", 1.0, -6, -10, 2, legs=False, seed=4)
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
