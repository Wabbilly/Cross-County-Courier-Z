extends RefCounted
# The trip test's checks for the far country (note N44; called from scripts/trip_test.gd, alone with --only=far). Each returns "" or what is wrong.
# The whole country at once: godot --headless --path . res://tools/playtest/far.tscn -- --measure   (about four minutes)

const ROADS := [["CVF", "GJT"], ["GJT", "DEN"], ["GAL", "ABQ"], ["BNA", "TYS"], ["CHI", "TOL"], ["PDX", "SEA"]]      # mesas, passes, red rock, wooded hills, towers, forest
const LAID := [["CLT", "CRW", 11], ["CLT", "CRW", 35], ["FLG", "GAL", 21], ["OKC", "LIT", 0], ["BNA", "LOU", 0]]      # and these as they are laid out on that run of a save: until Dec 28 walls of trees hung over the foot of a steep cut there, and a cliff over a slope, and until Dec 29 trees grew through a bridge
const FLOATS := 0.5            # metres of daylight that may show under a corner of something big (the whole country, two layouts: 0.4 at most) ...
const DRAPED := 0.5            # ... and under a wall of trees, between two of its corners
const SOLID := ["dead_car", "semi", "rig_over", "car_pile", "bus", "tank", "chopper", "tractor_old", "rocks", "boulders", "lava", "litter"]      # what lies about beside the road
const NEAR := {"Chase": 0.5, "Close": 0.4, "High": 0.5, "Bumper": 0.2, "Driver": 0.08}      # further out than this and something of the car is cut open (measured with every front end, engine and roof)

var t: Node          # the trip test
var S: Dictionary = Game.CFG.scenery
func _init(test: Node) -> void: t = test

func run() -> String:
    var at: String = Game.state.at
    for check in [standing, horizon, haze, lenses]:
        var why: String = await check.call()
        if why != "": return why
    Game.state.at = at
    t.main.go("garage")
    await t._frames(2)
    return ""

func _start(a: String, b: String) -> Node:
    Game.state.at = a
    Game.pending_run = Game.route(a, b)
    t.main.go("run")
    await t._frames(2)
    t.main.current.calm = true
    t.main.current.set_process(false)
    return t.main.current

func _to(run: Node, d: float) -> void:
    run.prog = d / run.scenery.metres_per_mile
    run.bend.tick(d)
    run.scenery.tick(0.0)

