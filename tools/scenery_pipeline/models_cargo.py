"""The trailers, what they carry, what lies on the road to pick up, and the pieces of a roadblock and a race that are not scenery.
Same kit and same picture sheet as the roadside, its own folder:   python3 models_cargo.py <out folder> [names]   then
  godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<out folder> --to=res://assets/cargo/ --index=res://data/cargo_models.json
A trailer's place 0 is the tow ball, on the ground; +z is backwards (scripts/run_trailer.gd). Its wheels are a model of their own: they turn."""
import models as base, models2 as more
from models import *
MODELS = {}
def model(rays=40, far=None, ground=True, deep=1.0, **opt):
    def deco(f): MODELS[f.__name__] = (f, dict(rays=rays, far=far, ground=ground, deep=deep), opt); return f
    return deco
W, FRONT, BACK, AXLE, BED = 2.1, .85, 6.12, 4.6, .74      # its width, where the bed starts and ends, the middle of its axles, the height of the bed
STEEL, DARK, RUSTY = "5c5a56", "34322f", "6b4a38"

def frame(m, fenders=True, paint="ffffff"):      # tongue, rails, fenders, lamps: the same under all of them
    m.tinted = 0
    for s in (-1, 1):
        m.rod((s * .04, .47, .08), (s * .62, .52, 1.25), .055, .055, 6, "paintmetal", STEEL); m.box((s * .62, .5, (FRONT + BACK) / 2), (.1, .16, BACK - FRONT), "paintmetal", STEEL)
        m.rod((s * .05, .38, .12), (s * .2, .3, .55), .014, .014, 3, "rust", "9a948a"); m.rod((s * .2, .3, .55), (s * .36, .42, .85), .014, .014, 3, "rust", "9a948a")      # safety chains
    m.box((0, .42, .02), (.16, .16, .3), "paintmetal", "77746c"); m.box((0, .56, .02), (.1, .07, .18), "rust", "8a8478")      # the coupler over the ball
    m.rod((.2, .18, .62), (.2, .92, .62), .035, .035, 6, "paintmetal", "8c887e", caps=2); m.box((.2, .12, .62), (.2, .05, .2), "rust", "8a8478"); m.rod((.2, .9, .62), (.34, .96, .62), .015, .015, 4, "plain", "a09a90")      # the jack
    for z in (1.5, 2.6, 3.6, 5.6): m.box((0, .52, z), (1.3, .1, .08), "rust", RUSTY)
    m.box((0, .5, BACK + .02), (W, .16, .1), "paintmetal", STEEL)
    for s in (-1, 1):
        m.tinted = 0; m.box((s * .88, .56, BACK + .08), (.26, .12, .04), "plain", "5a120e"); m.box((s * .88, .40, BACK + .06), (.3, .11, .02), "plain", "f0e8d8"); m.tinted = 1
        if fenders:
            z0, z1 = AXLE - .98, AXLE + .98; pts = [(z0, .5), (z0 + .16, .78), (AXLE - .5, .86), (AXLE + .5, .86), (z1 - .16, .78), (z1, .5)]
            for a, b in zip(pts, pts[1:]):
                p = [(s * .8, a[1], a[0]), (s * 1.18, a[1], a[0]), (s * 1.18, b[1], b[0]), (s * .8, b[1], b[0])]; m.quad(p if s < 0 else p[::-1], "carpaint", paint, both=True)
                q = [(s * 1.18, a[1], a[0]), (s * 1.18, a[1] - .05, a[0]), (s * 1.18, b[1] - .05, b[0]), (s * 1.18, b[1], b[0])]; m.quad(q if s > 0 else q[::-1], "carpaint", mul(paint, .8), both=True)
    m.tinted = 0

def deck(m, rail="ffffff"):
    for k in range(7): x = -W / 2 + W * (k + .5) / 7; m.quad([(x - .145, BED, BACK), (x + .145, BED, BACK), (x + .145, BED, FRONT), (x - .145, BED, FRONT)], "planks", mul("b09a76", .9 + .06 * ((k * 5) % 4)), uv=[(k * .13, 0), (k * .13 + .12, 0), (k * .13 + .12, 2.2), (k * .13, 2.2)], both=True)
    m.quad([(-W / 2, BED - .1, FRONT), (W / 2, BED - .1, FRONT), (W / 2, BED - .1, BACK), (-W / 2, BED - .1, BACK)], "rust", DARK); m.tinted = 1
    for s in (-1, 1): m.box((s * W / 2, BED - .1, (FRONT + BACK) / 2), (.07, .15, BACK - FRONT), "carpaint", rail)
    m.box((0, BED - .1, FRONT), (W + .07, .15, .07), "carpaint", rail); m.box((0, BED - .1, BACK), (W + .07, .15, .07), "carpaint", rail); m.tinted = 0
    for s in (-1, 1):
        for z in (1.3, 2.4, 3.4, 5.9): m.box((s * (W / 2 + .05), BED - .06, z), (.05, .1, .1), "rust", "8a8478")

