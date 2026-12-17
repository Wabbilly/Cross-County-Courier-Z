#!/usr/bin/env python3
"""Cuts the two zombies from export_zombies.js down to three levels of detail each.
usage: lod_zombies.py <full.json> <lods.json>          needs: pip install numpy scipy fast-simplification

Every region (head, hands, feet, body) and every piece that can be left off (hair styles, cap, forearms) is simplified on its own,
so a hidden piece never leaves a hole and the face keeps more than its share. What a vertex carries (zone, tint, wound, bones) is read
back from the full mesh at the nearest point. TARGET is the place to spend or save triangles."""
import json, sys
import numpy as np, fast_simplification as fs
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

# triangles per region, near / middle / far
TARGET = {"body": (1500, 520, 290), "fore": (230, 80, 36), "head": (1000, 230, 76), "hand": (190, 34, 12), "foot": (130, 40, 22), "HairThin": (170, 44, 12), "HairLong": (190, 60, 18), "Cap": (130, 44, 16)}
SMALLEST = (0.006, 0.03, 0.05)      # loose bits smaller than this (metres) are dropped at each level: teeth, eyelids, brows

def weld(p, f):
    q, inv = np.unique(np.round(p / 1e-4).astype(np.int64), axis=0, return_inverse=True)
    inv = inv.ravel(); out = np.zeros((len(q), 3)); cnt = np.bincount(inv)
    for k in range(3): out[:, k] = np.bincount(inv, p[:, k]) / cnt
    g = inv[f]; ok = (g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])
    return out, g, ok