# Nothing big floats over the ground or is lost in it, and what changes from its far to its near version is always there in one of them.
func standing() -> String:
    var roads := ROADS.duplicate()
    for k in range(4):      # and four others, not the same ones for every seed
        var r: Dictionary = Game.roads.pick_random()
        if not roads.has([r.a, r.b]): roads.append([r.a, r.b])
    roads.append_array(LAID)
    var runs: int = Game.state.runs
    var left_out := 0
    var walls := 0
    var seen := 0
    var most := 0.0
    var trees := 0.0
    for ends in roads:
        Game.state.runs = int(ends[2]) if ends.size() > 2 else runs
        var run: Node = await _start(ends[0], ends[1])
        var sc: Node = run.scenery
        sc.note = []
        sc.too_steep = 0
        run.prog = 0.0
        sc.jump()
        var length: float = run.miles * sc.metres_per_mile
        var d := 0.0
        while d < length:
            for k in range(5, -1, -1): _to(run, maxf(0.0, d - k * 30.0))
            var where := "%s to %s, seen from mile %d" % [ends[0], ends[1], int(run.prog)]
            if sc.land.first % 2 != 0: return "the land moved on by one row, so all its triangles turned over (%s)" % where
            for p in FarCheck.pieces(run, sc.note.filter(func(n): return -n[2].origin.z > d + 30.0 and -n[2].origin.z < d + 560.0)):
                seen += 1
                if p.drape: trees = maxf(trees, p.float)
                else: most = maxf(most, p.float)
                if p.float > (DRAPED if p.drape else FLOATS): return "a %s floats %.1f m over the ground at mile %.1f (%s)" % [p.shape, p.float, p.d / sc.metres_per_mile, where]
                if p.drape: walls += 1
                if p.drape and -p.low > float(S.drape_down[1]) + 0.01: return "a %s goes %.1f m into the ground at mile %.1f (%s)" % [p.shape, -p.low, p.d / sc.metres_per_mile, where]
                if FarCheck.lost(p): return "a %s is %.1f m in the ground at mile %.1f (%s)" % [p.shape, p.sunk, p.d / sc.metres_per_mile, where]
            for shape in sc.pools:
                var pool: Dictionary = sc.pools[shape]
                if not pool.has("thin"): continue
                for w in pool.wait:
                    if float(w[0]) < d + float(S.swap[1]): return "a %s %d m off is still only there in its simple form (%s)" % [shape, int(float(w[0]) - d), where]
                for w in pool.melt:
                    if float(w[0]) > d + float(S.swap[0]) and absf(pool.thin.until[w[1]] - float(w[0])) > 0.1: return "a %s changes over with nothing to change from (%s)" % [shape, where]
            var why := _beside(sc.note.filter(func(n): return n[0] in SOLID and -n[2].origin.z < d + 230.0), sc.metres_per_mile)
            if why == "": why = _trees(sc.note, sc.spots.filter(func(q): return q.across), sc.metres_per_mile)
            if why == "": why = _one_another(sc.note.filter(func(n): return -n[2].origin.z < d + 260.0 and (LINES.has(n[0]) or LIE.has(n[0]) or S.buildings.has(n[0]))), sc.metres_per_mile)
            if why != "": return "%s (%s)" % [why, where]
            sc.note = sc.note.filter(func(n): return -n[2].origin.z > d)
            d += 180.0
        left_out += sc.too_steep
        if sc.crowded > 0: return "%d things that were still ahead had to give their place away, so they vanished in plain sight (%s to %s)" % [sc.crowded, ends[0], ends[1]]
    Game.state.runs = runs
    if left_out * 20 > walls: return "%d pieces of the walls of trees are left out for being too steep, of %d" % [left_out, walls]
    print("TRIP far: %d big things on %d roads looked at: at most %.2f m of daylight under a corner, %.2f m under a wall of trees; what lies about beside them stays %.1f m from the middle of the road, and %d rails, walls, fences and lamps run through nothing" % [seen, roads.size(), most, trees, beside[1], lines])
    return ""

# What lies about beside the road stays off it (what is on it can be hit, this cannot), and no wrecked car stands in another one. By the models' own corners.
var beside := [0, INF]      # so many looked at, the closest to the middle of the road
func _beside(what: Array, mpm: float) -> String:
    var cars := []
    for n in what:
        var out := _round(n)
        for w in out:
            var from: float = w.x * signf(n[2].origin.x)
            if from < RunScenery.ROAD_HALF + 0.05: return "a %s beside the road reaches onto it, to %.1f m from its middle, at mile %.1f" % [n[0], from, -w.y / mpm]
            beside[1] = minf(beside[1], from)
        beside[0] += 1
        if n[0] != "dead_car": continue
        for c in cars:
            if absf(c[0].y - out[0].y) > 14.0: continue
            for bit in Geometry2D.intersect_polygons(c, out): if RunScenery._size(bit) > SLIVER: return "two wrecked cars stand in one another at mile %.1f" % [-out[0].y / mpm]
        cars.append(out)
    return ""