def headboard(m, h=.95):
    for s in (-1, 0, 1): m.box((s * .95, BED, FRONT + .04), (.07, h, .07), "paintmetal", STEEL)
    for k in range(3): m.box((0, BED + .08 + k * h / 3.2, FRONT + .04), (W - .06, .2, .05), "planks", mul("8f7b5c", .9 + .08 * k))

def strap(m, z, w, h, y=BED, col="c9772a"):      # a ratchet strap over a load w wide and h high
    a = w / 2 + .012
    for p in ([(-a, y, z + .03), (-a, y, z - .03), (-a, y + h + .012, z - .03), (-a, y + h + .012, z + .03)], [(a, y, z - .03), (a, y, z + .03), (a, y + h + .012, z + .03), (a, y + h + .012, z - .03)], [(-a, y + h + .014, z + .03), (-a, y + h + .014, z - .03), (a, y + h + .014, z - .03), (a, y + h + .014, z + .03)]): m.quad(p, "plain", col, both=True)

# ---------------------------------------------------------------- the trailers. A flatbed's loads are its variants; so are a box's doors and stalls.
@model(rays=48, ground=True)
def flatbed(m):
    frame(m); deck(m); headboard(m); r = random.Random(4)
    m.variant = 1      # lumber: two bundles on blocks
    for x in (-.5, .5):
        for row in range(6):
            for k in range(4):
                L = 4.7 + r.uniform(-.07, .07); c = mul("d8b684", r.uniform(.82, 1.06)); m.box((x + (k - 1.5) * .232, BED + .08 + row * .135, 3.45 + r.uniform(-.05, .05)), (.222, .118, L), "planks", c, skip="b" if row else "", dark=.8)
    for z in (1.6, 3.4, 5.2): m.box((0, BED, z), (1.95, .08, .1), "planks", "7a6448")
    for z in (1.75, 3.5, 5.2): strap(m, z, 1.95, .9)
    m.variant = 2      # scrap steel, held in by low sides
    for s in (-1, 1): m.box((s * (W / 2 - .02), BED, 3.5), (.05, .55, BACK - FRONT - .1), "corrugated", "8a5f46")
    m.box((0, BED, BACK - .04), (W - .06, .55, .05), "corrugated", "8a5f46"); cols = ["9a6a4c", "7d7a74", "a3552e", "6c7a78", "b08a4a", "8a3b2a"]
    v, fa = ico(2); n = v * V(.98, .62, 2.5) * (1 + .12 * np.sin(v * 9 + 1).sum(1))[:, None]; m.mesh(n + V(0, BED + .08, 3.5), fa, "rustpaint", "7a5a46", 1.0)
    for k in range(62):
        z = r.uniform(1.2, 5.7); x = r.uniform(-.62, .62); y = BED + .62 * math.sqrt(max(0, 1 - (x / 1.05) ** 2 - ((z - 3.5) / 2.75) ** 2)); c = cols[k % 6]; kind = k % 4
        with m.at((x, y, z), x=r.uniform(-28, 28), y=r.uniform(0, 180), z=r.uniform(-28, 28)):
            if kind == 0: m.box((0, 0, 0), (r.uniform(.5, .95), .04, r.uniform(.4, .8)), "rustpaint", c)
            elif kind == 1: m.rod((-.6, .06, 0), (.6, .1, 0), .05, .05, 6, "rust", c, caps=2)
            elif kind == 2: m.box((0, -.05, 0), (.34, .24, .42), "rust", c, taper=(.8, .8))
            else: m.rod((-.35, .05, 0), (.4, .05, .1), .13, .13, 8, "rustpaint", c, caps=2)
    tyre2(m, (.45, BED + .62, 4.5), 12, 70); tyre2(m, (-.4, BED + .64, 2.4), -15, 15)
    m.variant = 3      # old cedar logs, between stakes
    for s in (-1, 1):
        for z in (1.5, 3.4, 5.4): m.box((s * .98, BED, z), (.07, 1.05, .07), "paintmetal", STEEL)
    for row, n in enumerate((4, 3, 2)):
        for k in range(n):
            R = .225 + r.uniform(-.02, .02); x = (k - (n - 1) / 2) * .455; y = BED + .23 + row * .395; a, b = 1.05 + r.uniform(-.1, .12), 5.95 + r.uniform(-.2, .2); m.rod((x, y, a), (x, y + r.uniform(-.015, .015), b), R, R * .9, 9, "bark", mul("b07a5c", r.uniform(.85, 1.1)))
            for z, d in ((a, -1), (b, 1)):      # the cut ends: rings of pale and red wood
                for q0, q1, c in ((0, R * .55, "b05a3a"), (R * .55, R * .9, "d9b48a"), (R * .9, R * .985, "7a5442")):
                    for j in range(9):
                        g, h = j * TAU / 9, (j + 1) * TAU / 9; p = [(x + math.cos(t) * q, y + math.sin(t) * q, z + d * .004) for q, t in ((q0, g), (q1, g), (q1, h), (q0, h))]; m.quad(p if d > 0 else p[::-1], "plain", c)
    for z in (2.4, 4.6):      # chains over the top
        pts = [(-1.0, BED, z), (-.92, BED + .6, z), (-.5, BED + 1.22, z), (.5, BED + 1.22, z), (.92, BED + .6, z), (1.0, BED, z)]; [m.rod(a, b, .018, .018, 4, "rust", "a8a298") for a, b in zip(pts, pts[1:])]
    m.variant = 4      # V8 blocks, two rows on pallets
    for z in (1.55, 2.75, 3.95, 5.15):
        for x in (-.5, .5):
            with m.at((x, BED, z)):
                for k in range(3): m.box((0, .07, (k - 1) * .36), (.9, .03, .26), "planks", "a08a66")
                for k in (-1, 0, 1): m.box((k * .38, 0, 0), (.08, .07, 1.0), "planks", "8a7454")
                v8(m, ["c2592a", "3f5f86", "8a8880", "b8862e", "6d7d5a"][int(z * 3 + x * 2 + 3) % 5])
    for z in (1.55, 2.75, 3.95, 5.15): strap(m, z + .42, 1.75, .1)

