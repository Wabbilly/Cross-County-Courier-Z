#!/usr/bin/env python3
"""Step 2 of 2: turns the raw vehicles from export_enemies.js into the files the game ships.

  python3 optimize_enemies.py <raw dir> <assets/enemies> [id ...]

What it does:
  * One shared picture (enemy_atlas.png, with its shine in enemy_orm.png) and one shared paint material for every enemy. Plain
    colours and tints are vertex colours. Glass, mud and soot use the same picture on a see-through twin; mesh screens on a cut-out one.
  * Merges whatever rides together into one mesh, a "look", per damage state: Look_<part>_OK, _Damaged, _Wrecked. Only what moves by
    itself (wheels, fork, gun, crew pieces, glass panes) stays apart.
  * Keeps every part that can break off as its own loose mesh too (Loose_<part>), hidden until the state in which it drops.
  * Throws away what nobody can see (an engine under a shut hood), then simplifies to a triangle budget.
  * Merges a seated person's pelvis and legs into one piece (Crew_X_Seated); the loose ones are there, hidden, for a ragdoll.
  * Makes a one-mesh far version (Far, Far_Wrecked).
  * Keeps every named node of the page, with its name, parent and place, so enemies_rig.json means the same as before.
The looks are switched through the rig's "glass" list, which the game already follows state by state.
Needs numpy, scipy, Pillow, meshoptimizer and embreex.
"""
import ctypes, json, os, struct, sys, zlib
import numpy as np
import meshoptimizer as mo
from meshoptimizer._loader import lib as _lib
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh

RAW, OUT = sys.argv[1:3]
ONLY = sys.argv[3:]

# ---------------------------------------------------------------- tuning
FILES = {"technical": "raider_technical.glb", "buggy": "raider_buggy.glb", "van": "raider_van.glb", "boat": "raider_boat.glb", "flatbed": "raider_flatbed.glb", "bike": "raider_bike.glb", "bike_smg": "raider_bike_smg.glb", "props": "raider_props.glb", "rammer": "rammer.glb",
         "boss": "boss_hauler.glb", "foot_a": "raider_foot_a.glb", "foot_b": "raider_foot_b.glb"}
BUDGET = {"technical": 16000, "buggy": 15800, "van": 15800, "boat": 15800, "flatbed": 17500, "bike": 6900, "bike_smg": 6900, "props": 1300, "rammer": 15000, "boss": 28000, "foot_a": 2500, "foot_b": 2500}      # triangles on screen when OK
FAR = {"technical": 900, "buggy": 900, "van": 900, "boat": 900, "flatbed": 1000, "bike": 600, "bike_smg": 600, "rammer": 1000, "boss": 1400, "foot_a": 220, "foot_b": 220}             # triangles of the far version
APART = {"props"}           # files that are not vehicles: no rig entry, no far version
FAR_BOSS = 60.0            # the same for anything with a trailer
FAR_AT = 42.0              # metres from the camera where the far version takes over (post_import.gd reads it from the rig)
ERR = 0.0025               # simplification error in metres at scale 1; a search scales it to meet BUDGET
ERR_MAX = 0.02
CREASE = 62.0              # edges flatter than this are shaded smooth (a six-sided arm still looks round)
HAND_LEN = 0.085           # as in scripts/limb_ik.gd

# ---------------------------------------------------------------- the shared picture: where each texture sits (x, y, size, metres one tile covers, metal, rough)
ATLAS = 1024
PAD = 8
CELLS = {
    "worn":    (0,   0,   512, 2.0, 0.12, 0.81), "prust":   (512, 0,   256, 1.0, 0.42, 0.79), "rust":  (768, 0,   256, 1.0, 0.20, 0.95),
    "olive":   (512, 256, 256, 0.8, 0.20, 0.82), "crack":   (768, 256, 256, 1.0, 0.0,  0.5),  "grid":  (0,   512, 256, 1.0, 0.5,  0.8),
    "soot":    (256, 512, 128, 1.0, 0.0,  1.0),  "mud":     (384, 512, 128, 1.0, 0.0,  1.0),  "wood":  (512, 512, 128, 0.5, 0.0,  0.9),
    "burlap":  (640, 512, 128, 0.4, 0.0,  0.97), "brushed": (768, 512, 128, 0.5, 0.5,  0.62), "pit":   (896, 512, 128, 0.4, 0.6,  0.55),
    "dirt":    (256, 640, 128, 1.0, 0.0,  0.28), "oil":     (384, 640, 128, 1.0, 0.3,  0.12),
    "corr":    (512, 640, 256, 2.6, 0.20, 0.82), "hazard":  (768, 640, 128, 0.9, 0.15, 0.75), "mark":    (768, 768, 256, 1.0, 0.0,  0.95),
}
CELL_OF = {"cream": "worn", "tan": "worn", "oxide": "worn", "mustard": "worn", "dblue": "worn", "signY": "worn", "duney": "worn", "mint": "worn", "milk": "worn", "sea": "worn", "cone": "worn", "pink": "worn", "helmet": "worn", "rust": "rust", "prust": "prust", "plow": "prust",
           "brushed": "brushed", "olive": "olive", "alu": "pit", "wheel": "pit", "wood": "wood", "burlap": "burlap", "glass": "dirt", "lens": "dirt", "grid": "grid", "mud": "mud", "soot": "soot", "crack": "crack", "oil": "oil",
           "coal": "worn", "box": "corr", "boxD": "corr", "hazard": "hazard", "mark": "mark"}
