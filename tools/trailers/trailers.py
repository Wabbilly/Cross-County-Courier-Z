#!/usr/bin/env python3
"""The towed trailers and what they carry.   python3 trailers.py <out folder> [names]   gives <name>.bin files and an index; tools/scenery_pipeline/models_cargo.py takes them in with its own models.
Place 0 is the tow ball, on the ground; +z is backwards (scripts/run_trailer.gd). The wheels and the lamps' glass are models of their own: the wheels turn, the lamps light up.
From nothing: fetch.py <sources>, sheet.py <sources> <repo> (the pictures), props.py <sources> <repo> (props, hulks, animals), then this through models_cargo.py, pack_models.gd and an import. A change to a
model needs only the last three. --quick bakes with fewer rays; look.py shows one without the game. In the game: tools/playtest/trailers.tscn.
What every trailer keeps to: nothing is a loose sheet (each piece is closed, so nobody can look through one: the build says how much is seen from behind, and the trip test asks too), nothing is wider than
1.3 m from the middle, higher than 2.72 m or further back than 6.5 m."""
import sys, time
from rig import *
W, FRONT, BACK, AXLE, BED = 2.1, .85, 6.12, 4.6, .78      # its width, where the bed starts and ends, the middle of its axles, the top of the bed
A = W / 2; Z = (0, 0, 1)
# what things are made of. tint = 1: the trailer's own paint (CFG.trailers)
PAINT = S("paint", wear=.16, tint=1); RAIL = S("rail", wear=.10, tint=1); RAIL2 = S("rail2", wear=.12, tint=1); RIBS = S("ribbed", wear=.08, tint=1); RIVETS = S("rivets", wear=.10, tint=1)
FRAME = S("rail2", "5d5850", .22); BLACK = S("paint", "3d3a35", .26); GREY = S("paint", "8a8579", .22); STEEL = S("steel", wear=.12); DARK = S("steel", "6a655d", .3); RUST = S("rust", "e6dcd2", 0); TREAD = S("tread", "d8d3ca", .12); CORR = S("corr", "e4e0d8", .1); MESH = S("mesh", "c8c0b4", .1)
RUBBER = S("canvas", "2f2c29", .16); CANVAS = S("canvas", "8d8261", .12); TARP = S("canvas", "4f5f52", .12); BLUE = S("canvas", "4a6378", .12); ROPE = S("rope"); WIRE = S("wire"); HOLE = S("bore"); SOOT = S("paint", "1c1a18", .1)
MODELS = {}
def model(**bake):
    def deco(f): MODELS[f.__name__] = (f, bake); return f
    return deco
sides = (-1, 1)
def sign(m, side, c, w, h, name, tilt=0.0, t=.012, bolts=True, wear=0.0, **k):      # a board on a wall. side: l r (the trailer's sides), f (its back), k (its front), t (lying on top, read from behind)
    R = {"f": np.eye(3), "k": rot(y=180), "r": rot(y=90), "l": rot(y=-90), "t": rot(x=-90)}[side]; m.part = "signs"
    with m.at(c, R=R @ rot(z=tilt)):
        a, b = w / 2, h / 2; m.sheet([(-a, -b, t), (a, -b, t), (a, b, t), (-a, b, t)], t, S(name, wear=wear, **k) if isinstance(name, str) else name)
        if bolts: [m.bolt((x * (a - .03), y * (b - .03), t), Z, .012, .007, sides=5) for x in sides for y in sides]

# ---------------------------------------------------------------- what every trailer has
def frame(m, chest=True):      # tongue, rails, axles, springs, fenders, tail
    m.part = "tongue"
    for s in sides:
        m.beam((s * .07, .475, .12), (s * .66, .55, 1.32), .085, .12, FRAME, bevel=.009); m.beam((s * .66, .565, FRONT), (s * .66, .565, BACK - .02), .09, .19, FRAME, bevel=.008); m.beam((s * .30, .545, .62), (s * .30, .49, .62), .20, .11, STEEL(wear=.3), up=Z); m.chain([(s * .20, .50, .46), (s * .09, .42, -.10)], .10)
    m.box((0, .415, .30), (.20, .03, .52), STEEL(wear=.3)); m.box((0, .53, .24), (.17, .022, .36), STEEL(wear=.25)); m.box((0, .425, .10), (.125, .115, .42), BLACK, bevel=.012, taper=(.8, 1)); m.lathe([(.0, .40), (.074, .40), (.086, .43), (.086, .49), (.07, .535), (.03, .555), (0, .557)], 14, BLACK)      # the coupler over the ball
    m.pipe([(0, .545, .10), (.0, .60, .16), (.0, .61, .30)], .012, STEEL(wear=.3), n=5); m.box((0, .60, .30), (.05, .022, .09), S("paint", "8c2f22", .3), bevel=.004)
    m.part = "jack"; x, z = -.16, .56
    m.pipe([(x, .27, z), (x, .98, z)], .036, GREY, n=10); m.pipe([(x, .19, z), (x, .30, z)], .027, STEEL, n=8); m.box((x, .165, z), (.17, .025, .17), STEEL(wear=.35), bevel=.004); m.box((x, .955, z), (.09, .075, .09), BLACK, bevel=.008); m.pipe([(x, .99, z + .04), (x, .99, z - .09), (x, .88, z - .09), (x, .88, z - .16)], .0095, STEEL, n=5); m.box((x, .50, z), (.11, .09, .13), STEEL(wear=.3))
    m.part = "wiring"; m.pipe(bend([(.10, .56, .70), (.13, .60, .42), (.16, .55, .16), (.20, .50, -.06)], 2), .010, WIRE, n=4)
    m.part = "crossbars"; [m.beam((-A + .02, .615, z), (A - .02, .615, z), .06, .09, FRAME) for z in (1.34, 2.3, 3.3, 5.75)]
    m.part = "axles"
    for z in (AXLE - .45, AXLE + .45): m.pipe([(-.96, .36, z), (.96, .36, z)], .045, BLACK, n=8)
    for s in sides:
        for z in (AXLE - .45, AXLE + .45): m.strap([(s * .74, .50, z - .40), (s * .74, .435, z - .2), (s * .74, .415, z), (s * .74, .435, z + .2), (s * .74, .50, z + .40)], .07, BLACK, t=.035, side=(-1, 0, 0)); m.box((s * .74, .375, z), (.10, .05, .13), BLACK)
        for z in (AXLE - .86, AXLE, AXLE + .86): m.box((s * .74, .47, z), (.09, .12, .12), FRAME, taper=(1, 1.3))
    m.part = "fenders"; prof = [(3.63, .42), (3.665, .60), (3.75, .715), (3.88, .768), (4.6, .775), (5.32, .768), (5.45, .715), (5.535, .60), (5.57, .42)]; Q = []
    for i, (z, y) in enumerate(prof): a, b = prof[max(i - 1, 0)], prof[min(i + 1, 8)]; d = unit(V(0, b[1] - a[1], b[0] - a[0])); n = V(0, d[2], -d[1]); Q.append([V(1.197, y, z) - n * .055, V(1.197, y, z) - n * .012, V(1.185, y, z), V(1.03, y, z)])
    for s in sides:
        with (m.mirror() if s < 0 else m.at()): m.cloth(np.array(Q), .012, TREAD(wear=.2), crease=50); m.box((.99, .17, 5.60), (.30, .43, .014), RUBBER, lean=(0, .05)); m.box((.99, .165, 5.602), (.31, .035, .022), STEEL); m.beam((.84, .605, 5.60), (1.16, .605, 5.60), .03, .035, BLACK)
    m.part = "tail"; m.beam((-A - .02, .685, BACK + .035), (A + .02, .685, BACK + .035), .075, .19, RAIL, bevel=.010); m.beam((-.60, .72, BACK + .075), (.60, .72, BACK + .075), .008, .045, S("tape", wear=0)); m.beam((-.72, .385, BACK + .02), (.72, .385, BACK + .02), .07, .105, S("hazard", wear=.10), bevel=.008); [m.beam((s * .5, .60, BACK - .02), (s * .5, .37, BACK - .01), .07, .06, FRAME) for s in sides]
    for s in sides:      # a lamp box with two round glasses and a guard, on each side
        c = V(s * .875, .535, BACK + .075); m.box(c, (.34, .165, .085), BLACK, bevel=.010, mid=True); [m.lathe([(.066, 0), (.066, .014), (.058, .014), (.058, .002)], 16, STEEL(wear=.3), c=c + V(dx, 0, .042), x=90, crease=20) for dx in (-.079, .079)]
        for y in (-.045, .045): m.pipe([c + V(-.165, y, .035), c + V(-.155, y, .078), c + V(.155, y, .078), c + V(.165, y, .035)], .007, STEEL(wear=.4), n=5)
        m.box((s * (A + .034), .655, FRONT + .28), (.016, .05, .09), S("amber"), mid=True); m.box((s * (A + .042), .655, 5.86), (.016, .05, .09), S("tail"), mid=True)
    m.sheet([(-.47, .455, BACK + .085), (-.17, .455, BACK + .085), (-.17, .605, BACK + .085), (-.47, .605, BACK + .085)], .008, S("plate", wear=0)); m.box((-.32, .53, BACK + .04), (.2, .06, .08), BLACK, mid=True)
    if chest: m.part = "chest"; m.box((0, .605, .73), (.80, .27, .24), TREAD(wear=.1), bevel=.010); m.box((0, .872, .73), (.83, .035, .27), TREAD(wear=.16), bevel=.008); [m.box((s * .26, .82, .60), (.05, .075, .018), STEEL(wear=.3)) for s in sides]; m.pipe([(-.07, .77, .61), (-.07, .77, .585), (.07, .77, .585), (.07, .77, .61)], .008, STEEL, n=5)
def rails(m, st=RAIL):      # the edge beams of a deck: whole in front of and behind the wheels, shallow over them
    m.part = "rails"
    for s in sides: x = s * (A - .005); m.beam((x, .685, FRONT - .03), (x, .685, 3.615), .07, .19, st, bevel=.009); m.beam((x, .685, 5.585), (x, .685, BACK), .07, .19, st, bevel=.009); m.beam((x, .757, 3.60), (x, .757, 5.60), .07, .046, S("rail2", wear=.2, tint=1))
    m.beam((-A - .02, .685, FRONT - .01), (A + .02, .685, FRONT - .01), .07, .19, st, bevel=.009)
def pockets(m):      # stake pockets and the flat bar outside them, where straps and chains are hooked
    m.part = "pockets"
    for s in sides:
        for z in (1.12, 1.92, 2.72, 3.44, 5.68, 6.02): m.box((s * (A + .058), .625, z), (.062, .13, .085), FRAME)
        for a, b in ((1.0, 3.55), (5.6, 6.09)): m.beam((s * (A + .098), .70, a), (s * (A + .098), .70, b), .014, .055, STEEL(wear=.28))
def boards(m, seed=1, z0=FRONT + .02, z1=BACK, dirt=0.0, y=BED, x=A - .04, n=10):      # old boards on a closed floor, each cut and laid by itself
    r = random.Random(seed); m.part = "deck"; w = 2 * x / n; m.box((0, y - .075, (z0 + z1) / 2), (2 * x, .055, z1 - z0), BLACK)
    for k in range(n):
        cut = [z0, z1] if r.random() < .3 else [z0, r.uniform(z0 + 1.3, z1 - 1.3), z1]; x0, x1 = -x + w * k + .004, -x + w * (k + 1) - .004
        for a, b in zip(cut, cut[1:]):
            dy, tilt = r.uniform(-.006, .004), r.uniform(-.003, .003); st = S("deck", r.choice(("d9d0c2", "c4b8a6", "b3a592", "e2d8c6")), .10 + dirt + r.uniform(0, .08)); c = np.zeros((2, 2, 2, 3))
            for i, h, l in np.ndindex(2, 2, 2): c[i, h, l] = (x1 if i else x0, (y + dy + (tilt if i else -tilt)) if h else y - .04, (b - .004) if l else a + .004)
            m.solid(c, st, grain="z", grid=(1, 1, max(1, round((b - a) / .6))))
