"""More models: bridges, the trees of every region, farms, oil, factories, towns, cities and the rare set pieces. Read by models.py."""
from models import *
from models import MODELS, TAU
def lines(m, pts, r, layer="rust", col="8a7868", n=4):
    for a, b in pts: m.rod(a, b, r, r, n, layer, col)
def windows(m, side, x, z0, z1, y, n, w=1.0, h=1.2, kinds=(WIN, WINB, WINX, WIN)):      # a row of windows along a wall that looks to -x or +x (z0..z1) or +z or -z (x is then z, z0..z1 is x)
    for k in range(n):
        t = z0 + (z1 - z0) * (k + .5) / n; put(m, side, (x, y, t) if side in ("-x", "+x") else (t, y, x), w, h, kinds[(k * 7 + int(y * 3)) % len(kinds)])

def tyre(m, x, y, z, r, w):      # a wheel that stands free: round, not a square in an arch
    s = -1 if x < 0 else 1; t = m.tinted; m.tinted = 0; m.rod((x - s * w, y, z), (x, y, z), r, r, 12, "plain", "2a2826", caps=2); sh, c, q, cw, ch = WHEEL; u = lambda a: ((c + cw / 2 + cw * .48 * math.cos(a)) / 4, (q + ch / 2 - ch * .48 * math.sin(a)) / 4); P = lambda a: (x + s * .02, y + math.sin(a) * r, z - s * math.cos(a) * r)
    for k in range(12): a, b = k * TAU / 12, (k + 1) * TAU / 12; m.tri([(x + s * .02, y, z), P(a), P(b)], [((c + cw / 2) / 4, (q + ch / 2) / 4), u(a), u(b)], sh, "808080")
    m.tinted = t

# ---------------------------------------------------------------- bridges and the raised highway: the half on the gun side, 8 m of it; the other half is the same turned round
@model(rays=32, ground=False)
def deck(m):
    m.tinted = 0; m.quad([(7.2, -.035, 4), (15.2, -.035, 4), (15.2, -.035, -4), (7.2, -.035, -4)], "concrete", "9c988e"); m.box((15.4, -.6, 0), (.45, 1.45, 8), "concrete", "b0aca0"); m.box((15.4, .85, 0), (.6, .12, 8), "concrete", "bab6aa")
    m.box((11.6, -.75, 0), (8.2, .6, 8), "concrete", "8a867c", skip="t"); [m.box((x, -2.3, 0), (.5, 1.6, 8), "rustpaint", "8a9488", skip="fk") for x in (9.0, 14.2)]
@model(rays=32, ground=False)
def deck_twin(m):
    m.tinted = 0; m.quad([(-7.2, -.04, 4), (7.2, -.04, 4), (7.2, -.04, -4), (-7.2, -.04, -4)], "plain", "77746e")
    for s in (-1, 1): m.box((s * 7.4, -.6, 0), (.45, 1.45, 8), "concrete", "b0aca0"); m.box((s * 5.5, -2.2, 0), (.5, 1.6, 8), "rustpaint", "8a9488", skip="fk"); m.quad([(s * 6.6 - .08, -.03, 4), (s * 6.6 + .08, -.03, 4), (s * 6.6 + .08, -.03, -4), (s * 6.6 - .08, -.03, -4)], "plain", "c8c4b8")
    m.box((0, -.7, 0), (14.6, .55, 8), "concrete", "8a867c", skip="t"); m.quad([(-.08, -.03, 1.6), (.08, -.03, 1.6), (.08, -.03, -1.6), (-.08, -.03, -1.6)], "plain", "c8c4b8")
@model(rays=32, ground=False)
def legs(m): m.tinted = 0; m.box((8.0, -3.6, 0), (16, 1.3, 1.5), "concrete", "a09c90"); [m.rod((x, -16, 0), (x, -3.5, 0), .75, .75, 8, "concrete", "a09c90") for x in (4.5, 12.6)]
@model(rays=24, ground=False)
def truss(m):      # 16 m of an old steel truss over the road
    m.tinted = 1; c = "ffffff"; x = 16.4; h = 12.6; R = "rustpaint"
    for s in (-1, 1):
        m.box((s * x, h, 0), (.7, .7, 16), R, c, skip="fk"); m.box((s * x, -.7, 0), (.7, .8, 16), R, c, skip="fk"); m.box((s * x, 0, -8), (.6, h, .5), R, c); m.box((s * x, 0, 0), (.4, h, .4), R, c)
        for a, b in (((s * x, 0, -8), (s * x, h, 0)), ((s * x, h, 0), (s * x, 0, 8))): m.rod(a, b, .28, .28, 4, R, c)
    m.box((0, h - .3, -8), (2 * x, .7, .5), R, c); m.box((0, h - 1.7, -8), (2 * x, .4, .3), R, c)
    for k in range(8): a = -x + k * x / 4; m.rod((a, h - 1.5, -8), (a + x / 8, h - .2, -8), .12, .12, 3, R, c); m.rod((a + x / 8, h - .2, -8), (a + x / 4, h - 1.5, -8), .12, .12, 3, R, c)
    m.rod((-x, h, -8), (x, h, 8), .16, .16, 3, R, c); m.rod((x, h, -8), (-x, h, 8), .16, .16, 3, R, c)
@model(rays=20, ground=False)
def arch(m):      # a tied arch, 150 m, its two ribs beside the road
    m.tinted = 1; n = 14; L = 150; H = 30; f = lambda t: V(0, 4 * H * t * (1 - t) + .5, (t - .5) * L)
    for s in (-1, 1):
        o = V(s * 16.8, 0, 0)
        for k in range(n):
            a, b = f(k / n) + o, f((k + 1) / n) + o; m.rod(a, b, .95, .95, 4, "rustpaint", "ffffff", smooth=False)
            if k: m.rod(V(s * 16.8, 0, a[2]), a, .1, .1, 4, "plain", "8a8a86")
    for k in range(3, n - 2): a = f(k / n); m.box((0, a[1] - .4, a[2]), (33.6, .8, .6), "rustpaint", "ffffff") if a[1] > 13 else None
@model(rays=20, ground=False)
def suspension(m):      # two towers and their cables, 230 m
    m.tinted = 1
    for z in (-62, 62):
        for s in (-1, 1): m.box((s * 17.4, -12, z), (2.4, 58, 3.4), "rustpaint", "ffffff", taper=(.75, .75))
        for y in (13.5, 28, 42): m.box((0, y, z), (34, 2.4, 2.4), "rustpaint", "ffffff")
    for s in (-1, 1):
        P = [(-115, 2)] + [(-62 + 124 * k / 12, 5 + 41 * ((k - 6) / 6) ** 2) for k in range(13)] + [(115, 2)]
        for i in range(len(P) - 1):
            (z0, y0), (z1, y1) = P[i], P[i + 1]; m.rod((s * 17.4, y0, z0), (s * 17.4, y1, z1), .32, .32, 5, "plain", "8a7060")
            if 1 <= i <= 12: m.rod((s * 17.4, 0, z0), (s * 17.4, y0, z0), .07, .07, 3, "plain", "77706a")

# ---------------------------------------------------------------- trees
def leafball(m, c, R, n, size, layer, col="ffffff", squash=.8, dark=.55, r=None, up=0.0):
    r = r or random.Random(n); c = V(*c)
    for k in range(n):
        y = 1 - 2 * (k + .5) / n; a = k * 2.39996; q = math.sqrt(max(0, 1 - y * y)); d = V(math.cos(a) * q, y, math.sin(a) * q); p = c + d * V(R, R * squash, R) * r.uniform(.62, .86); s = size * r.uniform(.85, 1.2); b = a + math.pi / 2 + r.uniform(-.5, .5); tilt = -d[1] * .7
        right = V(math.cos(b), r.uniform(-.25, .25), math.sin(b)) * s; upv = unit(V(math.cos(a) * tilt, 1 - abs(d[1]) * .45, math.sin(a) * tilt)) * s; shade = dark + (1 - dark) * max(0, min(1, .5 + .5 * d[1] + up)); m.card(p - upv / 2, right, upv, layer, mul(col, shade), lambda v: unit((v - c) / V(R, R * squash, R) + V(0, .25, 0)), dark=.82)
def crown(m, c, R, H, lobes, n, size, layer, r):      # several heaps of leaves, not one ball
    c = V(*c)
    for k in range(lobes):
        t = k / max(1, lobes - 1); a = k * 2.39996 + r.uniform(-.3, .3); q = math.sin(math.pi * (.16 + .74 * t)); p = c + V(math.cos(a) * R * .56 * q, (t - .42) * H * 1.1, math.sin(a) * R * .56 * q); g = R * (.52 + .16 * q) * r.uniform(.9, 1.12); leafball(m, p, g, n, size * r.uniform(.85, 1.1), layer, mul("ffffff", .8 + .2 * t), squash=.78, dark=.5 + .12 * t, r=r, up=.12)