def tyre2(m, at, x=0, z=0, r=.33, w=.2):      # a loose tyre
    with m.at(at, x=x, z=z):
        m.lathe([(r * .56, 0), (r * .93, 0), (r, w * .25), (r, w * .75), (r * .93, w), (r * .56, w), (r * .5, w * .5), (r * .56, 0)], 12, "plain", "2b2927")

def v8(m, paint):      # an engine on its pallet: block, two heads, covers, manifold with a carb, pulleys
    Y = .1; m.box((0, Y, 0), (.34, .2, .62), "plain", mul(paint, .62), taper=(1.15, 1)); m.box((0, Y + .18, 0), (.42, .2, .66), "plain", mul(paint, .85), taper=(1.25, 1))
    for s in (-1, 1):
        with m.at((s * .2, Y + .34, 0), z=-s * 42): m.box((0, 0, 0), (.2, .15, .64), "plain", mul(paint, .95)); m.box((0, .15, 0), (.16, .08, .6), "plain", "b9b5aa", taper=(.75, .95)); m.rod((s * .13, .02, -.26), (s * .13, .02, .26), .045, .045, 6, "rust", "a07050", caps=2)
    m.box((0, Y + .38, 0), (.2, .13, .44), "plain", "a39e92", taper=(.7, .8)); m.rod((0, Y + .5, -.02), (0, Y + .56, -.02), .14, .14, 10, "plain", "8c8a84", caps=True); m.rod((0, Y + .56, -.02), (0, Y + .6, -.02), .16, .15, 10, "plain", "c9c4b8", caps=True)
    m.rod((0, Y + .12, .33), (0, Y + .12, .39), .1, .1, 10, "plain", "3a3836", caps=True); m.rod((.06, Y + .36, .33), (.06, Y + .36, .38), .07, .07, 8, "plain", "4a4844", caps=True)

def shell(m, top, slats=False):      # the body of a box trailer from the bed to its roof
    z0, z1, a = FRONT + .02, BACK, W / 2; m.tinted = 1; C = "ffffff"; h = top - BED
    if not slats:
        for s in (-1, 1):
            p = [(s * a, BED, z0), (s * a, BED, z1), (s * a, top, z1), (s * a, top, z0)]; m.quad(p if s < 0 else p[::-1], "container", [mul(C, .78), mul(C, .78), rgb(C), rgb(C)])
            for k in range(9): z = z0 + .12 + (z1 - z0 - .24) * k / 8; m.box((s * (a + .012), BED, z), (.03, h, .05), "container", mul(C, .92), skip="b")
            m.box((s * (a + .02), BED, (z0 + z1) / 2), (.05, .1, z1 - z0), "paintmetal", mul(C, .6)); m.box((s * (a + .012), top - .09, (z0 + z1) / 2), (.05, .1, z1 - z0), "paintmetal", mul(C, .75))
        m.quad([(a, BED, z0), (-a, BED, z0), (-a, top, z0), (a, top, z0)], "container", mul(C, .9))
    r0 = [(-a, top), (-a + .16, top + .07), (a - .16, top + .07), (a, top)]
    for p, q in zip(r0, r0[1:]): m.quad([(p[0], p[1], z1), (q[0], q[1], z1), (q[0], q[1], z0), (p[0], p[1], z0)], "corrugated" if slats else "container", mul("f4f2ea", .95))
    for z, d in ((z1, 1), (z0, -1)): t = [(p[0], p[1], z) for p in r0]; m.quad(t[::-1] if d > 0 else t, "container", mul(C, .8))
    m.tinted = 0