def tie(m, z, w, h, y=BED, col="strap", over=None, side=1):      # a strap over a load w wide and h high, hooked under the bar at each side, its ratchet on one of them
    m.part = "straps"; a = w / 2; st = S(col, wear=.1); lo = y + .06 if a > A - .1 else y + .25; p = over or [(-a - .004, lo, z), (-a - .004, y + h - .012, z), (-a + .02, y + h + .004, z), (a - .02, y + h + .004, z), (a + .004, y + h - .012, z), (a + .004, lo, z)]; p = [(-A - .105, .675, z), (-A - .115, .735, z)] + list(p) + [(A + .115, .735, z), (A + .105, .675, z)]; m.strap(p, .052, st, t=.007)
    if over is None: [m.box((s * (a - .012), y + h - .05, z), (.05, .062, .13), BLACK, bevel=.006) for s in sides]
    q0, q1 = (V(*p[-3]), V(*p[-2])) if side > 0 else (V(*p[2]), V(*p[1])); c = q0 * .8 + q1 * .2; m.box(c + V(side * .022, -.02, 0), (.034, .15, .075), STEEL(wear=.3), bevel=.005); m.pipe([c + V(side * .045, .0, -.045), c + V(side * .045, .0, .045)], .014, DARK, n=6)
def drape(m, z0, z1, line, st, t=.012, seed=1, n=9, sag=.03, hem=.05, part="tarp"):      # a tarpaulin over something: line = the points across, (x, y), that it lies over
    m.part = part; r = random.Random(seed); L = np.r_[0, np.cumsum([math.dist(a, b) for a, b in zip(line, line[1:])])]; k = 15; X = np.interp(np.linspace(0, L[-1], k), L, [p[0] for p in line]); Y = np.interp(np.linspace(0, L[-1], k), L, [p[1] for p in line]); Q = np.zeros((n, k, 3)); ph = [r.uniform(0, 6) for _ in range(6)]
    for i in range(n):
        f = i / (n - 1); e = min(f, 1 - f) * n
        for j in range(k): g = j / (k - 1); d = min(g, 1 - g) * k; q = math.sin(f * 11 + ph[0]) * math.sin(g * 9 + ph[1]) + .6 * math.sin(f * 23 + g * 7 + ph[2]); out = V(X[j] - .0, 0) if d < 3 else V(0, 1); out = out / max(1e-6, np.linalg.norm(out)); Q[i, j] = (X[j] + out[0] * (.012 + .022 * q * (d < 3)), Y[j] + out[1] * (.012 + sag * .4 * q) - (hem * (1 + .5 * math.sin(f * 17 + ph[3])) if d < 1 else 0), z1 - (z1 - z0) * f + (r.uniform(-.02, .02) if e < 1 else 0))
    m.cloth(Q, t, st, crease=75)

# ---------------------------------------------------------------- the flatbed. Its loads are its variants
@model()
def flatbed(m):
    frame(m); rails(m); pockets(m); headboard(m)
    for m.load, f in ((1, lumber), (2, scrap), (3, logs), (4, v8s)): boards(m, 2 + m.load, dirt=(0, .25, .12, .16)[m.load - 1]); f(m)
def headboard(m, h=.86):      # (how far down a shooter on the car can aim goes by its height: scripts/partner_rig.gd)
    m.part = "headboard"; z = FRONT + .045
    for x in (-A + .035, -.36, .36, A - .035): m.beam((x, BED - .02, z), (x, BED + h, z), .06, .06, FRAME, up=Z, bevel=.007)
    m.beam((-A, BED + h + .02, z), (A, BED + h + .02, z), .075, .065, S("rail2", wear=.2, tint=1), bevel=.010); m.box((0, BED, z), (W - .1, .40, .03), CORR); m.box((0, BED + .40, z), (W - .1, h - .40, .022), MESH); m.beam((-A + .05, BED + .40, z), (A - .05, BED + .40, z), .05, .05, FRAME)
    sign(m, "k", (.46, BED + .63, z - .02), .64, .33, "keepout", tilt=-2); sign(m, "k", (-.62, BED + .32, z - .032), .40, .40, "stop", tilt=5)
def lumber(m):      # two bundles of sawn boards on blocks, no two boards alike, half under a tarpaulin
    r = random.Random(4); y0 = BED + .085; m.part = "blocks"; [m.beam((-.98, BED + .042, z), (.98, BED + .042, z), .10, .085, S("lumber:%d" % (3 + k), "a08d74", .2), ends=S("ends:%d" % (8 + k), "b8a890")) for k, z in enumerate((1.5, 2.6, 3.9, 5.2))]; m.part = "lumber"; bw, bh = .232, .113; tone = ["efe3d2", "e2d3bd", "d8c6ab", "c9b698", "f4ead9", "a89b89", "b9ab95"]
    def board(x, y, z, L, tw=0.0): c = r.choice(tone); f = {k: S("lumber:%d" % r.randrange(14), c, .02) for k in "tblr"}; m.box((x, y, z), (bw - .006, bh - .005, L), S("lumber:%d" % r.randrange(14), c, .02, edge=.02), bevel=.006, y=tw, faces=f, ends=S("ends:%d" % r.choice((8, 8, 8, 10, 10, 11, 11, 13, 13, 13, 15, 15, 9, 12, 14)), c, 0), grain="z")
    for s in sides:
        for row in range(6):
            for k in range(4): board(s * .495 + (k - 1.5) * bw + r.uniform(-.003, .003), y0 + row * bh, 3.46 + r.uniform(-.06, .06), 4.72 + r.uniform(-.09, .07))
    for x, z, L, tw in ((-.62, 3.75, 3.6, .4), (-.37, 3.9, 3.0, -.5), (.30, 3.5, 3.3, .7), (.56, 3.7, 3.6, -.3)): board(x, y0 + 6 * bh, z, L, tw=tw)
    top = y0 + 6 * bh - BED; a = .98; drape(m, 1.02, 2.62, [(-a - .03, BED + .42), (-a - .02, BED + top - .02), (-a + .06, BED + top + .03), (-.72, BED + top + .125), (-.2, BED + top + .125), (0, BED + top + .06), (.2, BED + top + .125), (.68, BED + top + .125), (a - .06, BED + top + .03), (a + .02, BED + top - .02), (a + .03, BED + .42)], TARP, seed=3)
    for z in (1.32, 2.25): tie(m, z, 0, 0, col="strap2", over=[(-a - .055, BED + .30, z), (-a - .05, BED + top - .03, z), (-.72, BED + top + .150, z), (.72, BED + top + .150, z), (a + .05, BED + top - .03, z), (a + .055, BED + .30, z)])
    for z in (3.5, 5.05): tie(m, z, .232 * 8 + .116, .085 + 6 * bh, side=1 if z != 3.5 else -1)
def loose_tyre(m, p, x=0, y=0, z=0, rim=True, k=1.12):      # a loose wheel or just its tyre, lying on its side
    with m.at(p, x, y, z):
        m.prop("old_tyre", (0, .09 * k, -.303 * k), x=90, k=k)
        if rim: m.lathe([(0, .02), (.2, .02), (.215, .16), (.17, .13), (.15, .09), (0, .11)], 14, S("paint", "a49d90", .5), crease=25)
def drum(m, p, x=0, y=0, z=0, k=1.0, kind="steel", col="ffffff", wear=.1, n=17):      # a barrel, round where Poly Haven's thinned ones are not, in their pictures (sheet.py, props_a)
    m_ = {"steel": ([(.284, 0), (.288, .015), (.288, .87), (.297, .878), (.297, .902), (.278, .902), (.274, .886)], (4, 104, 262, 507), (205, 297, 35)), "plastic": ([(.215, 0), (.252, .07), (.262, .20), (.262, .60), (.246, .72), (.216, .785), (.228, .795), (.228, .85), (.205, .86)], (453, 506, 260, 474), (340, 378, 30))}[kind]; prof, (a0, a1, b0, b1), (cx, cy, cr) = m_; st = S("props_a", col, wear); st.num += .25 * (kind == "steel"); H = prof[-1][1]; g = np.arange(n + 1) / n
    with m.at(p, x, y, z, k):
        Q = [[(math.cos(q * TAU) * r, h, -math.sin(q * TAU) * r) for q in g[:-1]] for r, h in prof]; uv = [[((a0 + (a1 - a0) * h / H) / N, (b0 + (b1 - b0) * q) / N) if kind == "steel" else ((b0 + (b1 - b0) * q) / N, (a1 - (a1 - a0) * h / H) / N) for q in g] for r, h in prof]
        if kind == "plastic":
            for j in (-3, -2, -1): uv[j] = [((cx + math.cos(q * TAU) * cr * (1.02 - .04 * (j + 3))) / N, (cy + math.sin(q * TAU) * cr * (1.02 - .04 * (j + 3))) / N) for q in g]
        m.skin(Q, st, True, 34, uvs=uv); r0, h0 = prof[-1]; T = [[(0, h0, 0), (math.cos(a) * r0, h0, -math.sin(a) * r0), (math.cos(b) * r0, h0, -math.sin(b) * r0)] for a, b in zip(g[:-1] * TAU, g[1:] * TAU)]; c = lambda a: ((cx + math.cos(a) * cr * .94) / N, (cy + math.sin(a) * cr * .94) / N); m.add(T, [[(cx / N, cy / N), c(a), c(b)] for a, b in zip(g[:-1] * TAU, g[1:] * TAU)], st, crease=0); r1 = prof[0][0]; m.add([[(0, 0, 0), (math.cos(b) * r1, 0, -math.sin(b) * r1), (math.cos(a) * r1, 0, -math.sin(a) * r1)] for a, b in zip(g[:-1] * TAU, g[1:] * TAU)], [[(cx / N, 380 / N), c(b), c(a)] for a, b in zip(g[:-1] * TAU, g[1:] * TAU)], st, crease=0)
        if kind == "steel": m.lathe([(.034, 0), (.034, .012), (.026, .016), (0, .016)], 7, S("cast", "8f887c", .3), c=(-.185, h0, 0)); m.lathe([(.022, 0), (.022, .010), (0, .012)], 6, S("cast", "8f887c", .3), c=(.19, h0, .02))
def ibeam(m, a, b, h=.16, w=.12, t=.016, st=None): st = st or S("rust", "cfc4b8", 0); m.beam(a, b, w, t, st); a, b = V(*a), V(*b); m.beam(a + V(0, h, 0), b + V(0, h, 0), w, t, st); m.beam(a + V(0, h / 2, 0), b + V(0, h / 2, 0), t, h, st)
def tube(m, a, b, r, st, wall=.012, n=10):      # an open pipe
    m.pipe([a, b], r, st, n=n, end=HOLE)
