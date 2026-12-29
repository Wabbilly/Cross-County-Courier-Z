"""A modelling kit for the trailers: closed, solid pieces whose edges are worn. Metres; y up; z backwards along the road; place 0 = the tow ball, on the ground.
trailers.py builds with it. Every corner holds: place, normal, colour (with the shade of corners baked in), how much of the trailer's paint it takes, its place in the picture,
which square of the sheet (sheet.py; a quarter more: it is metal and rusts) and how worn it is (scripts/trailer.gdshader reads them)."""
import os, sys, json, math, random, ctypes, struct, subprocess
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + "/../scenery_pipeline"); from kit import ears
D = json.load(open(HERE + "/layers.json")); N = 512; TAU = math.tau
LAYER = {n: v[0] for n, v in D["layers"].items()}; TILE = {n: v[1] for n, v in D["layers"].items()}
LINES = {"deck", "bark", "ribbed", "corr", "hide"}      # pictures whose lines run up and down; the others' run across
METAL = {"paint", "ribbed", "rust", "steel", "tread", "trim", "signs", "signs2", "mesh", "corr", "cast"} ; SOFT = {"strap", "strap2", "rope", "gasket", "wire", "tape"}; TIN = {"metal_jerrycan", "metal_jerrycan_green", "barrel_03", "small_lpg_tank"}      # what rusts; the rest only gets dirty
CELL = {n: (lay, (k % 2) * 256, (k // 2) * 256) for lay, l in D["props"].items() for k, n in enumerate(l)}
V = lambda *a: np.array(a, float)
def unit(v): v = np.asarray(v, float); return v / max(1e-12, float(np.linalg.norm(v)))
def rgb(c): return np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]) if isinstance(c, str) else np.asarray(c, float)
def rot(x=0, y=0, z=0):
    x, y, z = map(math.radians, (x, y, z)); cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])

