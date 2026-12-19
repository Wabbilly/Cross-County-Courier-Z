class_name MapRange
extends RefCounted
# How far the car gets from where it is parked, road by road: on one full tank, and with fuel stops at depots.

# {"one": [[from, to], ...] stretches of road one tank covers, "stops": the same with fuel stops,
#  "near": {depot: true} in reach of one tank, "far": {depot: true} in reach with stops (near ones included)}
static func reach(from: String, tank: float) -> Dictionary:
    var first := _miles([from], tank)
    var seen := {from: true}
    var all := first
    while true:      # fill up at every depot found so far and see what that adds
        var grown := false
        for id in all:
            if Game.towns[id].depot and float(all[id]) <= tank and not seen.has(id):
                seen[id] = true
                grown = true
        if not grown:
            break
        all = _miles(seen.keys(), tank)
    var near := {}
    for id in first:
        if Game.towns[id].depot and float(first[id]) <= tank: near[id] = true
    return {"one": _stretches(first, tank), "stops": _stretches(all, tank), "near": near, "far": seen}

static func _miles(starts: Array, limit: float) -> Dictionary:
    var d := {}
    var open := []
    for id in starts:
        d[id] = 0.0
        open.append(id)
    while not open.is_empty():
        var best := 0
        for i in range(open.size()):
            if d[open[i]] < d[open[best]]: best = i
        var cur: String = open[best]
        open.remove_at(best)
        if float(d[cur]) >= limit:
            continue
        for e in Game.adj[cur]:
            if Game.gate_closed(int(e.road), e.to): continue
            var n: float = float(d[cur]) + float(e.miles)
            if not d.has(e.to) or n < float(d[e.to]):
                d[e.to] = n
                if not open.has(e.to): open.append(e.to)
    return d

static func _stretches(d: Dictionary, limit: float) -> Array:
    var out := []
    for i in range(Game.roads.size()):
        var r: Dictionary = Game.roads[i]
        var a := Vector2(Game.towns[r.a].x, Game.towns[r.a].y)
        var b := Vector2(Game.towns[r.b].x, Game.towns[r.b].y)
        var fa := clampf((limit - float(d[r.a])) / float(r.miles), 0.0, 1.0) if d.has(r.a) else 0.0
        var fb := clampf((limit - float(d[r.b])) / float(r.miles), 0.0, 1.0) if d.has(r.b) else 0.0
        # a gate on the way stops it there: the road is covered up to it from outside, and all of it from inside
        if Game.gate_closed(i, r.b): fa = minf(fa, Game.regions.stands_at(i, r.b))
        if Game.gate_closed(i, r.a): fb = minf(fb, Game.regions.stands_at(i, r.a))
        if fa + fb >= 1.0:
            out.append([a, b])
        else:
            if fa > 0.0: out.append([a, a.lerp(b, fa)])
            if fb > 0.0: out.append([b, b.lerp(a, fb)])
    return out