def run(b, zones, pieces):
    P = np.array(b["pos"]).reshape(-1, 3); N = np.array(b["nor"]).reshape(-1, 3); R = np.array(b["rest"]).reshape(-1, 3); F = np.array(b["idx"]).reshape(-1, 3)
    seg, zone, piece = (np.array(b[k]) for k in ("seg", "zone", "piece")); tint = np.array(b["tint"]).reshape(-1, 3)
    wound, wstr = np.array(b["wound"]), np.array(b["wstr"]); bi = np.array(b["bi"]).reshape(-1, 4); bw = np.array(b["bw"]).reshape(-1, 4)
    full = np.zeros((len(P), 11)); np.add.at(full, (np.repeat(np.arange(len(P)), 4), np.minimum(bi, 10).ravel()), bw.ravel())
    q, g, ok = weld(P, F); F, g = F[ok], g[ok]
    n = len(q); e = np.vstack([g[:, :2], g[:, 1:], g[:, ::2]]); comp = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)), directed=False)[1][g[:, 0]]
    region = np.empty(len(F), dtype=object); size = np.zeros(len(F))
    for c in np.unique(comp):
        m = comp == c; v = np.unique(F[m]); s = seg[v[0]]; pc = pieces[piece[v[0]]]; low = R[v][:, 1].mean(); z = {zones[k] for k in set(zone[v])}
        if pc in TARGET: r = pc
        elif s in (4, 6) : r = "hand" if low < .9 and R[v][:, 1].max() < .95 else "fore"
        elif s in (8, 10) and (z & {"boot", "footR"}): r = "foot"
        elif s == 2: r = "head"
        else: r = "body"
        side = "L" if R[v][:, 0].mean() > 0 else "R"
        if s in (8, 10) and z == {"socket"}: r = "sole"      # (the thin sole under a boot: left out, it only flickers)
        region[m] = r + ":" + (side if r in ("hand", "foot", "fore") else ""); size[m] = np.ptp(P[v], axis=0).max()
    # each forearm reaches a little way into its hand, so no gap opens at the wrist when the mesh gets coarse
    for side in "LR":
        ids = np.unique(g[region == "fore:" + side])
        if not len(ids): continue
        hand = q[np.unique(g[region == "hand:" + side])].mean(0); elbow = np.array(b["rig"]["rest"]["el" + side]); ax = hand - elbow; ax /= np.linalg.norm(ax)
        t = (q[ids] - elbow) @ ax; end = ids[t > t.max() - .035]; q[end] += ax * .045 * (1.3 if b["who"] == "zombieBig" else 1)
    lods = []
    for lv in range(3):
        V = {k: [] for k in ("pos", "nor", "tint", "zone", "piece", "wound", "wstr", "b0", "b1", "w1")}; I = []; base = 0; cn = {}
        for r in sorted(set(region)):
            m = (region == r) & (size >= SMALLEST[lv]);
            if not m.any() or r.startswith("sole"): continue
            f, gg = F[m], g[m]; ids, loc = np.unique(gg, return_inverse=True); tri = loc.reshape(-1, 3); want = TARGET[r.split(":")[0]][lv]
            vp, tf = q[ids].astype(np.float32), tri.astype(np.int32)
            if len(tf) > want: vp, tf = fs.simplify(vp, tf, target_count=want, agg=(4, 5, 5)[lv])
            cn[r] = len(tf)
            fc = P[f].mean(1); fn = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-12
            tree = cKDTree(np.hstack([fc, fn * .02])); tc = vp[tf].mean(1); tn = np.cross(vp[tf[:, 1]] - vp[tf[:, 0]], vp[tf[:, 2]] - vp[tf[:, 0]]); tn /= np.linalg.norm(tn, axis=1)[:, None] + 1e-12
            near = tree.query(np.hstack([tc, tn * .02]), k=min(5, len(fc)))[1].reshape(len(tc), -1)
            fz = zone[f[:, 0]]; tz = np.array([np.bincount(fz[k]).argmax() for k in near])
            for z in np.unique(tz):
                src = np.unique(f[fz == z]);
                if not len(src): continue
                kt = cKDTree(np.hstack([P[src], N[src] * .015])); faces = tf[tz == z]; used, lo = np.unique(faces, return_inverse=True)
                # normals at the corners of this region's simplified mesh, to look on the right side of thin parts
                vn = np.zeros((len(vp), 3)); [np.add.at(vn, tf[:, k], tn) for k in range(3)]; vn /= np.linalg.norm(vn, axis=1)[:, None] + 1e-12
                k = min((8, 24, 60)[lv], len(src)); d, j = kt.query(np.hstack([vp[used], vn[used] * .015]), k=k); d, j = d.reshape(len(used), -1), src[j.reshape(len(used), -1)]
                w = 1 / (d + .004); w /= w.sum(1)[:, None]; nn = (N[j[:, :min(3, k)]]).sum(1); nn /= np.linalg.norm(nn, axis=1)[:, None] + 1e-12
                bb = (full[j[:, :min(3, k)]]).mean(1); o = np.argsort(-bb, axis=1); b0, b1 = o[:, 0], o[:, 1]; a, c = bb[np.arange(len(bb)), b0], bb[np.arange(len(bb)), b1]
                V["pos"].append(vp[used]); V["nor"].append(nn); V["tint"].append((tint[j] * w[:, :, None]).sum(1)); V["zone"].append(np.full(len(used), z)); V["piece"].append(piece[j[:, 0]]); V["wound"].append(wound[j[:, 0]]); V["wstr"].append((wstr[j] * (wound[j] == wound[j[:, :1]]) * w).sum(1))
                V["b0"].append(b0); V["b1"].append(b1); V["w1"].append(c / (a + c + 1e-9)); I.append(lo.reshape(-1, 3) + base); base += len(used)
        out = {k: np.concatenate(v) for k, v in V.items()}; I = np.concatenate(I)
        # tint is relative to the zone's average, so a zone's colour in the palette is the colour it has on screen
        for z in np.unique(out["zone"]):
            s = zone == z; mean = max(.05, float((tint[s] @ [.3, .59, .11]).mean())); out["tint"][out["zone"] == z] /= mean
        out["tint"] = np.clip(out["tint"], 0, 2)
        lods.append({"idx": I.ravel().tolist(), **{k: np.round(v, 5).ravel().tolist() if v.dtype.kind == "f" else v.ravel().tolist() for k, v in out.items()}}); print(b["who"], "level", lv, len(I), "triangles", base, "vertices", cn)
    return lods

d = json.load(open(sys.argv[1]))
for b in d["bodies"]:
    b["lods"] = run(b, d["zones"], d["pieces"])
    for k in ("pos", "nor", "rest", "idx", "seg", "bi", "bw", "zone", "tint", "piece", "wound", "wstr"): del b[k]
json.dump(d, open(sys.argv[2], "w"))
