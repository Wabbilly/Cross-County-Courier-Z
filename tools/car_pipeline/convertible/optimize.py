#!/usr/bin/env python3
"""The convertible, step 2 of 2: from the raw export to the light model the game ships.

  python3 optimize.py raw.glb raw_meta.json crew.json out.glb out_rig.json [--report]

It grew out of tools/car_pipeline/optimize_car.py (the first car) and does the same: every named part stays a part, everything without a name joins the nearest
named one, corners are thinned out to an error in metres, colours without a picture go into the corners. New here:
  * his legs get their bones back (crew.json has the weights), as a skin with eight joints: Leg_root and the seven that partner_rig.gd bends
  * within a part, plain materials that shine nearly alike become one, and so do small bits with a dirt picture nobody can make out: fewer things to draw
  * triangles that a part itself covers from all sides are taken out (../hidden.py), but not on the sheets that dent
  * it counts what is on the screen for each full build, against the first car's limits
"""
import io, json, os, re, struct, sys, hashlib
import numpy as np
import meshoptimizer as mo
from PIL import Image
sys.path.insert(1, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from hidden import take_out

import ctypes
from meshoptimizer._loader import lib as _lib
_u32p, _f32p = ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_float)
_simp = _lib.meshopt_simplifyWithAttributes
_simp.restype = ctypes.c_size_t
_simp.argtypes = [_u32p, _u32p, ctypes.c_size_t, _f32p, ctypes.c_size_t, ctypes.c_size_t, _f32p, ctypes.c_size_t, _f32p, ctypes.c_size_t,
                  ctypes.POINTER(ctypes.c_ubyte), ctypes.c_size_t, ctypes.c_float, ctypes.c_uint, _f32p]

RAW, META, CREW, OUT, OUT_RIG = sys.argv[1:6]

