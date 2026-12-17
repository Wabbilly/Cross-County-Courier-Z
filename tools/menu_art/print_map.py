# Writes data/map_print.json: the printed sheet of the road map (state shapes with a tint each, coast and state lines, Canada,
# Mexico, the Great Lakes), in the same 975 by 610 units as data/world.json.
# Sources: US Census Bureau cartographic boundaries 2017 by way of the npm package us-atlas 3.0.1 (states-albers-10m.json), and
# Natural Earth by way of world-atlas 2.0.2 (countries-50m.json). Both data sets are public domain; the packages are ISC licensed.
# The lakes are a handful of points written by hand, only to colour the water north of the shoreline.
# Usage: print_map.py <states-albers-10m.json> <countries-50m.json> <out.json>
import json, math, sys
from shapely.geometry import LineString, Polygon, MultiPolygon, box
from shapely.ops import polylabel, unary_union
us, world, out = sys.argv[1:4]
def arcs(t):
    s, o = t['transform']['scale'], t['transform']['translate']; L = []
    for a in t['arcs']:
        x = y = 0; p = []
        for d in a: x += d[0]; y += d[1]; p.append((x * s[0] + o[0], y * s[1] + o[1]))
        L.append(p)
    return L
def ring(A, ids):
    p = []
    for i in ids:
        a = A[i] if i >= 0 else A[~i][::-1]; p += a if not p else a[1:]
    return p
T = json.load(open(us)); A = arcs(T); A = [list(LineString(a).simplify(.45).coords) if len(a) > 2 else a for a in A]
SKIP = {'02', '15', '60', '66', '69', '72', '78'}; used = {}; S = []
for g in T['objects']['states']['geometries']:
    if g['id'] in SKIP: continue
    polys = g['arcs'] if g['type'] == 'MultiPolygon' else [g['arcs']]
    for p in polys:
        for r in p:
            for i in r: used.setdefault(i if i >= 0 else ~i, []).append(g['id'])
    shapes = [Polygon(ring(A, p[0])).buffer(0) for p in polys]; shapes = [q for s in shapes for q in (s.geoms if hasattr(s, 'geoms') else [s]) if q.area > 1.2]
    S.append({'id': g['id'], 'name': g['properties']['name'], 'shape': shapes})
near = {s['id']: set() for s in S}
for i, u in used.items():
    if len(set(u)) == 2: a, b = set(u); near[a].add(b); near[b].add(a)
tint = {}
left = [s['id'] for s in S]
while left:      # no two neighbours share a tint: the most hemmed-in state picks first
    i = max(left, key=lambda i: (len({tint[k] for k in near[i] if k in tint}), len(near[i]))); left.remove(i)
    c = [k for k in range(5) if k not in {tint.get(q) for q in near[i]}]; tint[i] = min(c, key=lambda k: list(tint.values()).count(k))
R = lambda pts: [[round(x, 1), round(y, 1)] for x, y in pts]
def label(shapes):
    b = max(shapes, key=lambda q: q.area); p = polylabel(b, 1.0); x0, y0, x1, y1 = b.bounds; return [round(p.x, 1), round(p.y, 1)], round(b.exterior.distance(p), 1)
f = math.radians; n = (math.sin(f(29.5)) + math.sin(f(45.5))) / 2; C = math.cos(f(29.5)) ** 2 + 2 * n * math.sin(f(29.5)); rho = lambda q: math.sqrt(C - 2 * n * math.sin(f(q))) / n
def albers(lon, lat):      # d3.geoAlbersUsa's lower 48: scale 1300, middle of the sheet at 96 W (shifted 0.6), 38.7 N
    th = n * f(lon + 96); r0 = rho(37.5 + 1.2); cx = rho(38.7) * math.sin(n * f(-.6)); cy = r0 - rho(38.7) * math.cos(n * f(-.6))
    return 487.5 + 1300 * (rho(lat) * math.sin(th) - cx), 305 - 1300 * ((r0 - rho(lat) * math.cos(th)) - cy)
W = json.load(open(world)); WA = arcs(W); sheet = box(-320, -330, 1300, 950); land = {}
for g in W['objects']['countries']['geometries']:
    if g['properties']['name'] not in ('Canada', 'Mexico', 'Cuba', 'Bahamas', 'Guatemala', 'Belize'): continue
    for p in (g['arcs'] if g['type'] == 'MultiPolygon' else [g['arcs']]):
        pts = [q for q in ring(WA, p[0]) if 12 < q[1] < 62 and -142 < q[0] < -50]
        if len(pts) < 4: continue
        q = Polygon([albers(*c) for c in pts]).buffer(0).intersection(sheet).simplify(.8)
        for k in (q.geoms if hasattr(q, 'geoms') else [q]):
            if k.geom_type == 'Polygon' and k.area > 6: land.setdefault(g['properties']['name'], []).append(k)
LAKES = {'Superior': [(-92.1, 46.7), (-90.5, 47.6), (-89.3, 48.3), (-88.3, 48.8), (-86.8, 48.7), (-85.9, 48.6), (-84.9, 47.9), (-84.7, 47.3), (-84.5, 46.5), (-85.5, 46.5), (-87.5, 46.3), (-89.5, 46.6)],
 'Huron': [(-84.7, 45.8), (-84.2, 46.2), (-83.0, 46.15), (-81.5, 46.0), (-80.5, 45.7), (-79.9, 44.9), (-80.2, 44.5), (-81.2, 44.9), (-81.6, 45.2), (-81.4, 44.6), (-81.75, 43.9), (-81.75, 43.3), (-82.4, 43.0), (-82.8, 43.8), (-83.6, 43.8), (-83.4, 44.8)],
 'Erie': [(-83.2, 42.1), (-82.5, 41.95), (-81.8, 42.35), (-81.2, 42.65), (-80.3, 42.55), (-79.6, 42.85), (-78.9, 42.9), (-79.5, 42.2), (-81.3, 41.6), (-83.0, 41.5)],
 'Ontario': [(-79.8, 43.3), (-79.4, 43.65), (-78.7, 43.9), (-77.5, 43.95), (-76.7, 44.15), (-76.2, 43.9), (-76.4, 43.4), (-78.0, 43.3), (-79.2, 43.2)], 'St. Clair': [(-82.9, 42.4), (-82.6, 42.65), (-82.4, 42.4), (-82.6, 42.25)]}
used48 = {i for i in used if used[i]}
J = {'states': [], 'coast': [R(A[i]) for i, u in used.items() if len(set(u)) == 1 and Polygon(A[i] + [A[i][0]]).area >= 0 and len(A[i]) > 1], 'lines': [R(A[i]) for i, u in used.items() if len(set(u)) == 2],
 'land': [R(list(k.exterior.coords)[:-1]) for v in land.values() for k in v], 'lakes': [R([albers(*c) for c in v]) for v in LAKES.values()]}
for s in S:
    at, r = label(s['shape']); J['states'].append({'name': s['name'], 'tint': tint[s['id']], 'at': at, 'room': r, 'polys': [R(list(q.exterior.coords)[:-1]) for q in s['shape']]})
json.dump(J, open(out, 'w'), separators=(',', ':')); print(len(J['states']), 'states', sum(len(p) for s in J['states'] for p in s['polys']), 'points,', len(J['land']), 'land', 'DC' if any(s['name'].startswith('District') for s in S) else '', 'SEA', albers(-122.33, 47.6), 'MIA', albers(-80.19, 25.76))
