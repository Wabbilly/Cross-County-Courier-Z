"""What lies on the road to pick up, and the pieces of a roadblock and a race that are not scenery: same kit and same picture sheet as the roadside, its own folder.
The trailers share the folder but are made in tools/trailers, with a kit and pictures of their own; this packs them too:   python3 models_cargo.py <out folder> [names]   then
  godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<out folder> --to=res://assets/cargo/ --index=res://data/cargo_models.json
"""
import models as base, models2 as more
from models import *
MODELS = {}
def model(rays=40, far=None, ground=True, deep=1.0, **opt):
    def deco(f): MODELS[f.__name__] = (f, dict(rays=rays, far=far, ground=ground, deep=deep), opt); return f
    return deco
def blob(m, c, s, col, layer="plain", sub=1, x=0, y=0, z=0): v, fa = ico(sub); R = rot(x, y, z); m.mesh((v * V(*s) / 2) @ R.T + V(*c), fa, layer, col, .15)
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
    import multiprocessing as mp, models_cargo as me; sys.path.append(os.path.join(HERE, "../trailers")); import trailers
    base.MODELS.clear(); base.MODELS.update(me.MODELS); out = sys.argv[1]; os.makedirs(out, exist_ok=True); every = list(MODELS) + list(trailers.MODELS); names = sys.argv[2:] or every; idx = json.load(open(f"{out}/index.json")) if os.path.exists(f"{out}/index.json") else {}
    with mp.Pool(2) as p:
        for n, i, t in p.imap_unordered(base.write, [(out, n) for n in names if n in MODELS]): idx[n] = i; print(f"{n:16s} {i['tris']:5d} tris {i['verts']:5d} verts v{i['variants']} {t:.1f}s")
    towed = [n for n in names if n in trailers.MODELS]; idx.update(trailers.build(out, towed) if towed else {}); json.dump({k: idx[k] for k in every if k in idx}, open(f"{out}/index.json", "w"), indent=0)
