"""Packs what flights.gd wrote, the models and the pictures into the small files the Dev Tool's scenery page (scenery.html) loads.
  python3 pack_flights.py <folder of flights.gd> <folder of models.py> <repo> <tool folder>      writes <tool folder>/scenery/*"""
import sys, os, json, gzip, struct, base64
import numpy as np, cv2
src, mod, repo, out = sys.argv[1:5]; out = f"{out}/scenery"; os.makedirs(out, exist_ok=True)
idx = json.load(open(f"{src}/index.json"))
def planes(a): return a.reshape(len(a), -1).T.tobytes()      # byte 0 of every entry, then byte 1 ...: packs much better
def delta(a): d = a.copy(); d[1:] = a[1:] - a[:-1]; return d
def road(id):
    b = open(f"{src}/{id}.bin", "rb").read(); p = 4
    rows, cols, row0, n = struct.unpack_from("<IIfI", b, p); p += 16
    L = np.frombuffer(b, np.uint8, n, p).reshape(rows, cols, 10); p += n
    parts = []
    for k in (0, 2): v = delta(L[:, :, k:k + 2].copy().view("<i2")[..., 0].astype(np.int32)).astype("<i2"); parts.append(planes(v.reshape(-1, 1).view(np.uint8)))
    for k in (4, 5, 6): parts.append(delta(L[:, :, k]).tobytes())
    for k in (7, 8, 9): parts.append(L[:, :, k].tobytes())
    m, = struct.unpack_from("<I", b, p); p += 4
    T = np.frombuffer(b, np.uint8, m * 33, p).reshape(m, 33); p += m * 33
    T = T[np.lexsort((T[:, 24:28].copy().view("<f4")[:, 0], T[:, 1], T[:, 0]))]      # by model, then layer, then distance
    c, = struct.unpack_from("<I", b, p); p += 4; B = np.frombuffer(b, "<f4", c * 2, p).reshape(c, 2)
    bend = np.round(B * 20000).clip(-32767, 32767).astype("<i2")
    return struct.pack("<IIfII", rows, cols, row0, m, c) + b"".join(parts) + planes(T) + planes(bend.view(np.uint8).reshape(c, 4))
packs, cur, size = [], [], 0
for r in idx["roads"]:
    z = gzip.compress(road(r["id"]), 9, mtime=0)
    if size + len(z) > 1_400_000 and cur: packs.append(cur); cur, size = [], 0
    cur.append((r, z)); size += len(z)
packs.append(cur)
text = lambda z: base64.b64encode(z).decode()      # (the Dev Tool serves json, not raw binary files)
for i, pk in enumerate(packs):
    for r, z in pk: r["pack"] = i
    json.dump({r["id"]: text(z) for r, z in pk}, open(f"{out}/roads_{i}.json", "w"), separators=(",", ":"))
# models: one file, each vertex 22 bytes
blob = b""
for id in idx["shapes"]:
    b = open(f"{mod}/{id}.bin", "rb").read(); n, ni = struct.unpack_from("<2I", b, 0); p = 8
    P = np.frombuffer(b, "<f4", n * 3, p).reshape(n, 3); p += n * 12; N = np.frombuffer(b, "<f4", n * 3, p).reshape(n, 3); p += n * 12; U = np.frombuffer(b, "<f4", n * 2, p).reshape(n, 2); p += n * 8; W = np.frombuffer(b, "<f4", n * 2, p).reshape(n, 2); p += n * 8
    C = np.frombuffer(b, np.uint8, n * 4, p).reshape(n, 4); p += n * 4; I = np.frombuffer(b, "<u4", ni, p)
    k = float(np.abs(P).max()) / 32000; u = float(max(1e-6, np.abs(U).max())) / 32000
    g = np.hstack([np.round(P / k).astype("<i2").view(np.uint8).reshape(n, 6), np.round(N * 127).astype(np.int8).view(np.uint8), np.zeros((n, 1), np.uint8), np.round(U / u).astype("<i2").view(np.uint8).reshape(n, 4), np.round(W).astype(np.uint8), C])
    assert g.shape[1] == 20
    idx["models"][id].update(v=n, i=int(ni), at=len(blob), k=k, u=u); blob += g.astype(np.uint8).tobytes() + I.astype("<u2").tobytes(); blob += b"\0" * (-len(blob) % 4)
json.dump({"models": text(gzip.compress(blob, 9, mtime=0))}, open(f"{out}/models.json", "w"))
def shrink(name, cols, rows, side, q):
    im = cv2.imread(f"{repo}/assets/scenery/{name}.webp", cv2.IMREAD_UNCHANGED); h, w = im.shape[0] // rows, im.shape[1] // cols; o = np.zeros((side[1] * rows, side[0] * cols, im.shape[2]), np.uint8)
    for r in range(rows):
        for c in range(cols): o[r * side[1]:(r + 1) * side[1], c * side[0]:(c + 1) * side[0]] = cv2.resize(im[r * h:(r + 1) * h, c * w:(c + 1) * w], side, interpolation=cv2.INTER_AREA)
    cv2.imwrite(f"{out}/{name}.webp", o, [cv2.IMWRITE_WEBP_QUALITY, q])
shrink("solid", 6, 6, (256, 256), 82); shrink("leaf", 6, 4, (256, 256), 80); shrink("ground", 1, 1, (512, 512), 80); shrink("road", 1, 1, (512, 512), 80); shrink("far", 1, 14, (2048, 128), 80); shrink("clouds", 1, 4, (1024, 256), 80)
for r in idx["roads"]: r["mpm"] = round(r["mpm"], 4); r["looks"] = [[s["look"], round(s["from"], 1), round(s["to"], 1)] for s in r["looks"]]
for m in idx["models"].values(): [m.pop(k, None) for k in ("tris", "verts", "rigid_", "art")]
json.dump(idx, open(f"{out}/index.json", "w"), separators=(",", ":"), ensure_ascii=False)
tot = 0
for f in sorted(os.listdir(out)): s = os.path.getsize(f"{out}/{f}"); tot += s; print(f"{f:16s} {s / 1024:8.0f} KB")
print(f"{len(idx['roads'])} roads, {tot / 1048576:.1f} MB")
