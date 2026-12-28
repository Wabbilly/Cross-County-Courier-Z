class_name FarCheck
extends RefCounted
# Measures how the far country sits: does a big piece float over the ground, or is it sunk in it, and does the painted horizon stand on the land. It does not ask
# the code that places things: it reads the ground from the same picture the graphics chip reads (RunLand.shape) and the corners of the models themselves.
# Used by the trip test (scripts/trip_test_far.gd) and by tools/playtest/far.tscn.

static var _bases := {}

# The edges a model stands on, two points each: every edge of its triangles that lies within a hand's breadth of its lowest corners (or as far up as its uneven foot goes: "uneven" in CFG.scenery).
static func base(id: String) -> PackedVector3Array:
    if _bases.has(id): return _bases[id]
    var hand := maxf(0.35, float(Game.CFG.scenery.uneven.get(id, 0.0)))
    var arrays := RunScenery.mesh(id).surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
    var low := INF
    for p in v: low = minf(low, p.y)
    var out := PackedVector3Array()
    var seen := {}
    for i in range(0, ix.size(), 3):
        for e in range(3):
            var a := v[ix[i + e]]
            var b := v[ix[i + (e + 1) % 3]]
            if a.y > low + hand or b.y > low + hand: continue
            var k := [Vector3i((a * 2.0).round()), Vector3i((b * 2.0).round())]
            k.sort()
            if seen.has(k): continue
            seen[k] = true
            out.append(a)
            out.append(b)
    _bases[id] = out
    return out

static func big(id: String) -> bool:      # worth measuring: as tall as a house and wider than a tree trunk
    var m: Dictionary = RunScenery.models()[id]
    return float(m.hi[1]) > 6.0 and maxf(float(m.hi[0]) - float(m.lo[0]), float(m.hi[2]) - float(m.lo[2])) > (16.0 if bool(m.get("leaf", false)) else 7.0)      # (of the green things the walls of trees)

# One row of the ground as it is drawn: [xs, ys]. i counts from the start of the trip.
static func _row(land: Node, i: int) -> Array:
    var xs := PackedFloat32Array()
    var ys := PackedFloat32Array()
    var tall: int = land.shape.get_height()
    for q in range(land.cols.size()):
        var c: Color = land.shape.get_pixel(q, i % tall)
        xs.append(c.r)
        ys.append(c.g)
    return [xs, ys]

# The drawn ground at a point of the straight road, with the lift of the hills on it (rise: how high the road is at a metre). rows: a cache.
# Beside a ramp the points of two rows stand at different x (they follow its cutting), so the four points round a place are looked for between the rows.
static func ground(land: Node, x: float, d: float, rise: Callable, rows: Dictionary) -> float:
    var f: float = (d - land.row0) / land.row - 0.5
    var i := int(floor(f))
    var t := f - i
    if i < land.laid - land.shape.get_height() or i + 1 >= land.laid or i < 0: return NAN      # not laid (any more)
    for k in range(2):
        if not rows.has(i + k): rows[i + k] = _row(land, i + k)
    var a: Array = rows[i]
    var b: Array = rows[i + 1]
    var q0 := 0
    var q1: int = a[0].size() - 1
    while q1 - q0 > 1:
        var m := (q0 + q1) / 2
        if lerpf(a[0][m], b[0][m], t) <= x: q0 = m
        else: q1 = m
    var x0 := lerpf(a[0][q0], b[0][q0], t)
    var x1 := lerpf(a[0][q1], b[0][q1], t)
    var u := clampf((x - x0) / maxf(0.001, x1 - x0), 0.0, 1.0)
    var y := 0.0      # on the triangle that is drawn there (the grid's lean left and right by turns: RunLand._grid)
    if posmod(i + q0, 2) == 0: y = a[1][q0] + u * (a[1][q1] - a[1][q0]) + t * (b[1][q0] - a[1][q0]) if u + t <= 1.0 else b[1][q1] + (1.0 - u) * (b[1][q0] - b[1][q1]) + (1.0 - t) * (a[1][q1] - b[1][q1])
    else: y = a[1][q0] + t * (b[1][q0] - a[1][q0]) + u * (b[1][q1] - b[1][q0]) if t >= u else a[1][q0] + u * (a[1][q1] - a[1][q0]) + t * (b[1][q1] - a[1][q1])
    return y + lerpf(float(rise.call(land.row0 + (i + 0.5) * land.row)), float(rise.call(land.row0 + (i + 1.5) * land.row)), t)

