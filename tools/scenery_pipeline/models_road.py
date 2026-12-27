"""What lies on the road to be steered round (scripts/run_hazards.gd): wrecked cars on their wheels, their side and their roof, a semi, loose trailers, a helicopter,
what the country drops there, and the small stuff in between. Same kit and picture sheets as the roadside, a folder of their own:
  python3 models_road.py <out folder> [names]   then
  godot --headless --path . -s tools/scenery_pipeline/pack_models.gd -- --from=<out folder> --to=res://assets/road/ --index=res://data/road_models.json
Every model lies the way it is met, its foot at 0, its middle at 0, its length along z; the traffic comes from +z. How wide and long it is for the rules is measured from
the model itself (solid(), into data/road_models.json), so what you see is what you hit. Long things are made in two halves that meet at z = 0: a blast throws each its own way.
tinted = 1 takes the paint (cars), the rock or the wood of the country."""
import models as base, models2 as more, models_cargo as cargo
from models import *
from models_exits import trestle, barrel, brush, disc, RED, WHITE, BLACK
MODELS = {}
def model(rays=40, far=None, ground=True, deep=1.0, **opt):
    def deco(f): MODELS[f.__name__] = (f, dict(rays=rays, far=far, ground=ground, deep=deep), opt); return f
    return deco
P, DARK, STEEL, RUSTY, TYRE = "ffffff", "2b2825", "5c5a56", "6b4a38", "2a2826"

# ---------------------------------------------------------------- tools
def bx(m, c, s, layer, col, **k):      # a box with its underside, for what may be seen from below
    k.setdefault("x", 1e-4); m.box(c, s, layer, col, **k)
def sub(f, n, *a, **k): s = M(n); f(s, *a, **k); return s      # another model built by itself first; n = its dice
def put_in(m, s, at=(0, 0, 0), yaw=0, roll=0, pitch=0, warp=None, only=None, tint=None, first=None):
    """Another model, put down somewhere. warp bends its corners first (metal that gave way); only = one of its variants; tint = a colour that stays; first = a turn before the others."""
    with m.at(at, y=yaw):
        with m.at((0, 0, 0), z=roll):
            with m.at((0, 0, 0), x=pitch):
                R, o = m.x[-1]
                for i in range(len(s.P)):
                    if only is not None and s.F[i] % 16 not in (0, only): continue
                    p, n = s.P[i], s.N[i]
                    if warp is not None:
                        q = [warp(np.asarray(v, float)) for v in p]
                        flat = all(np.allclose(n[0], v) for v in n)
                        if flat: k = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(k); n = [k / l] * 3 if l > 1e-9 else n
                        p = q
                    c = [tuple(a * b for a, b in zip(v, rgb(tint))) for v in s.C[i]] if s.T[i] and tint else s.C[i]
                    m.P.append([R @ v + o for v in p]); m.N.append([unit(R @ v) for v in n]); m.C.append(c); m.U.append(s.U[i]); m.L.append(s.L[i]); m.F.append(m.variant); m.T.append(0 if tint else s.T[i])
def settle(m, start, foot=0.0):      # what was built since "start" is let down until its lowest corner is on the road, and moved so its middle is at 0
    Q = np.array(m.P[start:]).reshape(-1, 3); lo, hi = Q.min(0), Q.max(0); d = V(-(lo[0] + hi[0]) / 2, foot - lo[1], -(lo[2] + hi[2]) / 2)
    for i in range(start, len(m.P)): m.P[i] = [v + d for v in m.P[i]]
    return d
def shards(m, r, n, wide, long, col="9fb4b8"):      # glass on the road, flat bits that catch the light
    t = m.tinted; m.tinted = 0
    for _ in range(n):
        x, z, a, s = r.uniform(-wide, wide), r.uniform(-long, long), r.uniform(0, 6.3), r.uniform(.03, .08); q = [(x + math.cos(a + k * 2.1) * s, .012, z + math.sin(a + k * 2.1) * s) for k in range(3)]; m.tri(q[::-1], [(0, 0), (.02, 0), (0, .02)], "plain", mul(col, r.uniform(.7, 1.2)), [(0, 1, 0)] * 3)
    m.tinted = t

# ---------------------------------------------------------------- a car, whole all round: it is seen from above, from beside and from below
CARS = {      # length, hood at the nose and at the windscreen, deck, belt, roof; glass house: bottom z0 z1, roof z0 z1
    "sedan": dict(L=4.95, nose=.80, cowl=.95, deck=.96, belt=.97, roof=1.42, g=(-.95, 1.55, -.32, .92)),
    "wagon": dict(L=4.95, nose=.82, cowl=.96, deck=1.0, belt=.99, roof=1.50, g=(-.95, 2.34, -.32, 2.1)),
    "pickup": dict(L=5.3, nose=.98, cowl=1.10, deck=1.12, belt=1.12, roof=1.80, g=(-1.05, .52, -.5, .42)),
    "van": dict(L=5.0, nose=1.08, cowl=1.18, deck=1.2, belt=1.18, roof=2.08, g=(-1.75, 2.42, -1.25, 2.34))}