# A rail, a wall or a fence does not run through a wreck, a rock or a building, a lamp does not stand in one, no building stands in another, and nothing stands there twice.
const SLIVER := 0.15      # square metres. The outlines the game goes by have few corners (tools/scenery_pipeline/models.py), so two things can still touch by a hand's breadth
const LINES := ["guardrail", "barrier", "soundwall", "fence", "chainfence", "dune_fence", "lamp"]
const LIE := ["dead_car", "tractor_old", "rocks", "drums"]
var lines := 0      # so many of them looked at
func _one_another(all: Array, mpm: float) -> String:
    var on := all.map(_round)
    var mids := on.map(func(o): return Array(o).reduce(func(a, b): return a + b, Vector2.ZERO) / o.size())
    for i in range(all.size()):
        var a: String = all[i][0]
        if LINES.has(a): lines += 1
        for k in range(i + 1, all.size()):
            var b: String = all[k][0]
            if mids[i].distance_squared_to(mids[k]) > 1600.0: continue
            var where := "at mile %.1f, %.0f m from the middle of the road" % [-mids[i].y / mpm, mids[i].x]
            if a == b and mids[i].distance_to(mids[k]) < 0.1: return "there are two %s in the same place %s" % [a, where]
            var line := LINES.has(a) or LINES.has(b)
            if LINES.has(a) and LINES.has(b): continue
            if LIE.has(a) and LIE.has(b): continue      # (wrecked cars: _beside)
            if not line and (LIE.has(a) or LIE.has(b)): continue
            var least := SLIVER if LIE.has(a) or LIE.has(b) else 0.12 * minf(RunScenery._size(on[i]), RunScenery._size(on[k]))
            for bit in Geometry2D.intersect_polygons(on[i], on[k]):
                if RunScenery._size(bit) > least: return "a %s stands in a %s %s" % [a, b, where]
    return ""

var _hulls := {}
func _round(n: Array) -> PackedVector2Array:      # what a piece takes up on the ground, by its model's own corners: (across, along)
    if not _hulls.has(n[0]):
        var low := PackedVector2Array()
        for v in RunScenery.mesh(n[0]).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: if v.y < 4.5: low.append(Vector2(v.x, v.z))
        _hulls[n[0]] = Geometry2D.convex_hull(low)
    var out := PackedVector2Array()
    for q in _hulls[n[0]]:
        var w: Vector3 = n[2] * Vector3(q.x, 0.0, q.y)
        out.append(Vector2(w.x, w.z))
    return out

# No tree grows in a house, or through a road that crosses. (Not those in rows: an orchard, palms along a street.)
func _trees(all: Array, over: Array, mpm: float) -> String:
    var houses := all.filter(func(n): return n[0] == "houses" or n[0] == "rowhouses").map(func(n):
        var less := Geometry2D.offset_polygon(_round(n), -0.2)      # (at the wall itself is all right)
        return less[0] if not less.is_empty() else _round(n))
    for n in all:
        var m: Dictionary = RunScenery.models()[n[0]]
        if not bool(m.leaf) or S.drape.has(n[0]) or S.level_rows.has(n[0]) or float(m.hi[1]) * n[2].basis.y.length() < 5.0: continue      # (the bridge is 10 m up: a sapling may stand under it)
        var at := Vector2(n[2].origin.x, n[2].origin.z)
        for h in houses: if absf(h[0].y - at.y) < 45.0 and Geometry2D.is_point_in_polygon(at, h): return "a %s grows in a house at mile %.1f, %.0f m from the road" % [n[0], -at.y / mpm, at.x]
        for q in over: if String(q.shape) == "overpass" and absf(float(q.d) + at.y) < 5.5 and absf(at.x) < 40.0: return "a %s grows through the road that crosses at mile %.1f" % [n[0], -at.y / mpm]
    return ""

