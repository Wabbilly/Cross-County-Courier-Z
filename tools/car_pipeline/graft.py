#!/usr/bin/env python3
"""Puts parts of the first car's model into another car's: the crew, their handguns, the machine guns, the headlight guns. They are the same on every car, and in that model they are finished.

  python3 graft.py <car from optimize_car.py> <its rig json> ../../assets/cars/muscle/road_runner_z.glb <out.glb> <out_rig.json> --profile=pickup/profile.py [--report]

The profile's GRAFT says what goes where: [(node there, node here it hangs on, position, {options})]. Options: "new" = the name of a pivot made for it first; "skip" = children left out; "name" = another name.
Plain vertex-coloured materials (flat_m50_r70) become this car's one plain material and keep their stored colours, so the parts look as they do on the first car, in one draw call instead of four.
A material both models have by name (prust, olive) is this car's own copy; the others come along with their pictures.
"""
import json, re, runpy, struct, sys
import numpy as np

car, rig_in, donor, out, rig_out = sys.argv[1:6]
PRO = runpy.run_path(next(a.split("=", 1)[1] for a in sys.argv if a.startswith("--profile=")))
rig = json.load(open(rig_in))

def load(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[20 + n + 8:])
A, abin = load(car); B, bbin = load(donor)
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
def acc(G, blob, i):
    a = G["accessors"][i]; v = G["bufferViews"][a["bufferView"]]; k = NC[a["type"]]
    return np.frombuffer(bytes(blob[v.get("byteOffset", 0) + a.get("byteOffset", 0):][:a["count"] * k * np.dtype(CT[a["componentType"]]).itemsize]), CT[a["componentType"]]).reshape(a["count"], k)
def view(data, target=None):
    while len(abin) % 4: abin.append(0)
    v = {"buffer": 0, "byteOffset": len(abin), "byteLength": len(data)}
    if target: v["target"] = target
    abin.extend(data); A["bufferViews"].append(v); return len(A["bufferViews"]) - 1
def put(arr, typ, comp, target, minmax=False):
    a = {"bufferView": view(arr.tobytes(), target), "componentType": comp, "count": len(arr), "type": typ}
    if comp == 5121: a["normalized"] = True
    if minmax: a["min"] = arr.min(axis=0).tolist(); a["max"] = arr.max(axis=0).tolist()
    A["accessors"].append(a); return len(A["accessors"]) - 1

names = {m.get("name"): i for i, m in enumerate(A["materials"])}
def plain(two):      # this car's one plain material
    n = "flat_2s" if two else "flat"
    if n not in names:
        m = json.loads(json.dumps(A["materials"][names["flat" if two else "flat_2s"]])); m["name"] = n
        m.pop("doubleSided", None)
        if two: m["doubleSided"] = True
        A["materials"].append(m); names[n] = len(A["materials"]) - 1
    return names[n]
moved = {}
def material(i):
    m = json.loads(json.dumps(B["materials"][i])); n = m.get("name")
    if n and n in names: return names[n]
    if i in moved: return moved[i]
    pbr = m.get("pbrMetallicRoughness", {})
    for own, slot in ((pbr, "baseColorTexture"), (m, "emissiveTexture"), (pbr, "metallicRoughnessTexture")):
        if slot in own:
            im = B["images"][B["textures"][own[slot]["index"]]["source"]]; v = B["bufferViews"][im["bufferView"]]
            A["images"].append({"bufferView": view(bytes(bbin[v.get("byteOffset", 0):][:v["byteLength"]])), "mimeType": im["mimeType"]})
            A["textures"].append({"sampler": 0, "source": len(A["images"]) - 1}); own[slot]["index"] = len(A["textures"]) - 1
    for e in list(m.get("extensions", {})) + list(pbr.get("baseColorTexture", {}).get("extensions", {})):
        A["extensionsUsed"] = sorted(set(A.get("extensionsUsed", [])) | {e})
    A["materials"].append(m); moved[i] = len(A["materials"]) - 1
    if n: names[n] = moved[i]
    return moved[i]