SILL, CREASE, BELT = .81, .90, .85      # half widths
def auto(m, kind, hood="shut", door=False, flats=(), glass=True, seed=1, off=()):
    """hood: shut, up or gone. door: the driver's stands open. flats: which wheels are flat (0..3). off: which are missing."""
    C = CARS[kind]; r = random.Random(seed); h = C["L"] / 2; ax = h * .61; wy, wr = .33, .335; y0, yc = .30, .70; m.tinted = 1
    hw = lambda y: SILL + (CREASE - SILL) * min(1, max(0, (y - y0) / (yc - y0))) if y <= yc else CREASE + (BELT - CREASE) * min(1, (y - yc) / max(.05, C["belt"] - yc))
    arch = lambda z: [(z - .44, y0), (z - .41, y0 + .2), (z - .25, y0 + .345), (z, y0 + .385), (z + .25, y0 + .345), (z + .41, y0 + .2), (z + .44, y0)]
    low = [(-h + .04, y0 + .12)] + arch(-ax) + arch(ax) + [(h - .04, y0 + .12), (h, yc), (-h, yc)]
    g0, g1, t0, t1 = C["g"]
    if kind == "pickup": top = [(-h, yc), (h, yc), (h - .03, C["deck"] - .02), (h - .08, C["deck"]), (g1 + .05, C["belt"]), (g0, C["cowl"]), (-h + .16, C["nose"]), (-h + .03, C["nose"] - .07)]
    else: top = [(-h, yc), (h, yc), (h - .03, C["deck"] - .07), (h - .12, C["deck"]), (g1, C["belt"]), (g0, C["cowl"]), (-h + .16, C["nose"]), (-h + .03, C["nose"] - .07)]
    for s in (-1, 1):
        for poly, shade in ((low, .93), (top, 1.0)):
            for t in ears(poly):
                q = [(s * hw(y), y, z) for z, y in t]; q = q if s > 0 else q[::-1]
                a = np.cross(V(*q[1]) - V(*q[0]), V(*q[2]) - V(*q[0])); q = q if a[0] * s > 0 else q[::-1]
                m.tri(q, [(v[2] / 3.2 + .3, -v[1] / 3.2) for v in q], "carpaint", mul(P, shade))
        m.tinted = 0
        for z in (-ax, ax):      # the wheel wells
            a = arch(z); [m.quad([(s * hw(p[1]), p[1], p[0]), (s * hw(q[1]), q[1], q[0]), (s * .46, q[1], q[0]), (s * .46, p[1], p[0])][:: s], "plain", "1c1a19") for p, q in zip(a, a[1:])]
            m.quad([(s * .46, y0 - .02, z - .44), (s * .46, y0 - .02, z + .44), (s * .46, y0 + .39, z + .3), (s * .46, y0 + .39, z - .3)][:: -s], "plain", "171615")
        for z in ((g0 + .12, (t0 + t1) / 2 + .1) + (((g1 - .3),) if kind in ("sedan", "wagon") else ())):      # door gaps
            m.quad([(s * (hw(y) + .004), y, z + d) for y, d in ((y0 + .06, -.008), (y0 + .06, .008))] + [(s * (CREASE + .004), yc, z + .008), (s * (CREASE + .004), yc, z - .008)], "plain", "1d1b1a", both=True); m.quad([(s * (CREASE + .004), yc, z - .008), (s * (CREASE + .004), yc, z + .008), (s * (BELT + .004), C["belt"] - .03, z + .008), (s * (BELT + .004), C["belt"] - .03, z - .008)], "plain", "1d1b1a", both=True)
        zh = (t0 + t1) / 2 - .14; bx(m, (s * (hw(.8) + .012), .8, zh), (.03, .035, .15), "paintmetal", "b8b4aa"); m.quad([(s * (CREASE + .012), yc - .03, -h + .5), (s * (CREASE + .012), yc - .03, h - .4), (s * (CREASE + .012), yc + .015, h - .4), (s * (CREASE + .012), yc + .015, -h + .5)][:: -s], "paintmetal", "8f8b82")
        m.tinted = 1
    # over the top: hood, cowl, deck; the pickup has a bed instead
    strip = lambda a, b, lay="carpaint", c=P: m.quad([(-hw(a[1]), a[1], a[0]), (hw(a[1]), a[1], a[0]), (hw(b[1]), b[1], b[0]), (-hw(b[1]), b[1], b[0])][::-1] if a[0] < b[0] else [(-hw(a[1]), a[1], a[0]), (hw(a[1]), a[1], a[0]), (hw(b[1]), b[1], b[0]), (-hw(b[1]), b[1], b[0])], lay, c)
    n0, n1 = (-h + .16, C["nose"]), (g0, C["cowl"])
    if hood == "shut": strip(n0, n1)
    else:      # the bay, with an engine in it
        m.tinted = 0; strip((n0[0], n0[1] - .1), (n1[0], n1[1] - .12), "plain", "1b1918"); bx(m, (0, n0[1] - .28, (n0[0] + n1[0]) / 2 + .1), (.5, .3, .62), "rust", "77706a", taper=(.8, .9)); m.rod((0, n0[1] + .0, (n0[0] + n1[0]) / 2 + .1), (0, n0[1] + .09, (n0[0] + n1[0]) / 2 + .1), .19, .19, 10, "plain", "8a4a30", caps=True); m.tinted = 1
        for s in (-1, 1): m.quad([(s * BELT, n0[1], n0[0]), (s * BELT, n1[1], n1[0]), (s * (BELT - .13), n1[1], n1[0]), (s * (BELT - .13), n0[1], n0[0])][:: -s], "carpaint", P)
        if hood == "up":
            l = n1[0] - n0[0]
            with m.at((0, n1[1] + .02, n1[0] - .02), x=47, z=-3): m.box((0, 0, -l / 2), (1.5, .035, l * .97), "carpaint", P); m.tinted = 0; m.quad([(-.68, -.004, -.05), (.68, -.004, -.05), (.68, -.004, -l + .1), (-.68, -.004, -l + .1)][::-1], "rust", "4a413a"); m.tinted = 1
    if kind == "pickup":
        zb0, zb1, y1 = g1 + .1, h - .1, C["deck"]; m.tinted = 0; m.quad([(-.72, .62, zb1), (.72, .62, zb1), (.72, .62, zb0), (-.72, .62, zb0)], "corrugated", "5a5048"); m.tinted = 1
        for s in (-1, 1): m.quad([(s * .72, .62, zb0), (s * .72, .62, zb1), (s * .72, y1, zb1), (s * .72, y1, zb0)][:: -s], "carpaint", mul(P, .7)); m.quad([(s * .72, y1, zb0), (s * .72, y1, zb1), (s * BELT, y1, zb1), (s * BELT, y1, zb0)][:: -s], "carpaint", P)
        m.quad([(-.72, .62, zb0), (.72, .62, zb0), (.72, y1, zb0), (-.72, y1, zb0)], "carpaint", mul(P, .7)); m.quad([(.72, .62, zb1), (-.72, .62, zb1), (-.72, y1, zb1), (.72, y1, zb1)], "carpaint", mul(P, .7)); strip((zb1, y1), (h - .08, C["deck"])); strip((g1 - .02, y1), (zb0, y1))
    elif g1 < h - .3: strip((g1, C["belt"]), (h - .12, C["deck"]))
    # nose and tail
    for (z, s) in ((-h, -1), (h, 1)):
        yt = C["nose"] - .07 if s < 0 else C["deck"] - (.07 if kind != "pickup" else .02); zt = z - s * .03
        q = [(-CREASE, yc, z), (CREASE, yc, z), (hw(yt), yt, zt), (-hw(yt), yt, zt)]; m.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "carpaint", mul(P, .92)); q = [(-hw(y0 + .12), y0 + .12, z - s * .04), (hw(y0 + .12), y0 + .12, z - s * .04), (CREASE, yc, z), (-CREASE, yc, z)]; m.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "carpaint", mul(P, .85))
        ye = C["nose"] if s < 0 else C["deck"]; ze = -h + .16 if s < 0 else (h - .12 if kind != "pickup" else h - .08); q = [(-hw(yt), yt, zt), (hw(yt), yt, zt), (hw(ye), ye, ze), (-hw(ye), ye, ze)]; m.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], "carpaint", P)
    m.tinted = 0; put(m, "-z", (0, .52, -h + .01), 1.66, .34, NOSE); [put(m, "+z", (s * .62, .55, h - .005), .44, .2, TAIL) for s in (-1, 1)]; put(m, "+z", (0, .54, h - .005), .34, .17, (B, 0, 3, 2, 1))
    for z in (-h - .07, h + .07): bx(m, (0, .36, z), (1.84, .16, .13), "rustpaint", "c0bcb0"); bx(m, (0, .33, z * .985), (1.2, .1, .2), "rust", "55504a")
    # the glass house
    b, t, y, top_ = BELT - .03, .64 if kind != "van" else .74, C["belt"], C["roof"]; m.tinted = 1
    m.quad([(-t, top_, t1), (t, top_, t1), (t, top_, t0), (-t, top_, t0)], "carpaint", P); m.tinted = 0; m.quad([(-t + .05, top_ - .03, t0 + .05), (t - .05, top_ - .03, t0 + .05), (t - .05, top_ - .03, t1 - .05), (-t + .05, top_ - .03, t1 - .05)], "plain", "3a3630")
    yc_ = C["cowl"]; m.cell([(b, yc_, g0), (-b, yc_, g0), (-t, top_, t0), (t, top_, t0)], *(SHIELD if glass else SIDEGL)); m.cell([(-b, y, g1), (b, y, g1), (t, top_, t1), (-t, top_, t1)], *SIDEGL)
    for s in (-1, 1):
        q = [V(s * b, y if z else yc_, zz) for z, zz in ((0, g0), (1, g1))] + [V(s * t, top_, t1), V(s * t, top_, t0)]; q = q if s < 0 else [q[1], q[0], q[3], q[2]]; m.tinted = 1; m.quad(q, "carpaint", mul(P, .9)); m.tinted = 0
        lo, hi = lambda z: V(s * (b - (b - t) * .12 + .012), y + (top_ - y) * .12, z), lambda z: V(s * (b - (b - t) * .86 + .012), y + (top_ - y) * .86, z); zz = lambda k, u: g0 + (g1 - g0) * k + ((t0 + (t1 - t0) * k) - (g0 + (g1 - g0) * k)) * u
        for k0, k1 in {"sedan": ((.14, .49), (.53, .86)), "wagon": ((.12, .36), (.39, .62), (.66, .92)), "pickup": ((.17, .88),), "van": ((.09, .34),)}[kind]:
            w = [lo(zz(k0, .12)), lo(zz(k1, .12)), hi(zz(k1, .86)), hi(zz(k0, .86))]; m.cell(w if s < 0 else [w[1], w[0], w[3], w[2]], *SIDEGL)
        bx(m, (s * (b + .11), y + .06, g0 + .5), (.16, .11, .07), "paintmetal", "8f8b82")      # mirrors
    if door:      # the driver's, swung open, and the dark where it was
        zd0, zd1 = g0 + .12, (t0 + t1) / 2 + .1; l = zd1 - zd0; m.quad([(-hw(y0 + .1) - .008, y0 + .1, zd0), (-hw(y0 + .1) - .008, y0 + .1, zd1), (-CREASE - .008, yc, zd1), (-CREASE - .008, yc, zd0)], "plain", "1a1817"); m.quad([(-CREASE - .008, yc, zd0), (-CREASE - .008, yc, zd1), (-BELT - .008, y - .03, zd1), (-BELT - .008, y - .03, zd0)], "plain", "1a1817")
        with m.at((-CREASE, 0, zd0), y=-62): m.tinted = 1; m.box((0, y0 + .08, l / 2), (.09, y - y0 - .1, l), "carpaint", P); m.tinted = 0; m.quad([(.05, y0 + .14, .05), (.05, y0 + .14, l - .05), (.05, y - .08, l - .05), (.05, y - .08, .05)][::-1], "plain", "4a4238"); [m.rod((0, y - .04, a), (0, top_ - .12, a + d), .02, .02, 4, "paintmetal", "8f8b82") for a, d in ((.12, .3), (l - .04, -.02))]; m.rod((0, top_ - .12, .42), (0, top_ - .12, l - .06), .02, .02, 4, "paintmetal", "8f8b82")
    # wheels, and what hangs under the floor
    for k, (s, z) in enumerate(((-1, -ax), (1, -ax), (-1, ax), (1, ax))):
        if k in off: m.rod((s * .62, wy, z), (s * .74, wy, z), .15, .15, 10, "rust", "8a6a50", caps=2); continue
        flat = k in flats; more.tyre(m, s * .86, wy - (.05 if flat else 0), z, wr * (.93 if flat else 1), .2)
    Y = y0 - .02; m.quad([(-.8, Y, -h + .3), (.8, Y, -h + .3), (.8, Y, h - .25), (-.8, Y, h - .25)], "rust", "4a423b")
    for s in (-1, 1): bx(m, (s * .4, Y - .09, 0), (.09, .09, C["L"] * .82), "rust", RUSTY)
    for z in (-ax, -.5, .6): bx(m, (0, Y - .07, z), (.95, .07, .12), "rust", "5a4636")
    bx(m, (0, Y - .17, -ax + .1), (.42, .17, .62), "rust", "3c3833", taper=(1.1, 1.1)); m.rod((0, Y - .06, -ax + .4), (0, Y - .06, -.35), .14, .09, 8, "rust", "6a645c"); m.rod((0, Y - .06, -.35), (0, wy - .08, ax), .038, .038, 6, "plain", "7a756c")
    m.rod((-.72, wy, ax), (.72, wy, ax), .05, .05, 6, "rust", "54483e"); m.rod((0, wy, ax - .16), (0, wy, ax + .16), .15, .13, 8, "rust", "6a5a4c", caps=2); m.rod((-.7, wy - .06, -ax), (.7, wy - .06, -ax), .035, .035, 5, "rust", "54483e")
    m.rod((.24, Y - .07, -ax + .4), (.24, Y - .06, .15), .032, .032, 6, "rust", "a0745a"); m.rod((.24, Y - .08, .15), (.24, Y - .08, .85), .1, .1, 8, "rust", "9a7a60", caps=2); m.rod((.24, Y - .06, .85), (.55, Y - .02, h - .05), .03, .03, 6, "rust", "a0745a")
    bx(m, (0, Y - .15, h - .62), (.95, .15, .55), "paintmetal", "77736a")

KINDS = ("sedan", "wagon", "pickup", "van")
def crumple(kind, nose=.0, roof=1.0, seed=1, push=(0, 0)):
    """What a crash does to the metal: the nose shoved in, the roof let down to a share of its height (push = and shoved aside, along), dents all over."""
    C = CARS[kind]; h = C["L"] / 2; r = random.Random(seed); f = [r.uniform(0, 6) for _ in range(6)]
    def w(p):
        x, y, z = p
        if nose and z < -h + 1.35:
            k = min(1, (-h + 1.35 - z) / 1.35); z += nose * k ** 1.4 * (.8 + .35 * math.sin(x * 3 + f[0]) + .2 * math.sin(y * 9 + f[1])); y += .16 * nose * k * math.sin(z * 7 + f[2]) * (1 if y > .5 else .2)
        if roof < 1 and y > C["belt"] - .01:
            k = (y - C["belt"]) / (C["roof"] - C["belt"]); y = C["belt"] + (y - C["belt"]) * (roof + .1 * math.sin(z * 2.2 + f[3]) + .06 * math.sin(x * 4 + f[4])); x += push[0] * k; z += push[1] * k
        d = .02 * (math.sin(z * 5 + f[5]) + math.sin(y * 8 + z * 3 + f[1]))
        return V(x + (d if x > .7 else -d if x < -.7 else 0), y, z)
    return w

@model(rays=48, cut=9)      # (cut: an open door is not the car)
def car_up(m):      # left where they stopped: a wheel flat, the hood up, a door open, the nose shoved in
    for v, (k, o, n) in enumerate((("sedan", dict(hood="up", flats=(0, 2)), .1), ("wagon", dict(door=True, flats=(1,)), .34), ("pickup", dict(hood="up", door=True, off=(0,)), .12), ("van", dict(door=True, flats=(3, 1)), .42)), 1):
        m.variant = v; put_in(m, sub(auto, v, k, seed=v, **o), (0, -.02, 0), roll=(3.2 if k == "pickup" else 1.2 if v % 2 else -1.2), pitch=(2.6 if k == "pickup" else 0), warp=crumple(k, n, seed=v)); shards(m, random.Random(v), 16, 1.1, 2.6)

@model(rays=48)
def car_side(m):      # on the driver's side, leaning on the edge of the roof
    for v, k in enumerate(KINDS, 1):
        m.variant = v; a = len(m.P); put_in(m, sub(auto, v, k, hood="gone" if v == 1 else "shut", glass=v != 4, seed=v + 10, off=(1,) if v == 2 else ()), roll={"sedan": 104, "wagon": 102, "pickup": 97, "van": 93}[k], pitch=random.Random(v).uniform(-2, 2), warp=crumple(k, .16 * (v % 2) + .06, .94, v + 4)); settle(m, a, -.015); shards(m, random.Random(v + 5), 22, 1.2, 2.6)

@model(rays=48)
def car_roof(m):      # on its roof, which gave way; the nose hangs down to the road
    for v, k in enumerate(KINDS, 1):
        m.variant = v; a = len(m.P); put_in(m, sub(auto, v, k, glass=False, seed=v + 20, off=(3,) if v == 1 else (), flats=(0,)), roll=180, pitch={"sedan": 7.5, "wagon": 5.0, "pickup": 9.0, "van": 2.5}[k], warp=crumple(k, .12, {"sedan": .62, "wagon": .6, "pickup": .55, "van": .72}[k], v + 8, (.1 * (-1) ** v, .06))); settle(m, a, -.02); shards(m, random.Random(v + 9), 26, 1.2, 2.4)