def scrap(m):      # low sides of roof sheet and road signs, and a heap of whatever was lying about
    r = random.Random(11); m.part = "sides"; h = .56; top = BED + h
    for s in sides:
        x = s * (A - .03); [m.beam((x + s * .035, BED - .1, z), (x + s * .035, top + .05, z), .05, .06, FRAME, up=Z, bevel=.006) for z in (1.12, 1.92, 2.72, 3.6, 4.6, 5.68)]
        cuts = [FRONT + .1, 1.98, 3.05, 4.0, 5.05, BACK - .02]
        for k, (a, b) in enumerate(zip(cuts, cuts[1:])): st = [CORR, RIBS(tint=0, col="8d7f6c"), CORR(col="b9a58e"), S("paint", "7f5a41", .45), CORR][(k + (s > 0)) % 5]; m.box((x - s * .004 * (k % 2), BED + .005, (a + b) / 2), (.022, h - .02 - .03 * (k % 3 == 1), b - a + .05), st, x=r.uniform(-.7, .7), grid=(1, 1, 2))
        m.beam((x + s * .035, top + .035, FRONT + .1), (x + s * .035, top + .035, BACK), .05, .045, S("rail2", "6f675c", .3), bevel=.007)
    sign(m, "r", (A + .045, BED + .30, 2.33), .78, .44, "exit", tilt=-3); sign(m, "l", (-A - .045, BED + .28, 5.2), .72, .26, "detour", tilt=2); sign(m, "r", (A + .045, BED + .28, 5.1), .40, .40, "chevron", tilt=4); sign(m, "l", (-A - .045, BED + .27, 3.15), .34, .46, "speed", tilt=-4)
    m.part = "gate"; z = BACK - .02
    for x in (-A + .03, -.02, .02, A - .03): m.beam((x, BED - .02, z), (x, top + .04, z), .05, .05, FRAME, up=Z, bevel=.006)
    for s in sides: m.box((s * .51, BED + .01, z), (.96, h - .02, .024), MESH if s < 0 else CORR(col="c9b8a4")); m.beam((s * 1.0, top + .03, z), (s * .03, top + .03, z), .05, .05, S("rail2", "6f675c", .3), bevel=.007)
    sign(m, "f", (.52, BED + .29, z + .02), .52, .30, "one", tilt=-2); m.chain([(-.14, BED + .40, z + .035), (.16, BED + .38, z + .035)], .07)
    m.part = "heap"; q = np.random.RandomState(5); X = np.linspace(-A + .06, A - .06, 9); Zs = np.linspace(BACK - .06, FRONT + .13, 17); Q = np.array([[(x, BED + .16 + .33 * (1 - abs(x) ** 2.4) * (.75 + .25 * math.sin(z * 2.1)) + q.uniform(-.055, .055), z) for x in X] for z in Zs]); m.cloth(Q, .10, S("rust", "a79a8d", 0), crease=20)
    y = lambda x, z: BED + .16 + .33 * (1 - abs(x) ** 2.4) * (.75 + .25 * math.sin(z * 2.1)); cols = ["8d6f58", "77736b", "8f5a3c", "5f6e6c", "9c8353", "7c3f30", "a59c8c", "4e5b63"]
    m.part = "drums"; drum(m, (.42, y(.4, 1.6) + .17, 1.86), z=84, y=16, wear=.62); drum(m, (.62, y(.6, 3.6) + .22, 3.95), z=90, y=-62, wear=.8, k=.96); drum(m, (-.40, y(-.5, 4.9) - .24, 5.05), x=24, z=-14, wear=.42, col="b5ada0", kind="plastic")
    m.part = "wheels"; loose_tyre(m, (.42, y(.5, 5.2) - .02, 5.35), x=14, z=-10); loose_tyre(m, (-.58, y(-.5, 3) + .02, 3.02), x=-20, z=24, rim=False); loose_tyre(m, (.56, y(.5, 1.3) + .02, 1.36), x=12, z=-14)
    m.part = "beams"; ibeam(m, (-.80, y(0, 3) - .02, 5.75), (.10, y(0, 3) + .22, 2.1)); ibeam(m, (.70, y(.7, 5) - .05, 5.9), (.32, y(0, 2) + .20, 2.75), h=.12, w=.10); tube(m, (.05, y(0, 5) + .05, 5.92), (-.30, y(0, 2) + .28, 3.3), .055, S("rust", "bfb2a4", 0)); tube(m, (.86, y(.86, 3) + .12, 3.4), (.60, y(.6, 1) + .16, 1.15), .07, S("paint", "6d7a78", .5)); tube(m, (-.86, y(-.86, 3) + .10, 5.2), (-.72, y(-.7, 1) + .22, 2.2), .04, S("steel", "a39c8f", .3))
    m.part = "engine"
    with m.at((.10, y(.1, 4.6) - .02, 4.72), x=-24, y=62, z=20): v8(m, "7d7466", 0)
    m.part = "radiator"
    with m.at((-.12, y(0, 2.4) + .10, 2.42), x=-66, y=24): m.box((0, 0, 0), (.66, .46, .07), BLACK, bevel=.008); m.box((0, .02, .037), (.58, .42, .006), S("radiator")); m.box((0, .46, 0), (.60, .06, .08), S("paint", "8f7a4c", .3), bevel=.010)
    m.part = "stove"
    with m.at((.56, y(.5, 2.1) + .02, 2.12), x=-12, y=38, z=14): m.box((0, 0, 0), (.56, .52, .5), S("paint", "d0c9b9", .34), bevel=.016); m.box((0, .10, .252), (.44, .28, .02), S("paint", "c4bdac", .3), bevel=.006); m.beam((-.17, .40, .285), (.17, .40, .285), .016, .016, STEEL); m.box((0, .44, .252), (.5, .05, .016), BLACK); [m.lathe([(0, 0), (.075, 0), (.075, .008), (.05, .012), (0, .012)], 10, SOOT, c=(a * .13, .52, b * .12)) for a in sides for b in sides]
    m.part = "door"
    with m.at((-.46, y(-.4, 4) + .05, 4.1), x=0, y=8, z=16): m.box((0, 0, 0), (.86, .055, .62), S("paint", "6f8a84", .40), bevel=.014); m.box((0, -.01, -.52), (.80, .035, .46), S("paint", "6f8a84", .5), taper=(.85, .8)); m.box((0, .032, -.50), (.60, .006, .30), S("glass", wear=0)); m.box((.30, .055, .20), (.12, .02, .03), STEEL)
    m.part = "gears"; m.plate([(math.cos(k * TAU / 48) * (.20 if k % 4 < 2 else .17), math.sin(k * TAU / 48) * (.20 if k % 4 < 2 else .17)) for k in range(48)], .05, S("cast", "8a7f70", .5), c=(.02, y(0, 3.4) + .16, 3.42), x=-70, y=20); m.lathe([(0, 0), (.06, 0), (.06, .09), (0, .09)], 10, HOLE(col="ffffff") if False else DARK, c=(.02, y(0, 3.4) + .14, 3.42), x=20, y=0)
    m.part = "bits"
    for k in range(34):
        z = r.uniform(1.05, 5.9); x = r.uniform(-.88, .88); w, d, t = r.uniform(.16, .62), r.uniform(.14, .42), r.choice((.012, .02, .05, .09)); c = np.array([[[(i * w + r.uniform(-.06, .06), j * t, l * d + r.uniform(-.06, .06)) for l in (-.5, .5)] for j in (0, 1)] for i in (-.5, .5)])
        with m.at((x, y(x, z) + r.uniform(-.02, .07), z), x=r.uniform(-34, 34), y=r.uniform(0, 180), z=r.uniform(-34, 34)): m.solid(c, S(r.choice(("paint", "paint", "rust", "cast", "steel", "corr", "ribbed")), r.choice(cols), r.uniform(.2, .7)))
    for k in range(9): z = r.uniform(1.4, 5.6); x = r.uniform(-.7, .7); a = r.uniform(0, 3.1); L = r.uniform(.5, 1.0); d = V(math.cos(a), r.uniform(-.2, .3), math.sin(a)) * L / 2; p = V(x, y(x, z) + .08, z); m.pipe([p - d, p + V(0, .05, 0), p + d], r.choice((.014, .02, .028)), S("rust", "c9bfb2", 0), n=5)
    m.part = "net"; [tie(m, z, 0, 0, over=[(-A - .02, top + .02, z), (-A + .02, top + .075, z), (-.5, y(.5, z) + .32, z), (.5, y(.5, z) + .32, z), (A - .02, top + .075, z), (A + .02, top + .02, z)], side=s) for z, s in ((2.55, 1), (4.5, -1))]
def logs(m):      # cedar logs between stakes, chained down
    r = random.Random(7); m.part = "stakes"
    for s in sides:
        for z in (1.92, 3.44, 5.68): m.beam((s * (A - .055), BED - .1, z), (s * (A - .055), BED + 1.10, z), .085, .085, S("rail2", "6a6257", .28), up=Z, bevel=.009); m.box((s * (A - .055), BED + 1.09, z), (.10, .02, .10), STEEL)
    m.part = "bunks"; [m.beam((-.98, BED + .03, z), (.98, BED + .03, z), .12, .07, S("lumber:%d" % (4 + k), "7d6c58", .3)) for k, z in enumerate((1.6, 3.0, 5.0))]; rows = []
    for row, n in enumerate((4, 3, 2)):
        for k in range(n):
            m.part = "logs"; R = .207 + r.uniform(-.016, .016); x = (k - (n - 1) / 2) * .457 + r.uniform(-.008, .008); y = BED + .07 + R + row * .350; a, b = 1.08 + r.uniform(-.12, .12), 5.92 + r.uniform(-.2, .24); N1 = 13; Q = []; ph = r.uniform(0, 6); bend = r.uniform(-.02, .02); t = r.uniform(.86, .95)
            for i in range(8): f = i / 7; z = a + (b - a) * f; Q.append([V(x + bend * math.sin(f * 3.1) + math.cos(q) * R * (1 + (t - 1) * f) * (1 + .045 * math.sin(3 * q + ph + f * 5) + .03 * math.sin(5 * q - ph + f * 9)), y + math.sin(q) * R * (1 + (t - 1) * f) * (1 + .045 * math.sin(3 * q + ph + f * 5)), z) for q in [j * TAU / N1 for j in range(N1)]])
            col = r.choice(("ffffff", "e8d8cc", "d8c8bc", "f2e2d4")); m.skin(Q, S("bark", col, .04), True, 60); e = [S("ends:%d" % r.randrange(8), "ffffff", 0) for _ in range(2)]; m.poly(Q[0][::-1], e[0], up=(math.cos(ph), math.sin(ph), 0)); m.poly(Q[-1], e[1], up=(math.cos(ph), math.sin(ph), 0))
            for _ in range(2): q = r.uniform(.3, 2.8); z = r.uniform(a + .5, b - .5); o = V(x + math.cos(q) * R * .8, y + math.sin(q) * R * .8, z); m.pipe([o, o + V(math.cos(q), math.sin(q), .3) * .10], .045, S("bark", col, 0), n=6, r1=.034, end=S("ends:3"))
    m.part = "chains"
    for z in (2.5, 4.35): m.chain([(-A - .10, .70, z), (-A - .06, BED + .2, z), (-.94, BED + .38, z), (-.73, BED + .78, z), (-.42, BED + 1.125, z), (-.1, BED + 1.185, z), (.1, BED + 1.185, z), (.42, BED + 1.125, z), (.73, BED + .78, z), (.94, BED + .38, z), (A + .06, BED + .2, z), (A + .10, .70, z)], link=.105, r=.016)
    m.box((A + .03, BED + .24, 4.35), (.05, .26, .05), S("paint", "9c3a28", .35), bevel=.006); m.box((-A - .03, BED + .24, 2.5), (.05, .26, .05), S("paint", "9c3a28", .35), bevel=.006)
