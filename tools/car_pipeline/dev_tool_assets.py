#!/usr/bin/env python3
"""The Dev Tool's copy of what is in the car file: data/assets.json and the textures in assets/tex/.

  python3 dev_tool_assets.py ../../assets/cars/muscle/road_runner_z.glb ../../assets/cars/muscle/car_rig.json <out folder>

Run it after every car re-export, then publish data/assets.json and the textures that changed to the Dev Tool artifact.
"""
import io, json, os, struct, sys
from PIL import Image

glb, rig, out = sys.argv[1:4]
b = open(glb, "rb").read()
n = struct.unpack("<I", b[12:16])[0]
g, BIN = json.loads(b[20:20 + n]), b[20 + n + 8:]
hidden = set(json.load(open(rig))["hidden"])
nodes, seen = [], set()

def walk(i, parent):
    q = g["nodes"][i]; name = q.get("name", "node%d" % i); seen.add(i)
    nodes.append({"n": name, "p": parent, "h": name in hidden, "t": [round(v, 3) + 0 for v in q.get("translation", [0, 0, 0])]})
    for c in q.get("children", []): walk(c, name)

for r in g["scenes"][g.get("scene", 0)]["nodes"]: walk(r, "")
os.makedirs(out + "/assets/tex", exist_ok=True); os.makedirs(out + "/data", exist_ok=True)
use = {}
for i, m in enumerate(g["materials"]):
    t = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
    if t: use.setdefault(g["textures"][t["index"]]["source"], []).append((m.get("name") or "mat%d" % i) + " (color)")
tex = []
for i, im in enumerate(g["images"]):
    v = g["bufferViews"][im["bufferView"]]; o = v.get("byteOffset", 0)
    p = Image.open(io.BytesIO(BIN[o:o + v["byteLength"]])); p.save("%s/assets/tex/tex_%d.png" % (out, i))
    tex.append({"f": "assets/tex/tex_%d.png" % i, "w": p.width, "h": p.height, "use": use.get(i, [])})
tris = sum((g["accessors"][p["indices"]]["count"] if "indices" in p else g["accessors"][p["attributes"]["POSITION"]]["count"]) // 3 for m in g["meshes"] for p in m["primitives"])
stats = {"nodes": len(g["nodes"]), "meshes": len(g["meshes"]), "materials": len(g["materials"]), "images": len(g["images"]), "triangles": tris, "bytes": len(b)}
json.dump({"nodes": nodes, "tex": tex, "stats": stats}, open(out + "/data/assets.json", "w"), separators=(",", ":"))
print(stats)