# ---------------------------------------------------------------- the semi: a truck, and its trailer in two halves that meet where they tore
def rig_truck(m):      # nose at -z, 6.9 m; the trailer sat on the plate round z = 2.2
    m.tinted = 1; W = 1.16
    m.slab([(-3.25, .95), (-1.15, .95), (-1.15, 2.02), (-3.05, 1.72), (-3.25, 1.55)], 1.62, "carpaint", P, "x", edge=mul(P, .94))
    m.slab([(-1.2, .8), (.5, .8), (.5, 3.0), (-.66, 3.0), (-1.18, 2.02)], 2.24, "carpaint", P, "x", edge=mul(P, .96)); m.box((0, .85, 1.12), (2.36, 2.3, 1.28), "carpaint", mul(P, .97)); m.slab([(-.5, 3.0), (1.74, 3.15), (1.74, 3.62), (1.2, 3.62)], 2.0, "carpaint", P, "x", edge=mul(P, .92))
    for s in (-1, 1):      # fenders over the front wheels, steps, tanks
        a = [(-3.2, .82), (-3.12, 1.12), (-2.72, 1.3), (-2.1, 1.28), (-1.72, 1.02), (-1.6, .7)]
        for p, q in zip(a, a[1:]): m.quad([(s * .78, p[1], p[0]), (s * 1.24, p[1], p[0]), (s * 1.24, q[1], q[0]), (s * .78, q[1], q[0])][:: -s], "carpaint", P, both=True); m.quad([(s * 1.24, p[1], p[0]), (s * 1.24, p[1] - .1, p[0]), (s * 1.24, q[1] - .1, q[0]), (s * 1.24, q[1], q[0])][:: s], "carpaint", mul(P, .85), both=True)
    m.tinted = 0
    for s in (-1, 1):
        m.rod((s * .98, .72, -.75), (s * .98, .72, .95), .32, .32, 12, "paintmetal", "b4b0a6", caps=2); [m.rod((s * .98, .72, z), (s * .98, .72, z + .05), .335, .335, 12, "plain", "4a4845") for z in (-.4, .5)]
        q = [(s * (W - .035), 1.98, -1.08), (s * (W - .035), 1.98, -.05), (s * (W - .035), 2.78, -.05), (s * (W - .035), 2.78, -.68)]; m.cell(q if s < 0 else [q[1], q[0], q[3], q[2]], *SIDEGL); put(m, "-x" if s < 0 else "+x", (s * 1.18, 2.2, 1.1), .6, .5, SIDEGL)
        m.rod((s * 1.05, .95, 1.98), (s * 1.05, 3.95, 1.98), .085, .085, 8, "paintmetal", "c4c0b6", caps=True); m.rod((s * 1.05, 1.5, 1.98), (s * 1.05, 2.6, 1.98), .13, .13, 8, "paintmetal", "9a968c")
        bx(m, (s * 1.34, 2.0, -1.05), (.1, .62, .2), "paintmetal", "9a968c"); m.rod((s * 1.1, 2.55, -1.0), (s * 1.34, 2.55, -1.05), .02, .02, 4, "plain", "6a665e")
        more.tyre(m, s * 1.2, .5, -2.42, .5, .3); [more.tyre(m, s * 1.22, .5, z, .5, .56) for z in (1.95, 3.1)]
        bx(m, (s * .43, .8, 1.35), (.1, .22, 5.2), "rust", STEEL); m.quad([(s * .7, .25, 3.68), (s * 1.2, .25, 3.68), (s * 1.2, .95, 3.68), (s * .7, .95, 3.68)], "plain", "1e1c1b", both=True)
    m.cell([(1.0, 2.05, -1.2), (-1.0, 2.05, -1.2), (-.98, 2.92, -.74), (.98, 2.92, -.74)], *SHIELD)
    m.quad([(.66, 1.05, -3.26), (-.66, 1.05, -3.26), (-.62, 1.58, -3.26), (.62, 1.58, -3.26)], "corrugated", "a8a49a"); [m.box((s * .62, 1.08, -3.27), (.26, .3, .06), "plain", "e6e2d4") for s in (-1, 1)]; bx(m, (0, .55, -3.34), (2.4, .42, .2), "paintmetal", "c4c0b6")
    for z in (0, 1.0, 2.2, 3.4): bx(m, (0, .84, z), (.8, .14, .14), "rust", RUSTY)
    m.rod((0, 1.03, 2.5), (0, 1.12, 2.5), .55, .55, 14, "rust", "3f3a35", caps=2); bx(m, (0, .72, -2.3), (.6, .4, 1.3), "rust", "55504a"); [m.rod((-1.0, .5, z), (1.0, .5, z), .07, .07, 6, "rust", "54483e") for z in (-2.42, 1.95, 3.1)]; [m.rod((0, .5, z - .2), (0, .5, z + .2), .2, .2, 9, "rust", "6a5a4c", caps=2) for z in (1.95, 3.1)]; m.rod((0, .75, -1.6), (0, .55, 1.8), .05, .05, 6, "plain", "7a756c")

HALF, TW, TOP, FLOOR = 6.2, 1.27, 3.95, 1.16
def rig_half(m, back):      # half of a box trailer, 6.2 m, open where it tore (at +z in front, -z behind)
    r = random.Random(7 + back); a, b = -HALF / 2, HALF / 2; tear = b if not back else a; C = P; m.tinted = 1
    for s in (-1, 1):
        q = [(s * TW, FLOOR, a), (s * TW, FLOOR, b), (s * TW, TOP, b), (s * TW, TOP, a)]; m.quad(q[:: -s], "container", [mul(C, .8), mul(C, .8), rgb(C), rgb(C)][:: -s])
        for k in range(8): m.box((s * (TW + .015), FLOOR + .05, a + .4 + k * (HALF - .8) / 7), (.04, TOP - FLOOR - .1, .06), "container", mul(C, .9), skip="b")
        m.box((s * (TW + .02), FLOOR - .06, 0), (.07, .16, HALF), "paintmetal", mul(C, .7)); m.box((s * (TW + .02), TOP - .12, 0), (.07, .14, HALF), "paintmetal", mul(C, .82))
    m.quad([(-TW, TOP, b), (TW, TOP, b), (TW, TOP, a), (-TW, TOP, a)], "container", mul(C, .96)); [m.box((0, TOP - .015, a + .5 + k * (HALF - 1.0) / 5), (2 * TW, .035, .07), "container", mul(C, .88)) for k in range(6)]
    m.tinted = 0
    for s in (-1, 1): m.quad([(s * (TW - .05), FLOOR, a + .02), (s * (TW - .05), FLOOR, b - .02), (s * (TW - .05), TOP - .04, b - .02), (s * (TW - .05), TOP - .04, a + .02)][:: s], "planks", "6a5c4a")
    m.quad([(-TW, TOP - .05, a), (TW, TOP - .05, a), (TW, TOP - .05, b), (-TW, TOP - .05, b)], "container", "4a4844"); m.quad([(-TW, FLOOR, b), (TW, FLOOR, b), (TW, FLOOR, a), (-TW, FLOOR, a)], "planks", "7a6850"); m.quad([(-TW, FLOOR - .04, a), (TW, FLOOR - .04, a), (TW, FLOOR - .04, b), (-TW, FLOOR - .04, b)], "rust", "3a342f")
    for s in (-1, 1): bx(m, (s * .5, FLOOR - .36, 0), (.12, .32, HALF - .1), "rust", STEEL)
    for k in range(9): bx(m, (0, FLOOR - .14, a + .35 + k * (HALF - .7) / 8), (2.4, .1, .09), "rust", RUSTY)
    d = 1 if not back else -1      # the torn end: bent sheets sticking out, and what it carried
    for k in range(9): x = -TW + .14 + k * .29; l = r.uniform(.12, .5); m.quad([(x, TOP - .02, tear), (x + .26, TOP - .02, tear), (x + .2, TOP + r.uniform(-.25, .12), tear + d * l), (x + .05, TOP + r.uniform(-.25, .12), tear + d * l)], "container", mul("b8b4aa", r.uniform(.7, 1)), both=True)
    for s in (-1, 1):
        for k in range(6): y = FLOOR + .1 + k * .45; l = r.uniform(.1, .42); m.quad([(s * TW, y, tear), (s * TW, y + .4, tear), (s * (TW + r.uniform(-.2, .12)), y + .33, tear + d * l), (s * (TW + r.uniform(-.2, .12)), y + .07, tear + d * l)], "container", mul("b8b4aa", r.uniform(.7, 1)), both=True)
    for k in range(7): q = r.uniform(.55, .85); m.box((r.uniform(-.75, .75), FLOOR + (0 if k < 4 else .7), tear - d * r.uniform(.5, 2.4)), (q, q * .9, q), "planks", mul("a98f68", r.uniform(.75, 1.1)), y=r.uniform(-20, 20))
    if not back:
        m.tinted = 1; m.quad([(TW, FLOOR, a), (-TW, FLOOR, a), (-TW, TOP, a), (TW, TOP, a)], "container", mul(C, .9)); m.tinted = 0
        for s in (-1, 1): bx(m, (s * .75, .12, a + 2.7), (.14, 1.0, .14), "rust", STEEL); bx(m, (s * .75, .05, a + 2.7), (.32, .07, .32), "rust", STEEL)
        m.rod((0, FLOOR - .4, a + .9), (0, FLOOR - .04, a + .9), .07, .07, 8, "rust", "8a8278")
    else:
        for s in (-1, 1): put(m, "+z", (s * .62, FLOOR + .02, b), 1.2, TOP - FLOOR - .08, MDOOR); [m.rod((s * x, FLOOR + .05, b + .06), (s * x, TOP - .06, b + .06), .022, .022, 5, "plain", "b4b0a6") for x in (.3, .92)]; put(m, "+z", (s * 1.0, FLOOR - .24, b), .3, .16, TAIL)
        bx(m, (0, .55, b - .05), (2.3, .14, .12), "paintmetal", "b0aca0"); [bx(m, (s * .8, .6, b - .06), (.08, .5, .1), "rust", STEEL) for s in (-1, 1)]
        for z in (b - 2.6, b - 1.35): [more.tyre(m, s * 1.24, .5, z, .5, .56) for s in (-1, 1)]; m.rod((-1.0, .5, z), (1.0, .5, z), .075, .075, 6, "rust", "54483e"); [bx(m, (s * .5, .5, z), (.1, .38, .9), "rust", "4a423b") for s in (-1, 1)]
        for s in (-1, 1): m.quad([(s * .72, .2, b - .72), (s * 1.24, .2, b - .72), (s * 1.24, .9, b - .72), (s * .72, .9, b - .72)], "plain", "1e1c1b", both=True)

@model(rays=40)
def semi_cab(m):      # 1 standing, its nose shoved in; 2 on its side
    def shove(p): x, y, z = p; k = max(0, min(1, (-1.9 - z) / 1.4)); return V(x + .06 * k * math.sin(y * 7), y - .1 * k * k, z + .4 * k ** 1.3 * (1 + .35 * math.sin(x * 4)))
    m.variant = 1; put_in(m, sub(rig_truck, 1), (0, -.02, -.2), warp=shove); shards(m, random.Random(1), 24, 1.5, 3.2)
    m.variant = 2; a = len(m.P); put_in(m, sub(rig_truck, 1), roll=93, warp=shove); settle(m, a, -.02); shards(m, random.Random(2), 24, 1.9, 3.4)
@model(rays=40)
def semi_box(m):      # front and back half standing (1, 2) and on their side (3, 4)
    for v, back, roll in ((1, 0, 0), (2, 1, 0), (3, 0, 90), (4, 1, 90)):
        m.variant = v; a = len(m.P); put_in(m, sub(rig_half, 3, back), roll=roll); d = V(0, 0, 0)
        Q = np.array(m.P[a:]).reshape(-1, 3); up = -Q[:, 1].min() if roll else 0; aside = -(Q[:, 0].min() + Q[:, 0].max()) / 2 if roll else 0
        for i in range(a, len(m.P)): m.P[i] = [q + V(aside, up - .015, 0) for q in m.P[i]]

# ---------------------------------------------------------------- the helicopter: what is left of the cabin, and the tail it lost
def ring(z, w, y0, y1, n=14, e=2.6):      # a rounded box, cut across: half width w, from y0 to y1
    c, h = (y0 + y1) / 2, (y1 - y0) / 2; f = lambda t: math.copysign(abs(t) ** (2 / e), t); return [V(f(math.sin(k * TAU / n)) * w, c - f(math.cos(k * TAU / n)) * h, z) for k in range(n)]
def loft(m, rings, lay, col, look=None, cap=(True, True), inside=None):
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            j = (k + 1) % n; q = [a[k], a[j], b[j], b[k]]; mid = sum(q) / 4; l, c, t = look(mid, k) if look else (lay, col, None); m.quad(q, l, c, tint=t)
            if inside: m.quad(q[::-1], "rust", inside, tint=0)
    for i, d in ((0, -1), (-1, 1)):
        if cap[0 if i == 0 else 1]:
            c = sum(rings[i]) / n
            for k in range(n): j = (k + 1) % n; t = [c, rings[i][k], rings[i][j]] if d > 0 else [c, rings[i][j], rings[i][k]]; t = t[::-1] if d > 0 else t[::-1]; m.tri(t, [(v[0] / 3, v[1] / 3) for v in t], lay, col)