def backdoors(m, top):      # two doors with bars, hinges and a placard
    z = BACK; h = top - BED; m.tinted = 1
    for s in (-1, 1): m.box((s * .51, BED + .04, z + .01), (.98, h - .1, .05), "container", "eeeade")
    m.tinted = 0; m.box((0, BED + .02, z + .03), (.025, h - .06, .03), "plain", "2a2826")
    for s in (-1, 1):
        m.rod((s * .2, BED + .08, z + .07), (s * .2, top - .1, z + .07), .018, .018, 5, "plain", "b4b0a6"); m.box((s * .3, BED + .55, z + .075), (.24, .04, .03), "plain", "c8c4ba"); [m.box((s * 1.0, BED + y, z + .04), (.08, .07, .04), "rust", "8a8478") for y in (.15, .7, 1.2)]
    put(m, "+z", (-.62, BED + .78, z + .04), .5, .34, HAZ)

@model(rays=48, ground=True, deep=.62)
def box(m):
    frame(m); top = 2.3
    m.quad([(-W / 2, BED, BACK), (W / 2, BED, BACK), (W / 2, BED, FRONT), (-W / 2, BED, FRONT)], "planks", "7a6a52"); m.quad([(-W / 2, BED - .03, FRONT), (W / 2, BED - .03, FRONT), (W / 2, BED - .03, BACK), (-W / 2, BED - .03, BACK)], "rust", DARK)
    m.variant = 1; shell(m, top); backdoors(m, top)
    put(m, "-x", (-W / 2 - .02, 1.15, 2.7), 1.9, .75, KEEP); put(m, "+x", (W / 2 + .02, 1.15, 2.7), 1.9, .75, KEEP)
    for v in (2, 3):      # a stock trailer: rails you can see the animals through
        m.variant = v; a = W / 2; z0, z1 = FRONT + .03, BACK; low = BED + .62; m.tinted = 1
        for s in (-1, 1):
            p = [(s * a, BED, z0), (s * a, BED, z1), (s * a, low, z1), (s * a, low, z0)]; m.quad(p if s < 0 else p[::-1], "corrugated", "ffffff"); p = p[::-1]; m.quad([(q[0] - s * .02, q[1], q[2]) for q in (p if s < 0 else p[::-1])], "corrugated", "8a8880")
            for y in (low + .16, low + .46, low + .76): m.box((s * a, y - .02, (z0 + z1) / 2), (.035, .09, z1 - z0), "paintmetal", "f2f0e8")
            for k in range(6): m.box((s * a, BED, z0 + (z1 - z0) * k / 5), (.07, top - BED, .07), "paintmetal", "dedacf")
        for z in (z0, z1):
            m.box((0, BED, z), (W, .62, .04), "corrugated", "ffffff"); [m.box((0, y - .02, z), (W, .09, .04), "paintmetal", "f2f0e8") for y in (low + .16, low + .46, low + .76)]; m.box((0, BED, z), (.07, top - BED, .07), "paintmetal", "dedacf")
        for k in range(6): m.box((0, top - .07, z0 + (z1 - z0) * k / 5), (W + .04, .07, .06), "paintmetal", "dedacf")
        for s in (-1, 1): m.box((s * a, top - .07, (z0 + z1) / 2), (.07, .07, z1 - z0), "paintmetal", "dedacf")
        m.tinted = 0; r = random.Random(v)
        if v == 2: [cow(m, (x, BED, z), y, c) for x, z, y, c in ((-.5, 1.95, 8, "a0623a"), (.48, 2.3, 176, "d8c8ac"), (-.46, 3.9, 184, "6a4a34"), (.5, 4.2, -5, "b87a4a"), (0, 5.35, 92, "c8b090"))]
        else:
            for x, z, y in ((-.45, 2.2, 6), (.5, 2.7, 172), (-.4, 4.6, 186), (.45, 4.9, -8)): gator(m, (x, BED + .05, z), y)
            m.quad([(-1.0, BED + .04, BACK - .05), (1.0, BED + .04, BACK - .05), (1.0, BED + .04, FRONT + .1), (-1.0, BED + .04, FRONT + .1)], "plain", "4a5a48")

