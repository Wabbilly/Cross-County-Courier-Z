"""A small modelling kit for the roadside: boxes, tubes, plates, cards and rocks with a picture layer and a colour per corner.
Metres; y up; z along the road; -x is a model's front (it faces the road). See models.py for what is built with it."""
import os, json, math, random, ctypes, struct
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
LAYERS = json.load(open(os.path.join(HERE, "layers.json")))
SOLID = {k: i for i, k in enumerate(LAYERS["solid"])}
LEAF = {k: 100 + i for i, k in enumerate(LAYERS["leaf"])}
# metres that one tile of a layer covers
TILE = {"plain": 4, "strata": 9, "rock": 5, "rock2": 6, "bark": 1.6, "planks": 2.4, "siding": 2.4, "corrugated": 2.4, "rustpaint": 2.5, "rust": 3, "concrete": 5, "brick": 2.2, "plaster": 4, "roof": 4, "block": 3.2,
        "container": 2.4, "palmbark": 1.6, "fac_brick": 18, "fac_brown": 18, "fac_glass": 22, "fac_bands": 26, "fac_tower": 26, "fac_dark": 26, "paintmetal": 3, "thatch": 3, "carpaint": 3.2, "tree_top": 3}
_lib = None

def rgb(c):
    if isinstance(c, str): return tuple(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return tuple(c)
def mul(c, k): return tuple(min(1, v * k) for v in rgb(c))
def V(*a): return np.array(a, float)
def unit(v): v = np.asarray(v, float); return v / max(1e-9, np.linalg.norm(v))
def rot(x=0, y=0, z=0):
    x, y, z = map(math.radians, (x, y, z)); cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])

