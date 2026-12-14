"""Small helpers for building low-poly models in code and writing them as .glb files.
Model space matches the car: x forward, y up, z toward the passenger side, metres."""
import json, struct
import numpy as np

class Mesh:
    """Triangle soup for one node, grouped by material name."""
    def __init__(self):
        self.tris = {}                                   # material -> list of (3,3) float arrays
    def tri(self, mat, a, b, c):
        self.tris.setdefault(mat, []).append(np.array([a, b, c], np.float64))
    def quad(self, mat, a, b, c, d):                     # a-b-c-d going round
        self.tri(mat, a, b, c); self.tri(mat, a, c, d)
    def box(self, mat, center, size, rot_y=0.0, rot_z=0.0):
        cx, cy, cz = center; sx, sy, sz = (s / 2 for s in size)
        P = np.array([[x, y, z] for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)])
        cz_, sz_ = np.cos(rot_z), np.sin(rot_z); cy_, sy_ = np.cos(rot_y), np.sin(rot_y)
        P = P @ np.array([[cz_, sz_, 0], [-sz_, cz_, 0], [0, 0, 1]]) @ np.array([[cy_, 0, -sy_], [0, 1, 0], [sy_, 0, cy_]]) + np.array(center)
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            self.quad(mat, *(P[i] for i in f))
    def cylinder(self, mat, a, b, r, seg=12, cap_mat=None, r2=None):
        a, b = np.array(a, float), np.array(b, float); ax = b - a; ax /= np.linalg.norm(ax)
        u = np.cross(ax, [0, 1, 0] if abs(ax[1]) < 0.9 else [1, 0, 0]); u /= np.linalg.norm(u); v = np.cross(ax, u)
        r2 = r if r2 is None else r2
        ring = lambda c, rr: [c + rr * (np.cos(t) * u + np.sin(t) * v) for t in np.linspace(0, 2 * np.pi, seg, endpoint=False)]
        A, B = ring(a, r), ring(b, r2)
        for i in range(seg):
            j = (i + 1) % seg
            self.quad(mat, A[i], B[i], B[j], A[j])
            self.tri(cap_mat or mat, a, A[i], A[j]); self.tri(cap_mat or mat, b, B[j], B[i])
    def sphere(self, mat, c, r, seg=10, rings=6, scale=(1, 1, 1)):
        c = np.array(c, float); S = np.array(scale, float)
        P = lambda i, j: c + r * S * np.array([np.sin(np.pi * j / rings) * np.cos(2 * np.pi * i / seg), np.cos(np.pi * j / rings), np.sin(np.pi * j / rings) * np.sin(2 * np.pi * i / seg)])
        for i in range(seg):
            for j in range(rings):
                self.quad(mat, P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1))
    def loft(self, mat, xs, ring):
        """ring(x) -> list of (z, y) points going round; consecutive sections are stitched and the ends capped."""
        R = [ring(x) for x in xs]; n = len(R[0])
        for k in range(len(xs) - 1):
            for i in range(n):
                j = (i + 1) % n
                a = [xs[k], R[k][i][1], R[k][i][0]]; b = [xs[k + 1], R[k + 1][i][1], R[k + 1][i][0]]
                c = [xs[k + 1], R[k + 1][j][1], R[k + 1][j][0]]; d = [xs[k], R[k][j][1], R[k][j][0]]
                self.quad(mat, a, d, c, b)
        for k, flip in ((0, False), (len(xs) - 1, True)):
            cz = sum(p[0] for p in R[k]) / n; cy = sum(p[1] for p in R[k]) / n
            for i in range(n):
                j = (i + 1) % n
                p, q = [xs[k], R[k][i][1], R[k][i][0]], [xs[k], R[k][j][1], R[k][j][0]]
                self.tri(mat, [xs[k], cy, cz], *((q, p) if flip else (p, q)))