def v8(m, col, kind):      # an engine block on its pan: 0 = bare, its bores open; 1 = with heads, covers and a carburettor. Its middle at 0, its front to -z
    c = S("cast", col, .10); d = S("cast", mulc(col, .72), .16); m.box((0, 0, 0), (.24, .13, .56), d, taper=(1.25, 1.03), bevel=.012); m.box((0, .13, 0), (.36, .17, .60), c, bevel=.012, taper=(1.12, 1))
    for s in sides:
        with m.at((s * .125, .235, 0), z=-s * 45):
            m.box((0, 0, 0), (.185, .19, .60), c, bevel=.010)
            if kind == 0: m.box((0, .19, 0), (.175, .006, .59), STEEL, faces={"t": S("bores", "c4bdb0", .04)}, grain="z")
            else: m.box((0, .19, 0), (.19, .10, .59), d, bevel=.010); m.box((0, .29, 0), (.15, .075, .55), S("paint", mulc(col, 1.15) if kind == 1 else "b9b2a4", .16), bevel=.022, taper=(.86, .97)); m.pipe([(s * .115, .22, -.25), (s * .13, .215, -.1), (s * .13, .215, .12), (s * .10, .13, .27)], .038, RUST, n=7); m.lathe([(0, 0), (.026, 0), (.026, .03), (0, .03)], 8, DARK, c=(0, .36, .18))
    m.box((0, .27, 0), (.17, .075 if kind == 0 else .13, .56), d, taper=(1.3, 1))
    if kind: m.box((0, .37, 0), (.21, .10, .40), S("cast", "a39d92", .1), bevel=.014, taper=(.7, .85)); m.lathe([(0, 0), (.11, 0), (.11, .035), (.155, .045), (.155, .105), (.14, .12), (0, .125)], 14, S("paint", "3a3631" if kind == 1 else "8c877c", .2), c=(0, .47, -.02)); m.lathe([(0, 0), (.045, 0), (.045, .10), (.03, .13), (0, .13)], 9, SOOT, c=(.0, .40, .25))
    else: [m.box((x, .345, 0), (.05, .004, .5), S("rivets", mulc(col, .8), .3)) for x in (-.05, .05)]
    m.box((0, .06, -.325), (.30, .30, .05), c, bevel=.010); m.lathe([(0, 0), (.088, 0), (.088, .02), (.07, .028), (.088, .036), (.088, .056), (0, .06)], 14, BLACK, c=(0, .15, -.345), x=-90); m.lathe([(0, 0), (.062, 0), (.062, .045), (0, .05)], 12, DARK, c=(0, .33, -.34), x=-90) if kind else None
    m.plate([(math.cos(q) * .23, .17 + math.sin(q) * .23) for q in np.linspace(-.35, math.pi + .35, 11)], .03, c, c=(0, 0, .315))
def mulc(c, k): c = np.clip(rgb(c) * k, 0, 1); return "".join("%02x" % int(round(v * 255)) for v in c)
def v8s(m):      # eight of them on pallets, one still wrapped
    r = random.Random(5); paint = ["b0552c", "4a6484", "857f73", "3f3b36", "6c7657", "a8812f", "8f4030", "77736a"]
    for i, z in enumerate((1.50, 2.72, 3.94, 5.16)):
        m.part = "pallets"
        for x in (-.52, .52):
            for k in (-1, 0, 1): m.box((x + k * .40, BED, z), (.09, .058, 1.06), S("lumber:%d" % r.randrange(14), "a08c72", .2))
            for k in range(6): m.box((x + r.uniform(-.006, .006), BED + .058, z + (k - 2.5) * .185), (.94, .022, .145), S("lumber:%d" % r.randrange(14), r.choice(("b7a386", "9c8a71", "c4b093", "8d7d68")), .14), ends=S("ends:%d" % (8 + k), "b0a08a"))
        for j, x in enumerate((-.52, .52)):
            k = i * 2 + j; m.part = "engines"
            with m.at((x, BED + .080, z + r.uniform(-.03, .03)), y=r.uniform(-7, 7) + (180 if k % 3 == 1 else 0), k=1.05):
                if k == 5: wrapped(m)
                else: [m.box((q * .15, 0, 0), (.06, .06, .5), S("lumber:2", "8d7a62", .2)) for q in sides]; m.x[-1] = (m.x[-1][0], m.x[-1][1] + m.x[-1][0] @ V(0, .05, 0)); v8(m, paint[k], (0, 1, 1, 0, 0, 0, 1, 0)[k])
        q = z - .25; tie(m, q, 0, 0, col=("strap", "strap2")[i % 2], side=1 if i % 2 else -1, over=[(-.985, BED + .10, q), (-.88, BED + .46, q), (-.69, BED + .60, q), (-.52, BED + .54, q), (-.35, BED + .60, q), (0, BED + .49, q), (.35, BED + .60, q), (.52, BED + .54, q), (.69, BED + .60, q), (.88, BED + .46, q), (.985, BED + .10, q)])
def cover(m, w, d, h, st, seed=1, n=13, bumps=()):      # a cloth thrown over something, its middle at 0: up to the shoulders, then down in folds to the floor. bumps: (x, z, how far across, how high)
    r = random.Random(seed); ph = [r.uniform(0, 6) for _ in range(5)]; Q = np.zeros((n, n, 3))
    for i in range(n):
        for j in range(n):
            u, v = 2 * j / (n - 1) - 1, 1 - 2 * i / (n - 1); s = max(abs(u), abs(v)); a = math.atan2(v, u); k = min(1, max(0, (s - .52) / .48)); f = 1 + .055 * math.sin(a * 9 + ph[0]) * k + .03 * math.sin(a * 17 + ph[1]) * k; q = .74 + .26 * k ** .6 if s > .52 else .74 * s / .52; q = q / max(s, 1e-6); x, z = u * q * w / 2 * f, v * q * d / 2 * f; y = h * (1 - k ** 1.7 * .985) * (1 - .05 * math.sin(u * 5 + ph[2]) * math.sin(v * 4 + ph[3]))
            for bx, bz, bw, bh in bumps: y += bh * math.exp(-((x - bx) ** 2 + (z - bz) ** 2) / bw ** 2) * (1 - k)
            Q[i, j] = (x, max(.004, y), z)
    m.cloth(Q, .012, st, crease=60)
def wrapped(m): m.part = "bundle"; cover(m, .84, .98, .50, CANVAS, 9, bumps=((-.18, 0, .16, .06), (.18, .05, .16, .07), (0, 0, .10, .05))); m.pipe([(math.cos(q) * .375 * (1 + .13 * math.cos(4 * q)), .20, math.sin(q) * .44 * (1 + .13 * math.cos(4 * q))) for q in np.linspace(0, TAU, 17)], .012, ROPE, n=4)

# ---------------------------------------------------------------- the box: shut, with animals in it, or open with barrels
Z0, Z1 = FRONT + .02, BACK - .01
def lpg(m):      # what sits on the tongue of the ones without a chest: a gas bottle and a can on a tray
    m.part = "tray"; m.box((0, .60, .64), (.80, .022, .34), TREAD, bevel=.004); m.prop("small_lpg_tank", (.17, .62, .64), y=30, wear=.25); m.prop("metal_jerrycan", (-.33, .62, .70), y=82, wear=.22); m.pipe([(-.02, .62, .48), (-.02, .86, .48), (.36, .86, .48), (.36, .62, .48)], .011, STEEL(wear=.4), n=5)
@model()
def box(m):
    frame(m, chest=False); rails(m); lpg(m); m.part = "floor"; m.box((0, BED - .075, (Z0 + Z1) / 2), (W - .06, .07, Z1 - Z0), BLACK)
    for m.load, f in ((1, van), (2, stalls), (3, basin), (4, barrels)): f(m)
def posts(m, zs, y1, st=RAIL2, w=.075, d=.075, x=A - .012, y0=BED - .02):
    m.part = "posts"; [m.beam((s * x, y0, z), (s * x, y1, z), w, d, st, up=Z, bevel=.009) for s in sides for z in zs]
def ladder(m, x, z, y0, y1, w=.34, over=.0):      # up the back
    m.part = "ladder"; [m.pipe([(x + s * w / 2, y0, z - .06), (x + s * w / 2, y0 + .04, z), (x + s * w / 2, y1 - .05, z), (x + s * w / 2, y1, z - .06 - over)], .016, GREY, n=6) for s in sides]; [m.pipe([(x - w / 2, y0 + .16 + k * .27, z), (x + w / 2, y0 + .16 + k * .27, z)], .013, STEEL(wear=.3), n=6) for k in range(int((y1 - y0 - .2) / .27) + 1)]