# ---------------------------------------------------------------- tuning
# Error budget in metres and a triangle floor, by the first rule whose prefix matches the node path.
# floor keeps enough vertices on panels that have to show dents.
RULES = [   # prefix (ends with _ or T) or exact node name, error in metres, triangle floor, prune loose bits smaller than the error
    ("Engine_", 0.007, 0, True), ("EngineBay", 0.007, 0, True), ("Under_", 0.005, 0, True), ("EngineTop_", 0.003, 0, True),
    ("Body_Shell", 0.0016, 700, False), ("Hood_Dark", 0.012, 0, False), ("DoorHole_", 0.010, 0, False),
    ("Fender_FL_Skin", 0.0026, 700, False), ("Fender_FR_Skin", 0.0026, 700, False), ("Fender_FL_Skin_Pop", 0.0026, 700, False), ("Fender_FR_Skin_Pop", 0.0026, 700, False),
    ("Door_FL_Skin", 0.0026, 560, False), ("Door_FR_Skin", 0.0026, 560, False), ("Quarter_RL_Skin", 0.0026, 700, False), ("Quarter_RR_Skin", 0.0026, 700, False),
    ("Hood_T", 0.0026, 620, False), ("TrunkLid_Skin", 0.0016, 620, False), ("Nose_Skin", 0.0016, 900, False), ("Nose_Skin_Pop", 0.0016, 900, False), ("Bumper_Rear_Skin", 0.0030, 900, False),
    ("Plate_T2_FenderFL", 0.0030, 0, True), ("Plate_T2_FenderFR", 0.0030, 0, True), ("Quarter_RR_Mesh", 0.0012, 0, False), ("Front_Stock", 0.0016, 0, True),      # the slots in the plate, the aerial, the driving lamps: thin things
    ("Fender_FL_Mesh", 0.0018, 0, False), ("Fender_FR_Mesh", 0.0018, 0, False), ("Plate_Stock_DoorFL", 0.0010, 0, False), ("Plate_Stock_DoorFR", 0.0010, 0, False), ("Door_FL_Mesh", 0.0020, 0, True), ("Door_FR_Mesh", 0.0020, 0, True),
    ("Front_T2", 0.0042, 0, True), ("Front_", 0.0032, 0, True), ("Plate_T2_", 0.0050, 0, True), ("Plate_", 0.0038, 0, True), ("Cage_T4", 0.0045, 0, True), ("Cage_", 0.0050, 0, True), ("Wing_T2", 0.0055, 0, True), ("Wing_T3", 0.0046, 0, True), ("Wing_", 0.0036, 0, True), ("Win_", 0.0024, 0, True), ("Nose_Pods", 0.0018, 0, False),
    ("HeadlightGun_", 0.001, 0, False), ("Gun_T", 0.0017, 0, True), ("Mag_T", 0.0016, 0, True), ("Driver_Handgun", 0.001, 0, False), ("Gunner_Handgun", 0.001, 0, False),
    ("Wheel_", 0.0030, 0, False), ("Rim0_", 0.0036, 0, False), ("Rim1_", 0.0028, 0, False), ("Rim2_", 0.0028, 0, False),
    ("Cargo_", 0.004, 0, False), ("Fuel_", 0.0028, 0, False), ("TowHitch", 0.003, 0, False), ("TowBall", 0.002, 0, False), ("Trunk", 0.004, 0, True),
    ("Stripes_", 0.0014, 0, False), ("Holes_L1", 0.0, 0, False), ("Holes_L2", 0.0, 0, False), ("Glass_ws", 0.0020, 0, False), ("Crack_ws", 0.0020, 0, False),
    ("Headlamps", 0.0040, 0, True), ("Headlamps_Pop", 0.0028, 0, True), ("Headlamp_", 0.0028, 0, True), ("Nose_Lights_Pop", 0.0028, 0, True), ("Bumper_Rear_Mesh", 0.0042, 0, True), ("Nose_Mesh", 0.0026, 0, True),
    ("Steering_Wheel", 0.0018, 0, False), ("Cockpit", 0.0052, 0, True), ("Seat_Driver", 0.004, 0, False), ("Shifter", 0.0025, 0, False), ("Windshield", 0.0022, 0, False), ("Wiper_", 0.0014, 0, False),
    ("Partner_Turn", 0.0028, 0, True), ("Safety_", 0.0024, 0, False), ("Body", 0.0048, 0, True),
]
ROUGH = {"weld": 0.0048}      # materials that may be thinned out more than their part: weld beads, a hundred little blobs along one seam
DEFAULT_RULE = (0.004, 0, False)
TEX_MAX = 512            # longest side of any texture after shrinking
TEX_SCALE = 0.5          # every texture is halved first (they were authored for a desktop browser)
KEEP_SEPARATE = {"paint", "paintD", "stripe", "stripeD", "glass", "crack", "holeD", "holeR", "amber", "tail", "tail2", "bulb"}   # the game recolours or fades these

# The two leads (Crew_Driver, Crew_Gunner and everything under them) get an error budget per piece: the legs are barely
# seen and go furthest, the hands are what the eye lands on and go least.
def crew_rule(name):
    if "_Hand" in name or name.endswith("_Sunglasses"): return 0.0022
    if name == "Crew_Gunner_Head": return 0.0038      # (most of it is his hair)
    if name.endswith("_Head"): return 0.0030
    if name.endswith("_Upper"): return 0.0042
    if name.startswith("Crew_Driver_Arm"): return 0.0016      # (right in front of the driver's eyes)
    if "_Arm" in name: return 0.0030
    if name.endswith("_Legs"): return 0.0042
    return 0.0085      # the driver's legs, down in the footwell
