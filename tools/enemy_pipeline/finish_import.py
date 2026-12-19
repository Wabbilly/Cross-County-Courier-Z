#!/usr/bin/env python3
"""Points the enemy models' import settings at the shared materials and at post_import.gd.
usage: finish_import.py <assets/enemies>   Run it once after Godot has imported a new model, then import again."""
import glob, json, os, re, sys
D = sys.argv[1]
MATS = ["enemy", "enemy_blend", "enemy_cut", "enemy_burnt", "enemy_flash"]
SUB = {"materials": {m: {"use_external/enabled": True, "use_external/path": "res://assets/enemies/%s.tres" % m} for m in MATS}}
for f in sorted(glob.glob(os.path.join(D, "*.glb.import"))):
    s = open(f).read(); new = s[:s.index("_subresources=")] + "_subresources=" + json.dumps(SUB, indent=0).replace("True", "true") + "\n" + s[s.index("gltf/naming_version"):]
    new = re.sub(r'import_script/path=.*', 'import_script/path="res://tools/enemy_pipeline/post_import.gd"', new)
    new = re.sub(r'meshes/ensure_tangents=.*', 'meshes/ensure_tangents=false', new)
    if new != s: open(f, "w").write(new); print("set", os.path.basename(f))
for f in sorted(glob.glob(os.path.join(D, "enemy_*.png.import"))):
    s = open(f).read(); new = re.sub(r'mipmaps/generate=.*', 'mipmaps/generate=true', s); new = re.sub(r'detect_3d/compress_to=.*', 'detect_3d/compress_to=0', new)
    if new != s: open(f, "w").write(new); print("set", os.path.basename(f))