const ROCK := ["cliff", "mesa", "butte", "spires"]      # these come out of a hillside

# Is so much of it in the ground that it looks swallowed?
static func lost(p: Dictionary) -> bool: return p.sunk > (0.6 * p.tall if ROCK.has(p.shape) else 0.25 * p.tall + 1.5)

# Every big piece now in the pools' notes: [{shape, x, d, float: metres of daylight under its worst corner, sunk: metres its middle is under the ground, low: how high it was put (of a wall of trees: over the ground)}].
static func pieces(run: Node, notes: Array) -> Array:
    var sc: Node = run.scenery
    var land: Node = sc.land
    var out := []
    var rows := {}
    var car: float = run.prog * sc.metres_per_mile
    var grade: float = run.bend.grade
    var h0: float = run.bend._look(run.bend.high, car)
    var rise := func(d: float) -> float: return 0.0 if run.bend.flat else run.bend._look(run.bend.high, d) - h0 - grade * (d - car)
    for n in notes:
        if not big(n[0]) or sc.S.bridge.any(func(b): return b.shape == n[0]) or n[0] == "overpass": continue
        var t: Transform3D = n[2]
        var foot := -t.origin.z
        var info: Dictionary = sc.pools[n[0]]
        var skirt := float(info.get("skirt", 0.0))
        var foot_to: float = (float(info.box[0].y) + float(sc.S.uneven.get(n[0], 0.0))) * t.basis.get_scale().y + 0.3 if info.has("box") else INF      # what is higher than that over its own zero does not go down with the skirt (scripts/scenery_prop.gdshader): it is not its foot
        var stiff: bool = bool(info.info.get("rigid", false)) and not info.has("skirt")
        var worst := -INF
        var lost := false
        var on := base(n[0])
        var drape := bool(info.get("drape", false))
        for i in range(0, on.size(), 2):
            var a := t * on[i]
            var b := t * on[i + 1]
            if skirt > 0.0 and maxf(a.y, b.y) - t.origin.y >= foot_to: continue      # a door on its wall, not its foot
            var ends := []      # how high the two ends are drawn
            for w in [a, b]: ends.append((w.y if not drape else w.y + ground(land, w.x, -w.z, func(_d): return 0.0, rows)) - skirt + float(rise.call(foot if stiff else -w.z)))
            var steps := maxi(1, int(a.distance_to(b) / 1.5))
            for k in range(steps + 1):      # and between them, where the ground may fall away under a long side
                var w := a.lerp(b, float(k) / steps)
                var g := ground(land, w.x, -w.z, rise, rows)
                if is_nan(g) or is_nan(ends[0]) or is_nan(ends[1]):
                    lost = true
                    break
                worst = maxf(worst, lerpf(ends[0], ends[1], float(k) / steps) - g)
            if lost: break
        if lost or worst == -INF: continue
        var mid := ground(land, t.origin.x, foot, rise, rows)
        out.append({"shape": n[0], "x": t.origin.x, "d": foot, "float": worst, "drape": drape, "low": t.origin.y, "sunk": 0.0 if drape else mid - (t.origin.y + float(rise.call(foot))), "tall": float(info.info.hi[1]) * t.basis.get_scale().y})
    return out

# Where the land ends against the sky straight ahead: the elevation (degrees) of the highest bit of land from an eye 5.4 m up, the worst of a fan as wide as the picture.
static func skyline(run: Node) -> float:
    var sc: Node = run.scenery
    var land: Node = sc.land
    var rows := {}
    var car: float = run.prog * sc.metres_per_mile
    var h0: float = run.bend._look(run.bend.high, car)
    var s0: float = run.bend._look(run.bend.side, car)
    var lowest := INF
    for a in range(-20, 21, 5):
        var top := -90.0
        for s in range(60, int(sc.S.see_ahead) - 8, 24):
            var d := car + s
            var side: float = run.bend._look(run.bend.side, d) - s0 - run.bend.heading * s
            var x: float = tan(deg_to_rad(a)) * s - side
            var g := ground(land, x, d, func(e): return run.bend._look(run.bend.high, e) - h0 - run.bend.grade * (e - car), rows)
            if not is_nan(g): top = maxf(top, rad_to_deg(atan2(g - 5.4, s / cos(deg_to_rad(a)))))
        lowest = minf(lowest, top)
    return lowest