def broadleaf(m, h, R, n, size, layer, trunk="8a7a68", r=None, lean=.0, squash=.82, base=.42, lobes=6):
    r = r or random.Random(int(h * 7)); m.tinted = 0; t = h * base; m.path([(0, -.3, 0), (lean * .4, t * .55, .1), (lean, t, 0)], h * .03, h * .021, 7, "bark", trunk)
    for k in range(4): a = k * 1.7 + .4; m.path([(lean, t * .92, 0), (lean + math.cos(a) * R * .35, t + h * .14, math.sin(a) * R * .35), (lean + math.cos(a) * R * .62, t + h * .27, math.sin(a) * R * .62)], h * .013, h * .005, 4, "bark", trunk)
    m.tinted = 1; crown(m, (lean, h * .66, 0), R, h * .5 * squash, lobes, n, size, layer, r)
@model(rays=20, leaf=True, thin="oak_far")
def oak(m): broadleaf(m, 12, 5.2, 8, 3.5, "broad", squash=.9, lobes=7)
@model(rays=20, leaf=True, thin="oak_far")
def maple(m): broadleaf(m, 14, 4.2, 8, 3.1, "fine", trunk="8f8478", squash=1.15, lobes=7)
@model(rays=10, deep=.4, leaf=True)
def oak_far(m):
    m.tinted = 0; m.rod((0, 0, 0), (0, 5.5, 0), .4, .3, 3, "bark", "8a7a68"); m.tinted = 1; leafball(m, (0, 8.0, 0), 4.0, 7, 6.2, "broad", squash=.85)
@model(rays=20, leaf=True)
def birch(m):
    for x, z, h in ((0, 0, 11), (1.1, .7, 9)):
        with m.at((x, 0, z)): m.tinted = 0; m.path([(0, -.2, 0), (.1, h * .5, 0), (.25, h * .95, .1)], .15, .05, 5, "plain", "e4e0d4"); m.tinted = 1; crown(m, (.15, h * .66, 0), 1.6, h * .56, 4, 5, 1.8, "fine", random.Random(int(h)))
@model(rays=20, leaf=True)
def sapling(m): broadleaf(m, 6.5, 2.1, 5, 1.9, "fine", squash=1.0, base=.36, lobes=4)
@model(rays=20, leaf=True, thin="pine_south_far")
def pine_south(m):      # a tall bare trunk with a small crown on top
    h = 21; r = random.Random(8); m.tinted = 0; m.path([(0, -.3, 0), (.1, 8, 0), (.3, 15, .2), (.2, 20, .1)], .34, .12, 7, "bark", "9a8270"); [m.rod((.1, 9 + k * 1.3, 0), (math.cos(k * 2.2) * 1.3, 9.2 + k * 1.3, math.sin(k * 2.2) * 1.3), .05, .02, 3, "bark", "7a6a5c") for k in range(3)]; m.tinted = 1
    for k in range(17): t = k / 16; a = k * 2.4; R = 2.9 * math.sin(math.pi * (.2 + .72 * (1 - t))); d = V(math.cos(a), 0, math.sin(a)); m.card(V(.2, 13.2 + 6.4 * t, 0) + d * R * .15, V(-d[2], 0, d[0]) * 3.1, d * R + V(0, 1.7, 0), "pine", "ffffff", lambda q: dome(q, (.2, 15, 0), 1), dark=.55)
@model(rays=10, deep=.4, leaf=True)
def pine_south_far(m):
    m.tinted = 0; m.rod((0, 0, 0), (.2, 16, 0), .34, .2, 3, "bark", "9a8270"); m.tinted = 1
    for k in range(3): a = k * 1.05; m.card((.2, 12.6, 0), (math.cos(a) * 5.6, 0, math.sin(a) * 5.6), (0, 8.2, 0), "pine", "e4e4e4", lambda q: dome(q, (0, 15, 0), 1), dark=.6)
@model(rays=24, leaf=True, thin="cypress_far")
def cypress(m):      # swollen foot, flat crown, moss
    r = random.Random(3); m.tinted = 0; m.lathe([(1.25, -2.4), (1.0, -.3), (.62, 1.4), (.42, 3.6), (.34, 8.0), (.2, 12.5)], 9, "bark", "94867a")
    for k in range(6): a = k * 1.9; y = 7.6 + k * .85; l = 3.2 - k * .2; p = V(math.cos(a) * l, y + .8, math.sin(a) * l); m.path([(0, y, 0), p * V(.5, 1, .5) , p], .13, .05, 4, "bark", "94867a"); m.card(p * V(.8, 0, .8) + V(0, p[1] - 2.6, 0), V(-math.sin(a), 0, math.cos(a)) * 2.0, (0, 2.7, 0), "moss", "b8c0a4", lambda q: dome(q, (0, 8, 0)), uv=(0, 0, 1, 1), tint=0)
    for k in range(3): a = k * 2.1 + .5; s = r.uniform(.4, .9); m.lathe([(.22, -1.6), (.16, s * .5), (.03, s)], 5, "bark", "8f8272", (math.cos(a) * 1.9, 0, math.sin(a) * 1.9))
    m.tinted = 1; crown(m, (0, 12.4, 0), 4.6, 4.2, 6, 6, 3.0, "cypress", random.Random(9))
@model(rays=10, deep=.4, leaf=True)
def cypress_far(m): m.tinted = 0; m.rod((0, -2, 0), (0, 12, 0), .8, .25, 4, "bark", "94867a"); m.tinted = 1; leafball(m, (0, 12, 0), 3.8, 6, 5.6, "cypress", squash=.5)
@model(rays=24, leaf=True)
def live_oak(m):      # wide and low, hung with moss
    r = random.Random(5); m.tinted = 0; m.path([(0, -.3, 0), (.2, 1.5, .1), (.1, 2.6, 0)], .75, .55, 8, "bark", "8a7c6e")
    for k in range(6): a = k * 1.05 + .2; p = V(math.cos(a), 0, math.sin(a)); m.path([(.1, 2.3, 0), p * 2.6 + V(0, 4.2, 0), p * 5.2 + V(0, 5.2, 0)], .34, .1, 5, "bark", "8a7c6e"); m.card(p * 4.6 + V(0, 2.3, 0), V(-p[2], 0, p[0]) * 2.6, (0, 3.2, 0), "moss", "aeb69a", lambda q: dome(q, (0, 4, 0)), tint=0)
    m.tinted = 1; [leafball(m, (math.cos(a) * 4.3, 5.9 + .5 * (k % 2), math.sin(a) * 4.3), 3.3, 8, 3.3, "broad", squash=.62, dark=.5, r=r, up=.1) for k, a in enumerate([j * 1.05 + .2 for j in range(6)])]; leafball(m, (0, 7.6, 0), 3.6, 8, 3.6, "broad", squash=.6, r=r)
def palmhead(m, c, n, L, layer, w, droop, col="ffffff", skirt=0):
    for k in range(n):
        a = k * 2.39996; el = .95 - 1.5 * (k / n); d = V(math.cos(a), 0, math.sin(a)); s = V(-d[2], 0, d[0]) * w; p0 = V(*c); p1 = p0 + d * L * .55 * math.cos(el * .8) + V(0, L * .5 * math.sin(el), 0); p2 = p1 + d * L * .45 * math.cos(el * .5) + V(0, L * .45 * math.sin(el) - droop, 0); nn = [unit(d * .4 + V(0, .9, 0))] * 4
        m.quad([p0 - s / 2, p0 + s / 2, p1 + s / 2, p1 - s / 2], layer, mul(col, .78), [(0, 1), (1, 1), (1, .5), (0, .5)], nn); m.quad([p1 - s / 2, p1 + s / 2, p2 + s / 2, p2 - s / 2], layer, col, [(0, .5), (1, .5), (1, 0), (0, 0)], nn)
    for k in range(skirt): a = k * TAU / skirt; d = V(math.cos(a), 0, math.sin(a)); m.card(V(*c) + d * .55 - V(0, 2.6, 0), V(-d[2], 0, d[0]) * 1.5, -d * .2 + V(0, 2.5, 0), "grass_dry", "b09a78", lambda q: d, uv=(0, 1, 1, 0), tint=0)
@model(rays=16, leaf=True)
def palm_fan(m):      # the tall thin ones of Los Angeles, with a skirt of dead leaves
    m.tinted = 0; m.path([(0, -.2, 0), (.15, 6, 0), (.05, 11, .1), (.2, 15.5, 0)], .3, .19, 7, "palmbark", "a49684"); m.tinted = 1; palmhead(m, (.2, 15.3, 0), 13, 2.6, "fan", 2.0, .3, skirt=5)
@model(rays=16, leaf=True)
def palm(m): m.tinted = 0; m.path([(0, -.2, 0), (.5, 3, 0), (.9, 6, 0), (1.0, 8.8, 0)], .26, .17, 7, "palmbark", "a89a86"); m.tinted = 1; palmhead(m, (1.0, 8.7, 0), 13, 4.4, "frond", 1.9, 1.1)
@model(rays=16, leaf=True)
def palmetto(m):
    for a in range(9): b = a * 2.4; d = V(math.cos(b), 0, math.sin(b)); m.card((0, 0, 0), V(-d[2], 0, d[0]) * 1.2, d * .7 + V(0, .95, 0), "fan", "ffffff", lambda q: dome(q), dark=.65)