CREW_NORMAL, CREW_COLOR = 0.26, 0.10      # how much a bent normal or another colour counts against a millimetre of shape
# Small bits whose picture is only dirt take its middle colour instead: a chrome ring is not worth a draw call of its own
PLAIN = {"chrome", "chromeD", "canRed", "jerry", "canvas", "wood", "woodD", "brushed", "prust", "rust", "olive", "comp", "alloy"}
PLAIN_ALWAYS = {"chrome", "chromeD"}      # these everywhere on this car: it has no chrome bumper that would show its specks
PLAIN_UNDER = 0.05      # square metres of it in one part
FOLD_NEAR, FOLD_SMALL = 0.45, 0.03      # plain materials of one part become one when they shine this much alike, or when there is less than so many square metres of it

def rule_for(path):
    """The node's own rule if it has one, else its nearest ancestor's (without the floor, which is per panel)."""
    if any(n.startswith(("Crew_Driver", "Crew_Gunner")) for n in path):
        return crew_rule(path[-1]), 0, False
    for depth, name in enumerate(reversed(path)):
        for pre, err, floor, prune in RULES:
            if name == pre or (pre.endswith(("_", "T")) and name.startswith(pre)):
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
AUTHORED = {"paint", "paintD", "stripe", "stripeD", "plate", "grille", "glass", "crack", "holeD", "holeR", "gauge"}
# The two leads' materials are named crew_<what> by the Dev Tool (data/crew_seated.json, tools/crew_pipeline). To keep their
# draw calls down, only the textures that carry a picture stay textures: the painted faces, the 70s shirt print, the football
# pad's stripes and the bandana's dots. Every other crew texture (leather, suede, denim with its wear, cords, hair, tee, tire
# rubber) is read at each vertex, blurred, and becomes vertex colour, and all the crew's untextured and flattened surfaces in
# a piece share one two-sided material. Seen from the chase camera the weave and grain are too fine to miss.
CREW_KEEP_TEX = ("face", "shirt", "pad", "bandana")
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
for i, m in enumerate(out_mats):
    pbr = m.get("pbrMetallicRoughness", {})
    if "baseColorTexture" in pbr or m.get("alphaMode", "OPAQUE") != "OPAQUE" or "extensions" in m or m.get("name") in KEEP_SEPARATE:
        continue
    if any(v > 0 for v in m.get("emissiveFactor", [0, 0, 0])):
        continue
    mt = min(M_STEPS, key=lambda v: abs(v - pbr.get("metallicFactor", 1.0)))
    rg = min(R_STEPS, key=lambda v: abs(v - pbr.get("roughnessFactor", 1.0)))
    flat_of[i] = CREW_FLAT if (m.get("name") or "").startswith("crew_") else (mt, rg, bool(m.get("doubleSided", False)))
    flat_color[i] = pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]
flat_ids, flat_key = {}, {}
def flat_id(k):
    """The shared plain material for one kind of shine, made when it is first asked for."""
    if k not in flat_ids:
        flat_ids[k] = len(out_mats); flat_key[len(out_mats)] = k
        out_mats.append({"name": "crew_flat", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0.0, "roughnessFactor": 0.7}, "doubleSided": True} if k == CREW_FLAT else
            {"name": "flat_m%02d_r%02d%s" % (round(k[0] * 100), round(k[1] * 100), "_2s" if k[2] else ""), "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": k[0], "roughnessFactor": k[1]}, **({"doubleSided": True} if k[2] else {})})
    return flat_ids[k]
_mean = {}
def mean_color(mi):
    """The middle colour of a material's picture times its own colour, linear."""
    if mi not in _mean:
        pbr = out_mats[mi]["pbrMetallicRoughness"]; im = g["images"][g["textures"][pbr["baseColorTexture"]["index"]]["source"]]; v = views[im["bufferView"]]; o = v.get("byteOffset", 0)
        a = np.asarray(Image.open(io.BytesIO(BIN[o:o + v["byteLength"]])).convert("RGB"), np.float64) / 255.0
        lin = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).reshape(-1, 3).mean(0)
        _mean[mi] = (lin * np.array(pbr.get("baseColorFactor", [1, 1, 1, 1])[:3])).tolist()
    return _mean[mi]