class S:
    """What a piece is made of: a picture (a square of the sheet, a strip of "trim", or a cut-out of "signs", "bits" or "ends"), its colour, how worn it is and how much of the trailer's paint it takes."""
    def __init__(s, name, col="ffffff", wear=.12, tint=0.0, edge=.28, k=1.0, turn=False, rim=None):
        s.name, s.col, s.wear, s.tint, s.edge, s.k, s.turn, s.rim = name, rgb(col), wear, tint, edge, k, turn, rim; s.strip = s.cell = None; s.layer = name
        if name in D["trim"]: s.layer, s.strip = "trim", D["trim"][name]
        elif name in D["signs"]: s.layer, s.cell = "signs", D["signs"][name]
        elif name in D["signs2"]: s.layer, s.cell = "signs2", D["signs2"][name]
        elif name in ("hay", "sack"): lay, x, y = CELL[name]; s.layer, s.cell = lay, (x, y, 256, 256)
        elif name in D["bits"]: s.layer, s.cell = "bits", D["bits"][name]
        elif name.startswith("ends:"): q = int(name[5:]); s.layer, s.cell = "ends", ((q % 4) * 128, (q // 4) * 128, 128, 128)
        elif name.startswith("wheel:"): s.layer, s.cell = "tire", (2 + int(name[6:]) * 256, 242, 252, 252)
        elif name.startswith("lumber:"): s.layer, s.strip = "lumber", (int(name[7:]) % 14 * N / 14, N / 14)
        elif name == "tread_strip": s.layer, s.strip = "tire", (0, 128)
        elif name == "wall_strip": s.layer, s.strip = "tire", (128, 96)
        s.num = LAYER[s.layer] + (.25 if s.layer in METAL and name not in SOFT else 0)
    def __call__(s, **q): a = dict(name=s.name, col=s.col, wear=s.wear, tint=s.tint, edge=s.edge, k=s.k, turn=s.turn, rim=s.rim); a.update(q); return S(**a)
    def uv(s, a, b, A, B, sh):      # a = metres along the lines, b = across them, of a piece A long and B wide
        a, b = np.asarray(a, float), np.asarray(b, float)
        if s.strip: y, h = s.strip; return np.stack([a / (TILE["trim"] if s.layer == "tire" else TILE[s.layer]) / s.k + sh[0], (y + 1 + np.clip(b / max(B, 1e-6), 0, 1) * (h - 2)) / N], -1)
        if s.cell: x, y, w, h = s.cell; return np.stack([(x + 1.5 + np.clip(a / max(A, 1e-6), 0, 1) * (w - 3)) / N, (y + 1.5 + np.clip(b / max(B, 1e-6), 0, 1) * (h - 3)) / N], -1)
        t = TILE[s.layer] * s.k; u, v = a / t + sh[0], b / t + sh[1]; return np.stack([v, u], -1) if s.layer in LINES else np.stack([u, v], -1)

FACES = {"r": (0, 1, (2, -1), (1, 1)), "l": (0, 0, (2, 1), (1, 1)), "t": (1, 1, (0, 1), (2, -1)), "b": (1, 0, (0, 1), (2, 1)), "f": (2, 1, (0, 1), (1, 1)), "k": (2, 0, (0, -1), (1, 1))}      # which way it looks, then its right and its up as seen from outside; f = backwards
_lib = None; _props = None

class Rig:
    def __init__(m, seed=1): m.b = []; m.r = random.Random(seed); m.x = [(np.eye(3), np.zeros(3))]; m.load = 0; m.part = ""
    class _At:
        def __init__(s, m, p, R): s.m, s.p, s.R = m, np.array(p, float), R
        def __enter__(s): R0, p0 = s.m.x[-1]; s.m.x.append((R0 @ s.R, p0 + R0 @ s.p)); return s.m
        def __exit__(s, *a): s.m.x.pop()
    def at(m, p=(0, 0, 0), x=0, y=0, z=0, k=1.0, R=None): return Rig._At(m, p, (rot(x, y, z) if R is None else R) * (np.array(k) if np.ndim(k) else k))
    def mirror(m): return Rig._At(m, (0, 0, 0), np.diag([-1., 1, 1]))      # the other side
    def shift(m): return (m.r.random(), m.r.random())
    # ----- everything ends up here: triangles, corners the way round that faces you
    def add(m, P, U, st, n=None, crease=38, wear=None, col=None, tint=None, lay=None):
        P = np.asarray(P, float).reshape(-1, 3, 3); U = np.asarray(U, float).reshape(-1, 3, 2); R, o = m.x[-1]; q = P @ R.T + o; k = len(q)
        if k == 0: return
        N_ = None if n is None else np.asarray(n, float).reshape(-1, 3, 3) @ np.linalg.inv(R)
        W = np.full((k, 3), st.wear if wear is None else 0.0) if np.ndim(wear) == 0 and wear is None else np.broadcast_to(np.asarray(wear, float), (k, 3)).copy() if np.ndim(wear) != 1 else np.repeat(np.asarray(wear, float)[:, None], 3, 1)
        C = np.broadcast_to(st.col if col is None else np.asarray(col, float), (k, 3, 3)).copy()
        if np.linalg.det(R) < 0: q, U, W, C = q[:, [0, 2, 1]], U[:, [0, 2, 1]], W[:, [0, 2, 1]], C[:, [0, 2, 1]]; N_ = None if N_ is None else N_[:, [0, 2, 1]]
        f = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); L = np.linalg.norm(f, axis=1); ok = L > 1e-9
        if N_ is None: N_ = smooth(q, crease)
        else: N_ = N_ / np.maximum(np.linalg.norm(N_, axis=2, keepdims=True), 1e-12)
        m.b.append(dict(P=q[ok], N=N_[ok], U=U[ok], C=C[ok], W=W[ok], T=np.full(ok.sum(), st.tint if tint is None else tint), L=np.full(ok.sum(), st.num if lay is None else lay), K=np.full(ok.sum(), m.load), S=[m.part] * int(ok.sum())))
    def face(m, p, st, g=(1, 1), n=None, wear=None, turn=None, sh=None, col=None):      # four corners seen from the front: bottom left, bottom right, top right, top left
        p = np.asarray(p, float); turn = st.turn if turn is None else turn; L = (np.linalg.norm(p[1] - p[0]) + np.linalg.norm(p[2] - p[3])) / 2; H = (np.linalg.norm(p[3] - p[0]) + np.linalg.norm(p[2] - p[1])) / 2; sh = sh or m.shift(); gx, gy = g
        s, t = np.meshgrid(np.linspace(0, 1, gx + 1), np.linspace(0, 1, gy + 1)); w = np.stack([(1 - s) * (1 - t), s * (1 - t), s * t, (1 - s) * t], -1); Q = w @ p; uv = st.uv(t * H, s * L, H, L, sh) if turn else st.uv(s * L, (1 - t) * H, L, H, sh)
        nn = None if n is None else w @ np.asarray(n, float); ww = None if wear is None or np.ndim(wear) == 0 else w @ np.asarray(wear, float); idx = [((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)) for j in range(gy) for i in range(gx)]; tri = [(a, b, c) for a, b, c, d in idx] + [(a, c, d) for a, b, c, d in idx]
        pick = lambda A: np.array([[A[q] for q in t3] for t3 in tri]); f = pick(Q); m.add(f, pick(uv), st, flat(f) if nn is None else pick(nn), wear=np.full((len(f), 3), float(wear)) if wear is not None and np.ndim(wear) == 0 else None if ww is None else pick(ww), col=col)
    def solid(m, c, st, bevel=0.0, skip="", grain=None, ends=None, top=None, bottom=None, grid=(1, 1, 1), wear=None, faces=None, low=0.0):
        """A block with eight corners, c[x][y][z]. skip = sides nobody can see (l r b t k f). grain = the way its lines run. ends, top, bottom = other stuff for those sides."""
        c = np.asarray(c, float); at = lambda u: (((c[0] * (1 - u[0]) + c[1] * u[0])[0] * (1 - u[1]) + (c[0] * (1 - u[0]) + c[1] * u[0])[1] * u[1])[0] * (1 - u[2]) + ((c[0] * (1 - u[0]) + c[1] * u[0])[0] * (1 - u[1]) + (c[0] * (1 - u[0]) + c[1] * u[0])[1] * u[1])[1] * u[2])
        size = [np.linalg.norm(c[1].mean((0, 1)) - c[0].mean((0, 1))), np.linalg.norm(c[:, 1].mean((0, 1)) - c[:, 0].mean((0, 1))), np.linalg.norm(c[:, :, 1].mean((0, 1)) - c[:, :, 0].mean((0, 1)))]; grain = int(np.argmax(size)) if grain is None else "xyz".index(grain); have = {(FACES[k][0], FACES[k][1]): k for k in FACES if k not in skip}
        inset = lambda a, s: min(.45, bevel / max(size[a], 1e-6)) if (a, s) in have else 0.0; lim = lambda a, s: 1 - inset(a, 1) if s else inset(a, 0); sh = m.shift(); w0 = st.wear if wear is None else wear; N_ = {}
        for k in have.values():
            a, s, (r, rs), (u, us) = FACES[k]; q = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)): e = [0, 0, 0]; e[a] = s; e[r] = lim(r, i if rs > 0 else 1 - i); e[u] = lim(u, j if us > 0 else 1 - j); q.append(at(e))
            nn = unit(np.cross(q[1] - q[0], q[3] - q[0]) + np.cross(q[3] - q[2], q[1] - q[2])); N_[(a, s)] = nn; mat = (faces or {}).get(k) or (ends if ends is not None and a == grain else top if top is not None and k == "t" else bottom if bottom is not None and k == "b" else st)
            turn = mat.turn if mat.cell else (u == grain or (a == grain and size[u] > size[r])); ww = mat.wear if mat is not st else w0; m.face(q, mat, (grid[r], grid[u]), None, [min(.95, ww + low), min(.95, ww + low), ww, ww] if low and u == 1 else ww, turn, sh if mat is st and not st.cell else None)
        if not bevel: return
        for (a1, s1) in have:
            for (a2, s2) in have:
                if a2 <= a1: continue
                e = 3 - a1 - a2; l0, l1 = lim(e, 0), lim(e, 1); g = grid[e]; nn = [N_[(a1, s1)], N_[(a2, s2)]]
                def pt(k, t): v = [0, 0, 0]; v[a1] = s1 if k == 0 else lim(a1, s1); v[a2] = s2 if k == 1 else lim(a2, s2); v[e] = l0 + (l1 - l0) * t; return at(v)
                q = [pt(0, 0), pt(0, 1), pt(1, 1), pt(1, 0)]; nq = [nn[0], nn[0], nn[1], nn[1]]
                if np.cross(q[1] - q[0], q[3] - q[0]) @ (nn[0] + nn[1]) < 0: q = [q[1], q[0], q[3], q[2]]
                m.face(q, st if not st.cell else S("edge", st.col, .6), (g, 1), nq, min(.95, w0 + st.edge), False)
        for s in np.ndindex(2, 2, 2):
            if all((a, s[a]) in have for a in range(3)):
                q = [at([s[b] if b == a else lim(b, s[b]) for b in range(3)]) for a in range(3)]; nq = [N_[(a, s[a])] for a in range(3)]
                if np.cross(q[1] - q[0], q[2] - q[0]) @ (nq[0] + nq[1] + nq[2]) < 0: q, nq = q[::-1], nq[::-1]
                m.add([q], [[(0, 0), (.005, 0), (0, .005)]], S("edge", st.col), [nq], wear=min(.95, w0 + st.edge + .1))
    def box(m, c, s, st, bevel=0.0, x=0, y=0, z=0, taper=(1, 1), lean=(0, 0), mid=False, **k):      # c = the middle of its foot (mid: of the whole)
        a, h, d = s[0] / 2, s[1], s[2] / 2; y0 = -h / 2 if mid else 0; q = np.zeros((2, 2, 2, 3))
        for i, j, l in np.ndindex(2, 2, 2): ta, td = (taper if j else (1, 1)); sx, sz = (lean if j else (0, 0)); q[i, j, l] = ((2 * i - 1) * a * ta + sx, y0 + h * j, (2 * l - 1) * d * td + sz)
        with m.at(c, x, y, z): m.solid(q, st, bevel, **k)
    def beam(m, a, b, w, h, st, up=(0, 1, 0), bevel=0.0, w1=None, h1=None, **k):      # a bar from a to b
        a, b = np.asarray(a, float), np.asarray(b, float); d = unit(b - a); up = V(0, 0, 1) if abs(d @ np.asarray(up, float)) > .98 else np.asarray(up, float); s = unit(np.cross(up, d)); u = np.cross(d, s); q = np.zeros((2, 2, 2, 3))
        for i, j, l in np.ndindex(2, 2, 2): ww, hh = (w1 or w, h1 or h) if l else (w, h); q[i, j, l] = (b if l else a) + s * (i - .5) * ww + u * (j - .5) * hh
        k.setdefault("grain", "z"); m.solid(q, st, bevel, **k)
    def skin(m, Q, st, wrap=False, crease=40, turn=False, flip=False, wear=None, col=None, sh=None, flat=False, uvs=None):      # a surface over rows of points Q[along][across]; seen from outside "across" goes right when "along" goes up. flat: the picture is laid on from behind (a tank's end); uvs: or place by place
        Q = np.asarray(Q, float); A, B = Q.shape[:2]; R = np.concatenate([Q, Q[:, :1]], 1) if wrap else Q; la = np.r_[0, np.cumsum(np.linalg.norm(np.diff(R, axis=0), axis=2).mean(1))]; lb = np.r_[0, np.cumsum(np.linalg.norm(np.diff(R, axis=1), axis=2).max(0))]
        t = TILE[st.layer] * st.k
        if wrap and not st.strip and not st.cell and lb[-1] > .8 * t: lb = lb * round(lb[-1] / t) * t / lb[-1]
        sh = sh or m.shift(); gb, ga = np.meshgrid(lb, la); uv = st.uv(gb, ga[-1:, :] - ga, lb[-1], la[-1], sh) if turn else st.uv(ga, gb, la[-1], lb[-1], sh); uv = np.stack([R[..., 0] / t + sh[0], -R[..., 1] / t + sh[1]], -1) if flat else uv if uvs is None else np.asarray(uvs, float); W = None if wear is None else np.broadcast_to(np.asarray(wear, float), (A, B)); W = np.concatenate([W, W[:, :1]], 1) if W is not None and wrap else W
        tri = []
        for i in range(A - 1):
            for j in range(R.shape[1] - 1): a, b, c, d = (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j); tri += [(a, b, c), (a, c, d)] if not flip else [(a, c, b), (a, d, c)]
        ix = np.array(tri); get = lambda X: X[ix[..., 0], ix[..., 1]]; C = None if col is None else get(np.concatenate([np.asarray(col, float), np.asarray(col, float)[:, :1]], 1) if wrap else np.asarray(col, float)); m.add(get(R), get(uv), st, None, crease, None if W is None else get(W), C)
    def poly(m, p, st, up=(0, 1, 0), wear=None):      # a flat outline, the way round that faces you; a cut-out fills the frame round it
        p = np.asarray(p, float); c = p.mean(0); n = unit(sum(np.cross(p[i] - c, p[(i + 1) % len(p)] - c) for i in range(len(p)))); up = np.asarray(up, float); up = V(0, 0, -1) if abs(up @ n) > .95 else up; r = unit(np.cross(up, n)); u = np.cross(n, r); a, b = (p - c) @ r, -(p - c) @ u; A, B = np.ptp(a), np.ptp(b); sh = m.shift(); uv = st.uv(a - a.min(), b - b.min(), A, B, sh); k = len(p)
        if k <= 4 or not st.cell: T = [(0, i, i + 1) for i in range(1, k - 1)]; m.add(p[T], uv[T], st, np.broadcast_to(n, (len(T), 3, 3)), wear=wear)
        else: uc = st.uv(-a.min(), -b.min(), A, B, sh); T = [(i, (i + 1) % k) for i in range(k)]; m.add([[c, p[i], p[j]] for i, j in T], [[uc, uv[i], uv[j]] for i, j in T], st, np.broadcast_to(n, (k, 3, 3)), wear=wear)
    def pipe(m, pts, r, st, n=8, caps=True, r1=None, turn=False, end=None, wear=None, crease=50, phase=0.0, oval=1.0, side=None):      # a tube along points; r may be a list
        p = np.asarray(pts, float); k = len(p); rr = np.asarray(r, float) if np.ndim(r) else np.linspace(r, r if r1 is None else r1, k); d = [unit(p[min(i + 1, k - 1)] - p[max(i - 1, 0)]) for i in range(k)]; u = unit(np.cross(d[0], V(0, 1, 0) if abs(d[0][1]) < .9 else V(1, 0, 0))) if side is None else unit(side); rows = []
        for i in range(k):
            u = unit(u - d[i] * (u @ d[i])); w = np.cross(d[i], u); s = 1.0
            if 0 < i < k - 1: s = 1 / max(.5, math.sqrt((1 + unit(p[i] - p[i - 1]) @ unit(p[i + 1] - p[i])) / 2))
            rows.append([p[i] + (u * math.cos(q) * oval + w * math.sin(q)) * rr[i] * (s if k > 2 else 1) for q in [phase + j * TAU / n for j in range(n)]])
        m.skin(rows, st, True, crease, turn, False, wear)
        if caps:
            e = end or (st if not st.cell else S("steel")); m.poly(rows[0][::-1], e) if rr[0] > 1e-6 else None; m.poly(rows[-1], e) if rr[-1] > 1e-6 else None
    def lathe(m, prof, n, st, c=(0, 0, 0), x=0, y=0, z=0, crease=32, turn=True, wear=None, end=None, phase=0.0):      # turned on a wheel: [(radius, height), ...] from the foot up; closed when it starts and ends at 0
        with m.at(c, x, y, z): m.skin([[(math.cos(phase + q * TAU / n) * r, h, -math.sin(phase + q * TAU / n) * r) for q in range(n)] for r, h in prof], st, True, crease, turn, False, wear)
    def plate(m, p, t, st, edge=None, c=(0, 0, 0), x=0, y=0, z=0, back=None, R=None):      # an outline cut from a plate t thick: p in the plane x, y; it faces +z
        p = [tuple(map(float, q)) for q in p]; area = sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p))); p = p if area > 0 else p[::-1]; lo = np.min(p, 0); hi = np.max(p, 0); A, B = hi - lo; sh = m.shift(); T = np.array(ears(p)); uv = lambda q: st.uv(q[..., 0] - lo[0], hi[1] - q[..., 1], A, B, sh) if not st.turn else st.uv(q[..., 1] - lo[1], q[..., 0] - lo[0], B, A, sh)
        with m.at(c, x, y, z, R=R):
            f = np.concatenate([T, np.full(T.shape[:2] + (1,), t / 2)], -1); m.add(f, uv(T), st, flat(f)); g = np.concatenate([T, np.full(T.shape[:2] + (1,), -t / 2)], -1)[:, ::-1]; b = back or st; m.add(g, (uv(T) if back is None else b.uv(T[..., 0], T[..., 1], A, B, sh))[:, ::-1], b, flat(g)); e = edge or S("edge", st.col, min(.9, st.wear + .3), st.tint)
            for i in range(len(p)): a, q = p[i], p[(i + 1) % len(p)]; m.face([(a[0], a[1], -t / 2), (q[0], q[1], -t / 2), (q[0], q[1], t / 2), (a[0], a[1], t / 2)], e, turn=False)
    def sheet(m, p, t, st, back=None, grid=(1, 1), edge=None, wear=None):      # a flat piece of sheet, four corners as for face, with a thickness behind it
        p = np.asarray(p, float); n = unit(np.cross(p[1] - p[0], p[3] - p[0])); q = p - n * t; m.face(p, st, grid, wear=wear); m.face([q[1], q[0], q[3], q[2]], back or (st if not st.cell else S("steel", "8a857a")), grid); e = edge or S("edge", st.col if not st.cell else "9a948a", .5, st.tint)
        for i in range(4): j = (i + 1) % 4; m.face([q[i], q[j], p[j], p[i]], e, (grid[i % 2], 1))
    def cloth(m, Q, t, st, crease=70, turn=False):      # a surface of points as for skin, with a thickness below it: closed all round
        Q = np.asarray(Q, float); du = np.gradient(Q, axis=0); dv = np.gradient(Q, axis=1); n = np.cross(dv, du); n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9); R = Q - n * t; sh = m.shift(); m.skin(Q, st, crease=crease, turn=turn, sh=sh); m.skin(R, st, crease=crease, flip=True, turn=turn, sh=sh)
        for a, b in ((Q[0], R[0]), (R[-1], Q[-1]), (R[:, 0], Q[:, 0]), (Q[:, -1], R[:, -1])): m.skin([b, a], st, crease=crease, turn=True)
    def strap(m, pts, w, st, t=.006, side=(0, 0, 1), wear=None):      # a band laid over things: points on the thing, side = the way it is wide
        p = np.asarray(pts, float); s = unit(side); k = len(p); up = []
        for i in range(k): d = unit(unit(p[min(i + 1, k - 1)] - p[max(i, 0)]) + unit(p[i] - p[max(i - 1, 0)])) if 0 < i < k - 1 else unit(p[min(i + 1, k - 1)] - p[max(i - 1, 0)]); up.append(unit(np.cross(s, d)))
        up = np.array(up); a, b = p + s * w / 2, p - s * w / 2; hi = up * t; m.skin(np.stack([b + hi, a + hi], 1), st, wear=wear); m.skin(np.stack([a, b], 1), st); m.skin(np.stack([a + hi, a], 1), st); m.skin(np.stack([b, b + hi], 1), st)
        for q, z in ((0, 1), (k - 1, 0)): f = [b[q], a[q], a[q] + hi[q], b[q] + hi[q]]; m.face(f if z else f[::-1], st)
    def bolt(m, p, n, r=.012, h=.01, st=None, sides=6):
        n = unit(n); u = unit(np.cross(n, V(0, 1, 0) if abs(n[1]) < .9 else V(1, 0, 0))); w = np.cross(n, u); p = np.asarray(p, float); st = st or S("steel", "8a8478", .5); lo = [p + (u * math.cos(k * TAU / sides) + w * math.sin(k * TAU / sides)) * r for k in range(sides)]; hi = [q + n * h for q in lo]; m.skin([lo, hi], st, True, 20, True); m.poly(hi, st)
    def chain(m, pts, sag=0.0, st=None, link=.08, r=.0115):      # links along a path, every other one on edge; between two points it may hang
        st = st or S("steel", "a39d92", .35); p = np.asarray(pts, float)
        if sag: t = np.linspace(0, 1, 9)[:, None]; p = p[0] + (p[-1] - p[0]) * t - V(0, 1, 0) * sag * 4 * t * (1 - t)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; k = max(2, round(L[-1] / (link * .74))); f = lambda t: V(*[np.interp(t * L[-1], L, p[:, q]) for q in range(3)])
        for i in range(k): a, b = f(i / k), f((i + 1) / k); c = (a + b) / 2; d = unit(b - a) * link / 2; m.beam(c - d, c + d, *((link * .62, r * 1.7) if i % 2 else (r * 1.7, link * .62)), st)
    def prop(m, name, p=(0, 0, 0), x=0, y=0, z=0, k=1.0, col="ffffff", wear=0.0, tint=0.0):      # one of props.npz, its foot at p
        global _props
        if _props is None: _props = np.load(HERE + "/props.npz", allow_pickle=False)
        P, N_, U = (_props[f"{name}.{q}"].astype(float) for q in "PNU"); lay = CELL[name][0]
        with m.at(p, x, y, z, k): m.add(P, U, S(lay, col, wear, tint), N_, lay=LAYER[lay] + .25 * (name in TIN))
    def shape(m, name, st, p=(0, 0, 0), x=0, y=0, z=0, k=1.0, wear=None, parts=None):
        """A shape of props.npz that has no picture of its own: the stuff is laid on from the side each triangle faces. parts: {what a hulk's piece is called or made of: stuff, or None to leave it out}."""
        global _props
        if _props is None: _props = np.load(HERE + "/props.npz", allow_pickle=False)
        P, N_ = _props[name + ".P"].astype(float), _props[name + ".N"].astype(float); T = _props[name + ".T"] if name + ".T" in _props else np.zeros(len(P), int); names = [str(q) for q in _props[name + ".names"]] if name + ".T" in _props else [""]; sh = m.shift()
        with m.at(p, x, y, z, k):
            for i, n in enumerate(names):
                mat = st
                for key, v in (parts or {}).items():
                    if key in n.split("|") or n == key: mat = v
                on = np.flatnonzero(T == i)
                if mat is None or not len(on): continue
                q, f = P[on], flat(P[on])[:, 0]; ax = np.argmax(np.abs(f) * np.array([1.0, .9, 1.0]), 1); a = np.where((ax == 0)[:, None], q[..., 2], q[..., 0]); b = np.where((ax == 1)[:, None], q[..., 2], -q[..., 1]); uv = mat.uv(*((b, a) if mat.layer in LINES else (a, b)), 1, 1, sh) if not mat.cell else mat.uv((a - a.min()), (b - b.min()), np.ptp(a), np.ptp(b), sh); m.add(q, uv, mat, N_[on], wear=wear)
    # ----- finishing
    def only(m, load): m.b = [b for b in m.b if len(b["K"]) and b["K"][0] in (0, load)]
    def join(m): m.a = {k: np.concatenate([b[k] for b in m.b]) for k in "PNUCWTLK"}; m.a["S"] = sum([b["S"] for b in m.b], []); return m.a
    def bake(m, rays=40, far=1.1, deep=.95, cull=True, lift=.06, tell=False, fine=False):
        """The shade of corners. Not taken at the corners, which often stick in something, but all over each piece, and then the corners that come closest to it. Triangles nobody can see go."""
        from scipy.sparse import coo_matrix, identity; from scipy.sparse.linalg import cg
        a = m.join(); loads = sorted(set(a["K"].tolist()) - {0}) or [0]; n = len(a["P"]); back = {}; shade = np.zeros((n, 3)); times = np.zeros(n); open_ = np.zeros(n); lib = rays_lib(); rnd = np.random.RandomState(1)
        for v in loads:
            on = np.flatnonzero((a["K"] == v) | (a["K"] == 0)); P, N_ = a["P"][on], a["N"][on]; heap(lib, P); area = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1) / 2; cnt = np.clip(np.ceil(area / .006), 3, 26).astype(int); own = np.repeat(np.arange(len(P)), cnt); s = np.sqrt(rnd.rand(len(own))); t = rnd.rand(len(own)); B = np.stack([1 - s, s * (1 - t), s * t], -1)
            p = (P[own] * B[..., None]).sum(1); q = (N_[own] * B[..., None]).sum(1); q /= np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-9); fn = flat(P)[:, 0][own]; got = cast(lib, "light", p, q, rays, far); out = cast(lib, "seen", p, fn, 260 if fine else 90); sum_ = np.zeros(len(P)); np.maximum.at(sum_, own, out); open_[on] = np.maximum(open_[on], sum_)
            if cull:      # and what a camera anywhere sees; what one sees from behind (the skin of a car's wing, over its wheel) gets a dark inside there
                for o, d, _ in cameras(P, 700 if fine else 90, 280 if fine else 180, rnd): h, b, _ = first(lib, np.broadcast_to(o, d.shape), d); ok = h >= 0; open_[on[np.unique(h[ok & (b <= 0)])]] = 1; g = on[np.unique(h[ok & (b > 0)])]; open_[g] = 1; back.update({int(q): v if back.get(int(q), v) == v else 0 for q in g})
            key = np.round(np.hstack([P.reshape(-1, 3) * 2000, N_.reshape(-1, 3) * 24, np.repeat(a["K"][on], 3)[:, None]])).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1, 3); k = inv.max() + 1; w = np.sqrt(area[own] / cnt[own]); M_ = coo_matrix(((B * w[:, None]).ravel(), (np.repeat(np.arange(len(own)), 3), inv[own].ravel())), (len(own), k)).tocsr(); base = np.zeros(k); hit = np.zeros(k); np.add.at(base, inv[own].ravel(), np.repeat(got, 3)); np.add.at(hit, inv[own].ravel(), 1); base /= np.maximum(hit, 1); dg = np.asarray(M_.multiply(M_).sum(0)).ravel(); lam = .12 * dg + 1e-7
            from scipy.sparse import diags
            x, _ = cg(M_.T @ M_ + diags(lam), M_.T @ (got * w) + lam * base, x0=base, maxiter=120); shade[on] += np.clip(x, 0, 1)[inv]; times[on] += 1
        shade /= np.maximum(times, 1)[:, None]; dim = 1 - deep * (1 - np.clip(shade * (1 + lift) + lift, 0, 1)); a["C"] = np.clip(a["C"] * dim[..., None], 0, 1); m.keep = open_ > 0
        if cull:
            if tell: print("   %d triangles, %d never seen, %d seen from behind" % (n, int((~m.keep).sum()), len(back)))
            b = np.array(sorted(back), int); twin = {k: a[k][b] for k in "PNUCWTLK"}; ts = [a["S"][i] for i in b]
            for k in "PNUCWTLK": a[k] = a[k][m.keep]
            a["S"] = [s for s, k in zip(a["S"], m.keep) if k]
            if len(b): twin = {k: v[:, ::-1] if k in "PNUCW" else v for k, v in twin.items()}; twin["N"] = -twin["N"]; twin["C"] = twin["C"] * .4; twin["K"] = np.array([back[int(i)] for i in b]); a.update({k: np.concatenate([a[k], twin[k]]) for k in "PNUCWTLK"}); a["S"] = a["S"] + ts
        return m
    def arrays(m):
        a = m.a; P, N_, U = a["P"].reshape(-1, 3), a["N"].reshape(-1, 3), a["U"].reshape(-1, 2); col = np.round(np.hstack([a["C"].reshape(-1, 3), np.repeat(a["T"], 3)[:, None]]) * 255).astype(np.uint8); K = np.clip(np.round(a["W"].reshape(-1), 2), 0, .95); L = np.repeat(a["L"], 3)
        key = np.hstack([np.round(P * 4000), np.round(N_ * 80), col, np.round(U * 4000), np.round(L * 4)[:, None], np.round(K * 100)[:, None]]).astype(np.int64); _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); ix = inv.reshape(-1, 3)[:, [0, 2, 1]].astype(np.uint32)      # (Godot's front is clockwise)
        return {"p": P[idx].astype(np.float32), "n": N_[idx].astype(np.float32), "u": U[idx].astype(np.float32), "w": np.column_stack([L[idx], K[idx]]).astype(np.float32), "c": col[idx], "i": ix}
    def save(m, path):      # the way pack_models.gd reads it
        a = m.arrays(); f = open(path, "wb"); f.write(struct.pack("<2I", len(a["p"]), a["i"].size)); [f.write(a[k].tobytes()) for k in ("p", "n", "u", "w", "c", "i")]; f.close(); lo, hi = a["p"].min(0), a["p"].max(0)
        return {"tris": int(a["i"].size // 3), "verts": len(a["p"]), "lo": [round(float(v), 2) for v in lo], "hi": [round(float(v), 2) for v in hi]}
    def holes(m, load=0, size=150):
        """Looks at it from all round, and says how much of what one sees is a face from behind: nothing, if it is solid. Gives (share, {piece: points})."""
        a = m.a; on = np.flatnonzero((a["K"] == load) | (a["K"] == 0)); P = a["P"][on]; lib = rays_lib(); heap(lib, P); seen = 0; bad = {}; where = {}
        for o, q, _ in cameras(P, 80, size, np.random.RandomState(77)):
            hit, back, dist = first(lib, np.broadcast_to(o, q.shape), q); ok = hit >= 0; seen += ok.sum(); b = ok & (back > 0)
            for i in np.flatnonzero(b): n = a["S"][on[hit[i]]]; bad[n] = bad.get(n, 0) + 1; where.setdefault(n, (o.round(1).tolist(), (o + q[i] * dist[i]).round(2).tolist()))
        return sum(bad.values()) / max(1, seen), {k: (v, *where[k]) for k, v in sorted(bad.items(), key=lambda q: -q[1])}

def cameras(P, n, size, rnd):      # n places round a model a camera may be at, with the rays of a small picture from each; every other one behind and above it, where the player looks from
    lo, hi = P.reshape(-1, 3).min(0), P.reshape(-1, 3).max(0); mid = (lo + hi) / 2; far = max(3.0, float(np.linalg.norm(hi - lo)) * 1.05)
    for k in range(n):
        if k % 2 and hi[2] - lo[2] > 5: g = rnd.uniform(-.75, .75); h = rnd.uniform(1.6, 8.5); R = rnd.uniform(5.5, 12); w = .30
        else: g = k * 2.39996 + rnd.rand(); h = (.22, .6, 1.3, 2.2, 3.4, 5.0, 7.5)[(k // 2) % 7] * (.8 + .4 * rnd.rand()); R = max(1.2, math.sqrt(max(0, far * far - h * h)) * (.75 + .4 * rnd.rand())); w = .42
        o = V(mid[0] + math.sin(g) * R, h, mid[2] + math.cos(g) * R); t = mid + (hi - lo) * (rnd.rand(3) - .5) * .5; d = unit(t - o); r = unit(np.cross(d, V(0, 1, 0))); u = np.cross(r, d); s, v = np.meshgrid(np.linspace(-w, w, size) + rnd.rand() * w / size, np.linspace(-w, w, size) + rnd.rand() * w / size); q = (d + s[..., None] * r + v[..., None] * u).reshape(-1, 3); yield o, q / np.linalg.norm(q, axis=1, keepdims=True), mid
def bend(pts, n=4):      # a soft line through points: a hose, a cable
    p = np.asarray(pts, float); q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]]); out = []
    for i in range(1, len(q) - 2):
        for t in np.arange(n) / n: a, b, c, d = q[i - 1:i + 3]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [p[-1]])
