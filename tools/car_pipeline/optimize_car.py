#!/usr/bin/env python3
"""Turns the raw garage export into the phone-ready car the game ships.

  python3 optimize_car.py raw_car.glb raw_meta.json out.glb out_rig.json [--profile=<a car's own settings>] [--report]

What it does:
  * keeps every named node (moving pivots, swappable groups, breakable panels) and its place in the tree
  * merges all unnamed meshes into the nearest named node, one surface per material
  * welds vertices, then simplifies each node to a size-based error budget (tighter outside, looser inside)
  * drops UVs where the material has no texture, merges duplicate materials and images, shrinks textures
  * shares identical meshes (the four wheels)
A profile (pickup/profile.py) replaces the numbers under "tuning" for its car, and can switch on ONE_FLAT: every untextured surface of a part in one draw call.
"""
import io, json, re, struct, sys, hashlib
import numpy as np
import meshoptimizer as mo
from PIL import Image

import ctypes
from meshoptimizer._loader import lib as _lib
_u32p, _f32p = ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_float)
_simp = _lib.meshopt_simplifyWithAttributes
_simp.restype = ctypes.c_size_t
_simp.argtypes = [_u32p, _u32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.c_size_t, _f32p, ctypes.c_size_t, _f32p, ctypes.c_size_t,
                  ctypes.POINTER(ctypes.c_ubyte), ctypes.c_size_t, ctypes.c_float, ctypes.c_uint, _f32p]

RAW, META, OUT, OUT_RIG = sys.argv[1:5]
import runpy
PRO = next((runpy.run_path(a.split("=", 1)[1]) for a in sys.argv if a.startswith("--profile=")), {})      # a car's own tuning (without one: the first car's, below)

# ---------------------------------------------------------------- tuning
# Error budget in metres and a triangle floor, by the first rule whose prefix matches the node path.
# floor keeps enough vertices on panels that have to show dents.
RULES = [   # prefix (ends with _) or exact node name, error in metres, triangle floor, prune loose bits smaller than the error
    ("Engine_", 0.008, 0, True), ("EngineBay", 0.01, 0, True),
    ("Body_Shell", 0.003, 2600, False), ("Roof", 0.003, 300, False), ("DoorHole_", 0.005, 60, False),
    ("Fender_", 0.003, 420, False), ("Quarter_", 0.003, 420, False), ("Door_", 0.003, 420, False),
    ("Hood", 0.003, 420, False), ("Hood_", 0.003, 420, False), ("TrunkLid", 0.003, 420, False), ("TrunkLid_", 0.003, 420, False), ("Bumper_Rear", 0.003, 260, False),
    ("Front_", 0.0025, 0, False), ("Plate_", 0.002, 0, False), ("Roof_", 0.003, 0, False), ("GasCan_", 0.003, 0, False), ("Win_", 0.002, 0, False),
    ("Crew_", 0.002, 0, False), ("BackSeat_", 0.003, 0, False), ("Seat_", 0.004, 0, False),
    ("HeadlightGun_", 0.001, 0, False), ("Cabin_", 0.0008, 0, False), ("Wiper_", 0.001, 0, False), ("Gun_", 0.001, 0, False), ("Gunner_Handgun", 0.001, 0, False), ("Driver_Handgun", 0.001, 0, False),
    ("Wheel_", 0.002, 0, False), ("Rim0_", 0.002, 0, False), ("Rim1_", 0.002, 0, False), ("Rim2_", 0.002, 0, False),
    ("Cargo_", 0.004, 0, False), ("Fuel_", 0.003, 0, False), ("TowHitch", 0.002, 0, False), ("TowBall", 0.002, 0, False),
    ("Livery_", 0.003, 0, False), ("Stripes_", 0.004, 0, False), ("Holes_L1", 0.0, 0, False), ("Holes_L2", 0.0, 0, False), ("Glass_", 0.0, 0, False), ("Crack_", 0.0, 0, False),
    ("Steering_Wheel", 0.002, 0, False), ("Body", 0.003, 0, False),
]
DEFAULT_RULE = (0.004, 0, False)
TEX_MAX = 512            # longest side of any texture after shrinking
TEX_SCALE = 0.5          # every texture is halved first (they were authored for a desktop browser)
KEEP_SEPARATE = {"paint", "paintD", "stripe", "stripeD", "glass", "crack", "holeD", "holeR"}   # the game recolours or fades these
RULES = PRO.get("RULES", RULES); KEEP_SEPARATE = PRO.get("KEEP_SEPARATE", KEEP_SEPARATE); TEX_SIZE = PRO.get("TEX_SIZE", {})
# ONE_FLAT: how shiny and how bright a surface is comes from a tiny picture (one square a kind of surface), its colour from its corners, so all of a part's untextured surfaces are one draw call.
# FOLD = textured materials that are given up for vertex colour everywhere; FOLD_AREA = and those that cover less than this many square metres of a part
ONE_FLAT = PRO.get("ONE_FLAT", False); FOLD = PRO.get("FOLD", set()); FOLD_AREA = PRO.get("FOLD_AREA", 0.0)

# The two leads (Crew_Driver, Crew_Gunner and everything under them) get an error budget per piece: the legs are barely
# seen and go furthest, the hands are what the eye lands on and go least.
def crew_rule(name):
    if "_Hand" in name or name.endswith("_Sunglasses"): return 0.002
    if name.endswith("_Head"): return 0.003
    if name.endswith("_Upper"): return 0.0035
    if name.startswith("Crew_Driver_Arm"): return 0.0012      # (right in front of the driver's eyes: coarser, his elbow patches cut through the sleeve)
    if "_Arm" in name: return 0.003
    return 0.006