def plain_key(mi):
    pbr = out_mats[mi]["pbrMetallicRoughness"]
    return (min(M_STEPS, key=lambda v: abs(v - pbr.get("metallicFactor", 1.0))), min(R_STEPS, key=lambda v: abs(v - pbr.get("roughnessFactor", 1.0))), bool(out_mats[mi].get("doubleSided", False)))
def area_of(P, idx):
    t = P[idx.reshape(-1, 3)]
    return float(np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1).sum() / 2)
def fold(pending):
    """Within one part: plain materials that shine nearly alike, or that cover next to nothing, become one."""
    left = {k: v for k, v in pending.items() if flat_key[k] != CREW_FLAT}; done = {k: v for k, v in pending.items() if flat_key[k] == CREW_FLAT}
    size = {k: sum(area_of(P, idx) for P, _, _, idx in v) for k, v in left.items()}
    while left:
        k = min(left, key=lambda q: size[q]); others = [q for q in list(left) + [d for d in done if flat_key[d] != CREW_FLAT] if q != k]
        if others:
            far = lambda q: abs(flat_key[q][0] - flat_key[k][0]) * 0.8 + abs(flat_key[q][1] - flat_key[k][1])
            j = min(others, key=lambda q: (far(q), -size[q]))
            if size[k] < FOLD_SMALL or far(j) <= FOLD_NEAR:
                kj, kk = flat_key[j], flat_key[k]; both = flat_id((kj[0], kj[1], kj[2] or kk[2])); home = left if j in left else done
                parts = home.pop(j) + left.pop(k); total = size[j] + size[k]
                home.setdefault(both, []).extend(parts); size[both] = total if both in (j, k) or both not in size else size[both] + total
                continue
        done.setdefault(k, []).extend(left.pop(k))
    return done

# ---------------------------------------------------------------- gather geometry per kept node
class Out:
    def __init__(self, name, src, parent):
        self.name, self.src, self.parent, self.kids, self.geo = name, src, parent, [], {}     # geo: material -> list of (P, N, UV)
        self.merge_kids = {}
kept, hidden = [], set(meta["hidden"])

def path_of(o):
    p = []
    while o is not None:
        p.append(o.name); o = o.parent
    return p[::-1]

def add_mesh(target, mesh_i, M):
    R = M[:3, :3]
    NM = np.linalg.inv(R).T
    flip = np.linalg.det(R) < 0
    for prim in g["meshes"][mesh_i]["primitives"]:
        at = prim["attributes"]
        P = read_acc(at["POSITION"]).astype(np.float64)
        N = read_acc(at["NORMAL"]).astype(np.float64) if "NORMAL" in at else None
        UV = read_acc(at["TEXCOORD_0"]).astype(np.float32) if "TEXCOORD_0" in at else None
        idx = read_acc(prim["indices"]).reshape(-1).astype(np.int64) if "indices" in prim else np.arange(len(P))
        P = (P @ R.T + M[:3, 3])[idx]
        if N is None:
            tri = P.reshape(-1, 3, 3); fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); N = np.repeat(fn, 3, axis=0)
        else:
            N = (N @ NM.T)[idx]
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        UV = UV[idx] if UV is not None else np.zeros((len(P), 2), np.float32)
        if flip:
            P = P.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); N = N.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); UV = UV.reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2)
        target.geo.setdefault(mat_map[prim.get("material", 0)], []).append((P.astype(np.float32), N.astype(np.float32), UV))

dropped_hidden = 0
def walk(ni, target, M):
    """ni is an unnamed node (or the kept node itself): add its meshes to target, descend."""
    global dropped_hidden
    n = nodes[ni]
    if "mesh" in n:
        add_mesh(target, n["mesh"], M)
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