@model(rays=24, leaf=True)
def joshua(m):
    r = random.Random(4); m.tinted = 0; tips = []
    def limb(p, d, l, w, k):
        q = p + d * l; m.path([p, (p + q) / 2 + V(r.uniform(-.1, .1), 0, r.uniform(-.1, .1)), q], w, w * .8, 6, "bark", "8f8068")
        if k == 0: tips.append((q, d)); return
        for i in range(2 + (k == 2)): a = r.uniform(0, 6.3) + i * 2.4; e = unit(d + V(math.cos(a), .5, math.sin(a)) * .95); limb(q, e, l * r.uniform(.5, .75), w * .78, k - 1)
    limb(V(0, -.2, 0), V(.05, 1, 0), 2.3, .24, 2); m.tinted = 1
    for q, d in tips:
        for a in (0, 1.57): u = unit(np.cross(d, V(math.cos(a), .2, math.sin(a)))); m.card(q - d * .45, u * 1.35, d * 1.35, "spike", "ffffff", lambda v: dome(v, q, .3), dark=.7)
        m.card(q - V(0, .1, .6), (1.25, 0, 0), (0, .2, 1.25), "spike", "f0f0f0", lambda v: V(0, 1, 0))
@model(rays=32)
def saguaro(m):
    m.tinted = 1; g = "7c9160"
    def arm(x, z, y0, out, h, w): d = V(x, 0, z); m.path([V(0, y0, 0), d * out * .7 + V(0, y0 + .05, 0), d * out + V(0, y0 + .5, 0), d * out + V(0, y0 + h, 0)], w, w * .9, 8, "corrugated", g); p = d * out + V(0, y0 + h, 0); m.lathe([(w * .9, 0), (w * .6, .18), (0, .28)], 8, "corrugated", g, p)
    for v, (h, arms) in enumerate([(6.2, [(1, .2, 2.4, 1.1, 2.0, .2), (-.9, .4, 3.1, 1.0, 1.5, .19)]), (7.4, [(1, 0, 2.2, 1.2, 2.8, .22), (-1, -.2, 2.8, 1.1, 2.2, .2), (.2, 1, 3.4, 1.0, 1.6, .19)]), (4.2, [])], 1):
        m.variant = v; m.lathe([(.27, -.2), (.33, h * .4), (.3, h * .85), (.2, h * .97), (0, h)], 9, "corrugated", g); [arm(*a) for a in arms]
@model(rays=16, leaf=True)
def ocotillo(m):
    for k in range(5): a = k * 1.3; m.card((0, 0, 0), (math.cos(a) * 2.4, 0, math.sin(a) * 2.4), (math.sin(a * 2) * .5, 3.4, 0), "bare", "ffffff", lambda q: dome(q), dark=.7)
@model(rays=20, leaf=True)
def orchard(m): m.tinted = 0; m.path([(0, -.2, 0), (.1, 1.2, 0)], .17, .13, 6, "bark", "8a7c6c"); [m.path([(.1, 1.1, 0), (math.cos(a) * 1.1, 2.3, math.sin(a) * 1.1)], .08, .04, 4, "bark", "8a7c6c") for a in (0, 2.1, 4.2)]; m.tinted = 1; crown(m, (0, 3.1, 0), 2.2, 2.3, 4, 6, 1.7, "fine", random.Random(4))
@model(rays=16, leaf=True)
def vines(m):      # 16 m of vineyard
    m.tinted = 0; [m.rod((0, 0, z), (0, 1.7, z), .05, .05, 4, "bark", "9a8a74") for z in (-6, -2, 2, 6)]; m.tinted = 1
    for k in range(8): z = -7 + 2 * k; m.card((.12 * (-1) ** k, .35, z), (0, 0, 2.4), (0, 1.5, 0), "kudzu", "ffffff", lambda q: unit(V(q[0] * 3 + (.6 if k % 2 else -.6), .7, 0)), dark=.7)
@model(rays=20, leaf=True)
def kudzu(m):      # vine that has swallowed whatever stood there
    m.tinted = 1; r = random.Random(6)
    for k in range(22):
        a = k * 2.4; t = k / 22; R = 4.6 * math.sqrt(t); y = 5.2 * (1 - t) ** .7; d = V(math.cos(a), 0, math.sin(a)); s = 3.6; up = d * 1.5 * (.4 + t) + V(0, 0, 0); m.card(d * (R + 1.3) + V(0, max(-.4, y - 2.8), 0), V(-d[2], 0, d[0]) * s, -d * (1.1 + t) + V(0, 3.1, 0), "kudzu", mul("ffffff", r.uniform(.85, 1)), lambda q: unit(d * .7 + V(0, .6 + (1 - t), 0)), dark=.7)
    for a in (0, 1.57): m.card((0, 2.8, -2 if a else 0), (math.cos(a) * 4.5, 0, math.sin(a) * 4.5), (0, 3.4, 1), "kudzu", "ffffff", lambda q: V(0, 1, .2))
def rowcards(m, layer, w, h, rows, L=16, cw=2.6, col="ffffff", dark=.5):
    for i, x in enumerate(rows):
        for k in range(int(L / cw)): z = -L / 2 + cw * (k + .5); m.card((x + .15 * (-1) ** k, 0, z), (.2 * (-1) ** (k + i), 0, cw * 1.08), (0, h * (1 + .07 * ((k * 3 + i) % 3 - 1)), 0), layer, col, lambda q: unit(V(-.35 if i == 0 else .1, 1, .2)), dark=dark)