def rule_for(path):
    """The node's own rule if it has one, else its nearest ancestor's (without the floor, which is per panel)."""
    if any(n.startswith(("Crew_Driver", "Crew_Gunner")) for n in path):
        return crew_rule(path[-1]), 0, False
    for depth, name in enumerate(reversed(path)):
        for pre, err, floor, prune in RULES:
            if name == pre or (pre.endswith("_") and name.startswith(pre)):
                return err, (floor if depth == 0 else 0), prune
    return DEFAULT_RULE

# ---------------------------------------------------------------- read
def load_glb(path):
    b = open(path, "rb").read()
    off, chunks = 12, []
    while off < len(b):
        clen, ctype = struct.unpack("<II", b[off:off + 8])
        chunks.append(b[off + 8:off + 8 + clen]); off += 8 + clen
    return json.loads(chunks[0]), chunks[1]

g, BIN = load_glb(RAW)
meta = json.load(open(META))
nodes, accs, views = g["nodes"], g["accessors"], g["bufferViews"]
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def read_acc(i):
    a = accs[i]; v = views[a["bufferView"]]
    dt, nc = np.dtype(CT[a["componentType"]]), NC[a["type"]]
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = v.get("byteStride", 0)
    if stride and stride != dt.itemsize * nc:
        raw = np.frombuffer(BIN, np.uint8, count=stride * a["count"], offset=start).reshape(a["count"], stride)
        return raw[:, :dt.itemsize * nc].copy().view(dt).reshape(a["count"], nc)
    return np.frombuffer(BIN, dt, count=a["count"] * nc, offset=start).reshape(a["count"], nc)

def local_matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], np.float64).reshape(4, 4).T
    m = np.eye(4)
    if "rotation" in n:
        x, y, z, w = n["rotation"]
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    if "scale" in n:
        m[:3, :3] = m[:3, :3] * np.array(n["scale"])
    if "translation" in n:
        m[:3, 3] = n["translation"]
    return m

# ---------------------------------------------------------------- materials and images
def mat_key(m):
    d = {k: v for k, v in m.items() if k != "name"}
    return json.dumps(d, sort_keys=True) + ("|" + m["name"] if (m.get("name") in KEEP_SEPARATE or (m.get("name") or "").startswith("crew_")) else "")

mat_map, out_mats, seen = {}, [], {}
for i, m in enumerate(g["materials"]):
    k = mat_key(m)
    if k not in seen:
        seen[k] = len(out_mats); out_mats.append(json.loads(json.dumps(m)))
    mat_map[i] = seen[k]
AUTHORED = PRO.get("AUTHORED") or {"cabFace", "paint", "paintD", "stripe", "stripeD", "white", "whiteD", "plate", "grille", "glass", "crack", "holeD", "holeR", "gap", "tail", "lensD"}
# The two leads' materials are named crew_<what> by the Dev Tool (data/crew_seated.json, tools/crew_pipeline). To keep their
# draw calls down, only the textures that carry a picture stay textures: the painted faces, the 70s shirt print, the football
# pad's stripes and the bandana's dots. Every other crew texture (leather, suede, denim with its wear, cords, hair, tee, tire
# rubber) is read at each vertex, blurred, and becomes vertex colour, and all the crew's untextured and flattened surfaces in
# a piece share one two-sided material. Seen from the chase camera the weave and grain are too fine to miss.
CREW_KEEP_TEX = ("face", "shirt", "pad", "bandana")
CUFF_FLARE = 0.14          # how much wider a sleeve gets toward the hand
CUFF_LID = 0.09            # the piece that lies wholly beyond this along the forearm is the skin that closes the sleeve: it draws in instead
CREW_FLAT = ("crew",)       # the crew's own vertex-coloured material, "crew_flat"
def to_srgb(c):
    c = np.clip(np.asarray(c, np.float64), 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)
def crew_name(mi):
    n = out_mats[mi].get("name") or ""
    return n[5:] if n.startswith("crew_") else None
def crew_flatten(mi):
    c = crew_name(mi)
    return c is not None and has_tex(mi) and not c.startswith(CREW_KEEP_TEX) and "--crew-textures" not in sys.argv
