#!/usr/bin/env python3
"""Looks for missing roads in data/world.json: pairs of depots that are much farther apart by road than in a straight line, with no
depot in between that explains it.

  python3 tools/world/audit.py [most]      most = how many times the straight line is still fine (default 1.3)
"""
import heapq, json, math, os, sys

W = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "world.json"), encoding="utf-8"))
T = W["towns"]
SCALE = 3.475          # miles per map unit, CFG.map_scale.miles_per_unit in scripts/game.gd
most = float(sys.argv[1]) if len(sys.argv) > 1 else 1.3
adj = {k: [] for k in T}
for r in W["roads"]:
    adj[r["a"]].append((r["b"], r["miles"]))
    adj[r["b"]].append((r["a"], r["miles"]))


def line(a, b):
    return math.hypot(T[a]["x"] - T[b]["x"], T[a]["y"] - T[b]["y"]) * SCALE


def drive(a):
    dist, prev, q = {a: 0}, {}, [(0, a)]
    while q:
        d, u = heapq.heappop(q)
        if d > dist[u]:
            continue
        for v, m in adj[u]:
            if d + m < dist.get(v, 1e9):
                dist[v], prev[v] = d + m, u
                heapq.heappush(q, (d + m, v))
    return dist, prev


depots = [k for k in T if T[k]["depot"]]
D = {k: drive(k) for k in depots}
found = []
for i, a in enumerate(depots):
    for b in depots[i + 1:]:
        s, d = line(a, b), D[a][0][b]
        if s > 700 or d < s * most:
            continue
        # another depot near the line between them carries the same gap: only the shortest piece is listed
        if any(c not in (a, b) and line(a, c) + line(c, b) < s * 1.12 for c in depots):
            continue
        way, c = [], b
        while c != a:
            c = D[a][1][c]
            if c != a and (T[c]["depot"] or len(way) < 2):
                way.append(T[c]["name"])
        found.append((d - s, "%-16s %-16s %4d by road, %4d straight, %.2fx, by way of %s" % (T[a]["name"], T[b]["name"], d, s, d / s, ", ".join(way[::-1]))))
for _, text in sorted(found, reverse=True):
    print(text)
print("%d pairs of depots" % len(found))