SWATCH = (0, 1008, 16)     # a row of plain white squares along the bottom, one per (metal, rough) pair
M_STEPS, R_STEPS = [0.0, 0.25, 0.5, 0.8], [0.3, 0.45, 0.6, 0.75, 0.9]
BLEND = {"glass", "mud", "soot", "crack", "oil", "mark"}
CUT = {"grid"}
FLAT_QUAD = {"glass", "mud", "soot", "crack", "grid", "oil", "mark"}      # these keep the page's own texture coordinates
OPEN_SIDED = {"alu"}       # drawn from both sides in the page: open shapes get an inside face
MATS = ["enemy", "enemy_blend", "enemy_cut", "enemy_burnt", "enemy_flash"]

def srgb(c):
    c = np.clip(np.asarray(c, np.float64), 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)
def linear(c):
    c = np.asarray(c, np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

def swatch(metal, rough):
    i = min(range(4), key=lambda k: abs(M_STEPS[k] - metal)) * 5 + min(range(5), key=lambda k: abs(R_STEPS[k] - rough))
    return (SWATCH[0] + i * SWATCH[2] + SWATCH[2] / 2) / ATLAS, (SWATCH[1] + SWATCH[2] / 2) / ATLAS

CELL_AVG = {}
def build_atlas(tex_dir):
    im = Image.new("RGBA", (ATLAS, ATLAS), (255, 255, 255, 255)); orm = np.zeros((ATLAS // 4, ATLAS // 4, 3), np.uint8); orm[:] = (255, 204, 0)
    for cell, (x, y, s, _, metal, rough) in CELLS.items():
        src = next((m for m, c in CELL_OF.items() if c == cell and os.path.exists(os.path.join(tex_dir, m + ".png"))), None)
        if src is None: continue
        t = Image.open(os.path.join(tex_dir, src + ".png")).convert("RGBA")
        if cell == "grid":      # the page repeats a small square; here the cell holds 11 by 11 of them
            n = 11; w = (s - 2 * PAD) // n; small = t.resize((w, w), Image.NEAREST); t = Image.new("RGBA", (w * n, w * n))
            for i in range(n):
                for j in range(n): t.paste(small, (i * w, j * w))
        size = (s - 2 * PAD, s - 2 * PAD); a = np.asarray(t, np.float64); hole = a[..., 3] < 8      # fill clear pixels with the picture's own colour first, so edges do not go dark
        if hole.any(): a = a.copy(); a[hole, :3] = a[~hole][:, :3].mean(0); t = Image.fromarray(a.astype(np.uint8))
        t = Image.merge("RGBA", (*t.convert("RGB").resize(size, Image.BICUBIC).split(), t.getchannel("A").resize(size, Image.NEAREST if cell == "grid" else Image.BICUBIC)))
        a = np.asarray(t, np.float64) / 255
        CELL_AVG[cell] = linear(a[..., :3]).reshape(-1, 3).mean(0)
        a = np.pad(np.asarray(t), ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")      # edges run on into the gutter so small mip levels do not bleed
        im.paste(Image.fromarray(a), (x, y))
        orm[y // 4:(y + s) // 4, x // 4:(x + s) // 4] = (255, round(rough * 255), round(metal * 255))
    for i in range(20):
        x = SWATCH[0] + i * SWATCH[2]
        orm[SWATCH[1] // 4:, x // 4:(x + SWATCH[2]) // 4] = (255, round(R_STEPS[i % 5] * 255), round(M_STEPS[i // 5] * 255))
    im.save(os.path.join(OUT, "enemy_atlas.png"), optimize=True)
    Image.fromarray(orm).save(os.path.join(OUT, "enemy_orm.png"), optimize=True)
    Image.open(os.path.join(tex_dir, "char.png")).convert("RGB").save(os.path.join(OUT, "enemy_burnt.png"), optimize=True)

# ---------------------------------------------------------------- small matrix helpers
def trs(t, q, s):
    x, y, z, w = q; m = np.eye(4)
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(s)
    m[:3, 3] = t; return m
def euler_xyz(r):
    (a, b, c), (d, e, f) = np.cos(r), np.sin(r)
    X = np.array([[1, 0, 0], [0, a, -d], [0, d, a]]); Y = np.array([[b, 0, e], [0, 1, 0], [-e, 0, b]]); Z = np.array([[c, -f, 0], [f, c, 0], [0, 0, 1]])
    m = np.eye(4); m[:3, :3] = X @ Y @ Z; return m

# ---------------------------------------------------------------- geometry
_u32p, _f32p = ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_float)
_simp = _lib.meshopt_simplify
_simp.restype = ctypes.c_size_t
_simp.argtypes = [_u32p, _u32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_float, ctypes.c_uint, _f32p]
_simpa = _lib.meshopt_simplifyWithAttributes
_simpa.restype = ctypes.c_size_t
_simpa.argtypes = [_u32p, _u32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.c_size_t, _f32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_ubyte), ctypes.c_size_t, ctypes.c_float, ctypes.c_uint, _f32p]

def weld(P, grain=20000):
    _, first, inv = np.unique(np.round(P * grain).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    idx = inv.reshape(-1, 3); ok = (idx[:, 0] != idx[:, 1]) & (idx[:, 1] != idx[:, 2]) & (idx[:, 0] != idx[:, 2])
    return P[first], idx[ok], ok

def simplify(Pw, tri, err, prune=True):
    if len(tri) <= 12 or err <= 0: return tri
    V = np.ascontiguousarray(Pw, np.float32); idx = np.ascontiguousarray(tri.reshape(-1), np.uint32); dest = np.zeros(len(idx), np.uint32)
    n = _simp(dest.ctypes.data_as(_u32p), idx.ctypes.data_as(_u32p), len(idx), V.ctypes.data_as(_f32p), len(V), 12, 0, float(err), mo.SIMPLIFY_ERROR_ABSOLUTE | (mo.SIMPLIFY_PRUNE if prune else 0), None)
    t = dest[:n].reshape(-1, 3).astype(np.int64)
    return t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]

def simplify_pieces(Pw, tri, err):
    """Simplifies each loose piece by itself. Long thin ones (rods, spokes, bars) are only allowed a share of their thickness, or they vanish."""
    comp = components(tri, len(Pw)); out = []; rest = np.ones(len(tri), bool)
    for c in range(comp.max() + 1):
        k = comp == c; V = Pw[np.unique(tri[k])]; V = V - V.mean(0)
        e = np.sort(np.ptp(V @ np.linalg.svd(V, full_matrices=False)[2].T, axis=0))[::-1] if len(V) > 2 else np.zeros(3)
        if e[0] > 5 * e[1]: rest[k] = False; out.append(simplify(Pw, tri[k], min(err, 0.28 * e[1]), False))
    if rest.any(): out.append(simplify(Pw, tri[rest], err))
    return np.concatenate(out)

def crease_normals(P, tri, deg=CREASE):
    fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]]); area = np.linalg.norm(fn, axis=1); ok = area > 1e-12
    tri, fn, area = tri[ok], fn[ok], area[ok]; unit = fn / area[:, None]
    by = [[] for _ in range(len(P))]
    for f, t in enumerate(tri):
        for v in t: by[v].append(f)
    ct = np.cos(np.radians(deg)); out = np.zeros((len(tri), 3, 3))
    for f, t in enumerate(tri):
        for k, v in enumerate(t):
            n = np.array(by[v]); n = n[unit[n] @ unit[f] >= ct]; s = fn[n].sum(0); L = np.linalg.norm(s); out[f, k] = s / L if L > 1e-12 else unit[f]
    return tri, out, unit

def components(tri, n, same=None):
    """Groups of triangles that share a corner (and, if given, the same label)."""
    v = tri if same is None else tri + n * same[:, None]
    _, v = np.unique(v, return_inverse=True); v = v.reshape(-1, 3); m = v.max() + 1 if len(v) else 0
    g = coo_matrix((np.ones(len(v) * 2), (np.concatenate([v[:, 0], v[:, 0]]), np.concatenate([v[:, 1], v[:, 2]]))), (m, m))
    return connected_components(g, False)[1][v[:, 0]] if len(v) else np.zeros(0, int)

class Part:
    """Finished triangles for one mesh, per material: corners' place, normal, texture place, colour."""
    def __init__(self): self.s = {}
    def put(self, mat, P, N, UV, C): self.s.setdefault(mat, []).append((P.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2), C.reshape(-1, 4)))
    def tris(self): return sum(len(p[0]) for l in self.s.values() for p in l) // 3
    def merged(self): return {m: tuple(np.concatenate([p[i] for p in l]) for i in range(4)) for m, l in self.s.items()}