_crew_px = {}
def crew_colors(mi, UV):
    """Vertex colours (uint8 RGBA) for a crew surface from its texture.
    The crew's vertex colours are stored sRGB-encoded, unlike the rest of the car's (which are the materials' linear factors):
    Godot's Compatibility renderer shows vertex colours as they are stored, so linear ones come out too dark, and a hand in
    vertex colour has to match a face in a texture. scripts/car_rig.gd marks crew_flat as sRGB for the other renderers."""
    pbr = out_mats[mi]["pbrMetallicRoughness"]; ti = pbr["baseColorTexture"]
    if mi not in _crew_px:
        im = g["images"][g["textures"][ti["index"]]["source"]]; v = views[im["bufferView"]]; o = v.get("byteOffset", 0)
        px = Image.open(io.BytesIO(BIN[o:o + v["byteLength"]])).convert("RGB")
        px = px.resize((max(1, px.width // 8), max(1, px.height // 8)), Image.BOX)       # weave and grain average out, wear and stains stay
        a = np.asarray(px, np.float64) / 255.0
        _crew_px[mi] = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    lin = _crew_px[mi]; hgt, w = lin.shape[:2]
    tt = ti.get("extensions", {}).get("KHR_texture_transform", {})
    uv = UV.astype(np.float64) * np.array(tt.get("scale", [1, 1])) + np.array(tt.get("offset", [0, 0]))
    x = (uv[:, 0] % 1.0) * w - 0.5; y = (uv[:, 1] % 1.0) * hgt - 0.5
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int); fx = (x - x0)[:, None]; fy = (y - y0)[:, None]
    at = lambda xi, yi: lin[yi % hgt, xi % w]
    c = (at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx) * (1 - fy) + (at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx) * fy
    c = to_srgb(c * np.array(pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]))
    return np.concatenate([np.round(c * 255).astype(np.uint8), np.full((len(c), 1), 255, np.uint8)], 1)

def authored(mi):
    """True when the surface must keep the UVs and normals it was built with (paint grime layout, decals, cut-out textures)."""
    m = out_mats[mi]
    if (m.get("name") or "").startswith("crew_") and "baseColorTexture" in m.get("pbrMetallicRoughness", {}):
        return True
    if m.get("name") in AUTHORED or m.get("alphaMode") in ("MASK", "BLEND") or "extensions" in m:
        return True
    tex = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    return bool(tex) and (m.get("name") is None or "extensions" in tex)      # unnamed textured = checker, taxi sign, window guards
def has_tex(mi):
    return "baseColorTexture" in out_mats[mi].get("pbrMetallicRoughness", {})

# Untextured, opaque materials only differ by colour and shine. Their colour moves into the vertices and they
# share a handful of materials bucketed by metalness and roughness, so one node draws in far fewer calls.
M_STEPS, R_STEPS = [0.0, 0.25, 0.5, 0.75, 0.9], [0.3, 0.5, 0.7, 0.9]
flat_of, flat_color = {}, {}
palette, cells = {}, []          # ONE_FLAT: (metal, rough, glow) -> its square in the picture
for k in PRO.get("CELLS", []):
    palette[k] = len(cells); cells.append(k)      # (room for parts that come from another car's model: graft.py)
def cell_of(m):
    pbr = m.get("pbrMetallicRoughness", {})
    k = (round(pbr.get("metallicFactor", 1.0) * 20) / 20, round(pbr.get("roughnessFactor", 1.0) * 20) / 20, tuple(round(float(c), 2) for c in m.get("emissiveFactor", [0, 0, 0])))
    if k not in palette:
        palette[k] = len(cells); cells.append(k)
    return palette[k]
def folds(i):      # a textured material that goes into the corners' colours
    m = out_mats[i]
    return ONE_FLAT and m.get("name") in FOLD
for i, m in enumerate(out_mats):
    pbr = m.get("pbrMetallicRoughness", {})
    if ONE_FLAT:
        if ("baseColorTexture" in pbr and not folds(i)) or m.get("alphaMode", "OPAQUE") != "OPAQUE" or "extensions" in m or m.get("name") in KEEP_SEPARATE:
            continue
        flat_of[i] = ("one", cell_of(m), bool(m.get("doubleSided", False)))
        flat_color[i] = pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]
        continue
    if "baseColorTexture" in pbr or m.get("alphaMode", "OPAQUE") != "OPAQUE" or "extensions" in m or m.get("name") in KEEP_SEPARATE:
        continue
    if any(v > 0 for v in m.get("emissiveFactor", [0, 0, 0])):
        continue
    mt = min(M_STEPS, key=lambda v: abs(v - pbr.get("metallicFactor", 1.0)))
    rg = min(R_STEPS, key=lambda v: abs(v - pbr.get("roughnessFactor", 1.0)))
    flat_of[i] = CREW_FLAT if (m.get("name") or "").startswith("crew_") else (mt, rg, bool(m.get("doubleSided", False)))
    flat_color[i] = pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]
flat_ids = {}
if any((m.get("name") or "").startswith("crew_") for m in out_mats):
    flat_ids[CREW_FLAT] = len(out_mats)
for i, k in ([] if ONE_FLAT else flat_of.items()):
    if k not in flat_ids:
        flat_ids[k] = len(out_mats) + len(flat_ids)
if ONE_FLAT:      # (glowing, seen from both sides): a part takes the one that covers all it has
    for lit in (False, True):
        for two in (False, True): flat_ids[("one", lit, two)] = len(out_mats) + len(flat_ids)
flat_mats = [None] * len(flat_ids)
for k, idx in flat_ids.items():
    if k[0] == "one":
        flat_mats[idx - len(out_mats)] = {"name": "flat%s%s" % ("_lit" if k[1] else "", "_2s" if k[2] else ""), "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 1.0, "roughnessFactor": 1.0, "metallicRoughnessTexture": {"index": "mr"}},
            **({"emissiveFactor": [1, 1, 1], "emissiveTexture": {"index": "glow"}} if k[1] else {}), **({"doubleSided": True} if k[2] else {})}
        continue
    if k == CREW_FLAT:
        flat_mats[idx - len(out_mats)] = {"name": "crew_flat", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.7}, "doubleSided": True}
        continue
    flat_mats[idx - len(out_mats)] = {"name": "flat_m%02d_r%02d%s" % (round(k[0] * 100), round(k[1] * 100), "_2s" if k[2] else ""),
        "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": k[0], "roughnessFactor": k[1]}, **({"doubleSided": True} if k[2] else {})}
n_src_mats = len(out_mats)
out_mats.extend(flat_mats)

# ---------------------------------------------------------------- gather geometry per kept node
class Out:
    def __init__(self, name, src, parent):
        self.name, self.src, self.parent, self.kids, self.geo = name, src, parent, [], {}     # geo: material -> list of (P, N, UV)
        self.merge_kids = {}; self.exact = {}      # exact: the same, but not one corner is taken out (a profile's cars: "exact" on a mesh)
kept, hidden = [], set(meta["hidden"])

def path_of(o):
    p = []
    while o is not None:
        p.append(o.name); o = o.parent
    return p[::-1]