# The land ends inside the haze, the sky has the haze's colour there, and the painted country stands on the end of the land and turns with the road.
func horizon() -> String:
    var tipped := 0.0
    var turned := 0.0
    for ends in [["GJT", "DEN"], ["TYS", "GSO"], ["PHX", "TUS"]]:
        var run: Node = await _start(ends[0], ends[1])
        var sc: Node = run.scenery
        var length: float = run.miles * sc.metres_per_mile
        var ahead := float(S.see_ahead)
        for k in range(12):
            var d := length * k / 12.0
            _to(run, d)
            var where := "%s to %s, mile %d" % [ends[0], ends[1], int(run.prog)]
            var ends_at: float = d - (sc.land.row0 + (sc.land.first + 0.5) * sc.land.row)      # looked back at from the gun
            if d > 200.0 and ends_at < float(S.keep_behind) + 30.0: return "the land ends %d m behind the car, and things stand until %d (%s)" % [int(ends_at), int(S.keep_behind), where]
            if sc.haze_share(ahead - 10.0) < 0.99: return "the land ends in plain view: the haze there is %.2f (%s)" % [sc.haze_share(ahead - 10.0), where]
            if sc.haze_share(120.0) > 0.35: return "the haze is %.2f thick only 120 m off (%s)" % [sc.haze_share(120.0), where]
            var air: Color = sc.sky.get_shader_parameter("air")
            if absf(air.r - sc.env.fog_light_color.r) + absf(air.g - sc.env.fog_light_color.g) + absf(air.b - sc.env.fog_light_color.b) > 0.12: return "the sky at the horizon has another colour than the haze (%s)" % where
            # where a point on the painted horizon, straight down the road, is seen: up or down, and which way round the country it lies
            var look := Basis.from_euler(sc.env.sky_rotation).inverse() * Vector3.FORWARD
            var up := rad_to_deg(asin(look.y))
            var land := rad_to_deg(atan2(run.bend.at(-ahead).y, ahead))
            if absf(-up - land) > 0.3: return "the painted horizon is %.1f degrees up and the land ends at %.1f (%s)" % [-up, land, where]
            var round := atan2(look.x, -look.z)
            if absf(angle_difference(round, run.bend.heading)) > 0.01: return "the road has turned %.2f and the painted country %.2f (%s)" % [run.bend.heading, round, where]
            tipped = maxf(tipped, absf(land))
            turned = maxf(turned, absf(run.bend.heading))
    if tipped < 1.0 or turned < 0.1: return "the road hardly tipped (%.1f degrees) or turned (%.2f): nothing was tested" % [tipped, turned]
    print("TRIP horizon: the painted country stands on the end of the land, tipped by up to %.1f degrees and turned by up to %.2f, and the land ends inside the haze" % [tipped, turned])
    return ""