def finish(part, mats, mname, P, N0, UV0, err, seed, xf=None):
    """One source mesh (triangle soup in the target's space) simplified, given normals, texture places and colours, and added to part."""
    m = mats[mname]; cell = CELL_OF.get(mname); rng = np.random.default_rng(seed)
    col = np.array(m["color"][:3]) + (np.array(m["emissive"]) * 1.6 if mname in ("lens", "tail", "amber", "hot") else 0)
    rgba = np.concatenate([srgb(col), [m["opacity"] if mname in BLEND else 1.0]])
    if mname == "flash": part.put("enemy_flash", P, N0, np.full((len(P), 2), 0.5), np.tile([1, 1, 1, 1.0], (len(P), 1))); return
    if mname == "char": part.put("enemy_burnt", P, N0, UV0, np.ones((len(P), 4))); return
    target = "enemy_blend" if mname in BLEND else "enemy_cut" if mname in CUT else "enemy"
    if mname in FLAT_QUAD:
        x, y, s = CELLS[cell][:3]; inner = s - 2 * PAD
        if mname == "grid": inner = (inner // 11) * 11 * inner / ((inner // 11) * 11)
        uv = np.clip(UV0, 0, 1); uv = np.stack([(x + PAD + uv[:, 0] * inner) / ATLAS, (y + PAD + (1 - uv[:, 1]) * inner) / ATLAS], 1)
        part.put(target, P, N0, uv, np.tile(rgba, (len(P), 1))); return
    Pw, tri, _ = weld(P)
    if len(tri) == 0: return
    tri = simplify_pieces(Pw, tri, err)
    if len(tri) == 0: return
    tri, N, unit = crease_normals(Pw, tri)
    if len(tri) == 0: return
    Pc = Pw[tri]
    if cell is None:
        u, v = swatch(m["metal"], m["rough"]); uv = np.tile([u, v], (len(tri), 3, 1)).astype(float)
    else:      # project along the axis each face looks down, then slide every connected piece to a spot inside the cell
        x, y, s, metres = CELLS[cell][:4]; ax = np.abs(unit).argmax(1); uv = np.zeros((len(tri), 3, 2))
        for a, (i, j) in enumerate(((2, 1), (0, 2), (0, 1))): uv[ax == a] = Pc[ax == a][:, :, [i, j]]
        uv /= metres; comp = components(tri, len(Pw), ax)
        for c in range(comp.max() + 1):
            k = comp == c; lo = uv[k].reshape(-1, 2).min(0); hi = uv[k].reshape(-1, 2).max(0); ext = hi - lo; f = 1 / max(1.0, ext.max())
            uv[k] = (uv[k] - lo) * f + rng.random(2) * (1 - ext * f)
        inner = s - 2 * PAD; uv = np.stack([(x + PAD + uv[..., 0] * inner) / ATLAS, (y + PAD + (1 - uv[..., 1]) * inner) / ATLAS], -1)
    part.put(target, Pc, N, uv, np.tile(rgba, (len(tri) * 3, 1)))

_rng = np.random.default_rng(5)
DIRS = _rng.normal(size=(72, 3)); DIRS /= np.linalg.norm(DIRS, axis=1, keepdims=True)
def seen_from_outside(T, extra=None):
    """Which triangles can be seen from anywhere outside, with everything in T and extra solid."""
    allT = np.concatenate([T, extra]) if extra is not None and len(extra) else T
    sc = EmbreeScene(); TriangleMesh(sc, allT.astype(np.float32))
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); L = np.linalg.norm(n, axis=1, keepdims=True); n = n / np.maximum(L, 1e-12); vis = np.zeros(len(T), bool)
    rng = np.random.default_rng(3); fixed = [(1 / 3, 1 / 3, 1 / 3), (.9, .05, .05), (.05, .9, .05), (.05, .05, .9), (.47, .47, .06), (.06, .47, .47), (.47, .06, .47)]
    for r in range(48):      # big faces get more looks than small ones, so a corner that peeks out is not missed
        todo = np.flatnonzero(~vis & ((r < len(fixed)) | (L[:, 0] > 0.004 * (r - len(fixed)))))
        if len(todo) == 0: continue
        w = np.tile(fixed[r], (len(todo), 1)) if r < len(fixed) else rng.dirichlet((1, 1, 1), len(todo))
        c = (T[todo] * w[:, :, None]).sum(1)
        for d in DIRS:
            f = np.einsum("ij,j->i", n[todo], d); k = np.flatnonzero((f > 0.02) & ~vis[todo])
            if len(k) == 0: continue
            o = (c[k] + n[todo][k] * 0.0015).astype(np.float32); hit = sc.run(o, np.tile(d.astype(np.float32), (len(k), 1)))
            vis[todo[k[hit < 0]]] = True
    return vis