def add_mesh(target, mesh_i, M, exact=False):
    R = M[:3, :3]
    NM = np.linalg.inv(R).T
    flip = np.linalg.det(R) < 0
    for prim in g["meshes"][mesh_i]["primitives"]:
        at = prim["attributes"]
        P = read_acc(at["POSITION"]).astype(np.float64)
        N = read_acc(at["NORMAL"]).astype(np.float64) if "NORMAL" in at else None
        UV = read_acc(at["TEXCOORD_0"]).astype(np.float32) if "TEXCOORD_0" in at else None
        C = read_acc(at["COLOR_0"]).astype(np.float32)[:, :3] if "COLOR_0" in at and ONE_FLAT else None
        idx = read_acc(prim["indices"]).reshape(-1).astype(np.int64) if "indices" in prim else np.arange(len(P))
        P = (P @ R.T + M[:3, 3])[idx]
        if N is None:
            tri = P.reshape(-1, 3, 3); fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); N = np.repeat(fn, 3, axis=0)
        else:
            N = (N @ NM.T)[idx]
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        UV = UV[idx] if UV is not None else np.zeros((len(P), 2), np.float32)
        C = C[idx] if C is not None else np.full((len(P), 3), -1.0, np.float32)      # -1: it has none of its own
        if flip:
            P = P.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); N = N.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); UV = UV.reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2); C = C.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3)
        (target.exact if exact and ONE_FLAT else target.geo).setdefault(mat_map[prim.get("material", 0)], []).append((P.astype(np.float32), N.astype(np.float32), UV, C))

dropped_hidden = 0
def walk(ni, target, M):
    """ni is an unnamed node (or the kept node itself): add its meshes to target, descend."""
    global dropped_hidden
    n = nodes[ni]
    if "mesh" in n:
        add_mesh(target, n["mesh"], M, bool(n.get("extras", {}).get("exact")))
    for c in n.get("children", []):
        cn = nodes[c]
        ex = cn.get("extras", {})
        if cn.get("name"):
            o = Out(cn["name"], c, target if target.src is not None and not getattr(target, "is_merge", False) else target.parent)
            # a named node always hangs off the nearest *named* ancestor; its transform must be relative to it
            o.parent = target.owner if getattr(target, "is_merge", False) else target
            o.rel = M @ local_matrix(cn)
            o.parent.kids.append(o); kept.append(o)
            walk(c, o, np.eye(4))
        elif ex.get("mergeAs"):
            owner = target.owner if getattr(target, "is_merge", False) else target
            mk = owner.merge_kids.get(ex["mergeAs"])
            if mk is None:
                mk = Out(ex["mergeAs"], None, owner); mk.is_merge = True; mk.owner = owner; mk.rel = np.eye(4)
                owner.merge_kids[ex["mergeAs"]] = mk; owner.kids.append(mk); kept.append(mk); hidden.add(ex["mergeAs"])
            walk(c, mk, M @ local_matrix(cn))
        elif ex.get("vis") is False:
            dropped_hidden += 1
        else:
            walk(c, target, M @ local_matrix(cn))

root_i = g["scenes"][0]["nodes"][0]
root = Out(nodes[root_i]["name"], root_i, None); root.rel = local_matrix(nodes[root_i]); kept.append(root)
walk(root_i, root, np.eye(4))

# ---------------------------------------------------------------- weld + simplify
def weld(P, N, UV, use_uv):
    key = np.concatenate([np.round(P * 20000).astype(np.int64), np.round(N * 64).astype(np.int64)] + ([np.round(UV * 2048).astype(np.int64)] if use_uv else []), axis=1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return P[first], N[first], UV[first], inv.reshape(-1).astype(np.uint32)

def drop_degenerate(idx):
    t = idx.reshape(-1, 3)
    ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])
    return t[ok].reshape(-1)

def simplify(P, N, UV, idx, err, floor_tris, use_uv, prune=False):
    if err <= 0 or len(idx) <= max(floor_tris * 3, 36):
        return idx
    dest = np.zeros(len(idx), np.uint32)
    attrs = np.ascontiguousarray(np.concatenate([N, UV] if use_uv else [N], axis=1).astype(np.float32))
    weights = np.array([0.6, 0.6, 0.6] + ([0.3, 0.3] if use_uv else []), np.float32)
    Pc = np.ascontiguousarray(P, np.float32); idx = np.ascontiguousarray(idx, np.uint32)
    n = _simp(dest.ctypes.data_as(_u32p), idx.ctypes.data_as(_u32p), len(idx), Pc.ctypes.data_as(_f32p), len(Pc), 12,
              attrs.ctypes.data_as(_f32p), attrs.shape[1] * 4, weights.ctypes.data_as(_f32p), len(weights), None,
              int(floor_tris * 3), float(err), mo.SIMPLIFY_ERROR_ABSOLUTE | (mo.SIMPLIFY_PRUNE if prune else 0), None)
    return dest[:n].copy()

_simp_pos = _lib.meshopt_simplify
_simp_pos.restype = ctypes.c_size_t
_simp_pos.argtypes = [_u32p, _u32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_float, ctypes.c_uint, _f32p]

def crease_normals(P, idx, deg=40.0):
    """One normal per triangle corner: the average of the faces around that vertex that lie within deg of this face."""
    tri = idx.reshape(-1, 3)
    fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]]).astype(np.float64)
    area = np.linalg.norm(fn, axis=1)
    keep = area > 1e-12
    tri, fn, area = tri[keep], fn[keep], area[keep]
    unit = fn / area[:, None]
    nf = len(tri)
    corner_v = tri.reshape(-1); corner_f = np.repeat(np.arange(nf), 3)
    order = np.argsort(corner_v, kind="stable")
    sv, sf = corner_v[order], corner_f[order]
    start = np.searchsorted(sv, np.arange(len(P)))
    cnt = np.bincount(sv, minlength=len(P))
    K = int(min(48, cnt.max()))
    slot = np.arange(len(sv)) - start[sv]
    inc = np.full((len(P), K), -1, np.int64)
    ok = slot < K
    inc[sv[ok], slot[ok]] = sf[ok]
    out = np.zeros((nf * 3, 3))
    ct = np.cos(np.radians(deg))
    for a in range(0, nf * 3, 60000):
        F = inc[corner_v[a:a + 60000]]                       # (c, K) faces around each corner's vertex
        mask = F >= 0
        nb = fn[np.where(mask, F, 0)]                         # area-weighted normals
        nbu = unit[np.where(mask, F, 0)]
        me = unit[corner_f[a:a + 60000]]
        use = mask & (np.einsum("ckj,cj->ck", nbu, me) >= ct)
        out[a:a + 60000] = (nb * use[:, :, None]).sum(axis=1)
    ln = np.linalg.norm(out, axis=1, keepdims=True)
    out = np.where(ln > 1e-12, out / np.maximum(ln, 1e-12), np.repeat(unit, 3, axis=0))
    return tri, out.astype(np.float32)