def blob(m, c, s, col, layer="plain", sub=1, x=0, y=0, z=0): v, fa = ico(sub); R = rot(x, y, z); m.mesh((v * V(*s) / 2) @ R.T + V(*c), fa, layer, col, .15)
def cow(m, at, y, col):      # a longhorn, as much of one as shows between the rails
    with m.at(at, y=y):
        w = "efe6d6"; blob(m, (0, .88, 0), (.52, .62, 1.35), col, sub=2); blob(m, (0, 1.0, -.5), (.44, .56, .55), mul(col, .95)); blob(m, (0, 1.2, -.86), (.27, .32, .5), mul(col, 1.05), x=35); blob(m, (0, 1.08, -1.08), (.18, .17, .2), w); blob(m, (.2, .95, .25), (.22, .4, .45), w)
        for sx in (-1, 1):
            m.rod((sx * .1, 1.33, -.78), (sx * .42, 1.36, -.8), .035, .028, 5, "plain", "e6dcc4"); m.rod((sx * .42, 1.36, -.8), (sx * .6, 1.5, -.86), .028, .006, 5, "plain", "cfc0a0")
            for lz in (-.42, .45): m.rod((sx * .16, 0, lz), (sx * .17, .68, lz), .05, .09, 5, "plain", mul(col, .8))
def gator(m, at, y):
    with m.at(at, y=y):
        g = "86995f"; d = "65754a"; blob(m, (0, .2, 0), (.5, .3, 1.15), g, "bark", 2); blob(m, (0, .2, -.75), (.34, .22, .6), g, "bark"); m.box((0, .13, -1.25), (.2, .09, .6), "bark", g, taper=(.8, .95)); m.box((0, .05, -1.22), (.2, .06, .56), "plain", "c9bf9a")
        m.rod((0, .2, .4), (.12, .15, 1.0), .17, .09, 6, "bark", g); m.rod((.12, .15, 1.0), (.35, .12, 1.45), .09, .02, 6, "bark", d)
        for k in range(7): [m.box((sx * .09, .33 - abs(k - 3) * .014, -.5 + k * .17), (.05, .06, .09), "plain", d, taper=(.3, .4)) for sx in (-1, 1)]
        for sx in (-1, 1): blob(m, (sx * .09, .31, -.98), (.07, .07, .09), "d8c24a"); [m.rod((sx * .2, .16, z), (sx * .36, .02, z + .05), .06, .04, 5, "bark", d) for z in (-.4, .4)]

@model(rays=48, ground=True)
def tanker(m):
    frame(m); n = 18; a, b = .98, .72; cy = BED + .1 + b; z0, z1 = FRONT + .25, BACK - .1
    ring = [(math.cos(k * TAU / n) * a, math.sin(k * TAU / n) * b) for k in range(n)]; nrm = [unit(V(math.cos(k * TAU / n) / a, math.sin(k * TAU / n) / b, 0)) for k in range(n)]
    secs = [(z0 - .16, .55), (z0 - .1, .86), (z0, 1), (z1, 1), (z1 + .1, .86), (z1 + .16, .55)]; m.tinted = 1
    for (za, ka), (zb, kb) in zip(secs, secs[1:]):
        for k in range(n):
            j = (k + 1) % n; P = lambda q, kk, z: (ring[q][0] * kk, cy + ring[q][1] * kk, z); t = V(0, 0, (ka - kb) * 2.2); stripe = "ffffff" if ring[k][1] + ring[j][1] > -.55 else "8c8a84"
            m.quad([P(k, ka, za), P(j, ka, za), P(j, kb, zb), P(k, kb, zb)], "paintmetal", stripe, n=[unit(nrm[k] + t), unit(nrm[j] + t), unit(nrm[j] + t), unit(nrm[k] + t)])
    for z, k, d in ((secs[0][0], .55, -1), (secs[-1][0], .55, 1)):
        for q in range(n): t = [(0, cy, z + d * .03), (ring[q][0] * k, cy + ring[q][1] * k, z), (ring[(q + 1) % n][0] * k, cy + ring[(q + 1) % n][1] * k, z)]; t = t if d > 0 else [t[0], t[2], t[1]]; m.tri(t, [(0, 0), (.2, 0), (0, .2)], "paintmetal", "f0eee6", n=[(0, 0, d)] * 3)
    m.tinted = 0
    for z in (z0 + .35, (z0 + z1) / 2, z1 - .35):      # bands and saddles
        for k in range(n): j = (k + 1) % n; q = 1.012; m.quad([(ring[k][0] * q, cy + ring[k][1] * q, z - .05), (ring[j][0] * q, cy + ring[j][1] * q, z - .05), (ring[j][0] * q, cy + ring[j][1] * q, z + .05), (ring[k][0] * q, cy + ring[k][1] * q, z + .05)], "paintmetal", "6a675f", n=[nrm[k], nrm[j], nrm[j], nrm[k]])
        m.box((0, BED - .12, z), (1.5, .42, .14), "paintmetal", STEEL)
    m.box((0, cy + b - .01, (z0 + z1) / 2), (.42, .04, z1 - z0 - .5), "corrugated", "8a877c"); m.rod((0, cy + b, 2.7), (0, cy + b + .15, 2.7), .24, .24, 12, "paintmetal", "a6a298", caps=True); m.rod((0, cy + b + .15, 2.7), (0, cy + b + .19, 2.7), .27, .27, 12, "paintmetal", "c4c0b4", caps=True)
    for s in (-1, 1): m.rod((s * .2, BED - .1, z1 + .2), (s * .2, cy + b + .06, z1 + .14), .022, .022, 5, "plain", "a8a49a")
    for k in range(5): m.rod((-.2, BED + .12 + k * .28, z1 + .2), (.2, BED + .12 + k * .28, z1 + .2), .016, .016, 4, "plain", "a8a49a")
    put(m, "+z", (.58, cy - .28, z1 + .13), .42, .42, HAZ); m.box((-.62, .62, BACK - .05), (.34, .3, .2), "paintmetal", "b03a26"); m.rod((-.62, .78, BACK + .05), (-.62, .78, BACK + .14), .07, .07, 8, "plain", "c8a04a", caps=True)      # the valve box
    [put(m, d, (s * (a + .02), cy - .16, 3.6), 1.6, .42, HAZ) for s, d in ((-1, "-x"), (1, "+x"))]