def _creased(P, deg=38.0):
    """P: (n,3,3) triangles -> welded positions, per-corner normals smoothed across edges flatter than deg."""
    flat = P.reshape(-1, 3)
    key = np.round(flat * 10000).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); area = np.linalg.norm(fn, axis=1)
    ok = area > 1e-12
    unit = np.where(ok[:, None], fn / np.maximum(area, 1e-12)[:, None], [0, 1, 0])
    cf = np.repeat(np.arange(len(P)), 3)
    by_v = {}
    for corner, v in enumerate(inv):
        by_v.setdefault(v, []).append(cf[corner])
    ct = np.cos(np.radians(deg)); N = np.zeros_like(flat)
    for corner, v in enumerate(inv):
        f = cf[corner]; faces = by_v[v]
        use = [g for g in faces if unit[g] @ unit[f] >= ct]
        n = fn[use].sum(axis=0); ln = np.linalg.norm(n)
        N[corner] = n / ln if ln > 1e-12 else unit[f]
    return flat[ok.repeat(3)], N[ok.repeat(3)]

def write_glb(path, nodes, materials):
    """nodes: list of {name, mesh: Mesh or None, translation, rotation (quat), parent: index or None}
    materials: {name: {color: [r,g,b] 0..1 sRGB-ish linear, metallic, roughness, alpha, emissive, double}}"""
    out = {"asset": {"version": "2.0", "generator": "Cross Country Courier Z model builder"}, "scene": 0, "scenes": [{"nodes": []}],
           "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "buffers": [{}], "materials": []}
    mat_index = {}
    for name, m in materials.items():
        c = m.get("color", [1, 1, 1])
        d = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*c, m.get("alpha", 1.0)], "metallicFactor": m.get("metallic", 0.0), "roughnessFactor": m.get("roughness", 0.7)}}
        if m.get("alpha", 1.0) < 1.0: d["alphaMode"] = "BLEND"
        if m.get("emissive"): d["emissiveFactor"] = m["emissive"]
        if m.get("double"): d["doubleSided"] = True
        mat_index[name] = len(out["materials"]); out["materials"].append(d)
    blob = bytearray()
    def acc(arr, typ, comp, target, minmax=False):
        while len(blob) % 4: blob.append(0)
        out["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, "target": target}); blob.extend(arr.tobytes())
        a = {"bufferView": len(out["bufferViews"]) - 1, "componentType": comp, "count": len(arr), "type": typ}
        if minmax: a["min"] = arr.min(axis=0).tolist(); a["max"] = arr.max(axis=0).tolist()
        out["accessors"].append(a); return len(out["accessors"]) - 1
    tris = 0
    for i, n in enumerate(nodes):
        d = {"name": n["name"]}
        if n.get("translation"): d["translation"] = [float(v) for v in n["translation"]]
        if n.get("rotation"): d["rotation"] = [float(v) for v in n["rotation"]]
        m = n.get("mesh")
        if m is not None and m.tris:
            prims = []
            for mat, tl in m.tris.items():
                P, N = _creased(np.array(tl))
                key = np.concatenate([np.round(P * 10000), np.round(N * 100)], axis=1).astype(np.int64)
                _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
                idx = inv.reshape(-1).astype(np.uint16 if len(first) < 65536 else np.uint32); tris += len(idx) // 3
                prims.append({"attributes": {"POSITION": acc(P[first].astype(np.float32), "VEC3", 5126, 34962, True), "NORMAL": acc(N[first].astype(np.float32), "VEC3", 5126, 34962)},
                              "indices": acc(idx, "SCALAR", 5123 if idx.dtype == np.uint16 else 5125, 34963), "material": mat_index[mat], "mode": 4})
            out["meshes"].append({"name": n["name"], "primitives": prims}); d["mesh"] = len(out["meshes"]) - 1
        out["nodes"].append(d)
    for i, n in enumerate(nodes):
        if n.get("parent") is None: out["scenes"][0]["nodes"].append(i)
        else: out["nodes"][n["parent"]].setdefault("children", []).append(i)
    while len(blob) % 4: blob.append(0)
    out["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(out, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack("<II", len(blob), 0x004E4942)); f.write(blob)
    return tris