# ---------------------------------------------------------------- a vehicle
class Node:
    def __init__(s, name, parent, M, hidden=False): s.name, s.parent, s.M, s.hidden, s.part = name, parent, M, hidden, None

class Vehicle:
    def __init__(s, vid):
        d = json.load(open(os.path.join(RAW, vid + ".json"))); s.id, s.tree, s.meta, s.mats = vid, d["tree"], d["meta"], d["mats"]; s.bin = np.fromfile(os.path.join(RAW, vid + ".bin"), np.float32)
        t, me = s.tree, s.meta; s.ix = {n["n"]: i for i, n in enumerate(t) if n["n"]}
        s.sag = {x["node"]: euler_xyz(np.array(x["rotation"], float)) for x in me["sag_when_damaged"]}
        s.at = {b["node"]: {"damaged": 1, "wrecked": 2, "never": 9}[b["at"]] for b in me["breakables"]}
        s.ok = {x["ok"]: x["dented"] for x in me["dents"]}; s.dented = set(s.ok.values()); s.over = set(me["overlays_when_damaged"])
        s.loc = [trs(n["t"], n["q"], n["s"]) for n in t]
        s.world = [s.worlds(l) for l in range(3)]
        s.limb = {n: (c, l, k) for c in me["crew"] for l in c["limbs"] for k, n in enumerate(l["nodes"])}
        s.people = {c["node"]: c for c in me["crew"]}
        panes = {x[k] for x in me["glass"] for k in ("ok", "cracked")}
        s.split = {t[0]["n"], "Body"} | set(me["movers"]) | set(me["solo"]) | panes | set(s.limb) | {c[k] for c in me["crew"] for k in ("node", "upper", "head")}
        s.meshes = []
        for i, n in enumerate(t):
            if "m" not in n: continue
            chain = []; p = i
            while p >= 0: chain.append(t[p]["n"]); p = t[p]["p"]
            names = [c for c in chain if c]
            chunk = next(c for c in names if c in s.split); brks = []
            for c in names:
                if c == chunk: break
                if c in s.at: brks.append(c)
            kind = "dented" if any(c in s.dented for c in names) else "ok" if any(c in s.ok for c in names) else "over" if any(c in s.over for c in names) else "any"
            s.meshes.append({"i": i, "m": n["m"], "chunk": chunk, "brks": brks, "kind": kind, "own_hidden": not n["v"] and n["n"] is None})
    def worlds(s, level):
        W = []
        for i, n in enumerate(s.tree):
            M = s.loc[i]
            if level and n["n"] in s.sag: M = M @ s.sag[n["n"]]
            W.append(M if n["p"] < 0 else W[n["p"]] @ M)
        return W
    def soup(s, mesh, level, into):
        n = s.tree[mesh["i"]]; a, c = n["at"], n["c"]; P = s.bin[a:a + 3 * c].reshape(-1, 3).astype(np.float64); N = s.bin[a + 3 * c:a + 6 * c].reshape(-1, 3).astype(np.float64); UV = s.bin[a + 6 * c:a + 8 * c].reshape(-1, 2).astype(np.float64)
        W = s.world[level]; M = mesh["rel"] if "rel" in mesh else np.linalg.inv(W[s.ix[into]]) @ W[mesh["i"]]; R = M[:3, :3]
        P = P @ R.T + M[:3, 3]; N = N @ np.linalg.inv(R); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        if np.linalg.det(R) < 0: P, N, UV = (x.reshape(-1, 3, x.shape[1])[:, ::-1].reshape(-1, x.shape[1]) for x in (P, N, UV))
        return P, N, UV
    def shown(s, mesh, level, drop=True):
        if mesh["own_hidden"]: return False
        if mesh["kind"] == "ok" and level > 0 or mesh["kind"] in ("dented", "over") and level == 0: return False
        if level == 2 and mesh["m"] in BLEND: return False
        return not (drop and any(s.at[b] <= level for b in mesh["brks"]))

    # -------- what goes into each mesh of the finished file
    def plan(s):
        s.recipe = []      # (node name, parent node, space, level, [meshes], cull hidden faces, hidden at start)
        s.switch = []      # extra entries for the rig's "glass" list
        s.looks = []       # documentation for the game: what stands for what
        me = s.meta; by = {}
        for m in s.meshes: by.setdefault(m["chunk"], []).append(m)
        crew_nodes = set(s.people) | set(s.limb) | {c[k] for c in me["crew"] for k in ("upper", "head")}
        panes = {x[k] for x in me["glass"] for k in ("ok", "cracked")}
        for chunk, ms in by.items():
            if chunk in crew_nodes: continue
            cname = chunk if chunk != s.tree[0]["n"] else "Root"
            if chunk in panes or chunk in me["solo"]:
                if chunk == "Mat_Char": s.recipe.append((chunk, None, chunk, 0, ms, False, True)); continue
                s.recipe.append((chunk, None, chunk, 0, ms, chunk not in panes and "Flash" not in chunk, s.hidden0(chunk))); continue
            sets = [[m for m in ms if s.shown(m, l)] for l in range(3)]
            sagged = any(any(p in s.sag for p in s.path(m["i"])) for m in ms)
            hollow = True
            same = sets[0] == sets[1] == [m for m in sets[2]] and not sagged
            if same or not any(m["kind"] != "any" or m["brks"] for m in ms) and not sagged and sets[0] == sets[1]:
                s.recipe.append(("Look_" + cname, chunk, chunk, 0, sets[0], hollow, False)); s.looks.append({"node": chunk, "whole": {"ok": "Look_" + cname, "damaged": "Look_" + cname, "wrecked": "Look_" + cname}}); continue
            L = ["Look_%s_%s" % (cname, w) for w in ("OK", "Damaged", "Wrecked")]
            for l in range(3): s.recipe.append((L[l], chunk, chunk, l, sets[l], hollow, l > 0))
            s.switch += [{"node": chunk, "ok": L[0], "cracked": L[1], "shows": ["ok", "cracked", "gone"], "look": True}, {"node": chunk, "ok": L[2], "cracked": "", "shows": ["gone", "gone", "ok"], "look": True}]
            loose = []
            for b in [b["node"] for b in me["breakables"] if any(b["node"] in m["brks"] for m in ms)]:
                own = [m for m in ms if m["brks"] and m["brks"][0] == b]
                if not own: continue
                chain = [c for c in own[0]["brks"]]; at = min(s.at[c] for c in chain)
                names = {"OK": "Loose_" + b + "_OK", "Damaged": "Loose_" + b}
                s.recipe.append((names["OK"], b, b, 0, [m for m in own if s.shown(m, 0, False)], False, True)); s.recipe.append((names["Damaged"], b, b, 1, [m for m in own if s.shown(m, 1, False)], False, True))
                if at < 9: s.switch.append({"node": b, "ok": "", "cracked": names["Damaged"], "shows": ["cracked" if l >= at else "gone" for l in range(3)], "look": True})
                loose.append({"piece": b, "ok": names["OK"], "damaged": names["Damaged"]})
            e = {"node": chunk, "whole": dict(zip(("ok", "damaged", "wrecked"), L))}
            if loose:
                core = [m for m in ms if not m["brks"] and s.shown(m, 1, False)]
                s.recipe.append(("Core_" + cname, chunk, chunk, 1, core, False, True)); e["core"] = "Core_" + cname; e["loose"] = loose
            s.looks.append(e)
        # -------- people
        for c in me["crew"]:
            P, legs = c["node"], [l for l in c["limbs"] if l["id"].startswith("Leg")]; pel = by.get(P, [])
            seats = c.pop("seats", None); names = {}
            if seats:      # one lower body per stance, the first one shown
                for k, at in seats["at"].items():
                    names[k] = P + "_Seated_" + k
                    s.recipe.append((names[k], P, P, 0, pel + [dict(m, rel=np.array(at[n]).reshape(4, 4).T) for l in legs for n in l["nodes"] for m in by.get(n, [])], True, k != seats["first"]))
            else: s.recipe.append((P + "_Seated", P, P, 0, pel + [m for l in legs for n in l["nodes"] for m in by.get(n, [])], True, False))
            s.recipe.append((P + "_Hips", P, P, 0, pel, False, True))
            for k in ("upper", "head"): s.recipe.append((c[k] + "_Look", c[k], c[k], 0, by.get(c[k], []), True, False))
            for l in c["limbs"]:
                up, lo, end = l["nodes"]
                if l in legs:
                    for n in l["nodes"]: s.recipe.append((n, None, n, 0, by[n], False, True))
                else:
                    s.recipe.append((up, None, up, 0, by[up], False, False)); s.recipe.append((lo, None, lo, 0, by[lo] + [dict(m, hand=l["lower_len"]) for m in by[end]], False, False))
            c["seated"] = {"node": names[seats["first"]] if seats else P + "_Seated", "instead_of": [P + "_Hips"] + [n for l in legs for n in l["nodes"]]}
            if seats: c["seated"]["poses"] = names; c["pose"] = seats["first"]
    def path(s, i):
        r = []
        while i >= 0: r.append(s.tree[i]["n"]); i = s.tree[i]["p"]
        return r
    def hidden0(s, name):
        return not s.tree[s.ix[name]]["v"] or any(x["cracked"] == name for x in s.meta["glass"])

    def base_err(s, name, mesh):
        if mesh["kind"] == "over": return 0.0
        if "_Head" in name: return 0.4
        if name.startswith("Crew_"): return 1.0
        if name.startswith("Look_Wheel"): return 0.8 if s.id.startswith("bike") else 1.5
        return 1.0
    def cook(s, recipe, f):
        name, _, space, level, ms, hollow, _ = recipe; part = Part(); W = s.world[level]; jobs = []
        for m in ms:
            if "hand" in m:      # the hand always points along the forearm: bake it onto its end
                n = s.tree[m["i"]]; a, c = n["at"], n["c"]; P = s.bin[a:a + 3 * c].reshape(-1, 3).astype(float); N = s.bin[a + 3 * c:a + 6 * c].reshape(-1, 3).astype(float)
                P = P * [1, HAND_LEN / 0.07, 1] + [0, m["hand"] / 2 + HAND_LEN / 2, 0]; UV = np.zeros((c, 2))
            else: P, N, UV = s.soup(m, level, space)
            jobs.append((m, P, N, UV))
            if m["m"] in OPEN_SIDED and "hand" not in m:      # an open shape (a rim) that shows from behind: add its inside as a shape of its own
                Pw, tri, _ = weld(P); e = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1)
                if (np.unique(e, axis=0, return_counts=True)[1] == 1).any(): jobs.append((m, *(k * x.reshape(-1, 3, x.shape[1])[:, ::-1].reshape(-1, x.shape[1]) for k, x in ((1, P), (-1, N), (1, UV)))))
        if hollow:
            solid = [(k, j) for k, j in enumerate(jobs) if j[0]["m"] not in FLAT_QUAD and j[0]["kind"] != "over"]
        if hollow and solid:
            T = np.concatenate([j[1].reshape(-1, 3, 3) for _, j in solid]); vis = seen_from_outside(T); o = 0
            for k, (m, P, N, UV) in solid:
                n = len(P) // 3; v = np.repeat(vis[o:o + n], 3); o += n; keep = vis[o - n:o]
                if not keep.any(): jobs[k] = None
                elif keep.mean() < 0.999: jobs[k] = (m, P, N, UV, keep)
        for j in jobs:
            if j is None: continue
            m, P, N, UV = j[:4]
            if len(j) == 5:      # drop whole hidden pieces and hidden faces; what is left is open underneath, which nobody sees
                P, N, UV = (x.reshape(-1, 3, x.shape[1])[j[4]].reshape(-1, x.shape[1]) for x in (P, N, UV))
            finish(part, s.mats, m["m"], P, N, UV, min(ERR_MAX, ERR * f * s.base_err(name, m)), zlib.crc32(np.round(P[:60] * 500).astype(np.int32).tobytes()))      # the same shape always lands on the same spot of the picture, so equal parts stay equal
        return part

    def far(s, level, target, space="Body"):
        """The whole vehicle as one small mesh in Body space: no pictures, only average colours."""
        P, C = [], []; names = []
        for m in s.meshes:
            if m["chunk"] in s.meta["solo"] and m["chunk"] != "Weapon_Bat" or not s.shown(m, level) or m["m"] in ("mud", "soot", "crack", "flash", "char", "holeD", "holeR", "mark"): continue
            crew = any(n and n.startswith("Crew_") for n in s.path(m["i"]))
            if crew and level == 2 or any(n in s.at and s.at[n] <= level for n in s.path(m["i"]) if n): continue
            if m["chunk"] in s.ix and s.hidden0(m["chunk"]): continue
            if "Trailer" in s.ix and ("Trailer" in s.path(m["i"])) != (space == "Trailer"): continue
            p, _, _ = s.soup(m, min(level, 1), space); mm = s.mats[m["m"]]; col = np.array(mm["color"][:3]) * CELL_AVG.get(CELL_OF.get(m["m"]), 1.0)
            P.append(p); C.append(np.tile(col, (len(p), 1)))
        if not P: return None
        P, C = np.concatenate(P), np.concatenate(C); T = P.reshape(-1, 3, 3); vis = seen_from_outside(T); k = np.repeat(vis, 3); P, C = P[k], C[k]
        lo, hi = 0.004, 0.2; best = None
        for _ in range(12):      # find the error that lands on the budget
            e = (lo * hi) ** 0.5; key = np.concatenate([np.round(P / 0.002), np.round(C * 64)], 1).astype(np.int64); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            idx = inv.reshape(-1, 3); idx = idx[(idx[:, 0] != idx[:, 1]) & (idx[:, 1] != idx[:, 2]) & (idx[:, 0] != idx[:, 2])]
            V = np.ascontiguousarray(P[first], np.float32); A = np.ascontiguousarray(C[first], np.float32); I = np.ascontiguousarray(idx.reshape(-1), np.uint32); D = np.zeros(len(I), np.uint32); w = np.full(3, 0.15, np.float32)
            n = _simpa(D.ctypes.data_as(_u32p), I.ctypes.data_as(_u32p), len(I), V.ctypes.data_as(_f32p), len(V), 12, A.ctypes.data_as(_f32p), 12, w.ctypes.data_as(_f32p), 3, None, 0, float(e), mo.SIMPLIFY_ERROR_ABSOLUTE | mo.SIMPLIFY_PRUNE | 16, None)
            best = (V, A, D[:n].reshape(-1, 3).astype(np.int64)) if n // 3 <= target or best is None else best
            if n // 3 > target: lo = e
            else: hi = e
        V, A, tri = best; tri, N, _ = crease_normals(V.astype(float), tri, 50); part = Part(); u, v = swatch(0.0, 0.9)
        part.put("enemy", V[tri].astype(float), N, np.tile([u, v], (len(tri), 3, 1)), np.concatenate([srgb(A[tri]), np.ones((len(tri), 3, 1))], -1)); return part

    def build(s):
        s.plan(); shown = [r for r in s.recipe if not r[6]]; target = BUDGET[s.id]
        lo, hi = 0.3, 12.0; f = 1.0
        for _ in range(9):
            parts = {r[0]: s.cook(r, f) for r in shown}; n = sum(p.tris() for p in parts.values())
            if abs(n - target) < target * 0.02: break
            if n > target: lo = f
            else: hi = f
            f = (lo * hi) ** 0.5
        s.f = f
        for r in s.recipe:
            if r[0] not in parts: parts[r[0]] = s.cook(r, f)
        s.parts = parts
        s.far_parts = {} if s.id in APART else {"Far": s.far(0, FAR[s.id]), "Far_Wrecked": s.far(2, FAR[s.id])}
        s.far_parts = {k: v for k, v in s.far_parts.items() if v}
        if "Trailer" in s.ix: s.far_parts.update({"Far_Trailer": s.far(0, FAR[s.id], "Trailer"), "Far_Trailer_Wrecked": s.far(2, FAR[s.id], "Trailer")})
        return s

    # -------- write
    def write(s):
        t, me = s.tree, s.meta; W = s.world[0]; nodes = []; index = {}
        named = [i for i, n in enumerate(t) if n["n"]]
        def add(name, parent, M, part=None):
            index[name] = len(nodes); nodes.append({"name": name, "parent": parent, "M": M, "part": part}); return index[name]
        for i in named:
            p = t[i]["p"]
            while p >= 0 and not t[p]["n"]: p = t[p]["p"]
            M = W[i] if p < 0 else np.linalg.inv(W[p]) @ W[i]
            name = t[i]["n"]; add(name, index[t[p]["n"]] if p >= 0 else -1, M, s.parts.get(name))
        hidden = {n for n in (t[i]["n"] for i in named) if not t[s.ix[n]]["v"]}
        for name, parent, space, level, ms, hol, hid in s.recipe:
            if parent: add(name, index[parent], np.eye(4), s.parts[name])
            if hid: hidden.add(name)
        for n in s.far_parts: add(n, index["Trailer" if "Trailer" in n else "Body"], np.eye(4), s.far_parts[n])
        if "Far" in s.far_parts and "Far_Wrecked" not in s.far_parts: s.switch += [{"node": "Body", "ok": "Far", "cracked": "", "shows": ["ok", "ok", "gone"], "look": True}]
        elif s.far_parts: hidden.add("Far_Wrecked"); s.switch += [{"node": "Body", "ok": "", "cracked": "Far_Wrecked", "shows": ["gone", "gone", "cracked"], "look": True}, {"node": "Body", "ok": "Far", "cracked": "", "shows": ["ok", "ok", "gone"], "look": True}]
        if "Far_Trailer" in s.far_parts: hidden.add("Far_Trailer_Wrecked"); s.switch += [{"node": "Trailer", "ok": "", "cracked": "Far_Trailer_Wrecked", "shows": ["gone", "gone", "cracked"], "look": True}, {"node": "Trailer", "ok": "Far_Trailer", "cracked": "", "shows": ["ok", "ok", "gone"], "look": True}]
        # ---- glb
        blob = bytearray(); views, accs, meshes, gnodes = [], [], [], []; mats = [{"name": m, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 0.8}} for m in MATS]
        def acc(a, ct, ty, target, norm=False, mm=False):
            while len(blob) % 4: blob.append(0)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes())
            d = {"bufferView": len(views) - 1, "componentType": ct, "count": len(a), "type": ty}
            if norm: d["normalized"] = True
            if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
            accs.append(d); return len(accs) - 1
        surf, same = {}, {}
        for n in nodes:
            g = {"name": n["name"]}; M = n["M"]; R = M[:3, :3].copy(); sc = np.linalg.norm(R, axis=0); R /= sc
            if np.abs(M[:3, 3]).max() > 1e-9: g["translation"] = [round(float(v), 7) for v in M[:3, 3]]
            if np.abs(R - np.eye(3)).max() > 1e-7: g["rotation"] = quat(R)
            if np.abs(sc - 1).max() > 1e-6: g["scale"] = [float(v) for v in sc]
            if n["part"] is not None and n["part"].tris():
                got = n["part"].merged(); h = repr([(m, zlib.crc32(np.concatenate([np.round(a * 2000) for a in v], 1).astype(np.int64).tobytes())) for m, v in got.items()])
                if h in same: g["mesh"] = same[h]; surf[n["name"]] = len(got); gnodes.append(g); continue
                prims = []
                for m, (P, N, UV, C) in got.items():
                    c8 = np.round(np.clip(C, 0, 1) * 255).astype(np.uint8); key = np.concatenate([np.round(P * 20000), np.round(N * 127), np.round(UV * 8192), c8], 1).astype(np.int64)
                    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); idx = inv.reshape(-1).astype(np.uint32)
                    o = np.zeros_like(idx); mo.optimize_vertex_cache(o, idx, len(idx), len(first)); order = np.full(len(first), -1); seq = []
                    for v in o:
                        if order[v] < 0: order[v] = len(seq); seq.append(v)
                    f = first[np.array(seq)]; idx = order[o]
                    at = {"POSITION": acc(P[f].astype(np.float32), 5126, "VEC3", 34962, mm=True), "NORMAL": acc(N[f].astype(np.float32), 5126, "VEC3", 34962), "TEXCOORD_0": acc(UV[f].astype(np.float32), 5126, "VEC2", 34962), "COLOR_0": acc(c8[f], 5121, "VEC4", 34962, norm=True)}
                    small = len(f) < 65536; prims.append({"attributes": at, "indices": acc(idx.astype(np.uint16 if small else np.uint32), 5123 if small else 5125, "SCALAR", 34963), "material": MATS.index(m)})
                meshes.append({"name": n["name"], "primitives": prims}); g["mesh"] = same[h] = len(meshes) - 1; surf[n["name"]] = len(prims)
            gnodes.append(g)
        for i, n in enumerate(nodes):
            if n["parent"] >= 0: gnodes[n["parent"]].setdefault("children", []).append(i)
        while len(blob) % 4: blob.append(0)
        js = json.dumps({"asset": {"version": "2.0", "generator": "Cross Country Courier Z enemy pipeline"}, "scene": 0, "scenes": [{"nodes": [0], "name": "AuxScene"}], "nodes": gnodes, "meshes": meshes, "materials": mats, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4); data = struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
        open(os.path.join(OUT, FILES[s.id]), "wb").write(data)
        # ---- rig entry
        def vis(i, hid):
            while i >= 0:
                if nodes[i]["name"] in hid: return False
                i = nodes[i]["parent"]
            return True
        def world(i):
            M = np.eye(4)
            while i >= 0: M = nodes[i]["M"] @ M; i = nodes[i]["parent"]
            return M
        def count(level):
            hid = set(hidden)
            for d in me["dents"]: (hid.add if level else hid.discard)(d["ok"]); (hid.discard if level else hid.add)(d["dented"])
            for g in me["glass"] + s.switch:
                for k in ("ok", "cracked"):
                    if g[k]: (hid.discard if g["shows"][level] == k else hid.add)(g[k])
            for b, a in s.at.items():
                if a <= level: hid.add(b)
            if level == 2: hid |= {n["name"] for n in nodes if n["name"].startswith(("Crew_", "Glass_"))}
            on = [i for i, n in enumerate(nodes) if n["part"] is not None and not n["name"].startswith("Far") and vis(i, hid)]
            return sum(surf.get(nodes[i]["name"], 0) for i in on), sum(nodes[i]["part"].tris() for i in on)
        r4 = lambda v: [round(float(x), 4) + 0.0 for x in v]
        C = {lv: count(l) for l, lv in enumerate(("ok", "damaged", "wrecked"))}
        meta = {k: v for k, v in me.items() if k not in ("movers", "solo", "hollow")}
        meta["glass"] = me["glass"] + s.switch; meta["looks"] = s.looks; meta["moves"] = me["movers"]
        meta["far"] = {"from": FAR_BOSS if "Trailer" in s.ix else FAR_AT, "ok": "Far", "wrecked": "Far_Wrecked", "triangles": sum(p.tris() for n, p in s.far_parts.items() if not n.endswith("Wrecked"))} if s.far_parts else {"triangles": 0}
        meta["triangles"] = sum(n["part"].tris() for n in nodes if n["part"] is not None); meta["triangles_default_look"] = C["ok"][1]
        meta["surfaces"] = sum(surf.values()); meta["surfaces_default_look"] = C["ok"][0]; meta["drawn"] = {k: {"surfaces": v[0], "triangles": v[1]} for k, v in C.items()}
        meta["hidden"] = sorted(hidden)
        meta["nodes"] = [{"n": n["name"], "p": nodes[n["parent"]]["name"], "t": r4(n["M"][:3, 3]), "w": r4(world(i)[:3, 3]), "h": n["name"] in hidden, "mesh": n["name"] in surf} for i, n in enumerate(nodes) if i > 0]
        meta["file"] = FILES[s.id]; meta["bytes"] = len(data)
        print("%-10s drawn ok %d surfaces %d triangles | damaged %d, %d | wrecked %d, %d | far %d | stored %d triangles, %.2f MB, error scale %.2f" % (s.id, *C["ok"], *C["damaged"], *C["wrecked"], meta["far"]["triangles"], meta["triangles"], len(data) / 1e6, s.f))
        if "--parts" in os.environ.get("ENEMY_DEBUG", ""):
            for n in nodes:
                if n["part"] is not None: print("   %-34s %5d %d%s" % (n["name"], n["part"].tris(), surf.get(n["name"], 0), " hidden" if n["name"] in hidden else ""))
        return meta

def quat(R):
    t = np.trace(R)
    if t > 0: s = np.sqrt(t + 1) * 2; q = [(R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(R))); j, k = (i + 1) % 3, (i + 2) % 3; s = np.sqrt(R[i, i] - R[j, j] - R[k, k] + 1) * 2; q = [0] * 4
        q[i] = s / 4; q[3] = (R[k, j] - R[j, k]) / s; q[j] = (R[j, i] + R[i, j]) / s; q[k] = (R[k, i] + R[i, k]) / s
    q = np.array(q, float); return [float(v) for v in q / np.linalg.norm(q)]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); build_atlas(os.path.join(RAW, "tex"))
    rig_path = os.path.join(OUT, "enemies_rig.json"); rig = json.load(open(rig_path)) if ONLY and os.path.exists(rig_path) else {}
    for vid in ONLY or [v for v in FILES if os.path.exists(os.path.join(RAW, v + ".json"))]:
        entry = Vehicle(vid).build().write()
        if vid not in APART: rig[vid] = entry
    rig = {k: rig[k] for k in FILES if k in rig}
    json.dump(rig, open(rig_path, "w"), separators=(",", ":"))
