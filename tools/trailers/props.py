#!/usr/bin/env python3
"""Makes props.npz, the light shapes trailers.py takes ready-made: the CC0 props that fetch.py brought (Poly Haven), two hulks of the game's own cars, and the longhorns and gators.
   pip install bpy scikit-image fast-simplification;  python3 props.py <source folder> <repo folder>
Needs Blender's Python package. Only to be run again when one is added or gets another weight; run sheet.py first (layers.json says where each prop's picture is)."""
import sys, os, json, math
import numpy as np, bpy
SRC, REPO = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); HERE = os.path.dirname(os.path.abspath(__file__)); out = {}

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def corners(o, smooth=38):      # an object's triangles in the kit's way: y up, every corner with its place, normal and picture place, and the name of its material
    me = o.data; me.calc_loop_triangles(); T = me.loop_triangles; n = len(T)
    if n == 0: return np.zeros((0, 3, 3)), np.zeros((0, 3, 3)), np.zeros((0, 3, 2)), []
    v = np.array([o.matrix_world @ q.co for q in me.vertices]); loops = np.array([t.loops for t in T]); vi = np.array([t.vertices for t in T]); P = v[vi]; P = np.stack([P[..., 0], P[..., 2], -P[..., 1]], -1); uv = np.zeros((n, 3, 2))
    if me.uv_layers.active: u = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", u); uv = u.reshape(-1, 2)[loops]
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); L = np.linalg.norm(f, axis=1, keepdims=True); fu = f / np.maximum(L, 1e-12); key = np.round(P.reshape(-1, 3) * 5000).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1); N = np.zeros((n * 3, 3)); own = np.repeat(fu, 3, 0); big = np.repeat(f, 3, 0); c = math.cos(math.radians(smooth)); order = np.argsort(inv); start = np.flatnonzero(np.r_[True, np.diff(inv[order]) > 0]); ends = np.r_[start[1:], len(order)]
    for a, b in zip(start, ends):      # normals shared where the surface is round, not over an edge
        g = order[a:b]; on = own[g] @ own[g].T > c; q = on @ big[g]; N[g] = q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-12)
    mats = [me.materials[t.material_index].name.split(".")[0] if me.materials and me.materials[t.material_index] else "" for t in T]; ok = L[:, 0] > 1e-10; return P[ok], N.reshape(-1, 3, 3)[ok], uv[ok], [m for m, k in zip(mats, ok) if k]
def thin(o, want, weld=1e-5):      # fewer triangles
    bpy.context.view_layer.objects.active = o
    if o.data.shape_keys: o.shape_key_clear()
    if weld: w = o.modifiers.new("w", "WELD"); w.merge_threshold = weld; bpy.ops.object.modifier_apply(modifier="w")
    o.data.calc_loop_triangles(); n = len(o.data.loop_triangles)
    if n > want: d = o.modifiers.new("d", "DECIMATE"); d.ratio = want / n; d.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier="d")