def edge_locks(P, idx, tol=0.0010):
    """The corners along a panel's edge that have to stay, so the gap beside it stays an even line: every edge, straightened to within tol."""
    _, inv = np.unique(np.round(P * 20000).astype(np.int64), axis=0, return_inverse=True); inv = inv.reshape(-1)
    t = inv[idx.reshape(-1, 3)]; E = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); S = np.sort(E, axis=1)
    u, cnt = np.unique(S, axis=0, return_counts=True); near = {}
    for a, b in u[cnt == 1]: near.setdefault(int(a), []).append(int(b)); near.setdefault(int(b), []).append(int(a))
    pos = np.zeros((inv.max() + 1, 3)); pos[inv] = P; keep, seen = set(), set()
    def thin(l):      # Douglas and Peucker
        if len(l) < 3: return
        a, b = pos[l[0]], pos[l[-1]]; d = b - a; q = pos[l[1:-1]] - a; L2 = float(d @ d); k = np.clip(q @ d / L2, 0, 1) if L2 > 1e-12 else np.zeros(len(q)); off = np.linalg.norm(q - np.outer(k, d), axis=1); i = int(off.argmax())
        if off[i] > tol: keep.add(l[i + 1]); thin(l[:i + 2]); thin(l[i + 1:])
    for start in sorted(near, key=lambda v: len(near[v]) == 2):
        for first in near[start]:
            if (start, first) in seen: continue
            l = [start, first]; seen.update([(start, first), (first, start)])
            while len(near[l[-1]]) == 2 and l[-1] != start:
                nx = [v for v in near[l[-1]] if v != l[-2]]
                if not nx or (l[-1], nx[0]) in seen: break
                seen.update([(l[-1], nx[0]), (nx[0], l[-1])]); l.append(nx[0])
            keep.update([l[0], l[-1]])
            if l[0] == l[-1] and len(l) > 4: m = len(l) // 2; keep.add(l[m]); thin(l[:m + 1]); thin(l[m:])
            else: thin(l)
    lock = np.zeros(inv.max() + 1, np.uint8); lock[list(keep)] = 1
    return lock[inv]