# This renderer adds the sun on top of all the rest, so in the engine's own haze things got brighter than they are and than the haze is: red mesas shone white until Dec 29. The country has sums of its
# own (scripts/haze.gdshaderinc). Whether a picture is right, tools/playtest/phone_view.sh measures. Here: whatever stands in the country goes by them and knows the air of the moment, and
# with every look's light they come out right.
const NEAR_ONES := ["zombie", "scenery_shade", "scenery_weather", "exit_lamps"]      # never far off, or not lit
func haze() -> String:
    if not load("res://scripts/haze.gdshaderinc").code.contains("const float SEEN = %s;" % str(Haze.SEEN)): return "scripts/haze.gd and its shader do not bend light the same way"
    var kinds := {}
    for f in DirAccess.get_files_at("res://scripts"):      # (in the finished app they stand there too, under the name they had)
        if not f.trim_suffix(".remap").ends_with(".gdshader"): continue
        var sh: String = load("res://scripts/" + f.trim_suffix(".remap")).code
        if not sh.contains("road_bend.gdshaderinc") or NEAR_ONES.has(f.get_basename().get_basename()): continue
        if not sh.contains("    FOG = misty;") or not sh.contains("    misty = haze("): return "%s follows the road, but goes into the haze the engine's way: in the sun it gets too bright there" % f
        kinds[f] = true
    if kinds.size() < 5: return "only %d shaders of the country were looked at" % kinds.size()
    var worst := [0.0, 0.0]
    for id in S.looks:
        var L: Dictionary = S.looks[id]
        var air := Color(String(L.fog)).srgb_to_linear()
        var under: Color = Color(String(L.get("shade", L.sky_top))).srgb_to_linear() * float(L.ambient)
        var sun: Color = Color(String(L.sun)).srgb_to_linear() * float(L.sun_energy)
        for paint in [Color(0.1, 0.15, 0.05), Color(0.35, 0.4, 0.2), Color(0.69, 0.46, 0.35), Color(0.8, 0.72, 0.5), Color(0.33, 0.33, 0.33)]:
            for c in range(3):
                for lit in [0.0, 0.3, 0.55]:
                    var itself := _shown(paint[c] * under[c]) + _shown(paint[c] * sun[c] * lit)
                    if itself > 1.0: continue
                    for h in [0.05, 0.1, 0.2, 0.35, 0.5, 0.7, 0.9]:
                        var k := pow(1.0 - h, 1.0 / Haze.SEEN)      # as in the shader: what is left of the thing, and light of the haze's own
                        var both := pow(pow(paint[c] * under[c], Haze.SEEN) * (1.0 - h) + pow(air[c], Haze.SEEN) * h, 1.0 / Haze.SEEN)
                        var off := _shown(both) + _shown(paint[c] * sun[c] * lit * k) - lerpf(itself, _shown(air[c]), h)
                        worst = [minf(worst[0], off), maxf(worst[1], off)]
                        if absf(off) > 0.1: return "in the light of %s something of the colour %s is %.2f too bright, %d%% of the way into the haze" % [id, paint.to_html(false), off, int(h * 100.0)]
    var n := 0
    var run: Node = await _start("FLG", "ABQ")
    for part in [0.12, 0.45, 0.8]:
        _to(run, run.miles * run.scenery.metres_per_mile * part)
        var env: Environment = run.scenery.env
        if not Haze.seen(env.fog_light_color.srgb_to_linear()).is_equal_approx(Haze.air.haze_air): return "the haze has another colour than the air at mile %d" % int(run.prog)
        for g in run.find_children("*", "GeometryInstance3D", true, false):
            var mesh: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else (g.mesh if g is MeshInstance3D else null)
            var worn := [g.material_override] if g.material_override else (range(mesh.get_surface_count()).map(func(i): return mesh.surface_get_material(i)) if mesh else [])
            for m in worn:
                if not (m is ShaderMaterial and m.shader.code.contains("    FOG = misty;")): continue
                n += 1
                for k in Haze.air: if m.get_shader_parameter(k) != Haze.air[k]: return "%s does not know what the air is like at mile %d (%s)" % [g.get_path(), int(run.prog), k]
    if n < 60: return "only %d things of a road stood in the haze" % n
    print("TRIP haze: %d kinds of material and %d things on a road go into it by sums of their own; in the light of %d looks nothing comes out more than %.2f too dark or %.2f too bright" % [kinds.size(), n, S.looks.size(), -worst[0], worst[1]])
    return ""

func _shown(light: float) -> float:      # how bright the screen shows it: Godot's filmic curve, then the screen's own
    var curve := func(x: float) -> float: return (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.6) + 0.06) - 0.01 / 0.3
    return Color(maxf(0.0, curve.call(light * float(S.exposure)) / curve.call(float(S.white) * float(S.exposure))), 0, 0).linear_to_srgb().r

# Every view begins as far out as it can and no further, and sees as far as the haze.
func lenses() -> String:
    var run: Node = await _start("GAL", "ABQ")
    run.set_process(true)
    if float(Game.CFG.run.cam_far) < Vector2(float(S.see_ahead), 0.0).length() + 15.0: return "the picture ends %d m off, before the haze is complete" % int(Game.CFG.run.cam_far)
    for i in range(Game.cams().size()):
        var c: Dictionary = Game.cams()[i]
        if not NEAR.has(c.name): return "nobody has measured how close the view %s may cut" % c.name
        if float(c.near) > float(NEAR[c.name]): return "the view %s begins %.2f m off: more than %.2f cuts into the car" % [c.name, c.near, NEAR[c.name]]
        run.cam_view = i
        await t._frames(3)
        if absf(run.cam.near - float(c.near)) > 0.001 or absf(run.cam.far - float(Game.CFG.run.cam_far)) > 0.5: return "the view %s does not use its own near and far" % c.name
    run.cam_view = 0
    print("TRIP lenses: %s; all see %d m" % [", ".join(Game.cams().map(func(c): return "%s from %.2f m" % [c.name, c.near])), int(Game.CFG.run.cam_far)])
    return ""