def van(m):      # an old mover's box, patched and locked
    top = 2.24; a = A - .025; h = top - BED; r = random.Random(3); m.part = "walls"
    for s in sides: m.box((s * a, BED, (Z0 + Z1) / 2), (.05, h, Z1 - Z0), RIBS, grain="y", grid=(1, 3, 7), low=.16)
    m.box((0, BED, Z0 + .025), (W - .08, h, .05), RIBS, grain="y", grid=(3, 3, 1), low=.12); posts(m, (Z0 + .02, Z1 - .03), top + .02)
    m.part = "eaves"; [m.beam((s * (A - .012), top + .005, Z0 - .02), (s * (A - .012), top + .005, Z1 + .01), .085, .085, RIVETS, bevel=.012) for s in sides]; [m.beam((-A, top + .005, z), (A, top + .005, z), .08, .085, RIVETS, bevel=.012) for z in (Z0 + .02, Z1 - .03)]; [m.beam((s * (A + .006), 1.36, Z0 + .05), (s * (A + .006), 1.36, Z1 - .08), .022, .075, RIVETS(wear=.24)) for s in sides]
    m.part = "roof"; crown = lambda x: top + .045 + .045 * (1 - (x / A) ** 2); xs = np.linspace(-A + .02, A - .02, 7); m.cloth([[(x, crown(x) + r.uniform(-.004, .004), z) for x in xs] for z in np.linspace(Z1, Z0, 9)], .05, S("paint", "e4ded2", .22, 1), crease=60); [m.strap([(x, crown(x) + .001, z) for x in np.linspace(-A + .03, A - .03, 6)], .055, RIVETS(wear=.22), t=.013) for z in np.linspace(Z0 + .38, Z1 - .36, 7)]
    m.part = "patches"; m.cloth([[(x, crown(x) + .022 + .006 * ((k + i) % 2), z) for k, x in enumerate(np.linspace(-.92, .02, 5))] for i, z in enumerate(np.linspace(2.72, 1.42, 4))], .016, CORR(col="cfc4b4"), crease=30, turn=False); m.cloth([[(x, crown(x) + .024, z) for x in np.linspace(.18, .86, 4)] for z in np.linspace(3.05, 2.35, 3)], .016, S("paint", "7d3f2c", .34), crease=30)
    m.part = "hatch"; m.box((.44, crown(.44) - .03, 1.62), (.62, .10, .62), S("paint", "a8a294", .25), bevel=.018, z=-1.5); m.pipe([(.34, crown(.4) + .075, 1.86), (.34, crown(.4) + .10, 1.86), (.54, crown(.5) + .10, 1.86), (.54, crown(.5) + .07, 1.86)], .010, STEEL, n=5)
    m.part = "rack"; y0 = top + .125
    for s in sides: m.pipe([(s * .84, top + .06, 3.26), (s * .84, y0 + .07, 3.30), (s * .84, y0 + .07, 5.86), (s * .84, top + .06, 5.90)], .018, BLACK, n=6)
    for z in (3.42, 4.05, 4.68, 5.31, 5.82): m.pipe([(-.84, y0, z), (.84, y0, z)], .015, BLACK, n=5); [m.pipe([(s * .84, top + .05, z), (s * .84, y0 + .07, z)], .014, BLACK, n=5) for s in sides]
    m.part = "roof load"; q = y0 + .012; m.prop("old_military_crate", (-.42, q, 3.80), y=4, wear=.18); m.prop("old_military_crate", (-.40, q, 4.32), y=-3, wear=.3); m.prop("wooden_crate_01", (.43, q, 3.74), y=2, wear=.2, k=.94)
    loose_tyre(m, (.44, q, 4.42), x=0, z=2); m.prop("metal_jerrycan_green", (.60, q + .09, 5.26), x=-90, y=4, wear=.25); m.prop("metal_jerrycan", (.22, q + .09, 5.24), x=-90, y=-5, wear=.25)
    with m.at((-.30, q - .01, 5.20)): cover(m, .92, 1.0, .25, TARP, 4, n=11)
    m.pipe([(.22, q + .05, 5.56), (.74, q + .05, 5.60)], .10, CANVAS, n=9); [m.pipe([(x, q + .05 + math.cos(k * TAU / 8) * .104, 5.58 + math.sin(k * TAU / 8) * .104) for k in range(9)], .009, ROPE, n=4) for x in (.34, .62)]
    m.strap([(-.86, y0 + .03, 4.06), (-.80, q + .30, 4.06), (0, q + .30, 4.06), (.80, q + .34, 4.06), (.86, y0 + .03, 4.06)], .05, S("strap"))
    m.part = "doors"; z = Z1
    for s in sides:
        c = s * .505; w, y1 = .93, top - .06; m.box((c, BED + .02, z + .005), (w, y1 - BED - .03, .05), RIBS(col="e8e2d6", wear=.14), grain="y", grid=(2, 3, 1), low=.2); e = S("rail2", wear=.26, tint=1)
        [m.beam((c + k * (w / 2 - .03), BED + .02, z + .038), (c + k * (w / 2 - .03), y1 - .01, z + .038), .06, .028, e, up=Z) for k in sides]; [m.beam((c - w / 2, y, z + .038), (c + w / 2, y, z + .038), .028, .06, e) for y in (BED + .05, 1.46, y1 - .04)]
        for x in (s * .13, s * .74): m.pipe([(x, BED - .04, z + .075), (x, y1 + .04, z + .075)], .017, STEEL(wear=.32), n=7); [m.box((x, y, z + .062), (.075, .06, .055), BLACK, bevel=.006, mid=True) for y in (BED + .01, 1.24, y1)]
        m.beam((s * .13, 1.24, z + .108), (s * .47, 1.27, z + .112), .022, .038, STEEL(wear=.4), bevel=.004); [m.box((s * (A - .03), y, z + .045), (.13, .055, .036), STEEL(wear=.35), bevel=.005, mid=True) for y in (.98, 1.52, 2.06)]
    m.beam((0, BED + .02, z + .036), (0, top - .07, z + .036), .05, .022, S("gasket"), up=Z); m.chain([(-.13, 1.30, z + .11), (0, 1.17, z + .15), (.13, 1.30, z + .11)], link=.06, r=.010); m.box((0, 1.09, z + .13), (.075, .075, .034), S("paint", "a8843a", .3), bevel=.008)
    [m.box((s * .84, top - .005, Z1 + .02), (.11, .05, .03), S("tail"), mid=True) for s in sides]; sign(m, "f", (.56, 1.76, Z1 + .054), .60, .25, "food", tilt=-1); sign(m, "f", (-.60, 1.80, Z1 + .054), .50, .26, "keepout", tilt=3); sign(m, "f", (-.56, 1.10, Z1 + .054), .30, .13, "arrow", tilt=-2)
    [sign(m, k, (s * (A + .001), 1.80, 2.65), 2.55, .64, "movers", t=.006, bolts=False, wear=.12) for k, s in (("l", -1), ("r", 1))]
    m.part = "plates"
    for s, z_, y, w, hh, st in ((1, 4.86, 1.78, .74, .56, S("paint", "6d5140", .4)), (1, 5.5, 1.08, .5, .36, CORR), (-1, 4.55, 1.86, .62, .44, TREAD), (-1, 5.35, 1.10, .82, .38, S("paint", "5f6d6a", .42)), (-1, 1.45, 1.08, .6, .36, CORR), (1, 1.75, 1.07, .72, .34, MESH)): sign(m, "r" if s > 0 else "l", (s * (A - .001), y, z_), w, hh, st, tilt=r.uniform(-3, 3), t=.014)
    [m.box((s * (A + .036), top + .005, z_), (.016, .035, .07), S("amber"), mid=True) for s in sides for z_ in (1.1, 3.5, 5.9)]; ladder(m, .0, 0, 0, 0) if False else None
    m.part = "nose"; m.box((-.52, 1.20, Z0 - .03), (.62, .34, .05), S("vent", wear=.2, tint=1), grain="x"); sign(m, "k", (.42, 1.78, Z0), .56, .56, "crosswalk", tilt=4); sign(m, "k", (-.50, 1.86, Z0), .60, .24, "detour", tilt=-3)
def stalls(m):      # a stock trailer: boards below, steel rails above, a canvas over the front, straw on the floor
    top = 2.10; low = 1.38; zs = np.linspace(Z0 + .03, Z1 - .04, 6); posts(m, zs, top + .03, st=RAIL2, w=.07); m.part = "walls"; r = random.Random(8)
    for s in sides:
        for k in range(3): m.box((s * (A - .045), BED + .005 + k * .198, (Z0 + Z1) / 2), (.036, .188, Z1 - Z0), S("deck", r.choice(("c9bda9", "b4a793", "d8ccb8")), .16), grain="z", x=r.uniform(-.25, .25), grid=(1, 1, 5))
        for y in (low + .13, low + .36, low + .59): m.beam((s * (A - .04), y, Z0), (s * (A - .04), y, Z1), .034, .10, S("rail2", wear=.22, tint=1), bevel=.007)
        m.beam((s * (A - .012), top + .04, Z0 - .01), (s * (A - .012), top + .04, Z1 + .02), .08, .075, RIVETS, bevel=.010)
    for z, d in ((Z0 + .02, -1), (Z1 - .015, 1)):
        for k in range(3): m.box((0, BED + .005 + k * .198, z), (W - .1, .188, .036), S("deck", r.choice(("c9bda9", "b4a793", "d8ccb8")), .18), grain="x")
        for y in (low + .13, low + .36, low + .59, top + .04): m.beam((-A + .02, y, z), (A - .02, y, z), .034, .10 if y < top else .075, S("rail2", wear=.24, tint=1), bevel=.007)
        [m.beam((x, BED, z + d * .028), (x, top + .02, z + d * .028), .055, .035, RAIL2, up=Z, bevel=.006) for x in ((-.50, -.03, .03, .50) if d > 0 else (-.5, .5))]
    m.box((0, 1.50, Z1 + .045), (.30, .06, .035), STEEL(wear=.35), bevel=.006); m.chain([(-.16, 1.62, Z1 + .05), (.16, 1.60, Z1 + .05)], .08, link=.06, r=.010); [m.box((s * (A - .03), y, Z1 + .03), (.13, .06, .036), STEEL(wear=.35), bevel=.005, mid=True) for s in sides for y in (.95, 1.62, 2.02)]
    m.part = "hoops"; arc = lambda z, g=0.0: [(-(A - .03 + g), top + .05, z), (-.92 - g, top + .165 + g, z), (-.55, top + .235 + g, z), (0, top + .255 + g, z), (.55, top + .235 + g, z), (.92 + g, top + .165 + g, z), (A - .03 + g, top + .05, z)]
    for z in (.95, 1.75, 2.55, 3.72, 4.88, 6.03): m.pipe(arc(z), .020, STEEL(wear=.35), n=6)
    drape(m, .90, 2.62, [(-A - .045, 1.76), (-A - .035, top + .10)] + [(x, y) for x, y, _ in arc(0, .025)[1:-1]] + [(A + .035, top + .10), (A + .045, 1.76)], CANVAS, seed=5, n=11, sag=.05); m.part = "ropes"
    for s in sides: [m.pipe([(s * (A + .06), 1.80, z), (s * (A + .05), 1.56, z + .06), (s * (A + .02), 1.40, z + .02)], .009, ROPE, n=4) for z in (1.15, 1.85, 2.5)]
    m.part = "straw"; hay = S("hay", "d8ccb0", 0)
    for i in range(3):
        for k in range(8): z = Z0 + .06 + (k + .5) * (Z1 - Z0 - .12) / 8; m.box(((i - 1) * .665, BED - .01, z), (.67, .045 + r.uniform(-.012, .012), (Z1 - Z0 - .12) / 8 + .004), hay, z=r.uniform(-1, 1), faces={"t": hay(turn=bool(r.randrange(2)))})
    bale(m, (-.52, BED + .03, 1.24), 4); bale(m, (.50, BED + .03, 1.22), -5); bale(m, (.46, BED + .43, 1.24), 6)
    for x, z, y, c, k in ((-.47, 2.62, 5, "8f5a3a", 1), (.47, 2.95, 183, "cdbda0", 3), (-.46, 4.55, 186, "5c4032", 2), (.47, 4.75, -4, "a56c45", 1)): cow(m, (x, BED + .03, z), y, c, k)
    sign(m, "f", (-.52, 1.10, Z1 + .050), .80, .32, "live", tilt=1); [sign(m, k, (s * (A + .027), 1.10, 2.2), .88, .36, "live", tilt=t) for k, s, t in (("r", 1, -2), ("l", -1, 2))]; sign(m, "r", (A + .027, 1.08, 4.6), .38, .38, "route", tilt=3); sign(m, "k", (.0, 1.08, Z0 - .03), .62, .34, "exit", tilt=-2)
def bale(m, p, y=0):
    m.part = "bales"
    with m.at(p, y=y): m.box((0, 0, 0), (.90, .40, .46), S("hay", "e2d6b8", 0), bevel=.03, grid=(2, 1, 1)); [m.strap([(x, .012, .234), (x, .404, .234), (x, .404, -.234), (x, .012, -.234)], .014, ROPE, side=(-1, 0, 0)) for x in (-.24, .24)]
def cow(m, p, y, col, k, size=.95):      # a longhorn
    m.part = "longhorns"; h, t = {1: (.05, 0), 2: (-.28, .10), 3: (.12, -.16)}[k]
    with m.at(p, y=y, k=size):
        m.shape("cow%d" % k, S("hide", col, 0, 0, k=1.0)); w = S("lumber:2", "f1e8d4", 0); tip = S("paint", "4a4036", 0)
        for s in sides: q = V(t * .8 + s * .085, 1.335 + h, -1.0); g = [q, q + V(s * .20, .03, -.01), q + V(s * .37, .015, -.05), q + V(s * .47, .07, -.09), q + V(s * .52, .17, -.12)]; m.pipe(g, [.038, .036, .029, .02, .006], w, n=7); m.lathe([(0, 0), (.017, 0), (.017, .008), (0, .011)], 7, S("eye", wear=0), c=(t * .92 + s * .098, 1.21 + h, -1.10), z=-s * 80)
        m.pipe([(0, 1.13, .76), (.01, 1.02, .85), (.02, .74, .86), (.03, .50, .84)], [.03, .021, .017, .015], S("hide", col, 0), n=5); m.pipe([(.03, .52, .84), (.035, .42, .84), (.04, .32, .83)], [.018, .042, .012], S("canvas", "3a3029", 0), n=6); m.box((t * 1.17, .955 + h, -1.415), (.125, .085, .03), S("nose", "ffffff", 0), taper=(.9, 1))