@model(rays=8, deep=.3, leaf=True)
def corn(m): rowcards(m, "corn", 0, 2.5, (0, 1.1, 2.4, 4.2, 6.6), dark=.45)
@model(rays=8, deep=.3, leaf=True)
def wheat_field(m): rowcards(m, "wheat", 0, 1.05, (0, 1.0, 2.2, 3.8, 6.0, 9.0), cw=3.2, dark=.6)
def wall(m, layer, h, seed):      # the edge of a wood, 60 m of it: cut-outs of uneven height, each a group of whole trees (walls.py), every other one the other way round, most at a slant so that they show from the road ahead and from the gunner's seat, a few straight to the side for him
    r = random.Random(seed)
    def one(x, z, dx, dz, hh, k):
        c = V(x, -1.5, z); R = V(dx, 0, dz); U = V(0, hh, 0); u = k % 2; m.quad([c - R / 2, c + R / 2, c + R / 2 + U, c - R / 2 + U], layer, ["a0a0a0", "a0a0a0", "ffffff", "ffffff"], [(u, 1), (1 - u, 1), (1 - u, 0), (u, 0)], [unit(V(-.4, .75, .4))] * 4)
    for k in range(10): s = 1 if k % 2 else -1; one((k * 7 % 4) * 4.6 + r.uniform(-1, 1), -27 + 6 * k, r.uniform(7.5, 10), s * r.uniform(5, 7), h * (r.uniform(.62, .8) if k % 3 == 0 else r.uniform(.85, 1.2)), k // 2)
    for k in range(6): one(5 + (k % 2) * 6, -25 + 10 * k, r.uniform(-2, 2), r.uniform(10, 12), h * (.7 if k % 3 == 1 else r.uniform(.85, 1.15)), k // 2)
@model(rays=8, deep=.2, leaf=True)
def grove(m): wall(m, "grove", 14, 3)
@model(rays=8, deep=.2, leaf=True)
def pinewall(m): wall(m, "pinewall", 17, 5)

# ---------------------------------------------------------------- farm and plain
@model(rays=48)
def barn(m):
    m.tinted = 1; R = "a8584a"; m.box((0, 0, 0), (10, 4.4, 15), "planks", R, skip="t", dark=.7); P = [(-5.3, 4.1), (-3.2, 7.2), (0, 8.9), (3.2, 7.2), (5.3, 4.1)]; m.tinted = 0
    for i in range(4): (a, b), (c, d) = P[i], P[i + 1]; m.quad([(a, b, 7.9), (c, d, 7.9), (c, d, -7.9), (a, b, -7.9)], "corrugated", "8f8a82"); m.quad([(a, b - .15, -7.9), (c, d - .15, -7.9), (c, d - .15, 7.9), (a, b - .15, 7.9)], "planks", "4a4038")
    m.tinted = 1
    for s in (-1, 1):
        pts = [(-5, 4.4), (5, 4.4), (3.1, 7.1), (0, 8.75), (-3.1, 7.1)]; [m.tri([(q[0] * (1 if s > 0 else -1), q[1], s * 7.5) for q in tr], [(q[0] / 2.4, -q[1] / 2.4) for q in tr], "planks", R) for tr in ears(pts)]
        m.tinted = 0; put(m, "+z" if s > 0 else "-z", (0, 0, s * 7.5), 3.8, 3.8, ROLL if s < 0 else MDOOR, col="6a5a50"); put(m, "+z" if s > 0 else "-z", (0, 5.4, s * 7.5), 1.4, 1.5, WINB); m.tinted = 1
    m.tinted = 0; windows(m, "-x", -5, -7, 7, 1.5, 4)
@model(rays=40)
def silo(m):
    m.tinted = 1
    for x, z, h, r in ((0, 0, 13, 2.3), (0, 5.4, 10.5, 2.0)): m.lathe([(r, 0), (r, h), (r * .75, h + 1.0), (0, h + 1.6)], 14, "corrugated" if h > 12 else "block", "d4d0c4", (x, 0, z)); m.box((x - r - .25, 0, z), (.5, h, .7), "rust", "9a8a78")
@model(rays=48)
def elevator(m):      # a grain elevator
    m.tinted = 1; m.box((0, 0, 0), (9, 24, 10), "corrugated", "d0ccc0", dark=.8); m.gable((0, 24, 0), (9, 0, 10), .2, .4, "corrugated", "a8a498", "corrugated", "c8c4b8"); m.box((0, 24, 0), (4, 8, 6), "corrugated", "c8c4b8"); m.gable((0, 32, 0), (4, 0, 6), .2, .5, "corrugated", "a8a498", "corrugated", "c8c4b8")
    for k in range(3): m.lathe([(3.4, 0), (3.4, 15), (.6, 17.5)], 14, "corrugated", "c8c8c2", (1, 0, 9.4 + k * 7.2))
    m.rod((0, 28, 3), (1, 17.6, 23.8), .35, .35, 5, "rust", "a09484"); m.tinted = 0; m.box((-6, 0, 0), (4, 4.5, 8), "corrugated", "a89a88"); put(m, "-x", (-8, 0, 0), 3.6, 3.6, ROLL); put(m, "-x", (-4.5, 13, 0), 5.5, 2.8, (B, 2, 3, 1, 1)) if False else None
@model(rays=48)
def farmhouse(m):
    m.tinted = 1; W = "e6e2d6"; m.box((0, 0, 0), (7, 5.6, 9), "siding", W, skip="t", dark=.75); m.gable((0, 5.6, 0), (7, 0, 9), .45, .8, "roof", "6f6a66", "siding", W); m.box((5, 0, 1.5), (4.5, 3.2, 6), "siding", W, dark=.75, topc="6f6a66", top="roof"); m.tinted = 0
    windows(m, "-x", -3.5, -4.2, 4.2, 3.6, 3); put(m, "-x", (-3.5, .5, 0), 1.0, 2.1, DOOR); put(m, "-x", (-3.5, 1.1, -2.9), 1.0, 1.3, WINX); put(m, "-x", (-3.5, 1.1, 2.9), 1.0, 1.3, WINB); windows(m, "+z", 4.5, -3, 3, 3.6, 2); windows(m, "+z", 4.5, -3, 3, 1.1, 2); windows(m, "-z", -4.5, -3, 3, 3.6, 2); windows(m, "-z", -4.5, -3, 3, 1.1, 2)
    m.box((-4.7, 2.75, 0), (2.4, .18, 8.6), "roof", "7a746e", z=8); [m.box((-5.7, .4, z), (.16, 2.3, .16), "planks", "d8d2c4") for z in (-4, -1.4, 1.4, 4)]; m.box((-4.6, 0, 0), (2.3, .42, 8.6), "planks", "9a9284"); m.box((2, 7, -2), (.8, 3.0, .8), "brick", "9a6a58")
@model(rays=24)
def bales(m):
    m.variant = 1
    for x, z in ((0, 0), (1.2, 2.6)): m.rod((x - .7, .72, z), (x + .7, .72, z), .75, .75, 12, "thatch", "c4ac78", caps=2)
    m.variant = 2; [m.box((0, y * .72, z * 1.15 + y * .5), (2.1, .7, 1.08), "thatch", "c0a870", y=2 * z) for y in range(3) for z in range(3 - y)]
@model(rays=32)
def tractor_old(m):
    m.tinted = 1; m.box((0, .8, -1.0), (.8, .75, 1.9), "rustpaint", "ffffff"); m.box((0, .7, .5), (1.2, .5, 1.3), "rustpaint", "ffffff"); m.tinted = 0; put(m, "-z", (0, .85, -1.95), .7, .65, NOSE); m.rod((.25, 1.5, -1.0), (.25, 2.4, -1.0), .06, .06, 5, "rust", "6a5a4c")
    for s in (-1, 1): tyre(m, s * 1.15, .8, .9, .8, .42); tyre(m, s * .75, .42, -1.5, .42, .22)
    m.box((0, 1.2, .75), (.6, .12, .5), "rust", "4a3a30"); m.box((0, 1.3, 1.0), (.6, .5, .08), "rust", "4a3a30")
@model(rays=20)
def pivot(m):      # an irrigation arm on wheels, 70 m
    m.tinted = 0
    for k in range(3):
        z0, z1 = -35 + k * 23.3, -35 + (k + 1) * 23.3; f = lambda t: V(0, 3.6 + 1.0 * math.sin(math.pi * t), z0 + (z1 - z0) * t)
        for i in range(6): m.rod(f(i / 6), f((i + 1) / 6), .1, .1, 4, "rustpaint", "c4c8c4")
        for s in (-1, 1): m.rod((s * .6, 2.7, z0 + 2), (s * .6, 2.7, z1 - 2), .03, .03, 3, "rust", "8a8478"); [m.rod(f(i / 6), (s * .6, 2.7, z0 + (z1 - z0) * i / 6), .03, .03, 3, "rust", "8a8478") for i in range(1, 6)]
        m.rod((0, 3.6, z1), (0, .5, z1 - 1.8), .07, .07, 4, "rustpaint", "c4c8c4"); m.rod((0, 3.6, z1), (0, .5, z1 + 1.8), .07, .07, 4, "rustpaint", "c4c8c4"); [m.rod((-.15, .5, z1 + d), (.15, .5, z1 + d), .5, .5, 8, "plain", "3a3834", caps=2) for d in (-1.8, 1.8)]
@model(rays=32)
def church(m):
    m.tinted = 1; W = "ece8dc"; m.box((0, 0, 1.5), (7, 4.6, 12), "siding", W, skip="t", dark=.75); m.gable((0, 4.6, 1.5), (7, 0, 12), .3, 1.0, "roof", "5f5c5a", "siding", W); m.box((0, 0, -5.6), (2.8, 8.4, 2.8), "siding", W, dark=.8); m.lathe([(2.1, 8.4), (1.1, 10.6), (0, 15.5)], 4, "roof", "5f5c5a", (0, 0, -5.6)); m.tinted = 0
    put(m, "-z", (0, 0, -7), 1.5, 2.6, DOOR); windows(m, "-x", -3.5, -3.8, 6.8, 1.4, 3, 1.0, 2.2, (WINB, WIN)); windows(m, "+x", 3.5, -3.8, 6.8, 1.4, 3, 1.0, 2.2, (WIN, WINB)); m.box((0, 15.4, -5.6), (.12, 1.4, .12), "rust", "8a8478"); m.box((0, 16.1, -5.6), (.8, .12, .12), "rust", "8a8478")
@model(rays=24, rigid=True)
def turbine(m):      # a wind turbine, stopped, one blade broken
    m.tinted = 1; W = "e8e8e2"; m.lathe([(2.1, 0), (1.15, 74)], 12, "plain", W); m.box((0, 73.5, 1.5), (3.4, 3.4, 8.5), "plain", W, taper=(.9, .9)); m.lathe([(1.4, 0), (.2, 2)], 8, "plain", W, (0, 75, -4.6))
    for k, L in enumerate((38, 38, 17)):
        a = k * TAU / 3 + .35; d = V(math.sin(a), math.cos(a), 0); s = V(d[1], -d[0], 0); c = V(0, 75.2, -3.6); p = [c + d * 1.2 - s * .7, c + d * 1.2 + s * .7, c + d * 8 + s * 1.7, c + d * 8 - s * .8, c + d * L + s * .35, c + d * L - s * .3]; m.quad([p[0], p[1], p[2], p[3]], "plain", W, both=True); m.quad([p[3], p[2], p[4], p[5]], "plain", W, both=True)
@model(rays=32)
def pumpjack(m):
    m.tinted = 1; R = "rustpaint"; m.box((0, 0, 0), (2.2, .4, 8), "concrete", "a09a8c"); c = "b86a4a"
    for s in (-1, 1): m.rod((s * .8, .4, -.2), (s * .2, 4.6, .6), .13, .12, 4, R, c); m.rod((s * .8, .4, 1.6), (s * .2, 4.6, .6), .13, .12, 4, R, c)
    with m.at((0, 4.7, .6), x=13): m.box((0, 0, 0), (.45, .6, 7.6), R, c); p = [(-.9, -1.3), (.2, -1.6), (.6, 0), (.2, 1.4), (-.9, 1.1)]; m.slab([(q[0] - 4.1, q[1] + .2) for q in p], .5, R, c, "x")
    m.rod((0, .4, -3.9), (0, 4.0, -3.9), .03, .03, 3, "plain", "4a4640"); m.lathe([(.35, .4), (.35, 1.0), (.15, 1.5)], 7, R, "8a8478", (0, 0, -3.9)); m.box((0, .4, 3.4), (1.2, 1.5, 1.4), R, "7a6a5a"); [m.slab([(2.4, 1.2), (3.6, .9), (4.0, 2.2), (3.2, 3.4), (2.2, 2.8)], .22, R, "6a5c50", "x") for _ in (0,)]; [m.rod((s * .75, 1.9, 3.2), (s * .75, 4.5, 4.1), .06, .06, 4, R, c) for s in (-1, 1)]
@model(rays=32)
def oil_tanks(m):
    m.tinted = 1
    for k, (z, r, h) in enumerate(((-6, 2.2, 5.2), (-1, 2.2, 5.2), (4, 2.2, 5.2))): m.lathe([(r, 0), (r, h), (0, h + .5)], 14, "rustpaint", "d0c8b4" if k != 1 else "9a6a50", (0, 0, z))
    m.tinted = 0; m.box((-2.4, 4.9, -1), (.9, .08, 13), "rust", "7a6c5c"); [m.box((-2.8, 4.9, -7 + k * 2.4), (.05, 1.0, .05), "rust", "7a6c5c") for k in range(6)]; m.box((-2.8, 5.9, -1), (.05, .06, 12.6), "rust", "7a6c5c"); m.rod((-3.2, .5, -8), (-3.2, .5, 8), .12, .12, 5, "rust", "8a7a68"); m.rod((2.0, 0, 8), (2.0, 4.5, 8), .5, .5, 8, "rustpaint", "b8b0a0", caps=True)
@model(rays=40, far=9)
def refinery(m):      # columns, stacks, pipes and tanks: 70 m of it
    r = random.Random(7); m.tinted = 1; S = "rustpaint"
    for k, (x, z, w, h) in enumerate([(8, -26, 1.7, 30), (13, -20, 1.3, 38), (6, -14, 2.3, 21), (15, -8, 1.0, 46), (9, -3, 1.6, 27), (18, 3, 2.0, 24), (7, 8, 1.2, 33)]):
        m.lathe([(w, 0), (w, h), (0, h + w * .7)], 8, S, "d0ccc0" if k % 2 else "b8b0a0", (x, 0, z)); [m.lathe([(w + .9, y), (w, y + .12)], 6, "rust", "6a5c50", (x, 0, z)) for y in range(8, int(h), 11)]; m.rod((x + w + .3, 1, z), (x + w + .3, h * .9, z), .16, .16, 3, S, "9a9284")
    for k in range(3): m.lathe([(7.4, 0), (7.4, 9), (0, 10.4)], 14, S, "d8d4c8" if k != 1 else "8a6a54", (16, 0, 20 + k * 17 - 2))
    m.tinted = 0
    for y in (4.2, 5.2, 8.0): [m.rod((1.5 + d, y, -32), (1.5 + d, y, 34), .2, .2, 4, S, c) for d, c in ((0, "a89c88"), (.7, "8a9088"), (1.4, "9a7a5c"))]
    for z in range(-30, 34, 12): m.box((.9, 0, z), (.25, 8.2, .25), "rust", "7a6a5a"); m.box((3.6, 0, z), (.25, 8.2, .25), "rust", "7a6a5a"); m.box((2.2, 3.9, z), (3, .25, .25), "rust", "7a6a5a"); m.box((2.2, 7.7, z), (3, .25, .25), "rust", "7a6a5a")
    for k in range(4): y = 4 + k * 4.5; m.box((10.5, y, -14), (12, .2, 18), "rust", "5f5248"); [m.box((5 + q * 5.5, y - 4.4, -22 + p * 16), (.3, 4.5, .3), "rust", "6a5c50") for q in range(3) for p in (0, 1)]
    m.rod((22, 0, -30), (22, 52, -30), .45, .3, 6, S, "8a7a6a"); lines(m, [((22, 40, -30), (22 + d[0], 0, -30 + d[1])) for d in ((11, 5), (-9, 8), (-3, -12))], .05)

# ---------------------------------------------------------------- works
@model(rays=40, far=8)
def factory(m):      # saw-tooth roofs, broken glass, two stacks
    m.tinted = 1; K = "a8705c"; m.box((10, 0, 0), (18, 8, 46), "brick", K, dark=.7, skip="t"); n = 6
    for k in range(n):
        z0 = -23 + k * 46 / n; z1 = z0 + 46 / n; m.tinted = 0; m.quad([(1, 8, z0), (1, 12, z1), (19, 12, z1), (19, 8, z0)][::1], "corrugated", "7a726a"); m.quad([(19, 8, z1), (1, 8, z1), (1, 12, z1), (19, 12, z1)][::-1], "fac_dark", "808080", both=True); m.tinted = 1
        m.tri([(1, 8, z0), (1, 8, z1), (1, 12, z1)], [(0, 0), (3, 0), (3, -2)], "brick", K); m.tri([(19, 8, z1), (19, 8, z0), (19, 12, z1)], [(0, 0), (3, 0), (0, -2)], "brick", K)
    m.tinted = 0
    for k in range(7): put(m, "-x", (1, 2.4, -20 + k * 6.5), 4.2, 3.6, SHOP if k % 3 else WINX)
    put(m, "-x", (1, 0, 3), 4.2, 4.4, ROLL); m.tinted = 1
    for z, h in ((-12, 34), (-4, 29)): m.lathe([(2.0, 0), (1.3, h), (1.5, h), (1.5, h + .8), (1.1, h + .8)], 12, "brick", "a87866", (24, 0, z))
@model(rays=32)
def warehouse(m):
    m.tinted = 1; m.box((8, 0, 0), (14, 11, 24), "brick", "a07866", dark=.72, top="plain", topc="5f5a54"); m.tinted = 0
    for y in (1.6, 5.0, 8.2): windows(m, "-x", 1, -11, 11, y, 7, 1.9, 1.9, (WINB, WINX, WIN, WINB, WINB)); windows(m, "+z", 12, 2, 14, y, 4, 1.9, 1.9, (WINB, WINX, WIN))
    for k in range(2): m.rod((10, 11, -6 + k * 5), (10, 14, -6 + k * 5), 1.2, 1.2, 10, "planks", "7a6a58", caps=True)
    m.box((.8, 9.7, 0), (.1, 1.0, 22), "plaster", "c8bca8")
@model(rays=32, rigid=True)
def stack(m):      # one tall chimney, banded
    m.tinted = 1
    for k in range(5): h = 11; r0, r1 = 2.5 - k * .22, 2.5 - (k + 1) * .22; m.lathe([(r0, k * h), (r1, (k + 1) * h)], 12, "concrete", "d8d0c4" if k % 2 == 0 else "b06050")
@model(rays=24, rigid=True)
def cooling(m): m.tinted = 1; P = [(22, 0), (17.5, 12), (14, 28), (12.8, 40), (13.6, 52)]; m.lathe(P, 24, "concrete", "c8c4b8"); m.lathe([(13.4, 52), (12.4, 40), (13.4, 30)][::1], 24, "concrete", "6a665e")
@model(rays=32)
def furnace(m):      # a blast furnace and its skip bridge
    m.tinted = 1; S = "rust"; c = "a87a64"; m.lathe([(5.5, 0), (5.0, 9), (4.2, 18), (2.6, 25), (2.0, 31)], 14, S, c, (12, 0, 0)); [m.lathe([(2.6, 0), (2.6, 24), (0, 27)], 12, S, "9a7a68", (11 + (k % 2) * 2, 0, 11 + k * 6.4)) for k in range(3)]
    m.tinted = 0
    for s in (-1, 1): m.rod((12 + s * 1.2, 30, 0), (12 + s * 1.2, 0, -30), .3, .3, 4, S, "7a5f50"); m.rod((12 + s * 1.2, 32.4, 0), (12 + s * 1.2, 2.4, -30), .2, .2, 4, S, "7a5f50")
    for k in range(9): t = k / 9; p = V(12, 30 - 30 * t, -30 * t); m.rod(p + V(1.2, 0, 0), p + V(1.2, 2.4, 0), .12, .12, 3, S, "7a5f50"); m.rod(p - V(1.2, 0, 0), p + V(-1.2, 2.4, 0), .12, .12, 3, S, "7a5f50")
    m.rod((12, 30, 0), (6, 36, 5), .9, .9, 8, S, "8a6a58"); m.rod((6, 36, 5), (10, 25, 11), .9, .9, 8, S, "8a6a58"); m.box((12, 14, 0), (14, .3, 14), S, "5f4e44"); [m.box((12 + a * 6.5, 0, b * 6.5), (.6, 14, .6), S, "6a584c") for a in (-1, 1) for b in (-1, 1)]; m.box((14, 0, -20), (10, 8, 12), "corrugated", "8a7a6c"); put(m, "-x", (9, 0, -20), 4, 4.5, ROLL)
@model(rays=20, leaf=True)
def pylon(m):      # a transmission tower and its wires to the next, 90 m on
    m.tinted = 0; c = "9a9c98"
    for a in range(4):
        b = a * math.pi / 2 + math.pi / 4
        for (w0, y0), (w1, y1) in (((3.2, 0), (1.5, 14)), ((1.5, 14), (.8, 25)), ((.8, 25), (.25, 31))):
            p = lambda w, y, g: V(math.cos(g) * w * 1.41, y, math.sin(g) * w * 1.41); q = b + math.pi / 2; P = [p(w0, y0, b), p(w0, y0, q), p(w1, y1, q), p(w1, y1, b)]; nn = unit(np.cross(P[1] - P[0], P[3] - P[0])); m.quad(P, "lattice", c, [(0, 1), (1, 1), (1, 0), (0, 0)], [nn] * 4)
    for y, w in ((19.5, 6.2), (23.5, 4.8), (27.5, 3.6)):
        for s in (-1, 1): m.rod((0, y + .9, 0), (s * w, y, 0), .1, .06, 4, "plain", c); m.rod((0, y - .5, 0), (s * w, y, 0), .1, .06, 4, "plain", c); m.rod((s * w, y, 0), (s * w, y - 1.3, 0), .07, .07, 4, "plain", "6a7a78")
        wires(m, 0, 90, y - 1.3, (-w, w), 3.4, 7, .06)
@model(rays=32)
def coal(m): m.tinted = 1; [m.rock((x, 0, z), (s, s * .55, s * 1.1), "rock2", "4a4644", 2, rough=.08, cuts=2, flat=.3, seed=k, sink=.48) for k, (x, z, s) in enumerate(((0, 0, 15), (2, 11, 11), (-1, -10, 9)))]

# ---------------------------------------------------------------- towns and cities
def house(m, v, w, d, h, wall, layer, roofc, r):
    m.tinted = 1; m.box((0, 0, 0), (w, h, d), layer, wall, skip="t", dark=.75); ax = "z" if v % 2 else "x"; m.gable((0, h, 0), (w, 0, d), .4, .55, "roof", roofc, layer, mul(wall, .95), axis=ax); m.tinted = 0; x = -w / 2
    floors = 2 if h > 4 else 1
    for f in range(floors): windows(m, "-x", x, -d / 2 + .4, d / 2 - .4, 1.0 + f * 2.7, 3, 1.1, 1.2, (WIN, WINB, WINX) if f else (WINX, DOOR, WINB)) if f else [put(m, "-x", (x, 1.0 if k != 1 else .1, -d / 2 + d * (k + .5) / 3), 1.1 if k != 1 else .95, 1.2 if k != 1 else 2.1, (WINX, DOOR, WINB)[k]) for k in range(3)]; windows(m, "+z", d / 2, -w / 2 + .4, w / 2 - .4, 1.0 + f * 2.7, 2); windows(m, "-z", -d / 2, -w / 2 + .4, w / 2 - .4, 1.0 + f * 2.7, 2)
    m.box((w * .2, h + .6, d * .2), (.7, 2.2, .7), "brick", "9a6a58")
@model(rays=40)
def houses(m):
    for v, a in enumerate([(8, 11, 5.4, "d8d2c2", "siding", "6a6460"), (9, 12, 3.0, "c8a890", "brick", "5c5854"), (7.5, 10, 5.4, "b8c0b4", "siding", "70665c"), (8.5, 10, 5.6, "a87a66", "brick", "5a5652")], 1):
        m.variant = v; r = random.Random(v); house(m, v, *a, r); w, d = a[0], a[1]; s = 1 if v % 2 else -1; m.box((0, 0, s * (d / 2 + 2)), (w * .75, 2.7, 4), a[4], mul(a[3], .95), topc="5c5854", top="roof", dark=.75); put(m, "-x", (-w * .375, 0, s * (d / 2 + 2)), 3.2, 2.3, ROLL)
@model(rays=40)
def rowhouses(m):      # a terrace of city houses, one burnt out
    r = random.Random(3); c = ["a06a58", "8f8478", "b0846c", "7a6a64", "a8927c"]; m.tinted = 0
    for k in range(5):
        z = -12 + k * 6; h = r.choice((8.6, 9.4, 10.2)); burnt = k == 3; m.box((5, 0, z), (10, h, 5.95), "brick", mul(c[k], .45 if burnt else 1), dark=.75, top="plain", topc="4a4642"); m.box((-.15, h - .5, z), (.5, .6, 5.9), "plaster", mul("b8ac98", .5 if burnt else 1))
        for f in range(3): windows(m, "-x", 0, z - 2.6, z + 2.6, 1.6 + f * 2.8, 2, 1.1, 1.6, (WINB,) if burnt else (WIN, WINX, WINB))
        put(m, "-x", (0, .7, z + 1.6), 1.0, 2.2, DOOR); m.box((-.9, 0, z + 1.6), (1.8, .7, 1.3), "concrete", "a09a8e")
@model(rays=40)
def stripmall(m):
    m.tinted = 0; m.box((7, 0, 0), (13, 4.6, 36), "plaster", "c8bca4", dark=.8, topc="5c5852", top="plain"); m.box((-.4, 3.4, 0), (2.4, 1.3, 36.4), "paintmetal", "8a6a54"); cells = (CASH, ICE, EAT, CLOSED, GAS)
    for k in range(5): z = -14.4 + k * 7.2; put(m, "-x", (.5, .2, z), 5.6, 2.9, SHOP if k != 2 else ROLL); put(m, "-x", (-1.6, 3.55, z), 2.4 if k != 0 else 3.2, 1.0, cells[k])
    [m.box((-1.3, 0, -17 + k * 6.8), (.3, 3.4, .3), "block", "a8a090") for k in range(6)]
@model(rays=32)
def midrise(m):      # an office block, 5 to 8 floors
    for v, (w, h, d, fac) in enumerate([(16, 26, 24, "fac_bands"), (15, 32, 20, "fac_brick"), (18, 21, 30, "fac_brown")], 1):
        m.variant = v; m.tinted = 1; m.box((w / 2, 0, 0), (w, h, d), fac, "8a8a88", top="plain", topc="5a5650", dark=.75); m.tinted = 0; m.box((w / 2, h, 0), (w * .4, 3, d * .3), "block", "8a857a"); m.box((w / 2, h, d * .3), (3, 1.6, 4), "corrugated", "8a8478"); m.box((w / 2, 0, 0), (w + .3, 4.2, d + .3), "concrete", "8f8a80"); [put(m, "-x", (-.15, .3, -d / 2 + d * (k + .5) / 4), d / 4 - 1.2, 3.1, SHOP if k % 2 else ROLL) for k in range(4)]
def tower(m, w, d, h, fac, crown, r, broken=0, col="8a8c8e"):
    m.tinted = 1; H = h - broken; m.box((0, 0, 0), (w, H, d), fac, col, top="plain", topc="55524c", dark=.7)
    if broken:      # its top torn open: bare floors
        m.tinted = 0
        for k in range(int(broken / 3.4)): y = H + k * 3.4; s = 1 - .13 * (k + r.random()); m.box(((1 - s) * w * .5, y, -(1 - s) * d * .3), (w * s, .35, d * (s * .5 + .5)), "concrete", "7a756c"); [m.box((a * w * .42 * s + (1 - s) * w * .5, y - 3.2, b * d * .36 * s), (.7, 3.4, .7), "concrete", "6f6a62") for a in (-1, 0, 1) for b in (-1, 1)]
    elif crown == 1: m.box((0, H, 0), (w * .7, h * .12, d * .7), fac, col, top="plain", topc="55524c"); m.box((0, H * 1.12, 0), (w * .4, h * .08, d * .4), fac, col, topc="55524c", top="plain"); m.tinted = 0; m.rod((0, H * 1.2, 0), (0, H * 1.2 + 16, 0), .5, .1, 5, "rust", "8a8884")
    elif crown == 2: m.tinted = 0; m.box((0, H, 0), (w * .5, 5, d * .5), "block", "7f7a72"); [m.rod((a * w * .3, H, w * .2), (a * w * .3, H + 9, w * .2), .12, .05, 4, "rust", "8a8884") for a in (-1, 1)]
@model(rays=24, far=16, rigid=True)
def towers(m):      # city towers: one of four
    for v, a in enumerate([(26, 28, 92, "fac_glass", 2, 0), (24, 24, 118, "fac_tower", 1, 0), (30, 26, 84, "fac_dark", 0, 17), (22, 30, 66, "fac_bands", 0, 14)], 1): m.variant = v; tower(m, a[0], a[1], a[2], a[3], a[4], random.Random(v), a[5])
@model(rays=24)
def soundwall(m):      # 12 m of noise barrier
    m.tinted = 1; m.box((.1, 0, 0), (.25, 4.6, 12), "concrete", "b0a898"); [m.box((0, 0, z), (.5, 4.9, .5), "concrete", "a49c8c") for z in (-6, 0)]
@model(rays=20)
def lamp(m): m.tinted = 0; m.rod((0, 0, 0), (0, 10.5, 0), .16, .1, 7, "plain", "8a8c8a"); m.rod((0, 10.3, 0), (-2.8, 11.0, 0), .07, .05, 5, "plain", "8a8c8a"); m.box((-3.1, 10.9, 0), (1.0, .18, .4), "plain", "6a6c6a"); m.box((0, 0, 0), (.5, .8, .5), "concrete", "a8a498")
@model(rays=32)
def tower_water(m):      # a town's water tower
    m.tinted = 1; m.lathe([(0, 23.5), (3.8, 25.5), (4.6, 28.5), (3.8, 31.5), (0, 33.2)], 16, "rustpaint", "d8dcd8"); m.lathe([(1.4, 0), (.75, 3), (.75, 24)], 10, "rustpaint", "c8ccc8")
    for k in range(5): a = k * TAU / 5; m.rod((math.cos(a) * 5.4, 0, math.sin(a) * 5.4), (math.cos(a) * 4.2, 28, math.sin(a) * 4.2), .2, .2, 5, "rustpaint", "c8ccc8")
@model(rays=40)
def casino(m):
    m.tinted = 0; m.box((14, 0, 0), (26, 9, 46), "plaster", "c8b48a", dark=.8, top="plain", topc="5c564c"); m.box((18, 9, 4), (14, 44, 30), "fac_glass", "a89878", top="plain", topc="5c564c"); m.box((18, 53, 4), (14.6, 3.5, 30.6), "paintmetal", "b08a3c"); m.box((-.5, 4.4, 0), (3, 2.4, 20), "paintmetal", "a03a4a"); [m.rod((-1.6, 0, z), (-1.6, 4.4, z), .4, .4, 8, "plaster", "d8c89a") for z in (-8, -3, 3, 8)]
    [put(m, "-x", (1, .2, z), 5.4, 3.6, SHOP) for z in (-18, -11, 11, 18)]; m.box((-9, 0, -20), (1.0, 17, 1.0), "rust", "8a7a5c"); m.quad([(-9.6, 10, -24.6), (-9.6, 10, -15.4), (-9.6, 14.6, -15.4), (-9.6, 14.6, -24.6)], "ads_4", "808080", [(.002, .497), (.998, .497), (.998, .003), (.002, .003)]); m.box((-9, 9.8, -20), (1.1, 5, 9.6), "paintmetal", "7a2a4a")
    for s, n in ((1, "+z"), (-1, "-z")): z = -20 + s * 4.82; m.quad([(-9.5, 10, z + .02 * s), (-8.5, 10, z + .02 * s), (-8.5, 14.6, z + .02 * s), (-9.5, 14.6, z + .02 * s)][:: s], "paintmetal", "c8a03c")
@model(rays=32)
def beach_house(m):      # on stilts, its side gone
    m.tinted = 1; m.box((0, 3, 0), (7, 3, 9), "siding", "ffffff", skip="t", dark=.85); m.gable((0, 6, 0), (7, 0, 9), .5, .45, "roof", "7a746e", "siding", "f0f0f0"); m.tinted = 0; [m.box((x, -2.5, z), (.3, 5.6, .3), "planks", "9a8c78") for x in (-3.2, 0, 3.2) for z in (-4, 0, 4)]; put(m, "-x", (-3.5, 3.1, 0), 1.0, 2.1, DOOR); put(m, "-x", (-3.5, 4.0, -2.8), 1.5, 1.2, WINX); put(m, "-x", (-3.5, 4.0, 2.8), 1.5, 1.2, WINB); windows(m, "+z", 4.5, -3, 3, 4.0, 2); windows(m, "-z", -4.5, -3, 3, 4.0, 2)
    m.box((-4.7, 2.85, 0), (2.4, .14, 9), "planks", "a09480"); [m.box((-5.8, 3.0, z), (.08, 1.0, .08), "planks", "a09480") for z in (-4.4, -2.2, 0, 2.2, 4.4)]; m.box((-5.8, 3.95, 0), (.1, .08, 9), "planks", "a09480"); [m.box((-5.2 - k * .34, 2.6 - k * .4, 3.5), (.4, .1, 1.1), "planks", "a09480") for k in range(7)]
@model(rays=32)
def boat(m):      # a shrimp boat, thrown ashore
    m.tinted = 1
    with m.at((0, .9, 0), z=17, x=4):
        S = [(-6.5, .5, 2.3), (-5, 1.9, 1.5), (-2, 2.35, 1.0), (2, 2.35, .9), (6, 2.0, 1.2)]
        for i in range(4):
            (z0, w0, t0), (z1, w1, t1) = S[i], S[i + 1]
            for s in (-1, 1): q = [(s * w0, t0, z0), (s * w1, t1, z1), (s * w1 * .3, -1.2, z1), (s * w0 * .3, -1.2 if i else -.2, z0)]; m.quad(q if s > 0 else q[::-1], "rustpaint", "ffffff"); m.quad((q if s > 0 else q[::-1])[::-1], "rust", "6a5a4c")
            m.quad([(-w0, t0 - .4, z0), (w0, t0 - .4, z0), (w1, t1 - .4, z1), (-w1, t1 - .4, z1)][::-1], "planks", "9a8c78")
        m.quad([(-2, 1.2, 6), (2, 1.2, 6), (.6, -1.2, 6), (-.6, -1.2, 6)][::-1], "rustpaint", "ffffff"); m.tinted = 0; m.box((0, .6, -1.5), (2.6, 2.5, 3.4), "siding", "d8d4c8"); put(m, "-z", (0, 1.8, -3.2), 2.2, .9, SIDEGL); put(m, "-x", (-1.3, 1.8, -1.5), 2.4, .9, SIDEGL); put(m, "+x", (1.3, 1.8, -1.5), 2.4, .9, SIDEGL); m.rod((0, 3, .6), (0, 9, .6), .1, .07, 5, "rust", "8a8478"); [m.rod((0, 3.4, .6), (s * 5.5, 7.6, 1.4), .07, .05, 4, "rust", "8a8478") for s in (-1, 1)]
@model(rays=32)
def logs(m):      # a deck of logs
    r = random.Random(3); m.tinted = 0
    for row in range(5):
        for k in range(8 - row): x = (k - (7 - row) / 2) * .92; m.rod((x, .42 + row * .78, -5.5 + r.uniform(-.5, .5)), (x, .42 + row * .78, 5.5 + r.uniform(-.5, .5)), r.uniform(.4, .46), r.uniform(.36, .42), 7, "bark", mul("a08a74", r.uniform(.85, 1.1)), caps=2)
@model(rays=40)
def chalet(m): m.tinted = 1; m.box((0, 0, 0), (8, 3.2, 10), "planks", "a08468", skip="t", dark=.75); m.gable((0, 3.2, 0), (8, 0, 10), .9, 1.15, "roof", "5f6460", "planks", "a08468"); m.tinted = 0; put(m, "-x", (-4, .1, 0), 1.1, 2.2, DOOR); [put(m, "-x", (-4, .9, z), 1.4, 1.3, WINX if z < 0 else WINB) for z in (-3, 3)]; [put(m, n, (0, y, s * 5), 1.6, 1.5, WIN if y > 2 else WINB) for n, s in (("+z", 1), ("-z", -1)) for y in (1.0, 4.2)]; m.box((2, 4.4, 2), (.9, 5.0, .9), "rock2", "9a9288")
@model(rays=32)
def headframe(m):      # a mine's tower and shed
    m.tinted = 0; c = "8a7460"; T = V(0, 17, 0)
    for s in (-1, 1): m.rod((s * 2.2, 0, -2), (s * .9, 17, 0), .24, .2, 4, "planks", c); m.rod((s * 2.2, 0, 2), (s * .9, 17, 0), .24, .2, 4, "planks", c); m.rod((s * 2.2, 0, 12), (s * .9, 16, .4), .26, .2, 4, "planks", c)
    for y in (4, 8.5, 13): k = 1 - y / 22; m.box((0, y, 0), (4.4 * k + .4, .25, 4 * k + .4), "planks", c)
    for s in (-1, 1): m.lathe([(1.5, -.1), (1.5, .1), (1.2, .1)], 12, "rust", "6a5648", (s * .5, 17.4, 0)) if False else m.rod((s * .5 - .1, 17.6, 0), (s * .5 + .1, 17.6, 0), 1.5, 1.5, 12, "rust", "6a5648", caps=2)
    m.box((2, 0, 16), (9, 4.5, 8), "corrugated", "a08470", dark=.75); m.gable((2, 4.5, 16), (9, 0, 8), .3, .45, "corrugated", "8f6f5c", "corrugated", "a08470"); put(m, "-x", (-2.5, 0, 16), 3, 3.2, ROLL); m.rock((10, 0, 4), (12, 7, 14), "rock2", "a89884", 2, rough=.1, cuts=3, flat=.4, seed=5, sink=.45)

# ---------------------------------------------------------------- rare set pieces
def hull(m, pts, n, layer, col, inside="3a3632", open0=False, open1=False):      # a tube along z: pts = [(z, radius, y)]
    for i in range(len(pts) - 1):
        (z0, r0, y0), (z1, r1, y1) = pts[i], pts[i + 1]
        for k in range(n):
            a, b = k * TAU / n, (k + 1) * TAU / n; f = lambda z, r, y, g: V(math.sin(g) * r, y + math.cos(g) * r, z); nn = [V(math.sin(g), math.cos(g), 0) for g in (a, b, b, a)]; p = [f(z0, r0, y0, a), f(z0, r0, y0, b), f(z1, r1, y1, b), f(z1, r1, y1, a)][::-1]; m.quad(p, layer, col, [(b * 1.2, z1 / 3), (a * 1.2, z1 / 3), (a * 1.2, z0 / 3), (b * 1.2, z0 / 3)], nn[::-1]); m.quad(p[::-1], "rust", inside)
@model(rays=40, far=7)
def airliner(m):      # an airliner that did not make it: in three pieces along the road
    W = "dcdcd6"; m.tinted = 0
    with m.at((0, 1.4, -17), y=9, z=8):
        hull(m, [(-11, .2, -.5), (-10.2, 1.1, -.3), (-8.5, 1.75, 0), (-6, 2.0, 0), (4, 2.0, 0)], 14, "plain", W); m.quad([(-1.2, .9, -9.6), (1.2, .9, -9.6), (1.0, 1.65, -8.6), (-1.0, 1.65, -8.6)][::-1], "trim_a", "808080", [(.01, .74), (.49, .74), (.49, .51), (.01, .51)])
        for s in (-1, 1): [put(m, "-x" if s < 0 else "+x", (s * 1.97, .15, -5 + k * 1.1), .45, .55, SIDEGL, out=.03) for k in range(8)]; m.quad([(s * 2.02, .0, -6), (s * 2.02, .0, 4), (s * 1.98, -.35, 4), (s * 1.98, -.35, -6)][:: s], "paintmetal", "2f5a8a", both=True)
    with m.at((1.5, 1.0, 1.5), y=-14, z=-16):
        hull(m, [(-6, 2.0, 0), (7, 2.0, 0)], 14, "plain", W); m.slab([(1.5, 0), (14, 5.0), (14.6, 7.4), (12.6, 7.4), (1.5, 5.2)], .55, "plain", "c8c8c2") if False else None
        with m.at((0, -.8, 0), x=90): m.slab([(1.2, -4), (15, 2.2), (15, 4.4), (1.2, 2.6)], .5, "plain", "cfcfc8"); m.slab([(-1.2, 2.6), (-6.5, 3.2), (-7.4, 1.0), (-1.2, -4)], .5, "plain", "cfcfc8")
        m.rod((6.2, -1.6, -3.4), (6.2, -1.6, .6), 1.0, .85, 12, "plain", "b0b0aa", caps=2)
    with m.at((-1, 1.7, 19), y=22, x=-5):
        hull(m, [(-5, 2.0, 0), (1, 1.7, .25), (6, .9, .9), (9, .25, 1.4)], 12, "plain", W); m.slab([(2.5, 1.5), (8.5, 1.8), (9.5, 7.6), (7.0, 7.6)], .3, "paintmetal", "2f5a8a", "x")
        with m.at((0, 1.0, 0), x=90): m.slab([(.4, 4), (4.6, 7.4), (4.6, 8.8), (.4, 8)], .25, "plain", "cfcfc8"); m.slab([(-.4, 8), (-4.6, 8.8), (-4.6, 7.4), (-.4, 4)], .25, "plain", "cfcfc8")
    r = random.Random(4); [m.box((r.uniform(-7, 7), 0, r.uniform(-24, 24)), (r.uniform(.4, 1.8), r.uniform(.1, .5), r.uniform(.4, 1.6)), r.choice(("plain", "rust", "plain")), r.choice(("c8c8c2", "5a5048", "3a3632")), y=r.uniform(0, 180), z=r.uniform(-15, 15)) for _ in range(26)]
    m.rod((8.5, .9, 8), (8.5, .9, 11.4), 1.0, .9, 12, "plain", "b0b0aa", caps=2)
@model(rays=32)
def bus(m):      # a school bus across the shoulder
    m.tinted = 1; m.box((0, .6, .8), (2.4, 2.3, 8.6), "carpaint", "ffffff", taper=(.94, 1), topc="e8e8e8"); m.box((0, .6, -4.3), (2.1, 1.1, 1.8), "carpaint", "ffffff"); m.tinted = 0
    for s in (-1, 1):
        [put(m, "-x" if s < 0 else "+x", (s * 1.15, 1.85, -2.6 + k * 1.15), .95, .72, SIDEGL if k % 3 else WINB, out=.04) for k in range(7)]; m.box((s * 1.21, 1.35, .8), (.04, .1, 8.6), "plain", "2a2826"); [tyre(m, s * 1.22, .48, z, .48, .3) for z, r in ((-4.1, False), (3.2, True))]
    m.cell([(1.05, 1.75, -3.56), (-1.05, 1.75, -3.56), (-1.0, 2.7, -3.54), (1.0, 2.7, -3.54)], *SHIELD); put(m, "-z", (0, .75, -5.2), 1.8, .8, NOSE); put(m, "+z", (0, .8, 5.1), .9, 1.8, MDOOR)
@model(rays=32)
def tank(m):      # an army tank, burnt out (no particular one)
    m.tinted = 1; c = "ffffff"
    for s in (-1, 1): m.slab([(-3.4, .5), (-2.7, 0), (2.7, 0), (3.4, .6), (3.2, 1.05), (-3.3, 1.05)], .6, "rust", "6a6258", "x") if False else None
    for s in (-1, 1):
        with m.at((s * 1.45, 0, 0)): m.slab([(-3.4, .5), (-2.7, 0), (2.7, 0), (3.4, .6), (3.2, 1.05), (-3.3, 1.05)], .62, "rust", "5f564c", "x"); [m.rod((s * .22, .42, -2.4 + k * .95), (s * .36, .42, -2.4 + k * .95), .4, .4, 9, "rust", "7a7064", caps=2) for k in range(6)]
    m.box((0, .55, 0), (2.5, .75, 6.6), "rustpaint", c, taper=(1, .9)); m.box((0, 1.05, .1), (3.6, .35, 6.3), "rustpaint", c, taper=(.95, .9)); m.box((0, 1.4, .5), (2.4, .8, 3.0), "rustpaint", c, taper=(.75, .75))
    with m.at((0, 1.8, -.8), x=-7): m.rod((0, 0, 0), (0, 0, -4.6), .12, .1, 8, "rust", "6a6258", caps=True)
    m.rod((.4, 2.2, .8), (.4, 2.4, .8), .42, .42, 10, "rust", "5f564c", caps=True)
@model(rays=32)
def chopper(m):      # a helicopter on its side
    m.tinted = 1
    with m.at((0, 1.3, 0), z=68, y=12):
        hull(m, [(-3.6, .3, -.3), (-2.8, 1.0, 0), (-1.2, 1.35, .1), (1.6, 1.3, .15), (3.2, .7, .5), (9.0, .28, 1.0)], 10, "rustpaint", "ffffff"); m.tinted = 0; m.slab([(8.0, 1.0), (9.4, 1.0), (10, 2.9), (9.1, 2.9)], .14, "rustpaint", "a8a898", "x"); m.cell([(.8, .25, -3.0), (-.8, .25, -3.0), (-.75, 1.1, -1.9), (.75, 1.1, -1.9)], *SHIELD); [put(m, "-x" if s < 0 else "+x", (s * 1.36, -.5, 0), 1.6, 1.3, SIDEGL) for s in (-1, 1)]
        m.rod((0, 1.4, .3), (0, 2.2, .3), .15, .12, 6, "rust", "6a6258"); m.box((0, 2.2, .3), (9.0, .06, .42), "plain", "3a3836", z=5, y=25); m.box((1.5, 2.2, .3), (5.0, .06, .42), "plain", "3a3836", y=115, z=-7)
@model(rays=32, leaf=True)
def camp(m):      # an evacuation camp nobody came back to
    r = random.Random(6); m.tinted = 0
    for k in range(5):
        with m.at((3 + (k % 2) * 7, 0, -14 + k * 6.5), y=r.uniform(-8, 8)): c = "8f9478" if k % 2 else "b0a888"; m.box((0, 0, 0), (4.6, 1.3, 5.6), "plaster", c, skip="t"); m.gable((0, 1.3, 0), (4.6, 0, 5.6), .1, .6, "plaster", mul(c, 1.08), "plaster", mul(c, .9)); put(m, "-x", (-2.3, 0, 0), 1.2, 1.25, SIDEGL)
    for k in range(8): m.card((-1.5, 0, -16 + k * 4.2), (0, 0, 4.2), (0, 2.4, 0), "chainlink", "8f928e", lambda q: V(-1, .2, 0)); m.rod((-1.5, 0, -18 + k * 4.2), (-1.5, 2.6, -18 + k * 4.2), .05, .05, 4, "plain", "8a8c88")
    put(m, "-x", (-1.56, .8, 2), 2.6, 1.3, KEEP); m.box((2.5, 0, 18), (2.4, 2.6, 6), "container", "7a8a6a"); m.box((7, 0, 17), (2.4, 2.6, 6), "container", "8a6a50", y=12)
@model(rays=20, leaf=True)
def chainfence(m):      # 8 m of chain-link fence, part of it down
    m.tinted = 0
    for k in range(2):
        z = -2 + 4 * k; m.card((.5 if False else 0, 0, z), (0, 0, 4), (0, 2.3, 0), "chainlink", "9a9c98", lambda q: V(-1, .2, 0), uv=(0, 0, 1, .6))
        m.rod((0, 0, z - 2), (0, 2.45, z - 2), .05, .05, 5, "plain", "8f918d")
    m.rod((0, 2.35, -4), (0, 2.35, 4), .03, .03, 4, "plain", "8f918d")