class M:
    """One model. Every corner: place, normal, colour, how much of the tint it takes, picture place, layer, flag."""
    def __init__(self, seed=1):
        self.P, self.N, self.C, self.U, self.L, self.F, self.T = [], [], [], [], [], [], []      # one entry per triangle (3 corners)
        self.r = random.Random(seed); self.x = [(np.eye(3), np.zeros(3))]; self.variant = 0; self.tinted = 1.0
    # ----- placing: with m.at(...): things built inside are moved and turned
    class _At:
        def __init__(s, m, p, R): s.m, s.p, s.R = m, np.array(p, float), R
        def __enter__(s): R0, p0 = s.m.x[-1]; s.m.x.append((R0 @ s.R, p0 + R0 @ s.p)); return s.m
        def __exit__(s, *a): s.m.x.pop()
    def at(self, p=(0, 0, 0), x=0, y=0, z=0, k=1.0): return M._At(self, p, rot(x, y, z) * (np.array(k) if np.ndim(k) else k))
    def tri(self, p, uv, layer, col, n=None, flag=0, tint=None):
        R, o = self.x[-1]; q = [R @ np.asarray(v, float) + o for v in p]
        if n is None: k = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(k); 
        if n is None and l < 1e-9: return
        if n is None: n = [k / l] * 3
        else: n = [unit(R @ np.asarray(v, float)) for v in n]
        c = col if isinstance(col, list) else [col] * 3
        self.P.append(q); self.N.append(n); self.C.append([rgb(v) for v in c]); self.U.append(uv); self.L.append(LEAF[layer] if layer in LEAF else SOLID[layer]); self.F.append(self.variant + 16 * flag); self.T.append(self.tinted if tint is None else tint)
    def quad(self, p, layer, col, uv=None, n=None, flag=0, tint=None, both=False):      # corners counter-clockwise seen from the front
        p = [np.asarray(v, float) for v in p]
        if uv is None:
            t = TILE.get(layer, 4); a = unit(p[1] - p[0]); nn = np.cross(p[1] - p[0], p[3] - p[0]); b = unit(np.cross(nn, a)) if np.linalg.norm(nn) > 1e-9 else V(0, 1, 0); s = self.r.random() if layer not in ("corrugated",) else 0
            uv = [(float((v - p[0]) @ a) / t + s, -float((v - p[0]) @ b) / t + s) for v in p]
        c = col if isinstance(col, list) else [col] * 4
        for i in ((0, 1, 2), (0, 2, 3)): self.tri([p[k] for k in i], [uv[k] for k in i], layer, [c[k] for k in i], None if n is None else [n[k] for k in i], flag, tint)
        if both:
            for i in ((0, 2, 1), (0, 3, 2)): self.tri([p[k] for k in i], [uv[k] for k in i], layer, [c[k] for k in i], None, flag, tint)
    def cell(self, p, sheet, c, r, w, h, col="808080", flag=0, tint=0.0):      # a quad with one cell of a trim sheet (4 x 4 cells)
        e = .004; u0, v0, u1, v1 = c / 4 + e, r / 4 + e, (c + w) / 4 - e, (r + h) / 4 - e
        self.quad(p, sheet, col, [(u0, v1), (u1, v1), (u1, v0), (u0, v0)], flag=flag, tint=tint)
    # ----- shapes
    def box(self, c, s, layer, col, top=None, skip="", taper=(1, 1), shift=(0, 0), x=0, y=0, z=0, topc=None, dark=1.0):
        """c = centre of the bottom, s = (x, y, z) size. taper = top size as a share of the bottom. skip = faces left out (b t l r f k)."""
        a, h, d = s[0] / 2, s[1], s[2] / 2; ta, td = a * taper[0], d * taper[1]; sx, sz = shift
        B = [(-a, 0, -d), (a, 0, -d), (a, 0, d), (-a, 0, d)]; T = [(-ta + sx, h, -td + sz), (ta + sx, h, -td + sz), (ta + sx, h, td + sz), (-ta + sx, h, td + sz)]
        lo = mul(col, dark); hi = rgb(col); four = [lo, lo, hi, hi]
        with self.at(c, x, y, z):
            if "f" not in skip: self.quad([B[3], B[2], T[2], T[3]], layer, four)      # +z
            if "k" not in skip: self.quad([B[1], B[0], T[0], T[1]], layer, four)      # -z
            if "r" not in skip: self.quad([B[2], B[1], T[1], T[2]], layer, four)      # +x
            if "l" not in skip: self.quad([B[0], B[3], T[3], T[0]], layer, four)      # -x
            if "t" not in skip: self.quad([T[3], T[2], T[1], T[0]], top or layer, topc or col)
            if "b" not in skip and (c[1] > .3 or x or z): self.quad([B[0], B[1], B[2], B[3]], layer, lo)
    def rod(self, a, b, r0, r1=None, n=6, layer="plain", col="808080", caps=False, smooth=True, vt=None):
        a, b = V(*a), V(*b); r1 = r0 if r1 is None else r1; d = unit(b - a); u = unit(np.cross(d, V(0, 0, 1) if abs(d[2]) < .9 else V(1, 0, 0))); w = np.cross(d, u); t = TILE.get(layer, 2) if vt is None else vt; l = np.linalg.norm(b - a)
        ring = [u * math.cos(k * math.tau / n) + w * math.sin(k * math.tau / n) for k in range(n)]; rep = max(1, round(math.tau * max(r0, r1) / t * 1.0))
        for k in range(n):
            e, f = ring[k], ring[(k + 1) % n]; u0, u1 = k / n * rep, (k + 1) / n * rep
            p = [a + f * r0, a + e * r0, b + e * r1, b + f * r1]; uv = [(u1, 0), (u0, 0), (u0, -l / t), (u1, -l / t)]
            self.quad(p, layer, col, uv, [f, e, e, f] if smooth else None)
            if caps and r1 > 0: self.tri([b, b + f * r1, b + e * r1], [(0, 0), (r1 / t, 0), (0, r1 / t)], layer, col)
            if caps == 2: self.tri([a, a + e * r0, a + f * r0], [(0, 0), (r0 / t, 0), (0, r0 / t)], layer, col)
    def path(self, pts, r0, r1, n=5, layer="bark", col="808080"):
        for i in range(len(pts) - 1): f = lambda k: r0 + (r1 - r0) * k / (len(pts) - 1); self.rod(pts[i], pts[i + 1], f(i), f(i + 1), n, layer, col)
    def lathe(self, prof, n, layer, col, c=(0, 0, 0)):      # prof: [(radius, height), ...] bottom to top
        t = TILE.get(layer, 4)
        for i in range(len(prof) - 1):
            (r0, y0), (r1, y1) = prof[i], prof[i + 1]
            for k in range(n):
                a, b = k * math.tau / n, (k + 1) * math.tau / n; q = lambda r, y, g: V(c[0] + math.cos(g) * r, c[1] + y, c[2] + math.sin(g) * r); s = (y1 - y0, r0 - r1); nn = lambda g: (math.cos(g) * s[0], s[1], math.sin(g) * s[0]); R = max(r0, r1)
                uv = [(b * R / t, -y0 / t), (a * R / t, -y0 / t), (a * R / t, -y1 / t - abs(r1 - r0) / t * .5), (b * R / t, -y1 / t - abs(r1 - r0) / t * .5)]
                self.quad([q(r0, y0, b), q(r0, y0, a), q(r1, y1, a), q(r1, y1, b)], layer, col, uv, [nn(b), nn(a), nn(a), nn(b)] if abs(s[0]) + abs(s[1]) > 1e-6 else None)
    def slab(self, poly, depth, layer, col, axis="z", edge=None):      # a flat outline (counter-clockwise, x/y) given thickness along z (or turned: axis "x")
        import cv2
        f = (lambda q, z: V(q[0], q[1], z)) if axis == "z" else (lambda q, z: V(-z, q[1], q[0])); t = TILE.get(layer, 4)
        for tr in ears(poly):
            self.tri([f(q, depth / 2) for q in tr], [(q[0] / t, -q[1] / t) for q in tr], layer, col); self.tri([f(q, -depth / 2) for q in tr[::-1]], [(q[0] / t, -q[1] / t) for q in tr[::-1]], layer, col)
        for i in range(len(poly)):
            a, b = poly[i], poly[(i + 1) % len(poly)]; self.quad([f(b, depth / 2), f(a, depth / 2), f(a, -depth / 2), f(b, -depth / 2)], layer, edge or mul(col, .8))
    def gable(self, c, s, over, pitch, layer, col, wall="siding", wallc=None, axis="z"):      # a ridge roof sitting on a box of size s at height c[1]; the ridge runs along axis
        a, d = (s[0] / 2, s[2] / 2) if axis == "z" else (s[2] / 2, s[0] / 2); h = a * pitch
        with self.at(c, y=0 if axis == "z" else 90):
            for k in (-1, 1):
                p = [(k * (a + over), -over * pitch, k * (d + over)), (k * (a + over), -over * pitch, -k * (d + over)), (0, h, -k * (d + over)), (0, h, k * (d + over))]; self.quad(p, layer, col); self.quad([(q[0], q[1] - .12, q[2]) for q in p[::-1]], layer, mul(col, .5))
                if wallc: self.tri([(-k * a, 0, k * d), (k * a, 0, k * d), (0, h, k * d)], [(0, 0), (2 * a / 2.4, 0), (a / 2.4, -h / 2.4)], wall, wallc)
    def card(self, c, right, up, layer, col, n=None, uv=(0, 0, 1, 1), dark=1.0, both=False, tint=None, bow=0.0):      # a cut-out standing with the middle of its bottom edge at c
        c, right, up = V(*c), V(*right), V(*up); p = [c - right / 2, c + right / 2, c + right / 2 + up, c - right / 2 + up]; lo = mul(col, dark); hi = rgb(col)
        u0, v0, u1, v1 = uv; N = None if n is None else [unit(n(q)) if callable(n) else n for q in p]
        self.quad(p, layer, [lo, lo, hi, hi], [(u0, v1), (u1, v1), (u1, v0), (u0, v0)], N, tint=tint)
    def rock(self, c, s, layer="rock", col="808080", sub=2, rough=.22, cuts=7, flat=.55, seed=None, sink=.25, top=None):
        """A boulder: a ball cut by planes and roughened. flat = how hard its edges are."""
        r = random.Random(seed if seed is not None else self.r.random()); v, fa = ico(sub); v = v.copy()
        for _ in range(cuts):
            n = unit([r.gauss(0, 1), r.gauss(0, .8), r.gauss(0, 1)]); k = r.uniform(.62, .9); d = v @ n; v -= np.outer(np.maximum(d - k, 0), n)
        ph = np.array([[r.uniform(0, 9) for _ in range(3)] for _ in range(3)])
        for o, f in enumerate((2.1, 4.7, 9.0)): q = np.sin(v * f + ph[o]).sum(1) + np.sin(v[:, [1, 2, 0]] * f * 1.3 + ph[o][::-1]).sum(1); v *= (1 + rough * .16 / (o + 1) * q)[:, None]
        v = v * np.array(s) / 2; v[:, 1] += s[1] * (.5 - sink); self.mesh(v + np.array(c), fa, layer, col, flat, top)
    def mesh(self, v, fa, layer, col, flat=.5, top=None, t=None, cf=None):      # any triangle mesh: normals between flat and smooth, the picture laid on from the side it faces most
        fn = np.cross(v[fa[:, 1]] - v[fa[:, 0]], v[fa[:, 2]] - v[fa[:, 0]]); vn = np.zeros_like(v)
        for k in range(3): np.add.at(vn, fa[:, k], fn)
        vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-9); fl = np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9); fu = fn / fl; t = t or TILE.get(layer, 4); base = rgb(col)
        for i, f in enumerate(fa):
            if fl[i] < 1e-7: continue
            n = fu[i]; ax = int(np.argmax(np.abs(n) * np.array([1, .8, 1]))); g = {0: (2, 1), 1: (0, 2), 2: (0, 1)}[ax]; uv = [(float(v[k][g[0]]) / t, -float(v[k][g[1]]) / t) for k in f]
            c = [base] * 3
            if cf: c = [cf(v[k], n) for k in f]
            elif top: w = max(0, min(1, (n[1] - .45) * 2.5)); c = [tuple(a * (1 - w) + b * w for a, b in zip(base, rgb(top)))] * 3
            self.tri([v[k] for k in f], uv, layer, c, [n * flat + vn[k] * (1 - flat) for k in f])
    # ----- finishing
    def bake(self, rays=40, far=None, ground=True, deep=1.0, leafop=.22):
        global _lib
        if _lib is None:
            if not os.path.exists("/tmp/ao.so"): os.system(f"gcc -O3 -march=native -ffast-math -shared -fPIC {HERE}/ao.c -o /tmp/ao.so -lm")
            _lib = ctypes.CDLL("/tmp/ao.so")
        P = np.array(self.P, np.float32).reshape(-1, 3); N = np.array(self.N, np.float32).reshape(-1, 3); C = np.array(self.C, np.float32).reshape(-1, 3); L = np.repeat(np.array(self.L), 3); F = np.repeat(np.array(self.F), 3)
        size = float(np.linalg.norm(P.max(0) - P.min(0))); far = far or max(.8, size * .3); ao = np.ones(len(P), np.float32); vs = F % 16
        ptr = lambda a: a.ctypes.data_as(ctypes.POINTER(ctypes.c_float))
        for var in (sorted(set(vs.tolist()) - {0}) or [0]):      # each variant shades only itself and what they all share
            on = (vs == var) | (vs == 0); Q = P[on].copy(); key = np.round(np.hstack([Q * 200, N[on] * 20])).astype(np.int64); _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            p = Q[idx].copy(); n = N[on][idx].copy(); T = Q.reshape(-1, 9).copy(); op = np.where(L[on][::3] >= 100, leafop, 1.0).astype(np.float32).copy(); out = np.ones(len(p), np.float32)
            _lib.ao(len(p), ptr(p), ptr(n), len(T), ptr(T), ptr(op), rays, ctypes.c_float(far), int(ground), ptr(out)); ao[on] = out[inv.ravel()]
        self.C = (C * (1 - deep * (1 - np.clip(ao * 1.15 + .1, 0, 1)))[:, None]).reshape(-1, 3, 3).tolist(); return self
    def arrays(self):
        P = np.array(self.P, np.float32).reshape(-1, 3); N = np.array(self.N, np.float32).reshape(-1, 3); C = np.clip(np.array(self.C, np.float32).reshape(-1, 3), 0, 1); U = np.array(self.U, np.float32).reshape(-1, 2)
        T = np.repeat(np.array(self.T, np.float32), 3); L = np.repeat(np.array(self.L, np.float32), 3); F = np.repeat(np.array(self.F, np.float32), 3)
        col = np.round(np.hstack([C, T[:, None]]) * 255).astype(np.uint8)
        key = np.hstack([np.round(P * 500), np.round(N * 60), col, np.round(U * 1000), L[:, None], F[:, None]]).astype(np.int64)
        _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); ix = inv.reshape(-1, 3)[:, [0, 2, 1]].astype(np.uint32)      # Godot's front is clockwise
        return {"p": P[idx], "n": N[idx], "c": col[idx], "u": U[idx], "w": np.column_stack([L[idx], F[idx]]).astype(np.float32), "i": ix}
    def tris(self): return len(self.P)

_ico = {}
def ico(sub):
    if sub not in _ico:
        t = (1 + 5 ** .5) / 2; v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]; v = [unit(p) for p in v]
        f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        for _ in range(sub):
            m = {}; g = []
            def mid(a, b):
                k = (min(a, b), max(a, b))
                if k not in m: m[k] = len(v); v.append(unit(v[a] + v[b]))
                return m[k]
            for a, b, c in f: x, y, z = mid(a, b), mid(b, c), mid(c, a); g += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
            f = g
        _ico[sub] = (np.array(v), np.array(f))
    return _ico[sub]

def ears(poly):      # cuts an outline into triangles
    p = [tuple(map(float, q)) for q in poly]; out = []; cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    if sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p))) < 0: p = p[::-1]
    while len(p) > 3:
        for i in range(len(p)):
            a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
            if cr(a, b, c) <= 1e-9: continue
            if any(cr(a, b, q) >= 0 and cr(b, c, q) >= 0 and cr(c, a, q) >= 0 for q in p if q not in (a, b, c)): continue
            out.append((a, b, c)); p.pop(i); break
        else: break
    out.append(tuple(p[:3])); return out