def basin(m):      # gators in a steel tank, under bars
    top = 1.46; wy = 1.17; m.part = "walls"
    for s in sides: m.box((s * (A - .035), BED, (Z0 + Z1) / 2), (.05, top - BED, Z1 - Z0), PAINT(wear=.2), grid=(1, 2, 6), low=.24)
    for z in (Z0 + .025, Z1 - .02): m.box((0, BED, z), (W - .1, top - BED, .05), PAINT(wear=.2), grid=(3, 2, 1), low=.24)
    posts(m, np.linspace(Z0 + .04, Z1 - .04, 7), top, st=RAIL2(wear=.24), w=.05, d=.08, x=A + .012); m.part = "rim"
    for s in sides: m.beam((s * (A - .02), top + .02, Z0 - .02), (s * (A - .02), top + .02, Z1 + .02), .12, .055, RIVETS, bevel=.010); m.beam((s * (A + .005), 1.12, Z0), (s * (A + .005), 1.12, Z1), .035, .07, RIVETS(wear=.26))
    for z in (Z0 + .02, Z1 - .02): m.beam((-A - .03, top + .02, z), (A + .03, top + .02, z), .11, .055, RIVETS, bevel=.010)
    [m.beam((x, BED, Z1 + .025), (x, top, Z1 + .025), .08, .05, RAIL2(wear=.24), up=Z, bevel=.007) for x in (-.62, 0, .62)]
    m.part = "water"; [m.box(((i - .5) * .98, BED + .05, Z0 + .05 + (k + .5) * (Z1 - Z0 - .1) / 4), (.984, wy - BED - .05, (Z1 - Z0 - .1) / 4 + .004), S("pond", "c8d0b8", 0), faces={"t": S("pond", "c8d0b8", 0, turn=bool((i + k) % 2))}) for i in (0, 1) for k in range(4)]
    for x, z, y, k in ((-.47, 2.42, 3, 1), (.46, 2.46, 181, 2), (-.46, 4.70, 178, 2), (.46, 4.76, -3, 1)): gator(m, (x, wy - .10, z), y, k)
    m.part = "bars"; y = top + .062
    for z in np.linspace(2.30, 5.94, 9): m.pipe([(-A + .01, y, z), (A - .01, y, z)], .0125, STEEL(wear=.34), n=6)
    for x in (-.96, 0, .96): m.beam((x, y + .012, 2.12), (x, y + .012, 6.06), .045, .022, RAIL2(wear=.3))
    m.part = "lid"; m.box((0, top + .045, 1.49), (W + .02, .035, 1.24), TREAD(wear=.18), bevel=.008); [m.box((s * .7, top + .08, 2.09), (.16, .025, .10), STEEL(wear=.35), bevel=.004) for s in sides]; m.box((.0, y + .02, 6.03), (.10, .09, .05), S("paint", "a8843a", .3), bevel=.008)
    m.part = "pump"; q = top + .08; m.box((.42, q, 1.42), (.60, .05, .52), BLACK, bevel=.006); m.box((.36, q + .05, 1.42), (.34, .27, .34), S("paint", "8c3b2a", .32), bevel=.020); m.pipe([(.53, q + .17, 1.42), (.70, q + .17, 1.42)], .10, S("cast", "7a756a", .3), n=12); m.lathe([(0, 0), (.09, 0), (.09, .06), (0, .07)], 12, SOOT, c=(.36, q + .32, 1.42)); m.pipe([(.20, q + .24, 1.52), (.10, q + .26, 1.54), (.08, q + .20, 1.56)], .024, RUST, n=7, end=HOLE)
    m.pipe(bend([(.66, q + .17, 1.32), (.80, q + .20, 1.10), (.62, q + .06, .98), (.22, q + .045, .99), (-.05, q + .045, 1.22), (.0, q + .045, 1.72), (.16, q + .06, 2.10), (.18, top - .08, 2.24), (.18, wy - .05, 2.26)], 3), .034, S("canvas", "35322d", .1), n=7)
    m.part = "buckets"; [m.lathe([(0, 0), (.115, 0), (.15, .27), (.158, .275), (.158, .29), (.14, .29), (.115, .06), (0, .055)], 13, S("steel", c, .3), c=(x, q, z)) for x, z, c in ((-.40, 1.22, "b4ada0"), (-.68, 1.50, "8f9a94"))]; m.prop("wooden_crate_01", (-.42, q, 1.82), y=3, wear=.25, k=.8)
    sign(m, "f", (-.31, 1.17, Z1 + .008), .54, .25, "live", tilt=1.5); sign(m, "f", (.31, 1.16, Z1 + .008), .50, .28, "keepout", tilt=-2); [sign(m, k, (s * (A - .009), 1.28, 2.62), .66, .27, "live", tilt=t) for k, s, t in (("r", 1, 2), ("l", -1, -2))]; sign(m, "k", (.2, 1.16, Z0), .60, .26, "detour", tilt=2)
def gator(m, p, y, k, size=.86):
    m.part = "gators"; b = {1: 1, 2: -.7}[k]; P = rig_props("gator%d.P" % k); lib = rays_lib(); heap(lib, P)
    with m.at(p, y=y, k=size):
        m.shape("gator%d" % k, S("scales", "f0ead8", 0)); line = [(0, -.42), (0, -.1), (0, .22), (0, .50), (b * .05, .80), (b * .16, 1.08), (b * .30, 1.32), (b * .45, 1.50)]; L = np.r_[0, np.cumsum([math.dist(q, w) for q, w in zip(line, line[1:])])]; at = lambda t: V(np.interp(t, L, [q[0] for q in line]), np.interp(t, L, [q[1] for q in line]))
        for i in range(17):      # the ridges down its back, two rows that run together on the tail
            t = i * L[-1] / 17 + .04; c = at(t); d = unit(at(min(L[-1], t + .05)) - at(max(0, t - .05))); n = V(-d[1], d[0]); w = max(0, .085 * (1 - max(0, t - .75) / .55)); hh = .035 + .03 * min(1, t / 1.0)
            for s in (sides if w > .015 else (0,)):
                x, z = c + n * w * s; h, _, dist = first(lib, [(x, 2, z)], [(0, -1, 0)])
                if h[0] < 0: continue
                o = V(x, 2 - dist[0] - .012, z); e = V(d[0], 0, d[1]) * .048; f = V(n[0], 0, n[1]) * .014; tip = o + V(0, hh, 0) + e * .75; m.add([[o - e - f, tip, o - e + f][::-1], [o - e + f, tip, o + e], [o + e, tip, o - e - f]], np.zeros((3, 3, 2)) + (.3, .4), S("scales", "9a9a78", 0), flat_n([[o - e - f, tip, o - e + f][::-1], [o - e + f, tip, o + e], [o + e, tip, o - e - f]]))
        [m.lathe([(0, 0), (.022, 0), (.016, .012), (0, .017)], 8, S("eye", wear=0), c=(b * -.10 + s * .083, .305, -.93), z=-s * 62) for s in sides]; [m.box((b * -.205 + s * .066, .088, -1.27), (.012, .022, .34), S("teeth", wear=0), y=b * 12, grain="z") for s in sides]
def barrels(m):      # barrels of water between low boarded sides, some under a tarpaulin
    top = 1.44; r = random.Random(12); posts(m, np.linspace(Z0 + .04, Z1 - .04, 6), top + .04, st=FRAME, w=.06, d=.07, x=A - .02); m.part = "walls"
    for s in sides:
        for k in range(3): m.box((s * (A - .062), BED + .01 + k * .215, (Z0 + Z1) / 2), (.034, .20, Z1 - Z0 - .02), S("deck", r.choice(("c9bda9", "a99c88", "d8ccb8")), .16), grain="z", x=r.uniform(-.3, .3), grid=(1, 1, 5))
        m.beam((s * (A - .02), top + .055, Z0), (s * (A - .02), top + .055, Z1), .085, .055, S("rail2", wear=.24, tint=1), bevel=.008)
    for z, d in ((Z0 + .02, -1), (Z1 - .01, 1)):
        for k in range(3): m.box((0, BED + .01 + k * .215, z), (W - .13, .20, .034), S("deck", r.choice(("c9bda9", "b4a793", "d8ccb8")), .18), grain="x")
        m.beam((-A + .02, top + .055, z), (A - .02, top + .055, z), .07, .055, S("rail2", wear=.24, tint=1), bevel=.008); [m.beam((x, BED, z + d * .03), (x, top + .03, z + d * .03), .06, .035, FRAME, up=Z, bevel=.006) for x in (-.5, -.035, .035, .5)]
    m.box((0, 1.22, Z1 + .05), (.26, .05, .03), STEEL(wear=.35), bevel=.005)
    for k in range(8):
        for i in range(3):
            blue = (k * 3 + i * 2) % 5; x, z = (i - 1) * .645 + r.uniform(-.008, .008), Z0 + .39 + k * .640 + r.uniform(-.008, .008); m.part = "barrels"
            if blue in (1, 4): drum(m, (x, BED + .004, z), y=r.uniform(0, 360), k=1.10, kind="plastic", col="b9c4c8", wear=r.uniform(0, .10))
            else: drum(m, (x, BED + .004, z), y=r.uniform(0, 360), col="dfe2e0" if blue else "c4b9a8", wear=r.uniform(.10, .34), k=1.03)
    m.part = "pump"; m.pipe([(.645, 1.70, 5.55), (.645, 2.10, 5.55)], .022, S("paint", "8c3b2a", .3), n=8); m.pipe([(.645, 2.04, 5.55), (.645, 2.06, 5.70), (.645, 1.96, 5.80)], .018, S("paint", "8c3b2a", .3), n=7, end=HOLE); m.beam((.645, 2.10, 5.62), (.60, 2.20, 5.26), .02, .03, STEEL(wear=.35), bevel=.004); m.pipe(bend([(0, 1.745, 4.9), (.12, 1.765, 5.12), (.02, 1.755, 5.30), (-.2, 1.755, 5.2), (-.24, 1.755, 4.96), (-.05, 1.765, 4.80), (.2, 1.755, 4.72), (.42, 1.72, 4.6), (.52, 1.62, 4.55)], 3), .020, S("canvas", "4b5a46", .1), n=6)
    drape(m, .92, 2.92, [(-A - .03, 1.20), (-A - .02, top + .10), (-.90, 1.75), (-.5, 1.765), (0, 1.76), (.5, 1.765), (.90, 1.75), (A + .02, top + .10), (A + .03, 1.20)], BLUE, seed=6, n=10, sag=.06)
    for z in (1.35, 2.45, 3.86, 5.14): h = 1.80 if z < 3 else 1.735; tie(m, z, 0, 0, col="strap2" if z < 3 else "strap", side=1 if z in (1.35, 3.86) else -1, over=[(-A - .055, BED + .30, z), (-A - .05, top + .10, z), (-.90, h, z), (0, h + .01, z), (.90, h, z), (A + .05, top + .10, z), (A + .055, BED + .30, z)])
    sign(m, "f", (-.54, 1.12, Z1 + .054), .82, .34, "waterbig", tilt=-1); [sign(m, k, (s * (A + .016), 1.10, 3.98), .92, .35, "water", tilt=t) for k, s, t in (("r", 1, 1.5), ("l", -1, -2))]; sign(m, "k", (.1, 1.12, Z0 - .035), .64, .32, "waterbig", tilt=2); sign(m, "f", (.52, 1.02, Z1 + .054), .32, .32, "route", tilt=4)