@model(rays=48, ground=True)
def hauler(m):      # a low open deck with ramps at the back and a car chained down on it; the cars are its variants
    frame(m); m.variant = 0
    for s in (-1, 1):      # two steel runways, with the hole between them
        m.box((s * .68, BED - .12, (FRONT + BACK) / 2), (.62, .1, BACK - FRONT), "corrugated", "75726a"); m.tinted = 1; m.box((s * 1.02, BED - .12, (FRONT + BACK) / 2), (.08, .2, BACK - FRONT), "carpaint", "ffffff"); m.tinted = 0
        with m.at((s * .68, BED - .02, BACK + .02), x=-72): m.box((0, 0, 0), (.5, .06, .95), "corrugated", "8a867c", x=0)
    for z in (1.1, 2.4, 3.7, 5.0, 5.9): m.box((0, BED - .14, z), (1.5, .08, .1), "paintmetal", STEEL)
    m.box((0, BED - .02, FRONT + .15), (.5, .34, .3), "paintmetal", "a8842c"); m.rod((-.2, BED + .16, FRONT + .34), (.2, BED + .16, FRONT + .34), .08, .08, 8, "rust", "8a8478", caps=2)      # the winch
    for v, kind in ((1, "sedan"), (2, "pickup"), (3, "wagon")):
        m.variant = v; r = random.Random(v + 3); c = {"sedan": "7f9a8c", "pickup": "b0683a", "wagon": "c2a35c"}[kind]; sub = M(v + 20); base.car(sub, kind, r); keep = m.x[-1]
        with m.at((0, BED - .04, 3.62), k=.965):
            R, o = m.x[-1]
            for i in range(len(sub.P)): m.P.append([R @ q + o for q in sub.P[i]]); m.N.append([unit(R @ q) for q in sub.N[i]]); m.C.append([tuple(a * b for a, b in zip(q, rgb(c))) for q in sub.C[i]] if sub.T[i] else sub.C[i]); m.U.append(sub.U[i]); m.L.append(sub.L[i]); m.F.append(v); m.T.append(0)
        for s in (-1, 1): [m.rod((s * .55, BED + .22, z), (s * .95, BED - .02, z + d), .016, .016, 4, "rust", "b0aaa0") for z, d in ((1.5, -.35), (5.7, .25))]

@model(rays=24, ground=False)
def trailer_wheel(m):      # its axle along x, its face to +x
    more.tyre(m, .12, 0, 0, .36, .24)

@model(rays=8, ground=False)
def trailer_lamps(m):      # lit by the material
    for s in (-1, 1): m.box((s * .88, .555, BACK + .1), (.27, .13, .03), "plain", "ffffff")