def heli_cabin(m):
    m.tinted = 1; S = [(-3.05, .2, .62, .98), (-2.78, .56, .42, 1.3), (-2.25, .88, .28, 1.72), (-1.45, 1.1, .22, 2.12), (-.3, 1.16, .2, 2.22), (1.5, 1.14, .22, 2.22), (2.25, .86, .55, 2.12), (2.9, .5, .98, 1.9)]
    GL = "2c383c"
    def look(p, k):
        if p[2] < -1.35 and p[1] > 1.02 and p[2] > -2.95: return "plain", mul(GL, 1.0 + .5 * (k % 3 == 0)), 0
        if p[2] < -1.6 and p[1] < .62 and abs(p[0]) > .2: return "plain", GL, 0      # the chin windows
        return "rustpaint", P if p[1] > .95 else mul(P, .8), None
    loft(m, [ring(*q) for q in S], "rustpaint", P, look, cap=(True, False), inside="3a3632"); m.tinted = 0
    for z0, w0, a0, b0, z1, w1, a1, b1 in ((-2.78, .56, .42, 1.3, -1.45, 1.1, .22, 2.12),):      # the frame of the windscreen
        m.rod((0, 1.33, -2.76), (0, 2.13, -1.5), .035, .035, 4, "paintmetal", "8a867c")
        for s in (-1, 1): m.rod((s * .52, 1.12, -2.7), (s * .92, 2.0, -1.46), .035, .035, 4, "paintmetal", "8a867c"); m.rod((s * .86, 1.0, -2.3), (s * 1.12, 1.02, -1.4), .03, .03, 4, "paintmetal", "8a867c")
    for s in (-1, 1):      # the doorway, a frame round the dark, a seat inside; one door hangs off its rail
        x = s * 1.172; m.quad([(x, .42, -.95), (x, .42, 1.1), (x * .985, 1.92, 1.1), (x * .985, 1.92, -.95)][:: -s], "plain", "141414")
        for q0, q1 in (((x, .4, -.97), (x, 1.94, -.97)), ((x, .4, 1.12), (x, 1.94, 1.12)), ((x, 1.94, -.97), (x, 1.94, 1.9)), ((x, .4, -.97), (x, .4, 1.12))): m.rod(q0, q1, .035, .035, 4, "paintmetal", "9a968c")
        m.quad([(x * 1.004, .46, -.1), (x * 1.004, .46, .95), (x * 1.0, 1.0, .95), (x * 1.0, 1.0, -.1)][:: -s], "plain", "5a3a2a"); m.tinted = 1
        with m.at((s * 1.23, .42 if s > 0 else .3, 1.62), z=-s * (3 if s > 0 else 14), x=0 if s > 0 else 9): m.box((0, 0, 0), (.06, 1.46, 1.1), "rustpaint", P); m.tinted = 0; put(m, "-x" if s < 0 else "+x", (s * .03, .72, 0), .74, .56, SIDEGL)
        m.tinted = 0; m.quad([(s * 1.176, .98, -.98), (s * 1.176, .98, -1.36), (s * 1.16, 1.1, -1.36), (s * 1.17, 1.1, -.98)][:: s], "plain", "e8e2d2")
    m.quad([(1.178, .30, 1.12), (1.178, .30, 1.5), (1.165, .42, 1.5), (1.178, .42, 1.12)][::-1], "plain", "e8e2d2")
    m.tinted = 1; m.box((0, 2.12, .5), (1.26, .62, 2.5), "rustpaint", mul(P, .94), taper=(.78, .82), shift=(0, .1)); m.tinted = 0; m.quad([(.44, 2.26, -.78), (-.44, 2.26, -.78), (-.38, 2.62, -.62), (.38, 2.62, -.62)], "plain", "141414"); [m.rod((s * .26, 2.42, 1.6), (s * .34, 2.52, 2.15), .15, .17, 9, "rust", "4a4038", caps=2) for s in (-1, 1)]
    m.rod((0, 2.6, .35), (0, 3.2, .3), .11, .09, 8, "paintmetal", "9a968c"); m.rod((0, 3.12, .3), (0, 3.3, .3), .2, .16, 9, "rust", "6a645c", caps=2)
    B = "3b3a38"      # the blades: one bent down over the nose, one snapped off short
    def blade(p, w=.21, tip=True):
        for (a, b) in zip(p, p[1:]):
            a, b = V(*a), V(*b); u = unit(np.cross(b - a, V(0, 1, 0))) * w; t = V(0, .028, 0); m.quad([a - u + t, a + u + t, b + u + t, b - u + t][::-1], "plain", B); m.quad([a - u - t, a + u - t, b + u - t, b - u - t], "plain", mul(B, .8)); [m.quad([a + q * u - t, b + q * u - t, b + q * u + t, a + q * u + t][:: int(q)], "plain", "57544f") for q in (-1., 1.)]
        if tip: a, b = V(*p[-2]), V(*p[-1]); d = unit(b - a) * .34; u = unit(np.cross(b - a, V(0, 1, 0))) * (w + .004); m.quad([b - d - u + V(0, .032, 0), b - d + u + V(0, .032, 0), b + u + V(0, .032, 0), b - u + V(0, .032, 0)][::-1], "plain", "d8a81e", both=True)
    blade([(0, 3.22, .3), (.5, 3.3, -1.0), (1.1, 3.0, -2.3), (1.75, 2.1, -3.5)]); blade([(0, 3.22, .3), (-.35, 3.3, 1.5), (-.52, 3.42, 1.95)], tip=False)
    for x, y, k, h in ((-1.12, -.42, -.98, .02), (1.74, .79, 1.3, .53)):      # skids: one sticks up, the one it lies on is folded out flat beside it
        m.path([(x, y + .16, -2.1), (x, y, -1.75), (x, y, 1.7)], .045, .045, 6, "paintmetal", "77736a"); [m.path([(math.copysign(.6, x), .3, z), (k, h, z), (x, y, z)], .04, .04, 6, "paintmetal", "77736a") for z in (-1.0, 1.0)]
    r = random.Random(5)
    for k in range(10): a = k * TAU / 10; p = V(math.sin(a) * .5, 1.44 - math.cos(a) * .46, 2.9); q = p + V(math.sin(a) * r.uniform(-.1, .12), -math.cos(a) * r.uniform(-.1, .1), r.uniform(.15, .5)); m.tri([p, p + V(.16 * math.cos(a), .16 * math.sin(a), 0), q], [(0, 0), (.1, 0), (0, .1)], "rust", "7a7066"); m.tri([p + V(.16 * math.cos(a), .16 * math.sin(a), 0), p, q], [(0, 0), (.1, 0), (0, .1)], "rust", "5a5048")
def heli_boom(m):
    m.tinted = 1; loft(m, [ring(-2.7, .46, 1.0, 1.86, 10, 2.2), ring(-1.0, .36, 1.1, 1.8, 10, 2.2), ring(1.2, .24, 1.24, 1.74, 10, 2.2), ring(2.5, .15, 1.36, 1.7, 10, 2.2)], "rustpaint", P, cap=(False, True), inside="3a3632")
    m.slab([(1.7, 1.55), (2.55, 1.5), (3.15, 2.85), (2.6, 2.85)], .1, "rustpaint", P, "x"); m.slab([(1.95, 1.45), (2.5, 1.4), (2.75, .85), (2.45, .85)], .08, "rustpaint", mul(P, .9), "x"); m.box((0, 1.5, .85), (2.3, .06, .52), "rustpaint", P); m.tinted = 0; m.quad([(.052, 2.35, 2.42), (.052, 2.35, 2.88), (.052, 2.62, 3.0), (.052, 2.62, 2.53)], "plain", "e8e2d2", both=True); m.quad([(-.052, 2.35, 2.42), (-.052, 2.35, 2.88), (-.052, 2.62, 3.0), (-.052, 2.62, 2.53)], "plain", "e8e2d2", both=True)
    m.rod((.05, 2.35, 2.75), (.26, 2.35, 2.75), .05, .05, 6, "rust", "77736a", caps=2)
    with m.at((.26, 2.35, 2.75), x=28): m.box((0, .06, 0), (.03, .92, .17), "plain", "3b3a38"); m.box((0, -.62, 0), (.03, .56, .17), "plain", "3b3a38", z=9)
    r = random.Random(6)
    for k in range(9): a = k * TAU / 9; p = V(math.sin(a) * .46, 1.43 - math.cos(a) * .43, -2.7); q = p + V(math.sin(a) * r.uniform(-.1, .15), -math.cos(a) * r.uniform(-.1, .1), -r.uniform(.15, .5)); w = V(.15 * math.cos(a), .15 * math.sin(a), 0); m.tri([p + w, p, q], [(0, 0), (.1, 0), (0, .1)], "rust", "7a7066"); m.tri([p, p + w, q], [(0, 0), (.1, 0), (0, .1)], "rust", "5a5048")
@model(rays=48)
def heli(m):
    m.variant = 1; a = len(m.P); put_in(m, sub(heli_cabin, 5), roll=-24, pitch=-7); settle(m, a, -.12); shards(m, random.Random(4), 40, 1.8, 3.0)
    m.variant = 2; a = len(m.P); put_in(m, sub(heli_boom, 6), roll=62, pitch=3); settle(m, a, -.04)

# ---------------------------------------------------------------- loose trailers
def camper(m):      # a holiday trailer: rounded, cream over paint; its nose at -z
    W = 2.12; B, T = .48, 2.5; m.tinted = 0
    out = [(-1.75, B), (1.85, B), (2.12, B + .3), (2.2, 1.3), (2.12, 2.0), (1.8, 2.38), (1.3, T), (-1.2, T), (-1.75, 2.3), (-2.12, 1.75), (-2.2, 1.2), (-2.05, B + .3)]
    cut = lambda y0, y1: _band(out, y0, y1)
    m.slab(cut(1.28, 9), W, "paintmetal", "d9d2bd", "x", edge="d2cbb6"); m.slab(cut(1.12, 1.28), W + .03, "plain", "6a4a36", "x", edge="6a4a36"); m.tinted = 1; m.slab(cut(-9, 1.12), W, "rustpaint", P, "x", edge=mul(P, .9)); m.tinted = 0
    for s in (-1, 1): put(m, "-x" if s < 0 else "+x", (s * W / 2, 1.42, -1.15), 1.05, .62, SIDEGL); put(m, "-x" if s < 0 else "+x", (s * W / 2, 1.42, 1.25), .85, .62, WINB if s < 0 else SIDEGL)
    put(m, "+x", (W / 2, .55, .18), .72, 1.72, MDOOR); bx(m, (W / 2 + .16, .3, .18), (.3, .05, .7), "rust", STEEL)
    put(m, "+z", (0, 1.42, 2.2), 1.3, .55, SIDEGL); put(m, "-z", (0, 1.45, -2.13), 1.35, .5, SIDEGL); [put(m, "+z", (q * .8, .82, 2.16), .3, .15, TAIL) for q in (-1, 1)]
    bx(m, (0, T - .02, .3), (.75, .2, .75), "paintmetal", "b8b2a0"); bx(m, (0, B - .1, 0), (1.5, .1, 3.8), "rust", "4a423b"); m.quad([(-W / 2, B - .005, -1.75), (W / 2, B - .005, -1.75), (W / 2, B - .005, 1.85), (-W / 2, B - .005, 1.85)], "rust", "4f4840")
    m.rod((-.85, .34, .35), (.85, .34, .35), .05, .05, 6, "rust", RUSTY); [more.tyre(m, q * .98, .34, .35, .34, .2) for q in (-1, 1)]; [m.rod((q * .7, .42, -1.8), (0, .4, -2.85), .045, .045, 5, "rust", STEEL) for q in (-1, 1)]; m.rod((0, .4, -2.8), (0, .4, -3.05), .06, .08, 6, "rust", "6a645c", caps=2); [m.rod((q * .17, .46, -2.38), (q * .17, .98, -2.38), .15, .15, 8, "plain", "b9b4a4", caps=2) for q in (-1, 1)]; m.rod((.28, .06, -2.6), (.28, .8, -2.6), .035, .035, 5, "rust", "8a8278")
