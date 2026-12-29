#!/usr/bin/env python3
"""Step 3: what only the driver sees from his seat, Cabin_ and what follows. Borrowed from the first car's model, where it is finished: dials, mirror, the holes and the shards in the glass, the shutters, the boost button.
  python3 cockpit.py <convertible.glb> <car_rig.json> <raw_meta.json> <the first car's road_runner_z.glb>      (writes the first two again)

It is made smaller or bigger to fit this dash. What lies on the first car's flat windshield is laid onto this curved one (raw_meta.json, "glass": the glass as the page has it, 25 places across, 9 up).
Cabin_Glass_ws itself is not seen: its four corners tell scripts/run_cabin.gd where blood lands and the wipers go. The dirt on the glass is Cabin_Pane_ws, which hangs on it.
"""
import json, struct, sys
import numpy as np

car, rig_path, meta_path, donor = sys.argv[1:5]
DZ = -.385                                        # the driver's middle
DIALS = ((.134, .866, DZ), .78)                   # where the dials stand, right in front of their binnacle, and how big
MIRROR = ((-.150, 1.2285, -.300), 2.6)            # under the top bar of the windshield: further from his eyes than in the first car, so it is bigger, as far as the glass over it allows
AMMO = ((.232, .800, -.065), 1.0)
BOOST = (.232, .790, -.150)
DOOR_MIRROR = ((.3895, .962, -.9232), (.068, .029), .20)      # the middle of the glass, half its size, how far it is turned
WHEEL = 1.088                                     # the leather, the badge and the spokes of the steering wheel: this one is a little bigger
def load(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[20 + n + 8:])
A, abin = load(car); B, bbin = load(donor); rig = json.load(open(rig_path)); GL = np.array(json.load(open(meta_path))['glass'])
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def acc(i):
    a = B['accessors'][i]; v = B['bufferViews'][a['bufferView']]; k = NC[a['type']]; t = np.dtype(CT[a['componentType']])
    raw = np.frombuffer(bytes(bbin), np.uint8); o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride') or t.itemsize * k
    return np.lib.stride_tricks.as_strided(raw[o:], (a['count'], t.itemsize * k), (st, 1)).copy().view(t).reshape(a['count'], k)
def view(data, target=None):
    while len(abin) % 4: abin.append(0)
    v = {'buffer': 0, 'byteOffset': len(abin), 'byteLength': len(data)}
    if target: v['target'] = target
    abin.extend(data); A['bufferViews'].append(v); return len(A['bufferViews']) - 1
def put(arr, typ, comp, target, box=False):
    a = {'bufferView': view(arr.tobytes(), target), 'componentType': comp, 'count': len(arr), 'type': typ}
    if comp == 5121: a['normalized'] = True
    if box: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
    A['accessors'].append(a); return len(A['accessors']) - 1
names = {m.get('name'): i for i, m in enumerate(A['materials'])}
def material(i):
    m = json.loads(json.dumps(B['materials'][i])); n = m['name']
    if n in names: return names[n]
    pbr = m.get('pbrMetallicRoughness', {})
    for own, slot in ((pbr, 'baseColorTexture'), (m, 'emissiveTexture'), (pbr, 'metallicRoughnessTexture')):
        if slot in own:
            im = B['images'][B['textures'][own[slot]['index']]['source']]; v = B['bufferViews'][im['bufferView']]
            A['images'].append({'bufferView': view(bytes(bbin[v.get('byteOffset', 0):][:v['byteLength']])), 'mimeType': im['mimeType']})
            A['textures'].append({'sampler': 0, 'source': len(A['images']) - 1}); own[slot]['index'] = len(A['textures']) - 1
    for e in list(m.get('extensions', {})) + list(pbr.get('baseColorTexture', {}).get('extensions', {})): A['extensionsUsed'] = sorted(set(A.get('extensionsUsed', [])) | {e})
    A['materials'].append(m); names[n] = len(A['materials']) - 1
    return names[n]