# ---------------------------------------------------------------- things lying on the road; they turn round their middle, their foot at 0
@model(rays=48, ground=False)
def pick_gas(m):      # a jerrycan
    c = "c4301f"; m.slab([(-.27, 0), (.27, 0), (.3, .04), (.3, .58), (.2, .7), (-.24, .7), (-.3, .62), (-.3, .04)], .24, "plain", c, edge=mul(c, .8))
    for s in (-1, 1):
        for a, b in (((-.2, .12), (.2, .52)), ((-.2, .52), (.2, .12))): m.rod((a[0], a[1], s * .125), (b[0], b[1], s * .125), .018, .018, 4, "plain", mul(c, 1.25))
        for p in (((-.22, .08), (.22, .08)), ((.22, .08), (.22, .56)), ((.22, .56), (-.22, .56)), ((-.22, .56), (-.22, .08))): m.rod((*p[0], s * .122), (*p[1], s * .122), .014, .014, 4, "plain", mul(c, 1.15))
    for z in (-.07, 0, .07): m.rod((-.16, .76, z), (.06, .76, z), .016, .016, 5, "plain", mul(c, .7)); [m.rod((x, .68, z), (x, .76, z), .016, .016, 4, "plain", mul(c, .7)) for x in (-.16, .06)]
    m.rod((.16, .66, 0), (.27, .8, 0), .05, .05, 8, "plain", "d8b23c", caps=True); m.box((0, .24, .122), (.2, .2, .012), "plain", "f0e6cc"); m.box((0, .24, -.122), (.2, .2, .012), "plain", "f0e6cc")
@model(rays=48, ground=False)
def pick_ammo(m):      # an ammo can, its lid up, a belt of rounds hanging out
    c = "5d6b3c"; m.box((0, 0, 0), (.62, .4, .3), "plain", c, skip="t", dark=.85); m.quad([(-.3, .3, .14), (.3, .3, .14), (.3, .3, -.14), (-.3, .3, -.14)], "plain", "25291c")
    [m.box((x, .38, 0), (.02, .03, .3), "plain", mul(c, 1.2)) for x in (-.3, .3)]; [m.box((0, .38, z), (.62, .03, .02), "plain", mul(c, 1.2)) for z in (-.14, .14)]
    with m.at((0, .4, -.15), x=-70): m.box((0, 0, .15), (.64, .05, .32), "plain", mul(c, 1.1)); m.rod((-.12, .07, .15), (.12, .07, .15), .014, .014, 5, "plain", "30342a")
    m.box((0, .12, .152), (.34, .1, .01), "plain", "e8c84a"); m.box((.315, .15, 0), (.03, .16, .1), "plain", "30342a")
    for k in range(13):
        t = k / 12; x = -.22 + .44 * t; y = .36 + .1 * math.sin(t * math.pi) if k < 9 else .36 - (k - 8) * .062; z = .02 if k < 9 else .19; x = x if k < 9 else .12 + (k - 9) * .012
        q = (lambda a, b, r0, r1, col: m.rod(a, b, r0, r1, 6, "plain", col, caps=2)); d = V(0, .0, .1) if k < 9 else V(.1, 0, 0); p = V(x, y, z); q(p - d, p + d * .5, .02, .02, "d8a43c"); q(p + d * .5, p + d * 1.1, .016, .003, "b5683a")
@model(rays=48, ground=False)
def pick_paint(m):      # a tin of paint, its lid half off, running down its side (the paint takes the tint)
    m.lathe([(.0, 0), (.25, 0), (.262, .015), (.25, .03), (.25, .5), (.262, .515), (.262, .535), (.235, .535)], 18, "plain", "b9b7b0"); m.tinted = 1; m.lathe([(.237, .5), (0, .5)], 18, "plain", "ffffff"); m.lathe([(.252, .12), (.252, .38)], 18, "plain", "ffffff")
    for k, (a, l, w) in enumerate(((.3, .34, .1), (.62, .22, .07), (.05, .18, .07), (2.9, .26, .09), (4.4, .2, .08))):
        p = lambda g, r, y: (math.cos(g) * r, y, math.sin(g) * r); g0, g1 = a - w * 1.6, a + w * 1.6; m.quad([p(g1, .262, .535 - l), p(g0, .262, .535 - l), p(g0, .268, .54), p(g1, .268, .54)], "plain", "ffffff", both=True); blob(m, p(a, .262, .535 - l), (w * .8, w * .9, w * .8), "ffffff")
    with m.at((-.1, .56, -.06), z=14, x=-10): m.tinted = 0; m.rod((0, 0, 0), (0, .02, 0), .25, .25, 16, "plain", "cfcdc6", caps=2); m.tinted = 1; m.rod((0, .02, 0), (0, .026, 0), .19, .17, 12, "plain", "ffffff", caps=True)
    m.tinted = 0; pts = [(math.cos(t) * .28, .5 + math.sin(t) * -.2, .0 + .27 * 0 + math.sin(t) * .26) for t in [math.pi * k / 10 for k in range(11)]]; [m.rod(a, b, .009, .009, 4, "plain", "8a8880") for a, b in zip(pts, pts[1:])]