def box_uv(Pc, Nc, scale=2.0):
    """Texture coordinates for noise-like textures (rust, brushed steel, wood): project along the axis the surface faces."""
    ax = np.abs(Nc).argmax(axis=1)
    uv = np.zeros((len(Pc), 2), np.float32)
    for a, (u, v) in enumerate(((2, 1), (0, 2), (0, 1))):
        m = ax == a
        uv[m, 0] = Pc[m, u] * scale; uv[m, 1] = Pc[m, v] * scale
    return uv

def rebuild(P, err, prune, textured):
    """For bolt-on parts and interior: weld by position only, simplify hard, then make fresh normals (and UVs)."""
    key = np.round(P * 20000).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    Pw = np.ascontiguousarray(P[first], np.float32); idx = drop_degenerate(inv.reshape(-1).astype(np.uint32))
    if err > 0 and len(idx) > 36:
        dest = np.zeros(len(idx), np.uint32); idx = np.ascontiguousarray(idx)
        n = _simp_pos(dest.ctypes.data_as(_u32p), idx.ctypes.data_as(_u32p), len(idx), Pw.ctypes.data_as(_f32p), len(Pw), 12, 0, float(err),
                      mo.SIMPLIFY_ERROR_ABSOLUTE | (mo.SIMPLIFY_PRUNE if prune else 0), None)
        idx = drop_degenerate(dest[:n].copy())
    if len(idx) == 0:
        return None
    tri, Nc = crease_normals(Pw, idx)
    Pc = Pw[tri.reshape(-1)]
    UVc = box_uv(Pc, Nc) if textured else np.zeros((len(Pc), 2), np.float32)
    return weld(Pc, Nc, UVc, textured)

def compact(P, N, UV, idx):
    used, inv = np.unique(idx, return_inverse=True)
    idx = inv.astype(np.uint32)
    out = np.zeros_like(idx); mo.optimize_vertex_cache(out, idx, len(idx), len(used))
    order = np.full(len(used), -1, np.int64); nxt = 0; remap = np.zeros(len(used), np.int64)
    for v in out:                       # vertex-fetch order: first use
        if order[v] < 0:
            order[v] = nxt; remap[nxt] = v; nxt += 1
    return P[used][remap], N[used][remap], UV[used][remap], order[out].astype(np.uint32)