def mesh(i, move, again=False, cut=None):      # again: the shape is bent, so its normals are worked out anew. cut: nothing that reaches higher than this
    prims = []
    for p in B['meshes'][i]['primitives']:
        at = p['attributes']; P = move(acc(at['POSITION']).astype(float)).astype(np.float32); idx = acc(p['indices']).reshape(-1).astype(np.uint32); N = acc(at['NORMAL'])
        if cut is not None: idx = below(acc(at['POSITION']), idx, cut)
        if not len(idx): continue
        if again:
            n = np.zeros((len(P), 3)); t = P[idx.reshape(-1, 3)]; f = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            for k in range(3): np.add.at(n, idx.reshape(-1, 3)[:, k], f)
            N = (n / np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True))).astype(np.float32)
        q = {'POSITION': put(P, 'VEC3', 5126, 34962, True), 'NORMAL': put(N, 'VEC3', 5126, 34962)}
        if 'TEXCOORD_0' in at: q['TEXCOORD_0'] = put(acc(at['TEXCOORD_0']), 'VEC2', 5126, 34962)
        if 'COLOR_0' in at: q['COLOR_0'] = put(acc(at['COLOR_0']), 'VEC4', 5121, 34962)
        prims.append({'attributes': q, 'indices': put(idx.astype(np.uint16), 'SCALAR', 5123, 34963), 'material': material(p['material']), 'mode': 4})
    A['meshes'].append({'name': B['meshes'][i].get('name', ''), 'primitives': prims}); return len(A['meshes']) - 1
there = {}
for i, n in enumerate(B['nodes']): there.setdefault(n.get('name'), i)
here = {}
for i, n in enumerate(A['nodes']): here.setdefault(n.get('name'), i)
def node(name, onto, at=None, turn=None, m=None):
    n = {'name': name}
    if at is not None and any(at): n['translation'] = [float(v) for v in at]
    if turn is not None: n['rotation'] = [float(v) for v in turn]
    if m is not None: n['mesh'] = m
    A['nodes'].append(n); j = len(A['nodes']) - 1; A['nodes'][here[onto]].setdefault('children', []).append(j); here.setdefault(name, j); new.append(name); return j
new = []
def below(P, idx, y): return idx.reshape(-1, 3)[(P[idx.reshape(-1, 3), 1] < y).all(1)].reshape(-1)
def borrow(name, onto, at, k, skip=()):      # a part with all that hangs on it, k times as big. The size is in its corners, not in the node: the game moves these by their place alone
    n = B['nodes'][there[name]]
    node(name, onto, at, n.get('rotation'), mesh(n['mesh'], lambda P: P * k, cut=.022 if name == 'Cabin_Mirror' else None) if 'mesh' in n else None)      # (that mirror hangs on a rod from the roof)
    for c in n.get('children', []):
        b = B['nodes'][c]
        if b['name'] not in skip: borrow(b['name'], name, np.array(b.get('translation', [0, 0, 0])) * k, k, skip)

for old in [n for n in here if n and n.startswith('Cabin_')] + ['Boost_Button']: assert old not in here, 'the model has a cockpit already: make it anew first'
# ---------- what is on the dash besides: a strip of metal, two air vents, the seam of the soft top. Laid on the dash by rays, so it follows its shape
def own(i):
    a = A['accessors'][i]; v = A['bufferViews'][a['bufferView']]; k = NC[a['type']]; t = np.dtype(CT[a['componentType']]); o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride') or t.itemsize * k
    return np.lib.stride_tricks.as_strided(np.frombuffer(bytes(abin), np.uint8)[o:], (a['count'], t.itemsize * k), (st, 1)).copy().view(t).reshape(a['count'], k)