# ---------------------------------------------------------------- the tanker
@model()
def tanker(m):
    frame(m, chest=False); rails(m); a, b = .985, .735; cy = BED + .14 + b; z0, z1 = 1.12, 5.92; n = 30; m.part = "tray"; m.box((0, BED - .075, (Z0 + Z1) / 2), (W - .06, .07, Z1 - Z0), BLACK); r = random.Random(2)
    ring = lambda z, k=1.0, g=0.0, q0=0.0, q1=TAU, c=n: [(math.cos(q) * (a * k + g), cy + math.sin(q) * (b * k + g), z) for q in (np.arange(c) * TAU / c if q1 - q0 > 6.28 else np.linspace(q0, q1, c))]
    end = [(.215, .0), (.212, .22), (.195, .46), (.160, .68), (.110, .85), (.052, .955), (.0, 1.0)]; m.part = "tank"; P = PAINT(wear=.17); m.skin([ring(z) for z in np.linspace(z0, z1, 8)], P, True, 50); m.skin([ring(z0 - d, max(k, .001)) for d, k in end], P, True, 50, flat=True); m.skin([ring(z1 + d, max(k, .001)) for d, k in end[::-1]], P, True, 50, flat=True)
    m.part = "bands"; [m.skin([ring(z - .035, 1, -.004), ring(z - .030, 1, .011), ring(z + .030, 1, .011), ring(z + .035, 1, -.004)], RIVETS(wear=.22) if z in (z0, z1) else RAIL2(wear=.26), True, 25) for z in (z0, 2.42, 4.02, z1)]
    m.part = "patches"
    for q0, q1, za, zb, st in ((.5, 1.15, 2.62, 3.32, S("paint", "7a4a35", .42)), (2.0, 2.55, 4.3, 5.1, S("paint", "5e6f6c", .42)), (.15, .62, 4.5, 5.2, CORR(col="c9bba6")), (2.62, 3.1, 1.4, 2.1, S("paint", "9a8656", .4))): Q = [ring(z, 1, .012, q0, q1, 6)[::1] for z in np.linspace(za, zb, 3)]; m.cloth(Q, .02, st, crease=40)
    m.part = "saddles"
    for z in (1.42, 3.22, 5.62): m.plate([(-.93, BED - .02), (.93, BED - .02), (.93, BED + .22)] + [(math.cos(q) * (a + .004), cy + math.sin(q) * (b + .004)) for q in np.linspace(-.55, math.pi * -1 + .55, 9)] + [(-.93, BED + .22)], .09, FRAME, c=(0, 0, z))
    m.part = "catwalk"; y = cy + b + .035; m.box((0, y, 3.52), (.52, .024, 4.1), TREAD(wear=.16), bevel=.004); [m.beam((s * .27, y + .025, 1.47), (s * .27, y + .025, 5.57), .022, .06, S("hazard", wear=.2)) for s in sides]; [m.box((0, y - .05, z), (.46, .055, .05), BLACK) for z in (1.6, 2.5, 3.4, 4.3, 5.4)]
    m.part = "manholes"
    for z in (2.30, 4.62): m.lathe([(.235, 0), (.235, .10), (.262, .10), (.262, .125), (.235, .13), (.215, .155), (.09, .175), (0, .178)], 18, GREY(wear=.24), c=(0, y, z)); [m.box((math.cos(q) * .25, y + .085, z + math.sin(q) * .25), (.045, .06, .045), STEEL(wear=.3), y=-math.degrees(q)) for q in np.arange(6) * TAU / 6 + .3]; m.pipe([(-.07, y + .165, z), (-.07, y + .205, z), (.07, y + .205, z), (.07, y + .165, z)], .010, STEEL, n=5)
    m.lathe([(0, 0), (.05, 0), (.05, .09), (.075, .10), (.075, .14), (0, .16)], 10, S("paint", "9c3a28", .3), c=(.0, y + .02, 3.46)); m.part = "rails up top"; [m.pipe([(s * .30, y, 5.30), (s * .30, y + .15, 5.24), (s * .30, y + .15, 3.95), (s * .30, y, 3.88)], .013, S("paint", "a8842f", .3), n=6) for s in sides]
    m.part = "ladder"; x = .56; zz = z1 + .26; [m.pipe([(x + s * .16, .72, BACK + .06), (x + s * .16, BED + .10, zz), (x + s * .16, cy + .42, zz), (x + s * .12, y + .02, z1 + .02), (x + s * .10 - .22, y + .03, z1 - .30)], .017, GREY, n=7) for s in sides]; [m.pipe([(x - .16, BED + .16 + k * .235, zz), (x + .16, BED + .16 + k * .235, zz)], .013, STEEL(wear=.3), n=6) for k in range(5)]
    m.part = "valves"; m.box((-.42, BED + .005, BACK - .02), (.74, .20, .22), BLACK, bevel=.010)
    for k, x in enumerate((-.66, -.42, -.18)):
        c = ("9c3a28", "a8842f", "4f6a78")[k]; m.pipe([(x, BED + .28, z1 + .02), (x, BED + .26, BACK + .04), (x, BED + .10, BACK + .10), (x, BED + .09, BACK + .20)], .042, S("cast", c, .24), n=9); m.lathe([(0, 0), (.072, 0), (.072, .028), (.058, .034), (.058, .06), (0, .062)], 12, STEEL(wear=.25), c=(x, BED + .09, BACK + .195), x=90); q = V(x, BED + .345, BACK + .07); m.pipe([(x, BED + .24, BACK + .07), q], .011, STEEL, n=5); m.pipe([q + V(math.cos(t) * .066, 0, math.sin(t) * .066) for t in np.linspace(0, TAU, 11)], .011, S("paint", "9c2f22", .2), n=5); m.beam(q - V(.066, 0, 0), q + V(.066, 0, 0), .014, .010, S("paint", "9c2f22", .2))
    m.lathe([(0, 0), (.062, 0), (.062, .022), (.054, .026), (0, .026)], 14, STEEL, c=(-.42, cy - .24, z1 + .19), x=82); m.poly([(-.42 + math.cos(t) * .054, cy - .24 + math.sin(t) * .054, z1 + .224) for t in np.arange(14) * TAU / 14], S("gauge", wear=0))
    m.part = "hose"; h = S("canvas", "33302b", .12); R = .27; c = V(-.50, cy + .20, z1 + .20); m.box(c + V(0, R - .02, -.02), (.12, .05, .16), STEEL(wear=.3), mid=True); m.pipe([c + V(math.sin(t) * R * (1 + .05 * (t > TAU)), math.cos(t) * R * 1.12, .055 + t * .010) for t in np.linspace(.3, TAU * 2 - .5, 34)], .032, h, n=7)
    m.part = "tubes"
    for s, L, c in ((-1, (1.15, 3.45), "7d7a70"), (1, (1.15, 2.55), "7d7a70")): m.pipe([(s * .86, BED + .125, L[0]), (s * .86, BED + .125, L[1])], .105, S("paint", c, .26), n=12); [m.lathe([(0, 0), (.115, 0), (.115, .035), (.10, .045), (0, .045)], 12, S("paint", "9c3a28", .3), c=(s * .86, BED + .125, L[1] if d > 0 else L[0]), x=90 * d) for d in sides]; [m.strap([(s * .74, BED + .01, z), (s * .745, BED + .17, z), (s * .80, BED + .235, z), (s * .88, BED + .238, z), (s * .955, BED + .19, z), (s * .975, BED + .01, z)][::s], .04, STEEL(wear=.3), side=(0, 0, 1) if s > 0 else (0, 0, 1)) for z in (L[0] + .3, L[1] - .3)]
    m.box((.84, BED, 3.02), (.30, .25, .62), S("paint", "8c3b2a", .3), bevel=.012); m.box((.995, BED + .10, 3.02), (.012, .06, .10), STEEL, bevel=.003); m.pipe([(-.86, BED + .02, 5.05), (-.86, BED + .30, 5.05)], .062, S("paint", "a02c1f", .2), n=11); m.pipe([(-.86, BED + .30, 5.05), (-.86, BED + .345, 5.05)], .024, BLACK, n=7); m.pipe([(-.86, BED + .33, 5.05), (-.93, BED + .28, 5.10), (-.93, BED + .10, 5.10)], .011, WIRE, n=5)
    for k, s in (("l", -1), ("r", 1)): sign(m, k, (s * (a + .012), cy + .02, 3.30), 1.16, .40, "diesel", tilt=s); sign(m, k, (s * (a + .012), cy + .0, 4.85), .36, .36, "un1993", tilt=-s * 2, t=.010); [m.box((s * (a - .03), cy - .0 + d * .15, z), (.08, .04, .05), BLACK, mid=True) for d in sides for z in (2.85, 3.75, 4.85)]
    sign(m, "f", (.0, cy - .12, z1 + .21), .30, .30, "un1993", tilt=2); sign(m, "f", (.0, cy + .30, z1 + .195), .40, .11, "nosmoke", tilt=-2); m.part = "tank front"; m.box((0, BED, z0 - .10), (1.3, .34, .06), S("paint", "6d675c", .3), bevel=.010); sign(m, "k", (0, BED + .17, z0 - .135), .62, .26, "diesel", tilt=1)

# ---------------------------------------------------------------- the car hauler. The wrecks are its variants
@model()
def hauler(m):      # a low steel deck with a winch in front and short ramps folded up behind
    frame(m, chest=False); rails(m); m.part = "deck"; m.box((0, BED - .085, (Z0 + Z1) / 2), (W - .07, .05, Z1 - Z0), BLACK); m.box((0, BED - .05, (Z0 + Z1) / 2), (.66, .035, Z1 - Z0 - .02), MESH(wear=.16), grid=(1, 1, 6))
    for s in sides: m.box((s * .68, BED - .05, (Z0 + Z1) / 2), (.64, .05, Z1 - Z0 - .02), TREAD(wear=.14), bevel=.006, grid=(1, 1, 6)); m.beam((s * .345, BED + .012, Z0 + .3), (s * .345, BED + .012, Z1 - .05), .03, .05, S("rail2", wear=.25, tint=1)); m.beam((s * (A - .03), BED + .035, Z0 + .1), (s * (A - .03), BED + .035, Z1 - .02), .05, .07, S("rail2", wear=.2, tint=1), bevel=.006)
    m.part = "winch"; z = 1.02; [m.beam((s * .30, BED - .02, z - .08), (s * .17, BED + .46, z), .07, .07, S("rail2", wear=.2, tint=1), up=Z, bevel=.008) for s in sides]; m.box((0, BED + .40, z), (.46, .05, .30), STEEL(wear=.3), bevel=.006); m.pipe([(-.15, BED + .52, z), (.15, BED + .52, z)], .055, S("steel", "a39c8f", .2), n=10); [m.lathe([(0, 0), (.10, 0), (.10, .02), (0, .02)], 14, BLACK, c=(x, BED + .52, z), z=-90) for x in (-.17, .15)]; m.box((.24, BED + .45, z), (.13, .15, .17), S("paint", "a8842f", .28), bevel=.014); m.pipe([(-.24, BED + .52, z), (-.30, BED + .52, z), (-.30, BED + .70, z)], .011, STEEL, n=5)
    m.box((0, .605, .70), (.44, .22, .24), BLACK, bevel=.010); m.box((0, .825, .70), (.46, .03, .26), S("paint", "4b4a45", .3), bevel=.006); [m.lathe([(0, 0), (.018, 0), (.018, .03), (0, .034)], 7, S("paint", c, .1), c=(x, .855, .66)) for x, c in ((-.12, "9c2f22"), (.12, "22201d"))]      # its battery
    m.part = "ramps"
    for s in sides:
        with m.at((s * .68, BED - .06, BACK + .055), x=-7): m.box((0, 0, 0), (.56, .30, .028), MESH(wear=.2)); [m.beam((k * .265, 0, .022), (k * .265, .32, .022), .04, .05, S("rail2", wear=.25, tint=1), up=Z, bevel=.005) for k in sides]; [m.beam((-.27, y, .030), (.27, y, .030), .045, .04, S("rail2", wear=.28, tint=1)) for y in (.02, .30)]; m.beam((-.24, .16, .030), (.24, .16, .030), .010, .05, S("tape", wear=0))
    for m.load, f in ((1, sedan), (2, pickup), (3, covered)): f(m)
def stripped(c, dull=.44):      # what a hulk's parts are made of now
    return {"paint": S("paint", c, dull), "paint2": S("paint", mulc(c, .9), dull), "band": S("paint", mulc(c, .8), dull), "stencil": S("paint", c, dull), "chrome": S("steel", "b5aea2", .3), "glass": S("glass", "d8d4c8", 0), "tail": S("paint", "7a1a12", .15), "amber": S("paint", "a5601c", .2), "lensD": S("steel", "cfc8bb", .1), "plate": S("paint", "b3a478", .34), "rust": RUST, "grille": BLACK}
def down(m, x, z, dz, y=BED + .30):      # chained to the deck
    m.part = "chains"; [m.chain([(s * x, y, z), (s * (A - .06), BED + .07, z + dz)], link=.085, r=.012) for s in sides]