# ---------------------------------------------------------------- ONE_FLAT: a part's plain surfaces in one draw call
_soft = {}
def tex_colors(mi, UV):
    """What a texture shows at each corner, blurred to patches of a few centimetres, times the material's colour; stored sRGB-encoded (see crew_colors)."""
    pbr = out_mats[mi]["pbrMetallicRoughness"]; ti = pbr["baseColorTexture"]
    if mi not in _soft:
        im = g["images"][g["textures"][ti["index"]]["source"]]; v = views[im["bufferView"]]; o = v.get("byteOffset", 0)
        px = Image.open(io.BytesIO(BIN[o:o + v["byteLength"]])).convert("RGB")
        px = px.resize((max(1, px.width // 32), max(1, px.height // 32)), Image.BOX)
        a = np.asarray(px, np.float64) / 255.0
        _soft[mi] = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    lin = _soft[mi]; h, w = lin.shape[:2]
    x = np.floor((UV[:, 0].astype(np.float64) % 1.0) * w).astype(int) % w; y = np.floor((UV[:, 1].astype(np.float64) % 1.0) * h).astype(int) % h
    return to_srgb(lin[y, x] * np.array(pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]))
def rgba(c):
    return np.concatenate([np.round(np.clip(c, 0, 1) * 255).astype(np.uint8), np.full((len(c), 1), 255, np.uint8)], 1)
def square(c, n):      # where in the little picture this kind of surface is
    return np.tile(np.array([((c % 8) + 0.5) / 8, ((c // 8) + 0.5) / 8], np.float32), (n, 1))
def weld_c(P, N, UV, C, use_uv):
    key = np.concatenate([np.round(P * 20000).astype(np.int64), np.round(N * 64).astype(np.int64), np.round(C * 512).astype(np.int64)] + ([np.round(UV * 2048).astype(np.int64)] if use_uv else []), axis=1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return P[first], N[first], UV[first], C[first], inv.reshape(-1).astype(np.uint32)
def area_of(P):
    t = P.reshape(-1, 3, 3); return float(np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum() / 2)
PAINT_UV = PRO.get("PAINT_UV", {})      # material -> its picture's place from a point in car space: then its corners are free to go, like any plain surface's
def car_space(o, P):
    M = np.eye(4)
    while o is not None:
        M = o.rel @ M; o = o.parent
    return P @ M[:3, :3].T + M[:3, 3]
def one_flat(o, err, floor, prune):
    """Fills o.surfaces and returns (triangles before, after)."""
    before = after = 0; plain = []; two = False; lit = False
    total = sum(sum(len(p[0]) for p in parts) for parts in o.geo.values()) // 3
    allowed = err
    for mi, parts, exact in [(k, v, True) for k, v in o.exact.items()] + [(k, v, False) for k, v in o.geo.items()]:
        err = 0.0 if exact else allowed
        P, N, UV, C = (np.concatenate([p[k] for p in parts]) for k in range(4))
        before += len(P) // 3
        own = bool(C.min() >= 0)      # it brings colours of its own
        flat = mi in flat_of; tex = has_tex(mi)
        small = not flat and tex and not authored(mi) and out_mats[mi].get("name") not in KEEP_SEPARATE and area_of(P) < FOLD_AREA
        placed = PAINT_UV.get(out_mats[mi].get("name"))
        if err > 0 and floor == 0 and not own and (placed or not authored(mi)):
            r = rebuild(P, err, prune, tex)
            if r is None: continue
            P, N, UV, idx = r; C = np.full((len(P), 3), -1.0, np.float32)
            if placed: UV = placed(car_space(o, P)).astype(np.float32)
        else:
            P, N, UV, C, idx = weld_c(P, N, UV, C, tex)
            idx = drop_degenerate(idx); share = len(idx) / 3 / max(1, total)
            if not own: idx = drop_degenerate(simplify(P, N, UV, idx, err, floor * share, tex, prune))
            if len(idx) == 0: continue
        used, inv = np.unique(idx, return_inverse=True)
        P, N, UV, C, idx = P[used], N[used], UV[used], C[used], inv.reshape(-1).astype(np.uint32)
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        after += len(idx) // 3
        if flat or small:
            col = to_srgb(C) if own else (tex_colors(mi, UV) if tex else np.tile(to_srgb(flat_color[mi]), (len(P), 1)))
            c = cell_of(out_mats[mi])
            plain.append((P, N, square(c, len(P)), rgba(col), idx)); two |= bool(out_mats[mi].get("doubleSided", False)); lit |= any(v > 0 for v in cells[c][2])
        else:
            out_i = np.zeros_like(idx); mo.optimize_vertex_cache(out_i, idx, len(idx), len(P))
            new = (mi, P.astype(np.float32), N.astype(np.float32), UV.astype(np.float32) if tex else None, out_i, rgba(to_srgb(C)) if own else None)
            same = next((k for k, q in enumerate(o.surfaces) if q[0] == mi and (q[5] is None) == (new[5] is None)), None)
            if same is None: o.surfaces.append(new)
            else:
                q = o.surfaces[same]
                o.surfaces[same] = (mi, np.concatenate([q[1], new[1]]), np.concatenate([q[2], new[2]]), np.concatenate([q[3], new[3]]) if tex else None, np.concatenate([q[4], new[4] + len(q[1])]).astype(np.uint32), np.concatenate([q[5], new[5]]) if own else None)
    if plain:
        off, L = 0, [[], [], [], [], []]
        for part in plain:
            for k in range(4): L[k].append(part[k])
            L[4].append(part[4] + off); off += len(part[0])
        P, N, UV, col = (np.concatenate(L[k]) for k in range(4)); idx = np.concatenate(L[4]).astype(np.uint32)
        out_i = np.zeros_like(idx); mo.optimize_vertex_cache(out_i, idx, len(idx), len(P))
        o.surfaces.append((flat_ids[("one", lit, two)], P.astype(np.float32), N.astype(np.float32), UV.astype(np.float32), out_i, col))
    return before, after

def drop_hidden(o):
    """Takes out the triangles that nobody can ever see, because the part itself lies right on them (hidden.py). Returns how many."""
    from hidden import hidden
    solid = [k for k, q in enumerate(o.surfaces) if out_mats[q[0]].get("alphaMode") != "BLEND"]
    if not solid: return 0
    T = np.concatenate([o.surfaces[k][1][o.surfaces[k][4].reshape(-1, 3)] for k in solid]).astype(np.float64)
    two = np.concatenate([np.full(len(o.surfaces[k][4]) // 3, bool(out_mats[o.surfaces[k][0]].get("doubleSided", False))) for k in solid])
    gone = hidden(T, two); off = 0; left = []
    for k, q in enumerate(o.surfaces):
        if k not in solid: left.append(q); continue
        n = len(q[4]) // 3; idx = q[4].reshape(-1, 3)[~gone[off:off + n]].reshape(-1); off += n
        if len(idx) == 0: continue
        used, inv = np.unique(idx, return_inverse=True)
        left.append((q[0], q[1][used], q[2][used], q[3][used] if q[3] is not None else None, inv.reshape(-1).astype(np.uint32), q[5][used] if q[5] is not None else None))
    o.surfaces = left
    return int(gone.sum())

report = []
for o in kept:
    path = path_of(o) if not getattr(o, "is_merge", False) else path_of(o.owner) + [o.name]
    err, floor, prune = rule_for(path)
    o.surfaces = []
    if ONE_FLAT:
        before, o.tris = one_flat(o, err, floor, prune)
        if err > 0 and PRO.get("HIDDEN") and not re.search(PRO["HIDDEN"], o.name or ""): o.tris -= drop_hidden(o)
        report.append((before, o.tris, "/".join(path), err))
        continue
    pending = {}
    before = after = 0
    total_before = sum(sum(len(p[0]) for p in parts) for parts in o.geo.values()) // 3
    for mi, parts in o.geo.items():
        P = np.concatenate([p[0] for p in parts]); N = np.concatenate([p[1] for p in parts]); UV = np.concatenate([p[2] for p in parts])
        use_uv = has_tex(mi)
        before += len(P) // 3
        if err > 0 and floor == 0 and not authored(mi):
            r = rebuild(P, err, prune, use_uv)
            if r is None:
                continue
            P, N, UV, idx = r
        else:
            P, N, UV, idx = weld(P, N, UV, use_uv)
            idx = drop_degenerate(idx)
            share = len(idx) / 3 / max(1, total_before)
            idx = drop_degenerate(simplify(P, N, UV, idx, err, floor * share, use_uv, prune))
            if len(idx) == 0:
                continue
        P, N, UV, idx = compact(P, N, UV, idx)
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        if re.fullmatch(r"Crew_(Driver|Gunner)_Arm[LR]_Lo", o.name or ""):      # the cuffs open a little, so no wrist pokes through a sleeve when the hand bends
            flare = 1.0 + (-0.12 if P[:, 1].min() > CUFF_LID else CUFF_FLARE) * np.clip((P[:, 1] - 0.07) / 0.045, 0.0, 1.0)
            if "--report" in sys.argv: print("   cuff", o.name, crew_name(mi), "from %.3f" % P[:, 1].min(), "%d tris" % (len(idx) // 3))
            P = P.copy(); P[:, 0] *= flare; P[:, 2] *= flare
        after += len(idx) // 3
        if mi in flat_of:
            fc = to_srgb(flat_color[mi]) if flat_of[mi] == CREW_FLAT else flat_color[mi]
            col = np.tile(np.array([round(min(1.0, c) * 255) for c in fc] + [255], np.uint8), (len(P), 1))
            pending.setdefault(flat_ids[flat_of[mi]], []).append((P.astype(np.float32), N.astype(np.float32), col, idx))
        elif crew_flatten(mi) or (crew_name(mi) is not None and use_uv and len(idx) < 180 and not crew_name(mi).startswith("face") and "--crew-textures" not in sys.argv):
            # (a kept texture on a scrap of a piece, like the shirt's cuffs on the forearms, is not worth a draw call either)
            pending.setdefault(flat_ids[CREW_FLAT], []).append((P.astype(np.float32), N.astype(np.float32), crew_colors(mi, UV), idx))
        else:
            o.surfaces.append((mi, P.astype(np.float32), N.astype(np.float32), UV.astype(np.float32) if use_uv else None, idx, None))
        if "--mats" in sys.argv and o.name in sys.argv:
            print("   ", o.name, out_mats[mi].get("name"), len(idx) // 3)
    for fm, parts in pending.items():
        off, Ps, Ns, Cs, Is = 0, [], [], [], []
        for P, N, col, idx in parts:
            Ps.append(P); Ns.append(N); Cs.append(col); Is.append(idx + off); off += len(P)
        o.surfaces.append((fm, np.concatenate(Ps), np.concatenate(Ns), None, np.concatenate(Is).astype(np.uint32), np.concatenate(Cs)))
    o.tris = after
    report.append((before, after, "/".join(path), err))

# ---------------------------------------------------------------- write
out = {"asset": {"version": "2.0", "generator": "Cross Country Courier Z car optimizer"}, "scene": 0, "scenes": [{"nodes": [0]}],
       "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "buffers": [{}], "materials": [], "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]}
blob = bytearray()
def add_view(data, target=None):
    while len(blob) % 4: blob.append(0)
    v = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
    if target: v["target"] = target
    blob.extend(data); out["bufferViews"].append(v); return len(out["bufferViews"]) - 1
def add_acc(arr, typ, comp, target, minmax=False):
    a = {"bufferView": add_view(arr.tobytes(), target), "componentType": comp, "count": len(arr), "type": typ}
    if minmax:
        a["min"] = arr.min(axis=0).tolist(); a["max"] = arr.max(axis=0).tolist()
    out["accessors"].append(a); return len(out["accessors"]) - 1

# images: dedupe by content, shrink
used_mats = sorted({s[0] for o in kept for s in o.surfaces})
mat_out = {m: i for i, m in enumerate(used_mats)}
img_cache, tex_out, out["images"], out["textures"] = {}, {}, [], []
tex_bytes = 0
for m in used_mats:
    mm = json.loads(json.dumps(out_mats[m]))
    pbr = mm.get("pbrMetallicRoughness", {})
    for slot_owner, slot in ((pbr, "baseColorTexture"), (mm, "emissiveTexture"), (mm, "normalTexture"), (mm, "occlusionTexture"), (pbr, "metallicRoughnessTexture")):
        if slot in slot_owner:
            if isinstance(slot_owner[slot]["index"], str):      # the little picture of ONE_FLAT: eight by eight squares of eight points
                what = slot_owner[slot]["index"]
                if what not in img_cache:
                    px = np.zeros((64, 64, 3), np.uint8)
                    for c, (metal, rough, glow) in enumerate(cells):
                        y, x = c // 8 * 8, c % 8 * 8
                        px[y:y + 8, x:x + 8] = [255, round(rough * 255), round(metal * 255)] if what == "mr" else np.round(to_srgb(np.array(glow)) * 255)
                    buf = io.BytesIO(); Image.fromarray(px).save(buf, "PNG"); data = buf.getvalue(); tex_bytes += len(data)
                    out["images"].append({"bufferView": add_view(data), "mimeType": "image/png"}); out["textures"].append({"sampler": 0, "source": len(out["images"]) - 1})
                    img_cache[what] = len(out["textures"]) - 1
                slot_owner[slot]["index"] = img_cache[what]
                continue
            src = g["textures"][slot_owner[slot]["index"]]["source"]
            if slot != "baseColorTexture":
                del slot_owner[slot]; continue
            iv = views[g["images"][src]["bufferView"]]
            raw = BIN[iv.get("byteOffset", 0):iv.get("byteOffset", 0) + iv["byteLength"]]
            h = hashlib.sha1(raw).hexdigest()
            if h not in img_cache:
                im = Image.open(io.BytesIO(raw)); w, hgt = im.size
                s = TEX_SCALE if max(w, hgt) > 64 else 1.0
                s = min(s, TEX_MAX / max(w, hgt))
                if mm.get("name") in TEX_SIZE: s = min(1.0, TEX_SIZE[mm["name"]] / max(w, hgt))
                if s < 1.0:
                    im = im.resize((max(4, round(w * s)), max(4, round(hgt * s))), Image.LANCZOS)
                if im.mode == "RGBA" and im.getextrema()[3][0] == 255:
                    im = im.convert("RGB")
                buf = io.BytesIO(); im.save(buf, "PNG", optimize=True); data = buf.getvalue(); tex_bytes += len(data)
                out["images"].append({"bufferView": add_view(data), "mimeType": "image/png"})
                out["textures"].append({"sampler": 0, "source": len(out["images"]) - 1})
                img_cache[h] = len(out["textures"]) - 1
            slot_owner[slot]["index"] = img_cache[h]
    out["materials"].append(mm)

mesh_cache = {}
def write_mesh(o):
    h = hashlib.sha1()
    for mi, P, N, UV, idx, col in o.surfaces:
        h.update(str(mi).encode()); h.update(P.tobytes()); h.update(N.tobytes()); h.update(idx.tobytes())
        if UV is not None: h.update(UV.tobytes())
        if col is not None: h.update(col.tobytes())
    k = h.hexdigest()
    if k in mesh_cache:
        return mesh_cache[k]
    prims = []
    for mi, P, N, UV, idx, col in o.surfaces:
        at = {"POSITION": add_acc(P, "VEC3", 5126, 34962, True), "NORMAL": add_acc(N, "VEC3", 5126, 34962)}
        if UV is not None:
            at["TEXCOORD_0"] = add_acc(UV, "VEC2", 5126, 34962)
        if col is not None:
            at["COLOR_0"] = add_acc(col, "VEC4", 5121, 34962); out["accessors"][at["COLOR_0"]]["normalized"] = True
        small = len(P) < 65536
        prims.append({"attributes": at, "indices": add_acc(idx.astype(np.uint16 if small else np.uint32), "SCALAR", 5123 if small else 5125, 34963), "material": mat_out[mi], "mode": 4})
    out["meshes"].append({"name": o.name, "primitives": prims})
    mesh_cache[k] = len(out["meshes"]) - 1
    return mesh_cache[k]

def decompose(M):
    t = M[:3, 3]; R = M[:3, :3]
    s = np.linalg.norm(R, axis=0)
    if np.linalg.det(R) < 0: s[0] = -s[0]
    r = R / s
    tr = r[0, 0] + r[1, 1] + r[2, 2]
    if tr > 0:
        S = np.sqrt(tr + 1.0) * 2; q = [(r[2, 1] - r[1, 2]) / S, (r[0, 2] - r[2, 0]) / S, (r[1, 0] - r[0, 1]) / S, 0.25 * S]
    elif r[0, 0] > r[1, 1] and r[0, 0] > r[2, 2]:
        S = np.sqrt(1.0 + r[0, 0] - r[1, 1] - r[2, 2]) * 2; q = [0.25 * S, (r[0, 1] + r[1, 0]) / S, (r[0, 2] + r[2, 0]) / S, (r[2, 1] - r[1, 2]) / S]
    elif r[1, 1] > r[2, 2]:
        S = np.sqrt(1.0 + r[1, 1] - r[0, 0] - r[2, 2]) * 2; q = [(r[0, 1] + r[1, 0]) / S, 0.25 * S, (r[1, 2] + r[2, 1]) / S, (r[0, 2] - r[2, 0]) / S]
    else:
        S = np.sqrt(1.0 + r[2, 2] - r[0, 0] - r[1, 1]) * 2; q = [(r[0, 2] + r[2, 0]) / S, (r[1, 2] + r[2, 1]) / S, 0.25 * S, (r[1, 0] - r[0, 1]) / S]
    return t, q, s

index = {}
def write_node(o):
    i = len(out["nodes"]); index[id(o)] = i
    n = {"name": o.name}
    out["nodes"].append(n)
    t, q, s = decompose(o.rel)
    if np.abs(t).max() > 1e-7: n["translation"] = [round(float(x), 6) for x in t]
    if abs(abs(q[3]) - 1) > 1e-7: n["rotation"] = [round(float(x), 7) for x in q]
    if np.abs(s - 1).max() > 1e-6: n["scale"] = [round(float(x), 6) for x in s]
    if o.surfaces:
        n["mesh"] = write_mesh(o)
    kids = [write_node(k) for k in o.kids]
    if kids: n["children"] = kids
    return i
write_node(root)
while len(blob) % 4: blob.append(0)
out["buffers"][0]["byteLength"] = len(blob)
ext = set()
for m in out["materials"]:
    ext.update(m.get("extensions", {}).keys())
    ext.update(m.get("pbrMetallicRoughness", {}).get("baseColorTexture", {}).get("extensions", {}).keys())
if ext: out["extensionsUsed"] = sorted(ext)
js = json.dumps(out, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
with open(OUT, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
    f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack("<II", len(blob), 0x004E4942)); f.write(blob)

# ---------------------------------------------------------------- rig data and report
names = [o.name for o in kept]
dups = sorted({n for n in names if names.count(n) > 1})
total = sum(o.tris for o in kept)
vis_default = sum(o.tris for o in kept if not any(p in hidden for p in (path_of(o) if not getattr(o, "is_merge", False) else path_of(o.owner) + [o.name])))
rig = {"hidden": sorted(h for h in hidden if h in names), "pieces": meta["pieces"], "breakables": meta["breakables"], "glass": meta["glass"], "win": meta.get("win"),
       "triangles": total, "triangles_default_look": vis_default, "nodes": len(kept), "materials": len(out["materials"]), "surfaces": sum(len(o.surfaces) for o in kept)}
if ONE_FLAT: rig["cells"] = cells
json.dump(rig, open(OUT_RIG, "w"), separators=(",", ":"))
report.sort(reverse=True)
if "--report" in sys.argv:
    for b, a, p, e in report[:70]:
        print(f"{b:7d} -> {a:6d}  {p}  (err {e})")
print(f"raw {meta['tris']:.0f} tris -> merged+welded {sum(r[0] for r in report)} -> {total} tris  (default look {vis_default})")
print(f"surfaces (draw calls if everything showed): {sum(len(o.surfaces) for o in kept)}; flat materials {len(flat_ids)}")
print(f"nodes {len(nodes)} -> {len(kept)}; materials {len(g['materials'])} -> {len(out['materials'])}; textures {len(g['images'])} -> {len(out['images'])} ({tex_bytes/1e3:.0f} KB); file {(12+8+len(js)+8+len(blob))/1e6:.2f} MB; dropped hidden unnamed {dropped_hidden}; duplicate names {dups[:12]}")