# ---------------------------------------------------------------- the roadblock's own: fuel you can shoot, a barrel that burns. And the race's finish.
@model(rays=40)
def fuel_drums(m):
    for k, (x, z) in enumerate(((-.42, -.3), (.3, -.42), (-.05, .36), (.62, .25))):
        c = mul("c83a22", .95 + .05 * (k % 2)); m.rod((x, 0, z), (x, .92, z), .3, .3, 12, "paintmetal", c, caps=True); [m.rod((x, y, z), (x, y + .035, z), .315, .315, 12, "paintmetal", mul(c, 1.15)) for y in (.02, .3, .6, .87)]
        m.rod((x, .48, z), (x, .58, z), .304, .304, 12, "plain", "f0d25a")
    with m.at((.1, .92, -.05), x=0, y=20): m.rod((0, 0, 0), (0, .9, 0), .29, .29, 12, "paintmetal", "b8321e", caps=True); m.rod((0, .4, 0), (0, .52, 0), .295, .295, 12, "plain", "f0d25a")
    put(m, "+z", (0, .95, .34), .5, .5, HAZ); m.box((0, .9, .3), (.54, .56, .05), "rust", "6a5c50")
@model(rays=40)
def burn_barrel(m):
    m.lathe([(.29, 0), (.3, .9), (.27, .9), (.26, .7), (0, .66)], 12, "rust", "8a5a40")
    for k in range(5): a = k * 1.3; m.rod((math.cos(a) * .1, .6, math.sin(a) * .1), (math.cos(a) * .24, 1.1 + .06 * k, math.sin(a) * .22), .03, .025, 4, "bark", "3a302a")
@model(rays=32, far=3)
def finish(m):      # a gantry over the road: 8.6 m either side of the middle, its banner checkered
    r = random.Random(2)
    for s in (-1, 1):
        x = s * 8.7
        for dx, dz in ((-.3, -.3), (.3, -.3), (.3, .3), (-.3, .3)): m.rod((x + dx, 0, dz), (x + dx, 8.0, dz), .05, .05, 5, "rustpaint", "c8c4ba")
        for k in range(8):
            for a, b in (((-.3, -.3), (.3, -.3)), ((.3, -.3), (.3, .3)), ((.3, .3), (-.3, .3)), ((-.3, .3), (-.3, -.3))): m.rod((x + a[0], k * 1.0, a[1]), (x + b[0], k + 1.0, b[1]), .025, .025, 3, "rustpaint", "a8a498")
        for k in range(3): m.rod((x + (k - 1) * .62, 0, 1.0 + (k % 2) * .2), (x + (k - 1) * .62, .9, 1.0 + (k % 2) * .2), .3, .3, 10, "rustpaint", ("d8462c", "e8e2d2", "d8462c")[k], caps=True)
        for k in range(4): y = 1.2 + k * 1.5; w = .9; m.quad([(x - s * .36, y, .34), (x - s * .36 - s * w, y + .25, .34), (x - s * .36, y + .55, .34)] + [(x - s * .36, y + .55, .34)], "plain", "f2ead8" if k % 2 else "1a1a1c", both=True)
    for z in (-.3, .3): [m.rod((-8.7, y, z), (8.7, y, z), .05, .05, 5, "rustpaint", "c8c4ba") for y in (6.5, 8.0)]
    n = 22; w = 16.6 / n
    for j in range(3):
        for i in range(n):
            f = lambda q, y: .34 + .06 * math.sin(q * 1.1 + y); x0, x1 = -8.3 + i * w, -8.3 + (i + 1) * w; y0, y1 = 6.35 + j * .56, 6.35 + (j + 1) * .56; c = "151517" if (i + j) % 2 else "f4efe2"; m.quad([(x0, y0, f(x0, y0)), (x1, y0, f(x1, y0)), (x1, y1, f(x1, y1)), (x0, y1, f(x0, y1))], "plain", c, both=True)
    m.quad([(-8.7, .02, .5), (8.7, .02, .5), (8.7, .02, -.5), (-8.7, .02, -.5)], "plain", "eee8da")

if __name__ == "__main__":
    import multiprocessing as mp, models_cargo as me
    base.MODELS.clear(); base.MODELS.update(me.MODELS); out = sys.argv[1]; os.makedirs(out, exist_ok=True); names = sys.argv[2:] or list(MODELS); idx = json.load(open(f"{out}/index.json")) if os.path.exists(f"{out}/index.json") else {}
    with mp.Pool(2) as p:
        for n, i, t in p.imap_unordered(base.write, [(out, n) for n in names]): idx[n] = i; print(f"{n:16s} {i['tris']:5d} tris {i['verts']:5d} verts v{i['variants']} {t:.1f}s")
    json.dump({k: idx[k] for k in MODELS if k in idx}, open(f"{out}/index.json", "w"), indent=0)