def join(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        if o.data.users > 1: o.data = o.data.copy()
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    return bpy.context.view_layer.objects.active
def keep(name, P, N, U, tags=None):
    out[name + ".P"] = P.astype(np.float32); out[name + ".N"] = N.astype(np.float16); out[name + ".U"] = U.astype(np.float32)
    if tags is not None: names = sorted(set(tags)); out[name + ".T"] = np.array([names.index(t) for t in tags], np.uint8); out[name + ".names"] = np.array(names)
    lo, hi = P.reshape(-1, 3).min(0), P.reshape(-1, 3).max(0); print(f"{name:24s} {len(P):5d} tris  {np.round(hi - lo, 2)} from {np.round(lo, 2)}")

LAY = json.load(open(HERE + "/layers.json")) if os.path.exists(HERE + "/layers.json") else None
CELL = {n: (lay, k) for lay, l in LAY["props"].items() for k, n in enumerate(l)}
def prop(name, want, pick=None, drop=(), fix=None, smooth=38):
    clear(); bpy.ops.import_scene.gltf(filepath=f"{SRC}/models/{name}/{name}.gltf"); objs = [o for o in bpy.data.objects if o.type == "MESH" and (pick is None or any(o.name.startswith(p) for p in pick)) and not any(d in o.name for d in drop)]
    if fix: fix({o.name: o for o in objs}); bpy.context.view_layer.update()
    o = join(objs); thin(o, want); P, N, U, t = corners(o, smooth); lay, k = CELL.get(name, (None, 0)); U = U % 1.0 if U.size and (U.min() < -.01 or U.max() > 1.01) else U; e = .004
    U = np.stack([(k % 2) * .5 + e + U[..., 0] * (.5 - 2 * e), (k // 2) * .5 + e + (1 - U[..., 1]) * (.5 - 2 * e)], -1); lo, hi = P.reshape(-1, 3).min(0), P.reshape(-1, 3).max(0); P = P - np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]); keep(name, P, N, U)
WELLS = {}
def hulk(name, path, parts, drop=(), dropmat=()):      # one of the game's own cars, only its outside, by what it is made of; its panels keep more triangles than what sits on them
    clear(); bpy.ops.import_scene.gltf(filepath=REPO + "/" + path); everything = []
    hidden = set(json.load(open(os.path.dirname(REPO + "/" + path) + "/car_rig.json"))["hidden"])
    def off(o):
        while o:
            if o.name in hidden: return True
            o = o.parent
        return False
    allo = [o for o in bpy.data.objects if o.type == "MESH" and not off(o) and any(o.name == p or o.name.startswith(p + "_") or o.name.startswith(p + ".") for p in parts) and not any(d in o.name for d in drop)]; WELLS[name] = sorted({round(float(o.matrix_world.translation.x) * -1, 2) for o in bpy.data.objects if o.name in ("Wheel_FR", "Wheel_RR", "Wheel_FL", "Wheel_RL")})
    for o in allo:
        if o.data.users > 1: o.data = o.data.copy()
        gone = [i for i, q in enumerate(o.data.materials) if q and q.name.split(".")[0] in dropmat]
        if gone:
            import bmesh
            b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index in gone], context="FACES"); b.to_mesh(o.data); b.free()
        o.data.calc_loop_triangles(); n = len(o.data.loop_triangles)
        if not n: continue
        thin(o, max(8, n * (.60 if "Skin" in o.name else .55 if o.name in ("Roof", "Hood_T1") else .38 if o.name == "Body_Shell" else .30)), 2e-4); everything.append(corners(o, 32) + (o.name,))
    P = np.concatenate([e[0] for e in everything]); N = np.concatenate([e[1] for e in everything]); U = np.concatenate([e[2] for e in everything]); t = [f"{e[4]}|{m}" for e in everything for m in e[3]]
    P = np.stack([P[..., 2], P[..., 1], -P[..., 0]], -1); N = np.stack([N[..., 2], N[..., 1], -N[..., 0]], -1); g = np.array(["|glass" in q for q in t]); f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); c = P.mean(1) - np.array([0, .6, 0]); c[:, 2] *= .25; bad = g & ((f * c).sum(1) < 0); P[bad] = P[bad][:, ::-1]; N[bad] = -N[bad][:, ::-1]; keep(name, P, N, U, t)      # its nose looks to -z, as everything on a trailer does; its glass looks out
def core(name, floor, wells):      # what fills a hulk under its skin, so that nobody looks through its windows and wheel arches: everything below what one sees from above, a little smaller. wells: where its wheels go
    from scipy import ndimage as nd; from skimage.measure import marching_cubes; import fast_simplification as fs
    P = out[name + ".P"].astype(float); q = .05; lo = P.reshape(-1, 3).min(0) - q * 4; n = np.ceil((P.reshape(-1, 3).max(0) + q * 4 - lo) / q).astype(int); H = np.full((n[0], n[2]), -9.0); L = np.max([np.linalg.norm(P[:, i] - P[:, i - 1], axis=1) for i in range(3)], 0)
    for t, l in zip(P, L):
        if np.ptp(t[:, 1]) > .5 and np.ptp(t[:, 0]) < .03: continue      # an aerial
        k = int(l / q * 1.6) + 2; a, b = np.meshgrid(np.linspace(0, 1, k), np.linspace(0, 1, k)); on = a + b <= 1; w = t[0] + a[on][:, None] * (t[1] - t[0]) + b[on][:, None] * (t[2] - t[0]); i = ((w - lo) / q).astype(int); np.maximum.at(H, (i[:, 0], i[:, 2]), w[:, 1])
    H = nd.grey_closing(H, 3); H = nd.grey_erosion(H, 3) - .055; Y = lo[1] + (np.arange(n[1]) + .5) * q; X = lo[0] + (np.arange(n[0]) + .5) * q; Z = lo[2] + (np.arange(n[2]) + .5) * q; B = np.full_like(H, floor)
    for z in wells: B[(np.abs(X) > .70)[:, None] & (np.abs(Z - z) < .44)[None, :]] = .77
    g = (Y[None, :, None] > B[:, None, :]) & (Y[None, :, None] < H[:, None, :]); f = nd.gaussian_filter(g.astype(np.float32), .55); v, fa, _, _ = marching_cubes(f, .5); v = v * q + lo + q / 2; v, fa = fs.simplify(v.astype(np.float32), fa.astype(np.int32), target_count=520); T = v[fa]; vol = np.einsum("ij,ij->i", T[:, 0], np.cross(T[:, 1], T[:, 2])).sum(); T = T if vol > 0 else T[:, ::-1]; keep(name + "_core", T, soft(T, 40), np.zeros((len(T), 3, 2)))
def soft(P, smooth):
    sys.path.insert(0, HERE); import rig; return rig.smooth(P, smooth)
def flesh(name, parts, want, q=.022, k=.07):      # a beast out of round-ended bones, run together: (a, b, radius at a, radius at b) or (middle, radii)
    from skimage.measure import marching_cubes; import fast_simplification as fs
    pts = np.array([p[0] for p in parts] + [p[1] for p in parts if len(p) == 4]); hi_ = pts.max(0) + .55; lo_ = pts.min(0) - .55; ax = [np.arange(a, b, q) for a, b in zip(lo_, hi_)]; X = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32); d = None
    for p in parts:
        if len(p) == 4: a, b = np.array(p[0], np.float32), np.array(p[1], np.float32); h = np.clip(((X - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); e = np.linalg.norm(X - a - h[..., None] * (b - a), axis=-1) - (p[2] + (p[3] - p[2]) * h)
        else: c, r = np.array(p[0], np.float32), np.array(p[1], np.float32); u = (X - c) / r; l = np.linalg.norm(u, axis=-1); e = l * (l - 1) / np.maximum(np.linalg.norm(u / r, axis=-1), 1e-6)
        if d is None: d = e
        else: h = np.clip(.5 + .5 * (d - e) / k, 0, 1); d = d * (1 - h) + e * h - k * h * (1 - h)
    v, fa, _, _ = marching_cubes(d, 0.0); v = v * q + lo_; v, fa = fs.simplify(v.astype(np.float32), fa.astype(np.int32), target_count=want); T = v[fa]; vol = np.einsum("ij,ij->i", T[:, 0], np.cross(T[:, 1], T[:, 2])).sum(); T = T if vol > 0 else T[:, ::-1]; keep(name, T, soft(T, 70), np.zeros((len(T), 3, 2)))
def cow(head, turn):      # a longhorn without its horns and tail; it looks to -z. head = how high it holds it, turn = to which side
    h, t = head, turn; b = [((0, .90, .06), (.30, .34, .66)), ((0, .80, .10), (.27, .28, .52)), ((0, .95, -.46), (.24, .33, .30)), ((0, 1.0, .52), (.27, .25, .28)), ((0, 1.19, -.42), (0, 1.17, .62), .055, .05)]
    for s in (-1, 1):
        b += [((s * .17, 1.12, .44), (s * .19, 1.02, .60), .07, .10), ((s * .17, .74, -.48), (s * .165, .42, -.50), .105, .058), ((s * .165, .42, -.50), (s * .16, .04, -.47), .055, .05), ((s * .18, .82, .56), (s * .185, .46, .66), .14, .062), ((s * .185, .46, .66), (s * .17, .04, .58), .055, .05), ((s * .19 + t * .8, 1.27 + h, -1.0), (s * .30 + t * .8, 1.25 + h, -.97), .035, .022)]
    return b + [((0, 1.0, -.56), (t * .6, 1.20 + h * .8, -.92), .21, .14), ((0, .78, -.60), (t * .5, .98 + h * .7, -.88), .10, .07), ((t * .8, 1.25 + h, -.99), (t * 1.15, 1.0 + h * 1.0, -1.32), .125, .078), ((t * 1.17, .985 + h, -1.35), (.082, .072, .07))]
def gator(bend):      # 2.7 m from nose to tail, flat on its belly
    b = [((0, .17, 0), (.25, .135, .62)), ((0, .15, -.55), (.17, .115, .30)), ((0, .16, -.62), (bend * -.10, .17, -.86), .115, .12), ((bend * -.10, .175, -.86), (bend * -.17, .125, -1.12), .125, .085), ((bend * -.17, .115, -1.10), (bend * -.24, .10, -1.42), .085, .068), ((bend * -.24, .12, -1.42), (.085, .05, .06))]; p = [(0, .16, .50), (bend * .05, .15, .80), (bend * .16, .13, 1.08), (bend * .30, .11, 1.32), (bend * .47, .09, 1.52)]; r = (.17, .13, .095, .062, .03)
    b += [(p[i], p[i + 1], r[i], r[i + 1]) for i in range(4)]
    for s in (-1, 1): b += [((s * .20, .15, -.40), (s * .37, .09, -.46), .062, .048), ((s * .37, .09, -.46), (s * .40, .035, -.62), .045, .038), ((s * .22, .15, .40), (s * .41, .10, .36), .075, .055), ((s * .41, .10, .36), (s * .46, .035, .52), .05, .04), ((bend * -.10 + s * .062, .285, -.92), (.036, .036, .045))]
    return b

if __name__ == "__main__":
    prop("metal_jerrycan", 460); prop("metal_jerrycan_green", 340, pick=["metal_jerrycan_green_body"]); prop("barrel_03", 230); prop("Barrel_02", 260); prop("wooden_crate_01", 420, pick=["wooden_crate_01", "wooden_crate_01_lid"], drop=("latch",)); prop("cardboard_box_01", 90); prop("old_tyre", 420); prop("small_lpg_tank", 520)
    prop("old_military_crate", 420, pick=["old_military_crate_a", "old_military_crate_lid_a"]); prop("covered_car", 2300, pick=["covered_car"], drop=("wheel",), smooth=60)
    hulk("sedan", "assets/cars/muscle/road_runner_z.glb", ["Body", "Body_Shell", "Roof", "Bumper_Rear", "Door_FR_Skin", "Door_RR_Skin", "Door_FL_Skin", "Door_RL_Skin", "TrunkLid_Skin", "Quarter_RR", "Quarter_RL", "Fender_FR", "Fender_FL", "Hood_T1", "Front_Stock", "Glass_ws", "Glass_rw", "Glass_dq", "Glass_pl", "Glass_df", "Glass_dr"], dropmat=("rust", "flat_m50_r70", "flat_m50_r90", "flat_m50_r50", "gauge"))
    hulk("pickup", "assets/cars/pickup/pickup.glb", ["Body", "Body_Shell", "Roof", "Bumper_Rear", "Door_FR", "Door_FL", "Bed_Side_R", "Bed_Side_L", "Fender_FR", "Fender_FL", "Fender_Back", "Hood_T1", "Tailgate", "Front_Stock", "Nose", "Hood_Dark", "Glass_ws", "Glass_rw", "Glass_dp", "Glass_df", "Flare"], drop=("Wiper", "Crank", "Fuel"))
    core("sedan", .34, WELLS["sedan"]); core("pickup", .46, WELLS["pickup"]); flesh("cow1", cow(.05, 0), 720); flesh("cow2", cow(-.28, .10), 720); flesh("cow3", cow(.12, -.16), 720); flesh("gator1", gator(1), 760, q=.016, k=.05); flesh("gator2", gator(-.7), 760, q=.016, k=.05)
    np.savez_compressed(HERE + "/props.npz", **out); print("%.0f KB" % (os.path.getsize(HERE + "/props.npz") / 1024))