def _band(poly, y0, y1):      # the part of an outline between two heights
    for lim, side in ((y0, 1), (y1, -1)):
        o = []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            ina, inb = (a[1] - lim) * side >= 0, (b[1] - lim) * side >= 0
            if ina: o.append(a)
            if ina != inb: t = (lim - a[1]) / (b[1] - a[1]); o.append((a[0] + (b[0] - a[0]) * t, lim))
        poly = o
    return poly
def lockbox(m, doors=True):      # a small enclosed trailer, its back doors hanging open
    W, B, T, L = 1.9, .58, 2.42, 3.7; r = random.Random(2); m.tinted = 1; a, b = -L / 2, L / 2
    for s in (-1, 1):
        m.quad([(s * W / 2, B, a), (s * W / 2, B, b), (s * W / 2, T, b), (s * W / 2, T, a)][:: -s], "paintmetal", P); [m.box((s * (W / 2 + .012), B, a + .06 + k * (L - .12) / 5), (.035, T - B, .05), "paintmetal", mul(P, .86), skip="b") for k in range(6)]
    m.quad([(W / 2, B, a), (-W / 2, B, a), (-W / 2, T, a), (W / 2, T, a)], "paintmetal", mul(P, .92)); m.quad([(-W / 2, T, b), (W / 2, T, b), (W / 2, T, a), (-W / 2, T, a)], "paintmetal", mul(P, .95)); m.box((0, T - .06, 0), (W + .06, .07, L + .04), "paintmetal", mul(P, .8), skip="bt"); m.tinted = 0
    [m.quad([(s * (W / 2 - .03), B, a + .03), (s * (W / 2 - .03), B, b), (s * (W / 2 - .03), T, b), (s * (W / 2 - .03), T, a + .03)][:: s], "planks", "6a5c4a") for s in (-1, 1)]; m.quad([(-W / 2, B, a + .03), (W / 2, B, a + .03), (W / 2, T, a + .03), (-W / 2, T, a + .03)], "planks", "564a3c"); m.quad([(-W / 2, B, b), (W / 2, B, b), (W / 2, B, a), (-W / 2, B, a)], "planks", "7a6850"); m.quad([(-W / 2, T - .03, a), (W / 2, T - .03, a), (W / 2, T - .03, b), (-W / 2, T - .03, b)], "plain", "3a3630"); m.quad([(-W / 2, B - .03, a), (W / 2, B - .03, a), (W / 2, B - .03, b), (-W / 2, B - .03, b)], "rust", "4a423b")
    for s, turn in ((-1, 118), (1, 74)):
        with m.at((s * W / 2, B, b), y=-s * (turn - 90)): m.tinted = 1; m.box((s * .0, 0, W / 4), (.05, T - B - .05, W / 2 - .02), "paintmetal", P); m.tinted = 0; m.rod((s * .04, .06, W / 4 + .2), (s * .04, T - B - .12, W / 4 + .2), .018, .018, 4, "plain", "b4b0a6")
    for x, y, z, q in ((-.45, 0, .5, .72), (.42, 0, .7, .62), (-.4, .66, .4, .55), (.35, 0, -.3, .75), (.3, .75, -.2, .5)): m.box((x, B + y, z), (q, q * .85, q * .9), "plaster", mul("b08d5e", r.uniform(.8, 1.1)), y=r.uniform(-15, 15))
    for s in (-1, 1): bx(m, (s * .6, B - .15, 0), (.08, .12, L), "rust", STEEL); more.tyre(m, s * 1.06, .33, .25, .33, .2); m.tinted = 1; m.box((s * 1.06, .7, .25), (.27, .04, .85), "rustpaint", mul(P, .8)); m.tinted = 0; m.rod((s * .55, .46, a), (0, .42, a - 1.05), .045, .045, 5, "rust", STEEL); put(m, "+z", (s * .78, B - .16, b + .01), .26, .13, TAIL)
    m.rod((-.95, .33, .25), (.95, .33, .25), .05, .05, 6, "rust", RUSTY); m.rod((0, .42, a - 1.0), (0, .42, a - 1.25), .055, .075, 6, "rust", "6a645c", caps=2)