cells = {(c[0], c[1]): i for i, c in enumerate(rig["cells"]) if not any(c[2])}
meshes, tris = {}, {}
def mesh(i):
    if i in meshes: return meshes[i]
    prims, soft = [], []
    for p in B["meshes"][i]["primitives"]:
        at = p["attributes"]; mt = B["materials"][p["material"]]; m = re.fullmatch(r"flat_m(\d\d)_r(\d\d)(_2s)?", mt.get("name") or "")
        P, N = acc(B, bbin, at["POSITION"]), acc(B, bbin, at["NORMAL"]); idx = acc(B, bbin, p["indices"]).reshape(-1).astype(np.uint32)
        if m:
            c = cells[(int(m[1]) / 100, int(m[2]) / 100)]
            soft.append((P, N, np.tile(np.array([((c % 8) + 0.5) / 8, ((c // 8) + 0.5) / 8], np.float32), (len(P), 1)), acc(B, bbin, at["COLOR_0"]), idx, bool(m[3]))); continue
        q = {"POSITION": put(P, "VEC3", 5126, 34962, True), "NORMAL": put(N, "VEC3", 5126, 34962)}
        if "TEXCOORD_0" in at: q["TEXCOORD_0"] = put(acc(B, bbin, at["TEXCOORD_0"]), "VEC2", 5126, 34962)
        if "COLOR_0" in at: q["COLOR_0"] = put(acc(B, bbin, at["COLOR_0"]), "VEC4", 5121, 34962)
        prims.append({"attributes": q, "indices": put(idx.astype(np.uint16) if len(P) < 65536 else idx, "SCALAR", 5123 if len(P) < 65536 else 5125, 34963), "material": material(p["material"]), "mode": 4})
    if soft:
        off, L = 0, [[], [], [], [], []]
        for s in soft:
            for k in range(4): L[k].append(s[k])
            L[4].append(s[4] + off); off += len(s[0])
        P, N, UV, C = (np.concatenate(L[k]) for k in range(4)); idx = np.concatenate(L[4])
        prims.append({"attributes": {"POSITION": put(P, "VEC3", 5126, 34962, True), "NORMAL": put(N, "VEC3", 5126, 34962), "TEXCOORD_0": put(UV.astype(np.float32), "VEC2", 5126, 34962), "COLOR_0": put(C.astype(np.uint8), "VEC4", 5121, 34962)},
                      "indices": put(idx.astype(np.uint16) if len(P) < 65536 else idx, "SCALAR", 5123 if len(P) < 65536 else 5125, 34963), "material": plain(any(s[5] for s in soft)), "mode": 4})
    A["meshes"].append({"name": B["meshes"][i]["name"], "primitives": prims}); meshes[i] = len(A["meshes"]) - 1
    return meshes[i]
here = {n["name"]: i for i, n in enumerate(A["nodes"])}
there = {}
for i, n in enumerate(B["nodes"]): there.setdefault(n["name"], i)
done = []
def copy(i, skip):
    n = {k: v for k, v in B["nodes"][i].items() if k not in ("children", "mesh")}
    j = len(A["nodes"]); A["nodes"].append(n); done.append(n["name"])
    if "mesh" in B["nodes"][i]: n["mesh"] = mesh(B["nodes"][i]["mesh"])
    kids = [copy(c, skip) for c in B["nodes"][i].get("children", []) if B["nodes"][c]["name"] not in skip]
    if kids: n["children"] = kids
    return j
donor_rig = json.load(open(re.sub(r"[^/]+$", "car_rig.json", donor)))
for what, onto, at, how in PRO["GRAFT"]:
    host = A["nodes"][here[onto]]
    if "new" in how:
        if how["new"] not in here:
            A["nodes"].append({"name": how["new"]}); here[how["new"]] = len(A["nodes"]) - 1; host.setdefault("children", []).append(here[how["new"]])
        host = A["nodes"][here[how["new"]]]
    j = copy(there[what], set(how.get("skip", []))); n = A["nodes"][j]
    if at is not None:
        n.pop("translation", None)
        if any(at): n["translation"] = [float(v) for v in at]
    if "turn" in how: n["rotation"] = how["turn"]
    if "name" in how: n["name"] = how["name"]
    host.setdefault("children", []).append(j); here.setdefault(n["name"], j)
rig["hidden"] = sorted(set(rig["hidden"]) | {h for h in donor_rig["hidden"] if h in done})
rig["from_first_car"] = [g[0] for g in PRO["GRAFT"]]
all_names = [n["name"] for n in A["nodes"]]
count = lambda i: sum(A["accessors"][p["indices"]]["count"] // 3 for p in A["meshes"][A["nodes"][i]["mesh"]]["primitives"]) if "mesh" in A["nodes"][i] else 0
rig.update({"nodes": len(all_names), "materials": len(A["materials"]), "triangles": sum(count(i) for i in range(len(all_names)))}); rig.pop("triangles_default_look", None); rig.pop("surfaces", None); rig.pop("win", None)
while len(abin) % 4: abin.append(0)
A["buffers"][0]["byteLength"] = len(abin)
js = json.dumps(A, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
with open(out, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(abin))); f.write(struct.pack("<II", len(js), 0x4E4F534A)); f.write(js); f.write(struct.pack("<II", len(abin), 0x004E4942)); f.write(abin)
json.dump(rig, open(rig_out, "w"), separators=(",", ":"))
twice = sorted({n for n in all_names if all_names.count(n) > 1 and not n.startswith("Holes_L")})
print("%d nodes, %d materials, %d pictures, %d triangles in all, %.2f MB; names used twice: %s" % (len(all_names), len(A["materials"]), len(A["images"]), rig["triangles"], (20 + len(js) + 8 + len(abin)) / 1e6, twice or "none"))
if "--report" in sys.argv: print("materials:", [m.get("name") for m in A["materials"]])