DASH = np.concatenate([own(q['attributes']['POSITION']).astype(float)[own(q['indices']).reshape(-1, 3)] for q in A['meshes'][A['nodes'][here['Cockpit']]['mesh']]['primitives']]); DASH = DASH[(DASH[:, :, 0].min(1) > .02) & (DASH[:, :, 1].min(1) > .5)]
def hit(o, d):      # the first thing a ray meets: the place, and which way its surface faces
    a, e1, e2 = DASH[:, 0], DASH[:, 1] - DASH[:, 0], DASH[:, 2] - DASH[:, 0]; h = np.cross(d, e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-12; f = np.where(ok, 1 / np.where(ok, det, 1), 0)
    q = o - a; u = f * (q * h).sum(1); r = np.cross(q, e1); v = f * (r @ d); t = f * (e2 * r).sum(1); ok &= (u > -1e-4) & (v > -1e-4) & (u + v < 1.0002) & (t > 0); i = np.where(ok, t, 9).argmin(); assert ok[i], (o, d)
    n = np.cross(e1[i], e2[i]); n /= np.linalg.norm(n); return o + d * t[i], n if n @ d < 0 else -n
face = lambda y, z: hit(np.array([-.3, y, z]), np.array([1.0, 0, 0])); top = lambda x, z: hit(np.array([x, 1.2, z]), np.array([0, -1.0, 0]))
DP, DN, DC, DI = [], [], [], []
def quad(a, b, c, d, n, col):
    k = len(DP); DP.extend([a, b, c, d]); DN.extend([n] * 4); DC.extend([col] * 4); w = np.cross(np.subtract(b, a), np.subtract(c, a)) @ n > 0; DI.extend([k, k + 1, k + 2, k, k + 2, k + 3] if w else [k, k + 2, k + 1, k, k + 3, k + 2])
def bar(p, n, along, wide, high, thick, col):      # a small block that lies on a surface
    along = along - n * (along @ n); along /= np.linalg.norm(along); side = np.cross(n, along); c = [p + along * wide / 2 * i + side * high / 2 * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; up = n * thick
    quad(*[q + up for q in c], n, col)
    for i in range(4): a, b = c[i], c[(i + 1) % 4]; o = (a + b) / 2 - p; quad(a - n * .002, b - n * .002, b + up, a + up, o / np.linalg.norm(o), col)
METAL, BLACK, THREAD = (.30, .30, .31, 1), (.006, .006, .007, 1), (.20, .15, .09, 1); Z = np.array([0, 0, 1.0])
for a, b in ((-.725, -.595), (-.17, .70)):
    n = max(2, round((b - a) / .05))
    for i in range(n): z = a + (b - a) * (i + .5) / n; q, o = face(.838, z); r = face(.838, z + .01)[0] - q; bar(q, o, r, (b - a) / n * 1.06, .008, .003, METAL)
for z in (-.655, .055):      # the vents: a ring, a dark hole, three slats
    q, o = face(.790, z); u = Z - o * (Z @ o); u /= np.linalg.norm(u); v = np.cross(o, u); at = lambda r, h, k: q + (u * np.cos(k * np.pi / 10) + v * np.sin(k * np.pi / 10)) * r + o * h
    for k in range(20):
        quad(at(.031, .001, k), at(.031, .001, k + 1), q + o * .001, q + o * .001, o, BLACK)
        for (r0, h0), (r1, h1) in (((.031, .001), (.033, .010)), ((.033, .010), (.038, .010)), ((.038, .010), (.041, -.004))):
            a, b, c, d = at(r0, h0, k), at(r0, h0, k + 1), at(r1, h1, k + 1), at(r1, h1, k); m = np.cross(b - a, d - a); m /= np.linalg.norm(m); w = (a + c) / 2 - (q + o * .004) if r0 > .031 else q + o * .02 - (a + c) / 2; quad(a, b, c, d, m if m @ w > 0 else -m, METAL)
    for j in (-1, 0, 1): bar(q + v * .015 * j + o * .003, o, u, 2 * np.sqrt(.031 ** 2 - (.015 * j) ** 2), .006, .003, (.03, .03, .032, 1))
for k in range(int((.70 + .73) / .024)):      # the seam
    z = -.73 + .024 * (k + .5)
    if abs(z - DZ) > .205: q, o = top(.262 - .10 * (z / .735) ** 2, z); bar(q, o, top(.262 - .10 * ((z + .01) / .735) ** 2, z + .01)[0] - q, .013, .0026, .0012, THREAD)
flat = next(i for i, m in enumerate(B['materials']) if m.get('name') == 'flat_m50_r50')
A['meshes'].append({'name': 'Cabin_Detail', 'primitives': [{'attributes': {'POSITION': put(np.array(DP, np.float32), 'VEC3', 5126, 34962, True), 'NORMAL': put(np.array(DN, np.float32), 'VEC3', 5126, 34962), 'COLOR_0': put((np.array(DC) * 255).round().astype(np.uint8), 'VEC4', 5121, 34962)}, 'indices': put(np.array(DI, np.uint16), 'SCALAR', 5123, 34963), 'material': material(flat), 'mode': 4}]})
node('Cabin_Detail', 'Body', m=len(A['meshes']) - 1); print('on the dash: %d triangles' % (len(DI) // 3))
node('Cabin_Crack_ws', 'Cabin_Detail', m=A['nodes'][here['Crack_ws']]['mesh'])      # (the same cracks, but his to see: the car's own are only for who looks at it from outside)
borrow('Cabin_Cluster', 'Cabin_Detail', *DIALS)
borrow('Cabin_AmmoDial', 'Cabin_Detail', *AMMO)
borrow('Cabin_Mirror', 'Cabin_Detail', *MIRROR, skip=('Cabin_Charm',))
borrow('Boost_Button', 'Body', BOOST, 1.0)
borrow('Cabin_WheelTrim', 'Steering_Wheel', None, WHEEL)
if 1:      # the glass in the mirror on his door: a flat pane of its own
    (at, (a, b), turn), n = DOOR_MIRROR, B['nodes'][there['Cabin_DoorMirror_Glass']]; P0 = acc(B['accessors'].index(B['accessors'][B['meshes'][n['mesh']]['primitives'][0]['attributes']['POSITION']])); half = np.abs(P0).max(0)
    q = np.array([0, np.sin((-np.pi / 2 - turn) / 2), 0, np.cos((-np.pi / 2 - turn) / 2)])
    node('Cabin_DoorMirror', 'Door_FL'); d = A['nodes'][here['Door_FL']].get('translation', [0, 0, 0])
    node('Cabin_DoorMirror_Glass', 'Cabin_DoorMirror', np.array(at) - d, q, mesh(n['mesh'], lambda P: P / np.maximum(half, 1e-9) * (a, b, 0)))

# ---------- the windshield. A place on it: s across (-1 to 1), t up (0 to 1), and w out of the glass
W = acc(B['meshes'][B['nodes'][there['Cabin_Glass_ws']]['mesh']]['primitives'][0]['attributes']['POSITION']).astype(float); o = np.argsort(W[:, 1]); lo, hi = W[o[:2]], W[o[2:]]
l0, l1 = lo.mean(0), hi.mean(0); upv = l1 - l0; long = np.linalg.norm(upv); upv /= long; nrm = np.array([upv[1], -upv[0], 0.0]); nrm *= np.sign(nrm[0])
wide0, wide1 = np.abs(lo[:, 2]).max(), np.abs(hi[:, 2]).max()
def on_glass(s, t):
    x = np.clip((np.asarray(s) + 1) * 12, 0, 23.999); y = np.clip(np.asarray(t) * 8, 0, 7.999); i, j = x.astype(int), y.astype(int); u, v = (x - i)[..., None], (y - j)[..., None]
    a, b, c, d = GL[i, j], GL[i + 1, j], GL[i, j + 1], GL[i + 1, j + 1]
    out = np.cross(d - a, c - b); out /= np.linalg.norm(out, axis=-1, keepdims=True); out *= np.sign(out[..., :1])
    return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v, out
def lay(P):
    q = P - l0; t = q @ upv / long; s = P[:, 2] / (wide0 + (wide1 - wide0) * t); p, out = on_glass(np.clip(s, -1, 1), np.clip(t, 0, 1)); return p + out * (q @ nrm)[:, None]
for n in ('Cabin_Holes_1', 'Cabin_Holes_2', 'Cabin_Shards_ws', 'Cabin_Louvres'): node(n, 'Cabin_Detail', m=mesh(B['nodes'][there[n]]['mesh'], lay, True))
S0, S1, T0, T1 = -.90, .06, .10, .93      # the flat piece in front of him
C4 = on_glass(np.array([S0, S1, S0, S1]), np.array([T0, T0, T1, T1]))[0]; C4[2, 2], C4[3, 2] = C4[0, 2], C4[1, 2]
A['materials'].append({'name': 'cabNone', 'alphaMode': 'BLEND', 'doubleSided': True, 'pbrMetallicRoughness': {'baseColorFactor': [1, 1, 1, 0], 'metallicFactor': 0, 'roughnessFactor': 1}, 'extensions': {'KHR_materials_unlit': {}}})
A['meshes'].append({'name': 'Cabin_Glass_ws', 'primitives': [{'attributes': {'POSITION': put(C4.astype(np.float32), 'VEC3', 5126, 34962, True), 'NORMAL': put(np.tile(np.float32([[1, 0, 0]]), (4, 1)), 'VEC3', 5126, 34962)}, 'indices': put(np.uint16([0, 1, 3, 0, 3, 2]), 'SCALAR', 5123, 34963), 'material': len(A['materials']) - 1, 'mode': 4}]})
node('Cabin_Glass_ws', 'Cabin_Detail', m=len(A['meshes']) - 1)
q = B['meshes'][B['nodes'][there['Cabin_Glass_ws']]['mesh']]['primitives'][0]; uv = acc(q['attributes']['TEXCOORD_0']); at = lambda up, side: uv[[i for i in range(4) if (W[i, 1] > l0[1] + .01) == up and (W[i, 2] > 0) == side][0]]
ns, nt = 13, 4; s, t = [m.reshape(-1) for m in np.meshgrid(np.linspace(-1, 1, ns), np.linspace(0, 1, nt), indexing='ij')]; P, N = on_glass(s, t); u, v = ((s + 1) / 2)[:, None], t[:, None]
UV = (at(False, False) * (1 - u) + at(False, True) * u) * (1 - v) + (at(True, False) * (1 - u) + at(True, True) * u) * v
I = np.array([[a, a + nt, a + 1, a + 1, a + nt, a + nt + 1] for i in range(ns - 1) for a in range(i * nt, i * nt + nt - 1)], np.uint16).reshape(-1)
A['meshes'].append({'name': 'Cabin_Pane_ws', 'primitives': [{'attributes': {'POSITION': put((P - N * .004).astype(np.float32), 'VEC3', 5126, 34962, True), 'NORMAL': put(N.astype(np.float32), 'VEC3', 5126, 34962), 'TEXCOORD_0': put(UV.astype(np.float32), 'VEC2', 5126, 34962)}, 'indices': put(I, 'SCALAR', 5123, 34963), 'material': material(q['material']), 'mode': 4}]})
node('Cabin_Pane_ws', 'Cabin_Glass_ws', m=len(A['meshes']) - 1)
print('the flat piece of glass in front of him is %.2f across and %.2f up' % (abs(C4[1, 2] - C4[0, 2]), np.linalg.norm((C4[2] + C4[3] - C4[0] - C4[1]) / 2)))

rig['hidden'] = sorted(set(rig['hidden']) | {'Cabin_Holes_1', 'Cabin_Holes_2', 'Cabin_Shards_ws', 'Cabin_Louvres', 'Cabin_Detail', 'Cabin_Crack_ws', 'Cabin_DoorMirror', 'Cabin_WheelTrim'})
while len(abin) % 4: abin.append(0)
A['buffers'][0]['byteLength'] = len(abin); js = json.dumps(A, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
with open(car, 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(abin))); f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js); f.write(struct.pack('<II', len(abin), 0x004E4942)); f.write(abin)
json.dump(rig, open(rig_path, 'w'), separators=(',', ':'))
print('cockpit: %d parts of the first car, %.2f MB' % (len(new), (28 + len(js) + len(abin)) / 1e6))