def flat(m, load=True):      # an open trailer with a deck of planks
    W, B, L = 2.02, .64, 5.0; r = random.Random(6); a, b = -L / 2, L / 2; m.tinted = 0
    for k in range(8): x = -W / 2 + W * (k + .5) / 8; m.quad([(x - .12, B, b), (x + .12, B, b), (x + .12, B, a), (x - .12, B, a)], "planks", mul("b09a76", r.uniform(.78, 1.05)), both=False)
    m.quad([(-W / 2, B - .04, a), (W / 2, B - .04, a), (W / 2, B - .04, b), (-W / 2, B - .04, b)], "planks", "5a4c3c"); [bx(m, (0, B - .13, a + .3 + k * (L - .6) / 5), (W - .1, .09, .08), "rust", RUSTY) for k in range(6)]; m.tinted = 1
    for s in (-1, 1): bx(m, (s * W / 2, B - .13, 0), (.08, .18, L), "rustpaint", P)
    for z in (a, b): bx(m, (0, B - .13, z), (W + .08, .18, .08), "rustpaint", mul(P, .95))
    for s in (-1, 1): m.box((s * 1.18, .74, .35), (.3, .04, 1.7), "rustpaint", mul(P, .88)); m.box((s * 1.18, .5, -.52), (.3, .28, .04), "rustpaint", mul(P, .8)); m.box((s * 1.18, .5, 1.22), (.3, .28, .04), "rustpaint", mul(P, .8))
    m.tinted = 0
    for z in (-.1, .8): m.rod((-1.1, .34, z), (1.1, .34, z), .05, .05, 6, "rust", RUSTY); [more.tyre(m, s * 1.18, .34, z, .34, .21) for s in (-1, 1)]
    for s in (-1, 1): bx(m, (s * .55, B - .25, 0), (.08, .14, L - .1), "rust", STEEL); m.rod((s * .7, .5, a), (0, .44, a - 1.2), .05, .05, 5, "rust", STEEL); put(m, "+z", (s * .82, B - .1, b + .045), .26, .13, TAIL)
    m.rod((0, .44, a - 1.15), (0, .44, a - 1.42), .055, .08, 6, "rust", "6a645c", caps=2)
    if load:
        for k in range(11): x = .15 + .24 * (k % 5) + r.uniform(-.05, .05); m.box((x, B + .0 + .1 * (k // 5), .1 + r.uniform(-.25, .25)), (.2, .09, 4.0), "planks", mul("d8b684", r.uniform(.8, 1.06)), y=r.uniform(-4, 4), x=0)
        for s in (-1, 1): m.rod((s * .95, B, a + .1), (s * .95, B + .75, a + .1), .035, .035, 5, "rust", STEEL)
        bx(m, (0, B + .55, a + .1), (1.95, .12, .05), "rust", STEEL)
@model(rays=44)
def loose_trailer(m):      # 1, 2: the holiday trailer, its nose on the road and on its side. 3, 4: the box, open, and on its side. 5, 6: the flatbed with its lumber sliding off, and wheels up
    for v, f, args, how in ((1, camper, (), dict(pitch=-7)), (2, camper, (), dict(roll=90)), (3, lockbox, (), dict(pitch=-7.5)), (4, lockbox, (), dict(roll=-90)), (5, flat, (True,), dict(pitch=-9)), (6, flat, (False,), dict(roll=184))):
        m.variant = v; a = len(m.P); put_in(m, sub(f, 5, *args), **how); settle(m, a, -.02); shards(m, random.Random(v), 8, 1.1, 2.0)

# ---------------------------------------------------------------- a school bus, in two halves like the trailer
def bus_half(m, back):
    r = random.Random(3 + back); HL = 5.0; W, B, T = 1.2, .78, 3.02; m.tinted = 1; a, b = (-HL / 2 + (1.55 if not back else 0), HL / 2); tear, d = (b, 1) if not back else (-HL / 2, -1); a = a if not back else -HL / 2
    for s in (-1, 1):
        for y0, y1, w0, w1, c in ((B, 1.62, W, W, .95), (2.42, 2.72, W, W - .07, 1.0), (2.72, T, W - .07, W - .42, 1.0)): m.quad([(s * w0, y0, a), (s * w0, y0, b), (s * w1, y1, b), (s * w1, y1, a)][:: -s], "carpaint", mul(P, c)); m.quad([(s * w0, y0, a), (s * w0, y0, b), (s * w1, y1, b), (s * w1, y1, a)][:: s], "rust", "8a8474", tint=0)
        n = 4 if not back else 6; m.quad([(s * (W - .02), 1.6, a), (s * (W - .02), 1.6, b), (s * (W - .02), 2.44, b), (s * (W - .02), 2.44, a)][:: -s], "plain", "1a1a19"); step = (b - a) / n
        for k in range(n + 1): m.box((s * (W - .005), 1.6, a + step * k), (.04, .84, .1), "carpaint", mul(P, .92), skip="bt")
        m.tinted = 0
        for k in range(n):
            if r.random() < .62: z = a + step * (k + .5); m.cell([(s * (W + .0), 1.66, z + s * (step / 2 - .06)), (s * W, 1.66, z - s * (step / 2 - .06)), (s * W, 2.4, z - s * (step / 2 - .06)), (s * W, 2.4, z + s * (step / 2 - .06))][:: 1], *SIDEGL)
        for y in (.98, 1.3, 1.56): m.box((s * (W + .012), y, (a + b) / 2), (.03, .07, b - a), "plain", "1e1c1a")
        m.tinted = 1
    m.quad([(-W + .42, T, b), (W - .42, T, b), (W - .42, T, a), (-W + .42, T, a)], "carpaint", "cfc9ba", tint=0); m.quad([(-W + .42, T, a), (W - .42, T, a), (W - .42, T, b), (-W + .42, T, b)], "rust", "8a8474", tint=0)
    m.tinted = 0; m.quad([(-W, B, b), (W, B, b), (W, B, a), (-W, B, a)], "rust", "3a3632"); m.quad([(-W, B - .02, a), (W, B - .02, a), (W, B - .02, b), (-W, B - .02, b)], "rust", "46403a")
    for s in (-1, 1): bx(m, (s * .45, B - .24, 0), (.1, .22, HL - .1), "rust", STEEL)
    for k in range(7): bx(m, (0, B - .1, -HL / 2 + .3 + k * (HL - .6) / 6), (2.2, .08, .08), "rust", RUSTY)
    for k in range(3 if not back else 4):      # benches, seen through the tear and the windows
        z = tear - d * (.55 + k * .95); [m.box((s * .68, B, z), (.85, .82, .14), "plaster", "4a5a4a") for s in (-1, 1)]
    for k in range(8): x = -W + .16 + k * .3; l = r.uniform(.1, .42); y = T - (.16 if abs(x) > .8 else .02); m.quad([(x, y, tear), (x + .27, y, tear), (x + .22, y + r.uniform(-.22, .1), tear + d * l), (x + .06, y + r.uniform(-.22, .1), tear + d * l)], "rust", mul("c8c0b0", r.uniform(.6, 1)), both=True)
    for s in (-1, 1):
        for k in range(3): y = B + .04 + k * .27; l = r.uniform(.1, .36); m.quad([(s * W, y, tear), (s * W, y + .25, tear), (s * (W + r.uniform(-.2, .1)), y + .2, tear + d * l), (s * (W + r.uniform(-.2, .1)), y + .05, tear + d * l)], "rust", mul("c8c0b0", r.uniform(.6, 1)), both=True)
    if not back:
        m.tinted = 1; z0 = -HL / 2; m.quad([(W, B, a), (-W, B, a), (-W, 1.72, a), (W, 1.72, a)], "carpaint", mul(P, .9)); m.quad([(W - .02, 1.72, a), (-W + .02, 1.72, a), (-W + .42, T, a + .1), (W - .42, T, a + .1)], "carpaint", P); m.slab([(z0, .72), (a, .72), (a, 1.74), (z0 + .1, 1.52), (z0, 1.42)], 1.72, "carpaint", P, "x", edge=mul(P, .95))
        for s in (-1, 1): q = [(z0 + .25, .8), (z0 + .32, 1.1), (z0 + .62, 1.26), (z0 + 1.0, 1.26), (z0 + 1.3, 1.1), (z0 + 1.4, .8)]; [m.quad([(s * .82, u[1], u[0]), (s * 1.24, u[1], u[0]), (s * 1.24, w[1], w[0]), (s * .82, w[1], w[0])][:: -s], "carpaint", P, both=True) for u, w in zip(q, q[1:])]
        m.tinted = 0; m.cell([(1.02, 1.76, a - .02), (-1.02, 1.76, a - .02), (-.95, 2.62, a + .03), (.95, 2.62, a + .03)], *SHIELD); put(m, "-z", (0, .78, z0), 1.6, .62, NOSE); bx(m, (0, .5, z0 - .1), (2.4, .26, .16), "plain", "26241f"); m.rod((-1.0, .5, z0 + .82), (1.0, .5, z0 + .82), .06, .06, 6, "rust", RUSTY); [more.tyre(m, s * 1.12, .5, z0 + .82, .5, .28) for s in (-1, 1)]; bx(m, (0, .6, z0 + .75), (.55, .3, 1.1), "rust", "4a443e")
        for s in (-1, 1): m.rod((s * .55, 2.86, a + .02), (s * .55, 2.86, a - .06), .1, .1, 8, "plain", "a0421c", caps=2); m.rod((s * 1.2, 1.7, a - .1), (s * 1.42, 1.9, a - .35), .02, .02, 4, "plain", "2a2826"); bx(m, (s * 1.44, 1.72, a - .37), (.2, .36, .06), "plain", "2a2826")
    else:
        m.tinted = 1; m.quad([(-W, B, b), (W, B, b), (W, 2.72, b), (-W, 2.72, b)], "carpaint", mul(P, .92)); m.quad([(-W, 2.72, b), (W, 2.72, b), (W - .42, T, b), (-W + .42, T, b)], "carpaint", mul(P, .92)); m.tinted = 0; put(m, "+z", (0, .9, b), .92, 1.85, MDOOR); [put(m, "+z", (s * .82, 1.72, b), .55, .62, SIDEGL) for s in (-1, 1)]; [put(m, "+z", (s * .92, 1.2, b), .34, .2, TAIL) for s in (-1, 1)]; bx(m, (0, .56, b + .08), (2.4, .24, .14), "plain", "26241f"); [m.rod((s * .75, 2.8, b), (s * .75, 2.8, b + .08), .1, .1, 8, "plain", "a0421c", caps=2) for s in (-1, 1)]
        z = b - 1.75; m.rod((-1.0, .5, z), (1.0, .5, z), .08, .08, 6, "rust", RUSTY); m.rod((0, .5, z - .2), (0, .5, z + .2), .2, .2, 9, "rust", "6a5a4c", caps=2); [more.tyre(m, s * 1.08, .5, z, .5, .5) for s in (-1, 1)]; m.rod((.55, .52, -HL / 2 + .1), (.55, .5, z - .5), .05, .05, 6, "rust", "8a6a54")
@model(rays=40)
def bus_wreck(m):      # front and back half on their wheels (1, 2) and on their side (3, 4)
    for v, back, roll in ((1, 0, 0), (2, 1, 0), (3, 0, -90), (4, 1, -90)):
        m.variant = v; a = len(m.P); put_in(m, sub(bus_half, 3, back), roll=roll); Q = np.array(m.P[a:]).reshape(-1, 3); w = -(1.9 if roll else 0)      # both halves move by the same, so they still meet
        for i in range(a, len(m.P)): m.P[i] = [q + V(w, 1.24 if roll else -.02, 0) for q in m.P[i]]

# ---------------------------------------------------------------- what the country drops on the road
@model(rays=40)
def boulder(m):      # 1 as big as a car, 2 half that, 3 a slab with smaller ones round it
    m.tinted = 1
    for v, parts in ((1, (((0, 0, 0), (2.7, 2.2, 3.1), 3), ((1.5, 0, 1.3), (.8, .6, .7), 11), ((-1.3, 0, 1.7), (.55, .4, .6), 12))), (2, (((0, 0, 0), (1.75, 1.45, 1.9), 5), ((-.95, 0, .8), (.5, .4, .5), 13))), (3, (((0, 0, 0), (2.2, 1.15, 2.6), 8), ((1.2, 0, .7), (.9, .75, .8), 14), ((-1.1, 0, -.9), (.7, .55, .8), 15), ((.5, 0, 1.7), (.4, .3, .4), 16)))):
        m.variant = v; [m.rock(c, q, "rock2", mul("ffffff", random.Random(sd).uniform(.86, 1.04)), 2 if q[0] > 1.2 else 1, rough=.2, cuts=9, flat=.72, seed=sd, sink=.16) for c, q, sd in parts]
def split_end(m, z, r, d, seed, y):      # where a trunk broke: pale splinters
    q = random.Random(seed); t = m.tinted; m.tinted = 0
    for k in range(9): a = k * TAU / 9; p0, p1 = [V(math.cos(g) * r * .92, y + math.sin(g) * r * .92, z) for g in (a, a + TAU / 9)]; tip = (p0 + p1) / 2 * V(.75, 1, 1) + V(0, 0, d * q.uniform(.12, .6)); [m.tri(w, [(0, 0), (.15, 0), (.07, .4)], "planks", mul("dcb988", q.uniform(.75, 1.05))) for w in ([p0, p1, tip], [p1, p0, tip])]
    for k in range(9): a = k * TAU / 9; p = [V(0, y, z), V(math.cos(a) * r * .9, y + math.sin(a) * r * .9, z), V(math.cos(a + TAU / 9) * r * .9, y + math.sin(a + TAU / 9) * r * .9, z)]; m.tri(p if d > 0 else [p[0], p[2], p[1]], [(0, 0), (.2, 0), (0, .2)], "planks", "c8a878")
    m.tinted = t
@model(rays=36)
def tree_down(m):      # a dead tree across the road: the foot with its roots torn out (1), the crown with its broken limbs (2)
    r = random.Random(4); H = 5.6 / 2; bark = "80705c"; m.tinted = 1
    m.variant = 1; P0 = [(0, .62, -H + .3), (.05, .5, -H + 1.4), (-.06, .46, 0), (0, .42, H)]; R0 = (.56, .45, .42, .4)
    for i in range(3): m.rod(P0[i], P0[i + 1], R0[i], R0[i + 1], 10, "bark", bark)
    for k in range(15):      # the root plate
        a = k * 2.4; l = r.uniform(.75, 1.55); u = V(math.cos(a), math.sin(a) * .95, 0); u[1] = max(u[1], -.42); o = V(0, .62, -H + .35); m.path([o + u * .3, o + u * l * .62 + V(0, 0, -.12), o + u * l + V(r.uniform(-.15, .15), 0, -r.uniform(.15, .55))], .16, .035, 5, "bark", mul(bark, r.uniform(.6, .85)))
    m.tinted = 0; m.rock((0, .52, -H + .28), (1.5, 1.3, .55), "rock2", "6a5240", 1, rough=.25, cuts=3, flat=.4, seed=2, sink=.45); m.tinted = 1
    for a, l, z in ((.7, 1.1, .6), (2.3, .7, 1.4)): m.path([(math.cos(a) * .3, .5 + math.sin(a) * .3, z), (math.cos(a) * l, .5 + math.sin(a) * l, z + .5)], .11, .06, 5, "bark", bark)
    split_end(m, H, .4, 1, 5, .42)
    m.variant = 2; P0 = [(0, .42, -H), (.1, .46, -.8), (-.15, .62, 1.0), (.25, .95, H)]
    for i, (a, b) in enumerate(((.39, .33), (.33, .24), (.24, .09))): m.rod(P0[i], P0[i + 1], a, b, 9, "bark", bark)
    for k in range(13):
        z = -H + 1.1 + k * .36; t = (z + H) / (2 * H); a = k * 2.4 + .4; l = r.uniform(.9, 1.9) * (1.1 - t * .45); u = V(math.cos(a), math.sin(a), 0); y = .45 + .3 * t; u[1] = max(u[1], (.12 - y) / l); o = V(0, y, z); q = o + u * l * .55 + V(0, .05, .22); e = o + u * l + V(r.uniform(-.2, .2), r.uniform(0, .2), .6); m.path([o + u * .2, q, e], .1, .035, 5, "bark", mul(bark, r.uniform(.8, 1.05)))
        for w in range(2): g = e + V(r.uniform(-.55, .55), r.uniform(-.1, .5), r.uniform(.1, .6)); g[1] = max(.05, g[1]); m.rod(q + (e - q) * (.4 + .4 * w), g, .035, .012, 3, "bark", mul(bark, .85))
    split_end(m, -H, .39, -1, 6, .42)
@model(rays=36)
def log_spill(m):      # 1 four logs off a truck, 2 two of them
    r = random.Random(8); m.tinted = 1
    for v, L in ((1, ((-.75, .34, 0, 2, .34, 4.4), (.05, .37, .3, -5, .37, 4.8), (.85, .33, -.2, 7, .33, 4.2), (-.3, .99, .1, -9, .33, 4.5))), (2, ((-.4, .36, 0, 6, .36, 4.6), (.45, .32, .3, -11, .32, 3.8)))):
        m.variant = v
        for x, y, z, turn, q, l in L:
            with m.at((x, y - .02, z), y=turn): m.rod((0, 0, -l / 2), (0, .02, l / 2), q, q * .92, 10, "bark", mul("a08a74", r.uniform(.85, 1.1)), caps=False); [[m.tri([(0, 0, e), (math.cos(k * TAU / 10) * q * .96, math.sin(k * TAU / 10) * q * .96, e), (math.cos((k + 1) * TAU / 10) * q * .96, math.sin((k + 1) * TAU / 10) * q * .96, e)][:: (1 if e > 0 else -1)], [(0, 0), (.3, 0), (0, .3)], "planks", "d8b684") for k in range(10)] for e in (-l / 2, l / 2)]
@model(rays=32)
def hay(m):      # 1 a round bale and what came off it, 2 a stack of square ones fallen over
    r = random.Random(4); m.tinted = 0
    def straw(n, w, l): [m.quad([(x, .015, z), (x + math.cos(a) * s, .015, z + math.sin(a) * s), (x + math.cos(a) * s + math.cos(a + 1.4) * s * .5, .015, z + math.sin(a) * s + math.sin(a + 1.4) * s * .5), (x + math.cos(a + 1.4) * s * .5, .015, z + math.sin(a + 1.4) * s * .5)][::-1], "thatch", mul("c4ac78", r.uniform(.7, 1))) for x, z, a, s in ((r.uniform(-w, w), r.uniform(-l, l), r.uniform(0, 6), r.uniform(.25, .7)) for _ in range(n))]
    m.variant = 1; m.rod((-.75, .8, 0), (.75, .8, 0), .82, .82, 16, "thatch", "c4ac78", caps=2); straw(14, 1.2, 1.4)
    m.variant = 2; [m.box((x, y, z), (1.15, .5, .56), "thatch", mul("c8b07c", r.uniform(.82, 1.04)), y=a, z=t) for x, y, z, a, t in ((-.62, 0, -.7, 4, 0), (.6, 0, -.62, -6, 0), (-.55, 0, .05, 12, 0), (.68, 0, .15, -3, 0), (0, .5, -.45, 8, 0), (.1, 0, .85, 38, 0), (-.72, .48, -.1, -30, 9), (.75, 0, .95, 80, 0))]; straw(12, 1.4, 1.5)
@model(rays=32)
def jersey(m):      # 1 a length of concrete barrier, 2 knocked over, 3 two of them broken apart
    p = [(-.31, 0), (.31, 0), (.31, .08), (.15, .34), (.1, .84), (-.1, .84), (-.15, .34), (-.31, .08)]; m.tinted = 0
    def one(L, col="a29d92", dirt=True): m.slab(p, L, "concrete", col, "z", edge=mul(col, 1.03)); [m.quad([(s * .128, .5, -L / 2 + .2), (s * .128, .5, L / 2 - .2), (s * .112, .7, L / 2 - .2), (s * .112, .7, -L / 2 + .2)][:: -s], "plain", "c8871e") for s in (-1, 1)] if dirt else None
    m.variant = 1; one(3.7)
    m.variant = 2
    with m.at((.05, .3, 0), z=74): one(3.7)
    m.variant = 3
    with m.at((-.15, 0, -1.0), y=9): one(1.9)
    with m.at((.3, .24, 1.05), y=-24, z=-78): one(1.6)
    r = random.Random(3); [m.rock((r.uniform(-.7, .7), 0, r.uniform(-.5, .6)), (r.uniform(.15, .4),) * 3, "concrete", "98948a", 1, rough=.3, cuts=5, flat=.8, seed=k, sink=.2) for k in range(6)]; [m.rod((-.1 + k * .09, .42, -.05), (-.02 + k * .11, .5 - k * .06, .3), .012, .012, 3, "rust", RUSTY) for k in range(3)]

# ---------------------------------------------------------------- the small stuff
def ring_tyre(m, r=.34, w=.21, col="33302d"): m.lathe([(r * .56, .02), (r * .95, 0), (r, .05), (r, w - .05), (r * .95, w), (r * .56, w - .02), (r * .54, .02)], 12, "plain", col)
def tread(m, pts, w, t=.035, col="33302d"):      # a strip torn off a tire: its line along the middle, from below; ribs on the outside
    P_ = [V(*p) for p in pts]; n = len(P_); side = V(0, 0, 1)
    up = [unit(np.cross(side, P_[min(n - 1, k + 1)] - P_[max(0, k - 1)])) for k in range(n)]; rag = [.82 if k in (0, n - 1) else 1.0 for k in range(n)]
    at = lambda k, q, h: P_[k] + side * (q * w / 2 * rag[k]) + up[k] * h
    for k in range(n - 1):
        for q0, q1, c in ((-1, -.36, 1.0), (-.36, .36, 1.35), (.36, 1, 1.0)): m.quad([at(k, q1, t), at(k + 1, q1, t), at(k + 1, q0, t), at(k, q0, t)], "plain", mul(col, c))
        m.quad([at(k, -1, 0), at(k + 1, -1, 0), at(k + 1, 1, 0), at(k, 1, 0)], "plain", mul(col, .7))
        for q in (-1, 1): m.quad([at(k, q, 0), at(k + 1, q, 0), at(k + 1, q, t), at(k, q, t)][:: q], "plain", mul(col, .85))
    for k, o in ((0, 1), (n - 1, -1)): m.quad([at(k, -1, 0), at(k, 1, 0), at(k, 1, t), at(k, -1, t)][:: o], "plain", mul(col, .8))
@model(rays=28)
def small_tyre(m):      # 1 one lying flat, 2 a stack that tipped, 3 one on its edge against another, 4 the shreds of one, 5 a whole wheel
    r = random.Random(2); m.tinted = 0; m.variant = 1; ring_tyre(m, .36, .23); m.variant = 2; ring_tyre(m, .36, .22)
    with m.at((.06, .21, -.03), x=2): ring_tyre(m, .35, .22, "3a3633")
    with m.at((.42, .05, .42), z=-38, y=30): ring_tyre(m, .34, .21, "2d2a28")
    m.variant = 3; ring_tyre(m, .37, .23)
    with m.at((-.36, .33, .1), z=66, y=12): ring_tyre(m, .35, .21, "3a3633")
    m.variant = 4
    with m.at((-.05, 0, .3), y=62): tread(m, [(-.95, 0, .06), (-.66, .01, 0), (-.4, .13, -.05), (-.12, .22, -.06), (.16, .16, -.03), (.38, .03, .02), (.6, .02, .07), (.78, .12, .12), (.86, .3, .14)], .27)
    with m.at((.2, 0, -.78), y=-28): tread(m, [(.34 * math.cos(q), .34 * math.sin(q) + .01, .03 * k) for k, q in enumerate(math.radians(178 - 176 * k / 7) for k in range(8))], .24)
    for x, z, y, l in ((.62, .2, 20, .3), (-.6, -.5, 75, .24), (.5, .95, 140, .2)):
        with m.at((x, 0, z), y=y): tread(m, [(-l / 2, 0, 0), (0, .035, 0), (l / 2, .01, 0)], .13)
    m.variant = 5
    with m.at((0, .0, 0), z=-90): more.tyre(m, -.11, 0, 0, .35, .22)
@model(rays=28)
def small_crate(m):      # 1 a crate, 2 one burst open, 3 a pallet with a few cartons, 4 cartons
    r = random.Random(5); m.tinted = 0; W = "b8925e"
    def crate(s, c=W, lid=True):
        m.box((0, 0, 0), (s, s * .86, s), "planks", mul(c, .8), skip="" if lid else "t"); h = s * .86
        for x in (-1, 1):
            for z in (-1, 1): m.box((x * (s / 2 - .03), -.0, z * (s / 2 - .03)), (.1, h + .015, .1), "planks", mul(c, 1.05))
        for z in (-1, 1): m.box((0, h - .1, z * (s / 2 + .005)), (s, .1, .03), "planks", mul(c, 1.05)); m.box((0, 0, z * (s / 2 + .005)), (s, .1, .03), "planks", mul(c, 1.05)); m.box((z * (s / 2 + .005), h - .1, 0), (.03, .1, s), "planks", mul(c, 1.05)); m.box((z * (s / 2 + .005), 0, 0), (.03, .1, s), "planks", mul(c, 1.05))
    m.variant = 1
    with m.at((0, 0, 0), y=14): crate(.82)
    m.variant = 2
    with m.at((-.1, 0, -.1), y=-20): crate(.72, lid=False); m.quad([(-.3, .3, .3), (.3, .3, .3), (.3, .3, -.3), (-.3, .3, -.3)], "thatch", "b8a070")
    for k in range(8): m.box((r.uniform(-.9, .9), .0 + .03 * (k % 3), r.uniform(-.8, .9)), (r.uniform(.5, .85), .025, .1), "planks", mul(W, r.uniform(.8, 1.15)), y=r.uniform(0, 180), z=r.uniform(-6, 6))
    m.variant = 3
    for k in range(5): m.box((-.5 + k * .25, .11, 0), (.18, .025, 1.05), "planks", mul("b09a76", r.uniform(.85, 1.1)))
    for z in (-.46, 0, .46): m.box((0, 0, z), (1.15, .11, .08), "planks", "8a7658")
    for x, y, z, q, a in ((-.25, .135, -.2, .46, 6), (.25, .135, .12, .5, -12), (-.05, .55, -.05, .36, 30)): m.box((x, y, z), (q, q * .82, q), "plaster", mul("b08d5e", r.uniform(.85, 1.1)), y=a); 
    m.variant = 4
    for x, y, z, q, a, t in ((-.35, 0, 0, .52, 15, 0), (.32, 0, .3, .42, -20, 0), (-.25, .42, .02, .36, 40, 6), (.5, 0, -.42, .34, 60, 0)): m.box((x, y, z), (q, q * .8, q), "plaster", mul("b08d5e", r.uniform(.8, 1.1)), y=a, z=t); m.box((x, y + q * .8, z), (.05, .006, q), "plain", "d8caa0", y=a, z=t)
@model(rays=28)
def small_cone(m):      # 1 a cone, 2 one knocked over, 3 a work-zone drum, 4 one on its side, 5 a striped trestle, 6 one lying flat
    m.tinted = 0; O, W = "d0551c", "e0dccf"
    def cone(): m.box((0, 0, 0), (.38, .035, .38), "plain", mul(O, .8)); [m.rod((0, a, 0), (0, b, 0), q, w, 10, "plain", c, caps=k == 3) for k, (a, b, q, w, c) in enumerate(((.03, .26, .145, .107, O), (.26, .4, .107, .085, W), (.4, .5, .085, .068, O), (.5, .73, .068, .026, O)))]
    m.variant = 1; cone(); m.variant = 2
    with m.at((-.2, .13, 0), z=-80, y=25): cone()
    m.variant = 3; barrel(m, 0, 0, False, 2); m.variant = 4; barrel(m, .4, 0, True, 3); m.variant = 5; trestle(m, 0, 0, 0, 1.9, 1); m.variant = 6; trestle(m, 0, -.7, 0, 1.9, 1, fallen=True)
@model(rays=30)
def small_junk(m):      # what fell off somebody's roof: 1 a fridge on its back, 2 a couch, 3 suitcases, 4 a mattress, 5 a washing machine and a chair
    r = random.Random(6); m.tinted = 0; m.variant = 1; E = "d8d4c6"
    bx(m, (0, 0, 0), (.74, .66, 1.68), "rustpaint", E); m.quad([(-.372, .665, .32), (.372, .665, .32), (.372, .665, .345), (-.372, .665, .345)][::-1], "plain", "3a3834", both=True); m.box((.28, .66, .6), (.03, .05, .36), "plain", "8a8880"); m.box((.28, .66, .1), (.03, .05, .3), "plain", "8a8880"); m.rod((-.2, .2, -.845), (.2, .2, -.845), .1, .1, 6, "plain", "2a2826", caps=2)
    m.variant = 2; C = "7d4a34"
    with m.at((0, 0, 0), y=6): bx(m, (0, .1, 0), (1.95, .34, .82), "plaster", C); m.box((0, .3, -.34), (1.95, .55, .24), "plaster", mul(C, .92), x=-8); [m.box((q * .92, .1, .02), (.24, .56, .84), "plaster", mul(C, .86)) for q in (-1, 1)]; [m.box((q * .4, .44, .08), (.76, .15, .62), "plaster", mul(C, 1.12), y=q * 4, z=q * 3) for q in (-1, 1)]; [m.box((x, 0, z), (.07, .1, .07), "planks", "4a3a2c") for x in (-.85, .85) for z in (-.3, .3)]
    m.variant = 3
    for x, y, z, w, h, l, c, a, t in ((-.35, 0, .1, .28, .5, .74, "6a3c2c", 24, 0), (.32, 0, -.12, .74, .24, .52, "3f5a5c", -14, 0), (.1, 0, .62, .6, .2, .42, "8a7448", 40, 0)): m.box((x, y, z), (w, h, l), "plaster", c, y=a, z=t); m.box((x, y + h, z), (.2 if w > .5 else .05, .035, .05 if w > .5 else .2), "plain", "2a2624", y=a)
    [m.box((r.uniform(-.7, .9), .005, r.uniform(-.7, .9)), (r.uniform(.2, .4), .03, r.uniform(.15, .35)), "plaster", r.choice(("b8b0a0", "7a4a4a", "4a5a7a", "a08a5a")), y=r.uniform(0, 90)) for _ in range(6)]
    m.variant = 4; q = [(-.98, .02), (-.55, .1), (-.1, .32), (.35, .16), (.98, .03)]
    with m.at((0, 0, 0), y=20):
        for a, b in zip(q, q[1:]):
            m.quad([(-.68, a[1] + .19, a[0]), (-.68, b[1] + .19, b[0]), (.68, b[1] + .19, b[0]), (.68, a[1] + .19, a[0])], "plaster", "cfc5ae"); [m.quad([(s * .68, a[1], a[0]), (s * .68, b[1], b[0]), (s * .68, b[1] + .19, b[0]), (s * .68, a[1] + .19, a[0])][:: -s], "plaster", "a89c84") for s in (-1, 1)]; [m.quad([(x, a[1] + .193, a[0]), (x, b[1] + .193, b[0]), (x + .06, b[1] + .193, b[0]), (x + .06, a[1] + .193, a[0])], "plain", "7a8a94") for x in (-.5, -.2, .1, .4)]
        [m.quad([(-.68, .02 if e[0] < 0 else .03, e[0]), (.68, .02 if e[0] < 0 else .03, e[0]), (.68, e[1] + .19, e[0]), (-.68, e[1] + .19, e[0])], "plaster", "a89c84", both=True) for e in (q[0], q[-1])]
    m.variant = 5
    with m.at((-.25, 0, 0), y=-18): bx(m, (0, 0, 0), (.66, .84, .64), "rustpaint", E); m.rod((0, .42, .32), (0, .42, .35), .21, .19, 12, "plain", "3a3c3e", caps=True); m.box((0, .84, -.26), (.66, .12, .1), "rustpaint", E)
    with m.at((.62, .22, .25), y=40, z=84): m.box((0, .42, 0), (.42, .04, .42), "planks", "8a6844"); [m.box((x * .18, 0, z * .18), (.04, .42 if z > 0 else .92, .04), "planks", "7a5a3a") for x in (-1, 1) for z in (-1, 1)]; [m.box((0, y, -.18), (.36, .07, .03), "planks", "8a6844") for y in (.6, .78)]
@model(rays=28)
def small_part(m):      # off some car: 1 a bumper, 2 a hood, 3 a door, 4 an engine
    m.tinted = 0; m.variant = 1; q = [(-.95, .1, .22), (-.8, .06, .02), (0, .05, -.04), (.55, .06, .06), (.92, .22, .3)]
    for a, b in zip(q, q[1:]): a, b = V(*a), V(*b); m.quad([a + V(0, 0, .09), b + V(0, 0, .09), b + V(0, .17, .05), a + V(0, .17, .05)], "rustpaint", "c8c4ba", both=True); m.quad([a + V(0, .17, .05), b + V(0, .17, .05), b + V(0, .16, -.05), a + V(0, .16, -.05)], "rustpaint", "aaa69c", both=True)
    m.tinted = 1; m.variant = 2; g = lambda x, z: V(x * .74, .07 + .2 * max(0, .5 - abs(z - .1)) + .07 * abs(x) ** 2 + .03 * math.sin(x * 4 + z * 3), z * .62); n = 4
    for i in range(n):
        for k in range(n): x0, x1, z0, z1 = -1 + 2 * i / n, -1 + 2 * (i + 1) / n, -1 + 2 * k / n, -1 + 2 * (k + 1) / n; w = [g(x0, z1), g(x1, z1), g(x1, z0), g(x0, z0)]; m.quad(w, "carpaint", P); m.quad([v - V(0, .015, 0) for v in w[::-1]], "rust", "4a413a", tint=0)
    m.variant = 3
    with m.at((0, .03, 0), y=14, x=3): bx(m, (0, 0, .1), (1.06, .1, .62), "carpaint", P); m.tinted = 0; m.box((.36, .1, .3), (.16, .03, .04), "paintmetal", "c0bcb2"); [m.rod(a, b, .022, .022, 4, "paintmetal", "8f8b82") for a, b in (((-.5, .06, -.2), (-.28, .06, -.6)), ((-.28, .06, -.6), (.5, .06, -.6)), ((.5, .06, -.6), (.52, .06, -.2)))]; m.quad([(-.46, .055, -.22), (.5, .055, -.22), (.48, .055, -.58), (-.27, .055, -.58)], "plain", "4a5a60", both=True)
    m.tinted = 0; m.variant = 4
    with m.at((0, 0, 0), y=28, z=9): bx(m, (0, .04, 0), (.42, .34, .66), "rust", "7a7066"); [m.box((s * .2, .3, 0), (.2, .22, .6), "rust", "6a6058", z=-s * 32) for s in (-1, 1)]; m.rod((0, .46, .05), (0, .58, .05), .17, .17, 10, "plain", "8a4a30", caps=2); m.rod((0, .2, .33), (0, .2, .42), .16, .16, 10, "rust", "8a8278", caps=2); m.rod((0, .18, -.33), (0, .16, -.8), .15, .08, 8, "rust", "6a645c", caps=2)
@model(rays=30)
def small_rock(m):      # 1 one stone, 2 a scatter of them, 3 a length of log, 4 a broken branch
    m.tinted = 1; m.variant = 1; m.rock((0, 0, 0), (.8, .55, .72), "rock2", "ffffff", 1, rough=.2, cuts=8, flat=.75, seed=4, sink=.18); m.variant = 2; r = random.Random(7)
    [m.rock((x, 0, z), (q, q * .7, q * 1.1), "rock2", mul("ffffff", r.uniform(.85, 1.02)), 1, rough=.2, cuts=7, flat=.75, seed=20 + k, sink=.2) for k, (x, z, q) in enumerate(((-.5, .1, .55), (.35, -.25, .48), (.1, .55, .36), (.8, .35, .3), (-.15, -.6, .26)))]
    m.variant = 3
    with m.at((0, .2, 0), y=82): m.rod((0, 0, -.8), (0, .02, .8), .22, .2, 9, "bark", "a08a74", caps=False); [[m.tri([(0, 0, e), (math.cos(k * TAU / 9) * .21, math.sin(k * TAU / 9) * .21, e), (math.cos((k + 1) * TAU / 9) * .21, math.sin((k + 1) * TAU / 9) * .21, e)][:: (1 if e > 0 else -1)], [(0, 0), (.3, 0), (0, .3)], "planks", "d8b684") for k in range(9)] for e in (-.8, .8)]
    m.variant = 4; m.path([(-1.1, .12, .1), (-.3, .16, -.05), (.4, .14, .1), (1.1, .1, 0)], .1, .045, 6, "bark", "a3937f"); [m.path([a, b], .045, .015, 4, "bark", "a3937f") for a, b in (((-.3, .16, -.05), (.1, .5, -.6)), ((.1, .15, .0), (.6, .35, .65)), ((.5, .14, .1), (1.0, .4, -.4)), ((-.6, .14, .0), (-.5, .4, .5)))]
@model(rays=20)
def small_bale(m):      # 1 a square bale, 2 one that broke
    r = random.Random(9); m.tinted = 0; m.variant = 1
    with m.at((0, 0, 0), y=11): m.box((0, 0, 0), (1.05, .46, .54), "thatch", "c8b07c"); [m.box((x, .0, 0), (.02, .468, .548), "plain", "8a5a2a") for x in (-.26, .26)]
    m.variant = 2; m.box((-.4, 0, 0), (.55, .44, .52), "thatch", "c8b07c", y=-16); m.box((.3, 0, .1), (.42, .3, .5), "thatch", "bda56e", y=22, z=-8, taper=(.8, .8)); [m.box((r.uniform(-1, 1), 0, r.uniform(-.7, .7)), (r.uniform(.2, .45), .06, r.uniform(.2, .4)), "thatch", mul("c4ac78", r.uniform(.8, 1.05)), y=r.uniform(0, 90), taper=(.7, .7)) for _ in range(6)]
@model(rays=16)
def pothole(m):      # broken asphalt: the hole is dark, its edge pale, what came out of it lies round it
    m.tinted = 0
    for v, a, b, seed in ((1, .82, .62, 3), (2, .95, .8, 8)):
        m.variant = v; r = random.Random(seed); n = 13; o = [(math.cos(k * TAU / n) * a * r.uniform(.8, 1.12), math.sin(k * TAU / n) * b * r.uniform(.8, 1.12)) for k in range(n)]
        for f0, f1, y0, y1, c0, c1 in ((1.3, 1.02, .012, .05, "77736c", "a39e94"), (1.02, .84, .05, .018, "8a857c", "3a3733"), (.84, .0, .018, .016, "2b2927", "1c1b1a")):
            for k in range(n): p, q = o[k], o[(k + 1) % n]; m.quad([(p[0] * f0, y0, p[1] * f0), (p[0] * f1, y1, p[1] * f1), (q[0] * f1, y1, q[1] * f1), (q[0] * f0, y0, q[1] * f0)], "rock2", [c0, c1, c1, c0], n=[(0, 1, 0)] * 4)
        [m.rock((math.cos(g) * a * 1.3, 0, math.sin(g) * b * 1.3), (q, q * .6, q), "rock2", "6a665f", 1, rough=.2, cuts=5, flat=.9, seed=k + 40, sink=.15) for k, (g, q) in enumerate(((r.uniform(0, 6.3), r.uniform(.12, .26)) for _ in range(5)))]

# ---------------------------------------------------------------- what a blast throws about: 1 bent sheet, 2 a splintered board, 3 a lump
@model(rays=0 or 8, ground=False)
def shrapnel(m):
    m.tinted = 1; m.variant = 1; q = [(-.42, 0, -.3), (.1, .1, -.34), (.46, .02, -.1), (.36, -.04, .32), (-.12, .12, .3), (-.44, .05, .16)]; [[m.tri(t, [(v[0], v[2]) for v in t], "carpaint", P) for t in ([(0, .06, 0), q[k], q[(k + 1) % 6]], [(0, .06, 0), q[(k + 1) % 6], q[k]])] for k in range(6)]
    m.variant = 2; bx(m, (0, -.03, 0), (.16, .06, 1.1), "planks", P, y=0, taper=(.8, 1.0)); m.variant = 3; m.rock((0, -.15, 0), (.42, .32, .36), "rock2", P, 1, rough=.2, cuts=6, flat=.8, seed=3, sink=0)

def solid(a, cut=2.2):
    """What of a model can be run into, seen from above: where the bulk of it is, leaving out thin things that stick out (a mirror, an open door, a blade). [x from, z from, x to, z to, height]"""
    q = a["p"][a["i"]]; w = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1); w = w * (q[:, :, 1].max(1) > (.1 if q[:, :, 1].max() > .2 else -9)); r = np.random.RandomState(3)
    k = r.choice(len(q), 9000, p=w / w.sum()); u = r.rand(9000, 2); u[u.sum(1) > 1] = 1 - u[u.sum(1) > 1]; s = q[k, 0] + (q[k, 1] - q[k, 0]) * u[:, :1] + (q[k, 2] - q[k, 0]) * u[:, 1:]; x0, x1 = np.percentile(s[:, 0], [cut, 100 - cut]); z0, z1 = np.percentile(s[:, 2], [2.2, 97.8])
    return [round(float(x), 2) for x in (x0, z0, x1, z1, np.percentile(s[:, 1], 99))]
def write(args):      # every variant is a file of its own (car_up_1, car_up_2 ...): a run reads only what it is going to meet
    out, name = args; t = time.time(); a, info = base.build(name); F = a["w"][:, 1].astype(int) % 16; done = []
    for v in sorted(set(F.tolist()) - {0}) or [0]:
        ix = a["i"][(F[a["i"][:, 0]] == v) | (F[a["i"][:, 0]] == 0)]; use, to = np.unique(ix, return_inverse=True); b = {k: a[k][use] for k in ("p", "n", "u", "w", "c")}; b["i"] = to.reshape(-1, 3).astype(np.uint32); b["w"][:, 1] = 0; n = f"{name}_{max(1, v)}"
        with open(f"{out}/{n}.bin", "wb") as f: f.write(struct.pack("<2I", len(use), ix.size)); [f.write(b[k].tobytes()) for k in ("p", "n", "u", "w", "c", "i")]
        done.append((n, dict(tris=len(ix), verts=len(use), solid=solid(b, info.get("cut", 2.2)))))
    return name, done, time.time() - t
if __name__ == "__main__":
    import multiprocessing as mp, models_road as me
    base.MODELS.clear(); base.MODELS.update(me.MODELS); out = sys.argv[1]; os.makedirs(out, exist_ok=True); names = sys.argv[2:] or list(MODELS); idx = json.load(open(f"{out}/index.json")) if os.path.exists(f"{out}/index.json") else {}
    with mp.Pool(2) as p:
        for n, done, t in p.imap_unordered(me.write, [(out, n) for n in names]): idx = {k: v for k, v in idx.items() if k.rsplit("_", 1)[0] != n} | dict(done); print(f"{n:16s} {t:.1f}s  " + "  ".join(f"{k.rsplit('_', 1)[1]}: {i['tris']} {i['solid']}" for k, i in done))
    json.dump({k: idx[k] for n in MODELS for k in sorted(idx) if k.rsplit("_", 1)[0] == n}, open(f"{out}/index.json", "w"), indent=0)
