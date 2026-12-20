"""Packs the closed exits for the Dev Tool's scenery page (scenery.html): the blockades, a level ramp to stand them on, and what stands at every exit.
  python3 models_exits.py /tmp/mx
  godot --headless --path . res://tools/playtest/exits.tscn -- --dump=/tmp/exits.json
  python3 pack_exits.py /tmp/exits.json /tmp/mx <tool folder>      writes <tool folder>/scenery/exits.json"""
import sys, os, json, gzip, struct, base64, math
import numpy as np
from kit import *
import models_exits as X
src, mod, out = sys.argv[1:4]; d = json.load(open(src)); blob = b""; info = {}
def ramp(a0, a1):      # the same plan as scripts/run_ramps.gd: 60 m to open, 12 beside the road, then away; from a0 to a1 metres past the nose
    m = M(1); drift = lambda s: X.L_(s) if s < 198 else X.L_(198) + (s - 198) * .6; wide = lambda s: 4.6 * (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (s + 72) / 60))); st = list(range(a0, a1 + 1, 4))
    def strip(a, b, y, col, tint=0, lo=-72, every=0):
        for i, (s, t) in enumerate(zip(st, st[1:])):
            if s < lo or (every and i % 2): continue
            p = [(a(s), y, -s), (b(s), y, -s), (b(t), y, -t), (a(t), y, -t)]; m.quad(p, "plain", col, tint=1 if a0 > 0 else tint)
    L, R_ = drift, lambda s: drift(s) + wide(s)
    strip(lambda s: R_(s) - .06, lambda s: R_(s) + 1.4, .006, "8a8274"); strip(lambda s: L(s) - 1.4, lambda s: L(s) + .1, .004, "8a8274", lo=56); strip(L, R_, .016, "ffffff", 1); strip(lambda s: 7.3, L, .014, "ffffff", 1, lo=0)
    strip(lambda s: R_(s) - .5, lambda s: R_(s) - .32, .035, "c9c9c4", lo=-60); strip(lambda s: L(s) + .2, lambda s: L(s) + .38, .035, "b98f2e", lo=0); strip(lambda s: 6.86, lambda s: 7.3, .03, "ffffff", 1, lo=-60); strip(lambda s: 6.92, lambda s: 7.2, .04, "c9c9c4", lo=-60, every=2)
    for s in range(18, 50, 8) if a0 < 0 else ():
        l, r = 7.42, L(s) - .3; c, deep = (l + r) / 2, (r - l) * .55
        for x in (l, r): q = [(x, .03, -(s + deep)), (c, .03, -s), (c, .03, -(s + 1.3)), (x, .03, -(s + deep + 1.3))]; m.quad(q if x < c else q[::-1], "plain", "c9c9c4", tint=0)
    return m.arrays()
def add(id, P, N, U, W, C, I, **more):      # 20 bytes a corner, as in pack_flights.py
    global blob
    n = len(P); k = float(np.abs(P).max()) / 32000; u = float(max(1e-6, np.abs(U).max())) / 32000
    g = np.hstack([np.round(P / k).astype("<i2").view(np.uint8).reshape(n, 6), np.round(N * 127).astype(np.int8).view(np.uint8), np.zeros((n, 1), np.uint8), np.round(U / u).astype("<i2").view(np.uint8).reshape(n, 4), np.round(W).astype(np.uint8), C])
    info[id] = dict(more, v=n, i=int(I.size), at=len(blob), k=k, u=u, tris=int(I.size) // 3); blob += g.astype(np.uint8).tobytes() + I.astype("<u2").tobytes(); blob += b"\0" * (-len(blob) % 4)
for k, (a0, a1) in enumerate(((-72, 72), (72, 92), (92, 112), (112, 132), (132, 156))): a = ramp(a0, a1); add(f"ramp{k}", a["p"], a["n"], a["u"], a["w"], a["c"], a["i"].ravel())      # (its far end goes over into the colour of the land, piece by piece)
for id in d["set"]:
    b = open(f"{mod}/{id}.bin", "rb").read(); n, ni = struct.unpack_from("<2I", b, 0); p = 8; f = lambda c, at: np.frombuffer(b, "<f4", n * c, at).reshape(n, c)
    add(id, f(3, p), f(3, p + n * 12), f(2, p + n * 24), f(2, p + n * 32), np.frombuffer(b, np.uint8, n * 4, p + n * 40).reshape(n, 4), np.frombuffer(b, "<u4", ni, p + n * 44))
d["models"] = info; d["blob"] = base64.b64encode(gzip.compress(blob, 9, mtime=0)).decode(); os.makedirs(f"{out}/scenery", exist_ok=True)
json.dump(d, open(f"{out}/scenery/exits.json", "w"), separators=(",", ":"), ensure_ascii=False); print(f"exits.json {os.path.getsize(out + '/scenery/exits.json') / 1024:.0f} KB, {sum(map(len, d['roads'].values()))} closed exits from one end, {len(d["set"])} blockades")
