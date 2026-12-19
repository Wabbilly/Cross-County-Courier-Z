#!/usr/bin/env python3
"""Writes the exported files' draw calls and triangles into the Dev Tool page, so its figures are the game's.
usage: stamp_page.py <enemies_rig.json> <enemies.html>"""
import json, re, sys
rig = json.load(open(sys.argv[1])); page = open(sys.argv[2]).read()
line = "const GAME={%s};" % ",".join("%s:[%d,%d]" % (k, v["surfaces_default_look"], v["triangles_default_look"]) for k, v in rig.items())
new, n = re.subn(r"const GAME=\{.*?\};", line, page, count=1)
assert n == 1, "no GAME line in the page"
open(sys.argv[2], "w").write(new); print(line)