def simplify(P, N, UV, idx, err, floor_tris, use_uv, prune=False, lock=None):
    if err <= 0 or len(idx) <= max(floor_tris * 3, 36):
        return idx
    dest = np.zeros(len(idx), np.uint32)
    attrs = np.ascontiguousarray(np.concatenate([N, UV] if use_uv else [N], axis=1).astype(np.float32))
    weights = np.array([0.6, 0.6, 0.6] + ([0.3, 0.3] if use_uv else []), np.float32)
    Pc = np.ascontiguousarray(P, np.float32); idx = np.ascontiguousarray(idx, np.uint32)
    n = _simp(dest.ctypes.data_as(_u32p), idx.ctypes.data_as(_u32p), len(idx), Pc.ctypes.data_as(_f32p), len(Pc), 12,
              attrs.ctypes.data_as(_f32p), attrs.shape[1] * 4, weights.ctypes.data_as(_f32p), len(weights), None if lock is None else lock.ctypes.data_as(ctypes.POINTER(ctypes.c_ubyte)),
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

report = []; never_seen = 0
DENTS = "_Skin(_Pop)?$|^Body_Shell$|^Hood_T|^Crew_Gunner_Legs$"      # what gets dents, or bends, may show what lies under it now
for o in kept:
    path = path_of(o) if not getattr(o, "is_merge", False) else path_of(o.owner) + [o.name]
    err, floor, prune = rule_for(path)
    o.surfaces = []
    pending = {}
    before = after = 0
    total_before = sum(sum(len(p[0]) for p in parts) for parts in o.geo.values()) // 3
    own = err
    for mi, parts in o.geo.items():
        err = max(own, ROUGH.get(out_mats[mi].get("name"), 0.0)) if own > 0 else own
        P = np.concatenate([p[0] for p in parts]); N = np.concatenate([p[1] for p in parts]); UV = np.concatenate([p[2] for p in parts])
        use_uv = has_tex(mi)
        before += len(P) // 3
        tint = None
        if crew_flatten(mi) and err > 0:
            C = crew_colors(mi, UV); key = np.concatenate([np.round(P * 20000).astype(np.int64), np.round(N * 6).astype(np.int64)], axis=1)
            _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1); cnt = np.bincount(inv)[:, None]
            avg = lambda A: np.stack([np.bincount(inv, A[:, k].astype(np.float64)) for k in range(A.shape[1])], 1) / cnt
            N1, tint = avg(N), avg(C)[:, :3]; N1 /= np.maximum(np.linalg.norm(N1, axis=1, keepdims=True), 1e-9)
            P, N, UV, idx = P[first], N1.astype(np.float32), UV[first], drop_degenerate(inv.astype(np.uint32))
            attrs = np.ascontiguousarray(np.concatenate([N, tint / 255.0], axis=1).astype(np.float32)); wt = np.array([CREW_NORMAL] * 3 + [CREW_COLOR] * 3, np.float32); Pc = np.ascontiguousarray(P, np.float32); idx = np.ascontiguousarray(idx, np.uint32); dest = np.zeros(len(idx), np.uint32)
            n = _simp(dest.ctypes.data_as(_u32p), idx.ctypes.data_as(_u32p), len(idx), Pc.ctypes.data_as(_f32p), len(Pc), 12, attrs.ctypes.data_as(_f32p), attrs.shape[1] * 4, wt.ctypes.data_as(_f32p), len(wt), None, 0, float(err), mo.SIMPLIFY_ERROR_ABSOLUTE, None)
            idx = drop_degenerate(dest[:n].copy())
            if len(idx) == 0: continue
        elif err > 0 and floor == 0 and not authored(mi):
            r = rebuild(P, err, prune, use_uv)
            if r is None:
                continue
            P, N, UV, idx = r
        else:
            P, N, UV, idx = weld(P, N, UV, use_uv)
            idx = drop_degenerate(idx)
            share = len(idx) / 3 / max(1, total_before)
            idx = drop_degenerate(simplify(P, N, UV, idx, err, floor * share, use_uv, prune, edge_locks(P, idx) if floor else None))
            if len(idx) == 0:
                continue
        if tint is not None:      # (carried through compact() in place of the picture's layout)
            both = np.concatenate([UV, tint], axis=1); P, N, both, idx = compact(P, N, both, idx); UV, tint = both[:, :2], both[:, 2:]
        else: P, N, UV, idx = compact(P, N, UV, idx)
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        after += len(idx) // 3
        mname = out_mats[mi].get("name")
        if use_uv and mname in PLAIN and (mname in PLAIN_ALWAYS or area_of(P, idx) < PLAIN_UNDER):
            col = np.tile(np.array([round(min(1.0, c) * 255) for c in mean_color(mi)] + [255], np.uint8), (len(P), 1))
            pending.setdefault(flat_id(plain_key(mi)), []).append((P.astype(np.float32), N.astype(np.float32), col, idx))
        elif mi in flat_of:
            fc = to_srgb(flat_color[mi]) if flat_of[mi] == CREW_FLAT else flat_color[mi]
            col = np.tile(np.array([round(min(1.0, c) * 255) for c in fc] + [255], np.uint8), (len(P), 1))
            pending.setdefault(flat_id(flat_of[mi]), []).append((P.astype(np.float32), N.astype(np.float32), col, idx))
        elif crew_flatten(mi) or (crew_name(mi) is not None and use_uv and len(idx) < 180 and not crew_name(mi).startswith("face") and "--crew-textures" not in sys.argv):
            # (a kept texture on a scrap of a piece, like the shirt's cuffs on the forearms, is not worth a draw call either)
            pending.setdefault(flat_id(CREW_FLAT), []).append((P.astype(np.float32), N.astype(np.float32), crew_colors(mi, UV) if tint is None else np.concatenate([np.round(tint), np.full((len(tint), 1), 255)], 1).astype(np.uint8), idx))
        else:
            o.surfaces.append((mi, P.astype(np.float32), N.astype(np.float32), UV.astype(np.float32) if use_uv else None, idx, None))
        if "--mats" in sys.argv and o.name in sys.argv:
            print("   ", o.name, out_mats[mi].get("name"), len(idx) // 3)
    for fm, parts in fold(pending).items():
        off, Ps, Ns, Cs, Is = 0, [], [], [], []
        for P, N, col, idx in parts:
            Ps.append(P); Ns.append(N); Cs.append(col); Is.append(idx + off); off += len(P)
        o.surfaces.append((fm, np.concatenate(Ps), np.concatenate(Ns), None, np.concatenate(Is).astype(np.uint32), np.concatenate(Cs)))
    if err > 0 and not re.search(DENTS, o.name): o.surfaces, gone = take_out(o.surfaces, out_mats); after -= gone; never_seen += gone
    o.tris = after
    report.append((before, after, "/".join(path), err))

# ---------------------------------------------------------------- write
out = {"asset": {"version": "2.0", "generator": "Cross Country Courier Z, the convertible"}, "scene": 0, "scenes": [{"nodes": [0]}],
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

# ---------- his legs bend. The file with the people says how much each corner goes with each of the seven bones; thinned out, a corner still stands where it stood, so it is found again by its place
LEGS, RIG_JOINTS = "Crew_Gunner_Legs", ["Leg_root"]
def leg_weights():
    c = json.load(open(CREW)); d = c["people"]["Crew_Gunner"]["P_Rig"]; import base64
    B = base64.b64decode(c["blob"]); n = d["nv"]
    P = np.frombuffer(B, "<u2", n * 3, d["pos"]).reshape(n, 3) / 65535.0 * np.array(d["pext"]) + np.array(d["pmin"])
    RIG_JOINTS.extend("Leg_" + b for b in d["bones"])
    return P, np.frombuffer(B, np.uint8, n * 4, d["si"]).reshape(n, 4), np.frombuffer(B, np.uint8, n * 4, d["sw"]).reshape(n, 4)
LEG_P, LEG_I, LEG_W = leg_weights()
def legs_for(P):
    from scipy.spatial import cKDTree
    d, i = cKDTree(LEG_P).query(P)
    assert d.max() < 2e-4, "a corner of his legs is %.4f m from where it was" % d.max()
    w = LEG_W[i].copy(); j = LEG_I[i].astype(np.uint8) + 1; j[w == 0] = 0      # (joint 0 is the root, which never moves)
    return j, w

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
        if o.name == LEGS:
            j, w = legs_for(P); at["JOINTS_0"] = add_acc(j, "VEC4", 5121, 34962); at["WEIGHTS_0"] = add_acc(w, "VEC4", 5121, 34962); out["accessors"][at["WEIGHTS_0"]]["normalized"] = True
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
        if o.name == LEGS: n["skin"] = 0
    extra = []
    if any(k.name == LEGS for k in o.kids):      # the bones stand beside the mesh, all seven under one root, and none of them turned: a bone's pose says how its part has moved since he stood straight
        first = len(out["nodes"])
        for b in RIG_JOINTS: out["nodes"].append({"name": b})
        out["nodes"][first]["children"] = list(range(first + 1, first + len(RIG_JOINTS))); extra = [first]
        out["skins"] = [{"name": "Legs", "joints": list(range(first, first + len(RIG_JOINTS))), "skeleton": first, "inverseBindMatrices": add_acc(np.tile(np.eye(4, dtype=np.float32).T.reshape(1, 16), (len(RIG_JOINTS), 1)), "MAT4", 5126, None)}]
    kids = extra + [write_node(k) for k in o.kids]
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
rig = {"hidden": sorted(h for h in hidden if h in names), "pieces": meta["pieces"], "zones": meta["zones"],
       "triangles": total, "triangles_default_look": vis_default, "nodes": len(kept), "materials": len(out["materials"]), "surfaces": sum(len(o.surfaces) for o in kept)}
json.dump(rig, open(OUT_RIG, "w"), separators=(",", ":"))
report.sort(reverse=True)
if "--report" in sys.argv:
    for b, a, p, e in report[:400]:
        print(f"{b:7d} -> {a:6d}  {p}  (err {e})")
print(f"{never_seen} triangles that nobody can ever see were taken out")
print(f"raw {meta['tris']:.0f} tris -> merged+welded {sum(r[0] for r in report)} -> {total} tris  (default look {vis_default})")
print(f"surfaces (draw calls if everything showed): {sum(len(o.surfaces) for o in kept)}; shared plain materials {len(flat_ids)}")
print(f"nodes {len(nodes)} -> {len(kept)}; materials {len(g['materials'])} -> {len(out['materials'])}; textures {len(g['images'])} -> {len(out['images'])} ({tex_bytes/1e3:.0f} KB); file {(12+8+len(js)+8+len(blob))/1e6:.2f} MB; dropped hidden unnamed {dropped_hidden}; duplicate names {dups[:12]}")

# ---------------------------------------------------------------- what is on the screen
def shows(name, k):
    """Would the game draw this part in the build k (0 stock, 1 to 4)? The rules of CarRig.apply() for this car."""
    t = "Stock" if k == 0 else "T%d" % k; gun = max(1, k); fuel = [("Fuel_Stock",), ("Fuel_Stock",), ("Fuel_BigTank",), ("Fuel_Cell",), ("Fuel_Cell",)][k][0]; rim = [0, 0, 1, 2, 2][k]
    if name.endswith("_Pop"): return False
    for pre in ("Front_", "Plate_", "Cage_", "Wing_"):
        if name.startswith(pre): return name == pre + t or name.startswith(pre + t + "_")
    if name.endswith("_Pop"): return False
    if name.startswith("Win_T"): return name.startswith("Win_T%d_" % k)
    if name.startswith(("Gun_T", "Mag_T")): return name[4:] == "T%d" % gun
    if name.startswith("Hood_T"): return name == "Hood_T%d" % gun
    if name.startswith("EngineTop_"): return name == "EngineTop_T%d" % gun
    if name.startswith("Fuel_"): return name.startswith(fuel) and name != "Fuel_Cell"      # (the cell itself is under the trunk lid)
    if name.startswith("Rim"): return name.startswith("Rim%d_" % rim)
    if name in ("HeadlightGun_L", "HeadlightGun_R", "Nose_Pods"): return k > 0
    if name.startswith("HeadlightGun_T"): return False      # stowed
    if name.startswith(("Engine", "Under_", "Trunk", "Cargo_", "Stripes_", "Holes_", "Crack_", "Flash_", "Driver_Handgun", "Gunner_Handgun")) and name != "TrunkLid" and not name.startswith("TrunkLid"): return False
    if name.endswith(("_Open", "_Gloved", "_Sunglasses", "_Slide")): return False
    return True
def on_screen(k):
    d = t = 0; by = {}
    for o in kept:
        if all(shows(p, k) for p in (path_of(o) if not getattr(o, "is_merge", False) else path_of(o.owner) + [o.name])):
            d += len(o.surfaces); t += o.tris; top = (path_of(o) + ["", ""])[2] or "Body"; by.setdefault(top, [0, 0]); by[top][0] += len(o.surfaces); by[top][1] += o.tris
    return d, t, by
for k in range(5):
    d, t, by = on_screen(k)
    print("%-6s %3d things to draw, %6d triangles" % (["stock", "T1", "T2", "T3", "T4"][k], d, t), "" if d <= 210 and t <= 55000 else "  OVER the first car's 210 and 55,000")
    if "--report" in sys.argv: print("       " + ", ".join("%s %d/%d" % (n, v[0], v[1]) for n, v in sorted(by.items(), key=lambda q: -q[1][1])))