def wheel_on(m, x, z, r=.33, flat=0.0, y=0):      # a car's wheel, its foot on the deck
    m.part = "car wheels"
    with m.at((x, BED + r - flat, z), z=-90 if x > 0 else 90, y=0): loose_tyre(m, (0, -.10, 0), k=r / .303)
def sedan(m):      # a four-door without a bonnet, one wheel left at the back, on blocks in front
    k = .885; z = 3.62; y = BED; m.part = "wreck"; m.shape("sedan", S("paint", "4a463f", .4), (0, y, z), k=k, parts={**stripped("7f9a8c"), "Hood_T1": S("paint", "a59468", .46), "Door_RR_Skin": S("paint", "9a9488", .4), "Glass_dr": None, "Glass_dq": None}); m.part = "wreck inside"; m.shape("sedan_core", SOOT, (0, y, z), k=k)
    [wheel_on(m, s * .77, z + 1.45 * k, r=.32, flat=.03 * (s > 0)) for s in sides]; m.part = "blocks"
    for s in sides:
        for q in range(2): m.box((s * .70, BED + q * .125, z - 1.55 * k), (.40 - q * .06, .123, .22), S("lumber:%d" % (3 + q), "8d7a62", .2), y=s * 6 * (q - .5), ends=S("ends:%d" % (8 + q * 3), "a89880"))
        m.pipe([(s * .56, BED + .33, z - 1.55 * k), (s * .80, BED + .33, z - 1.55 * k)], .10, RUST, n=11)
    down(m, .62, z - 2.35 * k, -.28); down(m, .62, z + 2.30 * k, .22); m.part = "cable"; m.pipe([(0, BED + .50, 1.06), (0, BED + .36, z - 2.62 * k)], .009, WIRE, n=4)
def pickup(m):      # a pickup sunk down on flat tyres, with junk in its bed
    k = .95; z = 3.62; y = BED - .10; m.part = "wreck"; m.shape("pickup", S("paint", "4a463f", .4), (0, y, z), k=k, parts={**stripped("9c5a38", .40), "Door_FL_Skin": S("paint", "77877f", .4), "Tailgate_Skin": S("paint", "b3a788", .4), "Glass_rw": None}); m.part = "wreck inside"; m.shape("pickup_core", SOOT, (0, y, z), k=k); [m.beam((s * p, y + a, z + 2.18), (s * q, y + b, z + 2.18), .05, .12, SOOT, up=Z) for s in sides for p, a, q, b in ((.770, .53, .800, .74), (.800, .74, .778, 1.04))]      # (behind the slits at its tail lamps)
    [wheel_on(m, s * .70, z + q * k, r=.325, flat=.05 + .02 * (s * q > 0)) for s in sides for q in (-1.55, 1.37)]
    m.part = "junk"; b = y + .82 * k
    drum(m, (-.40, b - .02, z + 1.05), y=30, wear=.6, k=.9); loose_tyre(m, (.42, b - .05, z + 1.30), x=6); loose_tyre(m, (.40, b + .15, z + 1.27), x=-7, z=6, rim=False); m.prop("wooden_crate_01", (.30, b - .02, z + .60), y=12, wear=.3); tube(m, (-.10, b + .05, z + .42), (-.02, b + .42, z + 2.35), .035, S("rust", "c4b8ab", 0)); tube(m, (-.72, b + .05, z + .5), (-.62, b + .36, z + 2.25), .045, S("paint", "5f6d6a", .5))
    down(m, .60, z - 2.10 * k, -.30); down(m, .60, z + 2.12 * k, .26); m.part = "cable"; m.pipe([(0, BED + .50, 1.06), (0, BED + .40, z - 2.38 * k)], .009, WIRE, n=4)
def covered(m):      # something somebody thought worth a cover
    z = 3.64; k = 1.04; m.part = "covered car"; m.prop("covered_car", (0, BED + .01, z), y=180, k=k, col="ffffff")
    P = rig_props("covered_car.P") * V(-k, k, -k) + V(0, BED + .01, z)
    for q in (-1.38, -.10, 1.45): m.pipe([(-A + .04, BED + .08, z + q)] + girdle(P, z + q, .016) + [(A - .04, BED + .08, z + q)], .013, ROPE, n=5)
    [wheel_on(m, s * .70, z + q, r=.32) for s in sides for q in (-1.40, 1.42)]; m.part = "cable"; m.pipe([(0, BED + .50, 1.06), (0, BED + .34, z - 2.28)], .009, WIRE, n=4)

# ---------------------------------------------------------------- the wheels and the lamps' glass
@model(far=.25)
def trailer_wheel(m):      # its axle along x, its face to +x
    R = .36; n = 22; T = S("tread_strip", "ffffff", .1, k=1.13); wall = S("wall_strip", "ffffff", .05); ring = lambda q: [[(x, math.cos(k * TAU / n) * rr, math.sin(k * TAU / n) * rr) for k in range(n)] for rr, x in q]; q = [(.205, .088), (.225, .112), (.27, .121), (.325, .114), (.348, .098)]
    m.part = "tyre"; m.skin(ring(q[::-1]), wall, True, 50, True); m.skin(ring([(a, -b) for a, b in q[::-1]]), wall, True, 50, True, True); m.skin(ring([(.348, -.098), (R, -.080), (R, .080), (.348, .098)]), T, True, 40, True)
    m.part = "rim"; m.skin(ring([(.206, .092), (.198, .078), (.190, .04), (.178, .02)]), S("rail2", "e8e4da", .22, 1), True, 40, True); disc = ring([(.19, .02)])[0]; m.poly(disc, S("wheel:0", "ffffff", .05, 1)); m.skin(ring([(.206, -.092), (.15, -.085)]), BLACK, True, 30, True, True); m.poly(ring([(.15, -.085)])[0][::-1], BLACK)
@model(far=.05)
def trailer_lamps(m):      # lit by the material: only the colour of their corners counts, ribbed and darker to the rim
    n = 18; q = [(.0585, .000, .42), (.052, .007, .80), (.030, .013, 1.0), (.0, .0155, 1.0)]
    for s in sides:
        for dx in (-.079, .079): c = V(s * .875 + dx, .535, BACK + .1195); Q = [[c + V(math.cos(k * TAU / n) * r, math.sin(k * TAU / n) * r, d) for k in range(n)] for r, d, _ in q]; col = [[np.ones(3) * v * (1 if i > 1 else (.74 if k % 2 else 1)) for k in range(n)] for i, (_, _, v) in enumerate(q)]; m.skin(Q, S("paint"), True, 60, col=col); m.poly(Q[0][::-1], S("paint", "404040"))

def girdle(P, z, off):      # a line drawn tight over a shape, across it at z, from low on its left to low on its right
    pts = []
    for t in P:
        for a, b in ((0, 1), (1, 2), (2, 0)):
            if (t[a, 2] - z) * (t[b, 2] - z) < 0: f = (z - t[a, 2]) / (t[b, 2] - t[a, 2]); pts.append(tuple((t[a] + (t[b] - t[a]) * f)[:2]))
    pts = sorted(set((round(x, 3), round(y, 3)) for x, y in pts)); up = []
    for q in pts:      # the upper half of their hull
        while len(up) > 1 and (up[-1][0] - up[-2][0]) * (q[1] - up[-2][1]) - (up[-1][1] - up[-2][1]) * (q[0] - up[-2][0]) >= 0: up.pop()
        up.append(q)
    out = [up[0]]; [out.append(q) for q in up[1:] if math.dist(q, out[-1]) > .10]; c = np.mean(out, 0); return [(x + off * (1 if x > c[0] else -1) * min(1, abs(x - c[0]) / .5), y + off, z) for x, y in out]
def rig_props(k): import rig; rig._props = rig._props if rig._props is not None else np.load(HERE + "/props.npz", allow_pickle=False); return rig._props[k].astype(float)
def flat_n(P): return flat(np.asarray(P, float))
def make(name, load=None, **bake):      # load: only with that one (quicker)
    f, b = MODELS[name]; m = Rig(sum(map(ord, name))); f(m); m.only(load) if load else None; m.bake(**{**b, **bake}); return m

LOADS = {"flatbed": 4, "box": 4, "hauler": 3}
def tops(m, most=6):      # how high a load stands, for a gun that has to shoot over it (RunTrailer.tops): up to six stretches [from, to behind the ball, half its width, its top]. Aerials, straps, chains and the pump do not count
    P = m.a["P"][[s not in ("pump", "wiring", "cable", "straps", "chains", "ropes") for s in m.a["S"]]]; size = np.ptp(P, 1); P = P[~((size[:, 0] < .035) & (size[:, 1] > .12) & (size[:, 2] < .08))]; zs = np.arange(.85, 6.2, .15); lo, hi = P[..., 2].min(1), P[..., 2].max(1); row = []
    for z in zs: q = P[(lo < z + .15) & (hi > z)]; f = np.concatenate([q[:, a] + (q[:, b] - q[:, a]) * k for a, b in ((0, 1), (1, 2), (2, 0)) for k in np.linspace(0, 1, 9)[:, None, None]]); f = f[(f[:, 2] >= z - .01) & (f[:, 2] <= z + .16)]; top = f[:, 1].max(); w = np.abs(f[f[:, 1] > top - .30, 0]).max(); row.append([z, z + .15, w, top])
    over = lambda a, b: (max(a[3], b[3]) * max(a[2], b[2])) * (b[1] - a[0]) - a[3] * a[2] * (a[1] - a[0]) - b[3] * b[2] * (b[1] - b[0])
    while len(row) > 1:
        c = [over(a, b) for a, b in zip(row, row[1:])]; i = int(np.argmin(c))
        if len(row) <= most and c[i] > .03: break
        a, b = row[i], row[i + 1]; row[i:i + 2] = [[a[0], b[1], max(a[2], b[2]), max(a[3], b[3])]]
    return [[round(float(v), 2) for v in q] for q in row]
def one(job):
    out, name, load, fine = job; t = time.time(); m = make(name, load, fine=fine); f = "%s_%d" % (name, load) if load else name; i = m.save(f"{out}/{f}.bin"); i["tops"] = tops(m) if name in LOADS or name == "tanker" else None; return name, load, f, i, m.holes(load or 0)[0] if name in LOADS or name == "tanker" else 0, time.time() - t
def build(out, names=None, fine=True):      # every trailer with every load is a model of its own; gives their part of the index
    import multiprocessing as mp
    jobs = [(out, n, l or None, fine) for n in (names or MODELS) for l in (range(1, LOADS[n] + 1) if n in LOADS else [0])]; idx = {}; os.makedirs(out, exist_ok=True)
    with mp.Pool(2) as p:
        for n, l, f, i, h, t in p.imap(one, jobs):
            print("%-14s %5d triangles %5d corners  %.4f%% seen from behind  %.0f s" % (f, i["tris"], i["verts"], h * 100, t), flush=True); e = idx.setdefault(n, {"tris": 0, "verts": 0, "variants": LOADS.get(n, 1), "lo": [9] * 3, "hi": [-9] * 3, "leaf": False, "art": False, "rig": True, "files": []}); e["files"].append(f); e.setdefault("tops", []).append(i["tops"]) if i["tops"] else None
            for k in ("tris", "verts"): e[k] = max(e[k], i[k])
            e["lo"] = [min(a, b) for a, b in zip(e["lo"], i["lo"])]; e["hi"] = [max(a, b) for a, b in zip(e["hi"], i["hi"])]
    return idx
if __name__ == "__main__":
    import trailers as me; quick = "--quick" in sys.argv; a = [q for q in sys.argv[1:] if q != "--quick"]; idx = me.build(a[0], a[1:] or None, not quick); old = json.load(open(a[0] + "/index.json")) if os.path.exists(a[0] + "/index.json") else {}; old.update(idx); json.dump(old, open(a[0] + "/index.json", "w"), indent=0)