def flat(P): f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); f = f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12); return np.repeat(f[:, None], 3, 1)
def smooth(P, crease):      # normals shared where the surface is round, not over an edge
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); L = np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12); own = np.repeat(f / L, 3, 0)
    if crease <= 0 or len(P) < 2: return own.reshape(-1, 3, 3)
    e = lambda a, b: P[:, a] - P[:, b]; ang = np.stack([np.arccos(np.clip((e((i + 1) % 3, i) * e((i + 2) % 3, i)).sum(1) / np.maximum(np.linalg.norm(e((i + 1) % 3, i), axis=1) * np.linalg.norm(e((i + 2) % 3, i), axis=1), 1e-12), -1, 1)) for i in range(3)], 1).reshape(-1); key = np.round(P.reshape(-1, 3) * 5000).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1); order = np.argsort(inv, kind="stable"); st = np.flatnonzero(np.r_[True, np.diff(inv[order]) > 0]); en = np.r_[st[1:], len(order)]; c = math.cos(math.radians(crease)); out = own.copy()
    for a, b in zip(st, en):
        if b - a < 2: continue
        g = order[a:b]; q = ((own[g] @ own[g].T > c) * ang[g]) @ own[g]; out[g] = q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-12)
    return out.reshape(-1, 3, 3)
def rays_lib():
    global _lib
    if _lib is None:
        so = "/tmp/trailer_rays_%d.so" % os.getuid()
        if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(HERE + "/rays.c"): subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", HERE + "/rays.c", "-o", so, "-lm"])
        _lib = ctypes.CDLL(so)
    return _lib
_p = lambda a: a.ctypes.data_as(ctypes.c_void_p); _c = lambda a: np.ascontiguousarray(a, np.float32)
def heap(lib, P): t = _c(P.reshape(-1, 9)); lib.heap(len(t), _p(t))
def cast(lib, how, p, n, rays, far=None):
    p, n = _c(p), _c(n); out = np.zeros(len(p), np.float32)
    lib.light(len(p), _p(p), _p(n), rays, ctypes.c_float(far), 1, _p(out)) if how == "light" else lib.seen(len(p), _p(p), _p(n), rays, _p(out)); return out
def first(lib, o, d): o, d = _c(o), _c(d); h = np.zeros(len(o), np.int32); b = np.zeros(len(o), np.float32); s = np.zeros(len(o), np.float32); lib.look(len(o), _p(o), _p(d), _p(h), _p(b), _p(s)); return h, b, s
