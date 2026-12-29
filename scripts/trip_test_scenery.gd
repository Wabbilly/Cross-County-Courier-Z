extends RefCounted
# The trip test's checks for the country beside the road (called from scripts/trip_test.gd). Each returns "" or what is wrong.

var t: Node          # the trip test
var S: Dictionary = Game.CFG.scenery
func _init(test: Node) -> void: t = test

func run() -> String:
    var at: String = Game.state.at
    for check in [tables, country, landmarks, air, places]:
        var why: String = await check.call()
        if why != "": return why
    Game.state.at = at
    t.main.go("garage")
    await t._frames(2)
    return ""

func _props(look: String) -> Array:      # everything a look can put down, with where it is written
    var L: Dictionary = S.looks[look]
    var out := []
    for p in L.get("base", []) + L.get("rows", []) + L.get("sites", []): out.append([look, p])
    for s in L.get("sets", {}):
        for k in ["props", "rows", "sites"]:
            for p in L.sets[s].get(k, []): out.append(["%s, set %s" % [look, s], p])
    return out

# Everything the tables name is there: models, looks, pictures with a known source, landmarks of a known kind.
func tables() -> String:
    var models: Dictionary = RunScenery.models()
    var all := []
    for look in S.looks:
        all.append_array(_props(look))
        for k in ["name", "ground", "shoulder", "sky_top", "sky_horizon", "fog", "fog_density", "sun", "sun_energy", "ambient"]:
            if not S.looks[look].has(k): return "the look %s has no %s" % [look, k]
        if S.looks[look].has("horizon") and not Game.SCENERY_LAYERS.far.has(S.looks[look].horizon[0]): return "the look %s has a horizon that is not painted: %s" % [look, S.looks[look].horizon[0]]
        if S.looks[look].has("clouds") and not Game.SCENERY_LAYERS.clouds.has(S.looks[look].clouds[0]): return "the look %s has clouds that are not painted: %s" % [look, S.looks[look].clouds[0]]
    for p in S.everywhere + S.sites + S.bridge: all.append(["everywhere", p])
    for k in S.marks:
        for p in S.marks[k].get("parts", []): all.append(["landmark " + k, p])
    for a in all:
        var id := String(a[1].shape)
        if not models.has(id): return "%s: there is no model called %s" % [a[0], id]
        if not ResourceLoader.exists("res://assets/scenery/models/%s.res" % id): return "the model %s has no file" % id
        if a[1].has("x") and a[1].has("n") and float(a[1].x[0]) < RunScenery.ROAD_HALF + 0.2: return "%s: %s may stand on the road" % [a[0], id]
    for id in models:
        if models[id].has("thin") and not models.has(models[id].thin): return "the far version of %s is missing" % id
        if RunScenery.mesh(id).get_surface_count() != 1: return "the model %s is more than one draw call" % id
    for look in S.states:
        if not S.looks.has(look): return "states are given the look %s, which does not exist" % look
    var kinds := {}
    for r in Game.roads:
        for m in r.get("landmarks", []):
            if not S.marks.has(String(m.kind)): return "%s between %s and %s is a landmark of an unknown kind: %s" % [m.name, r.a, r.b, m.kind]
            kinds[m.kind] = int(kinds.get(m.kind, 0)) + 1
    var credits := FileAccess.get_file_as_string("res://assets/scenery/CREDITS.md")
    if credits != "":      # (not packed into the phone build)
        for f in ["solid.webp", "leaf.webp", "ground.webp", "road.webp", "far.webp", "clouds.webp"]:
            if not credits.contains(f): return "assets/scenery/%s is not in CREDITS.md" % f
    print("TRIP country: %d looks, %d models, %d landmarks of %d kinds" % [S.looks.size(), models.size(), kinds.values().reduce(func(a, b): return a + b, 0), kinds.size()])
    return ""

func _start(ends: Array, mile: float) -> Node:
    Game.state.at = ends[0]
    Game.pending_run = Game.route(ends[0], ends[1])
    t.main.go("run")
    await t._frames(2)
    var run: Node = t.main.current

    run.calm = true
    run.prog = mile
    run.scenery.jump()
    run.signs.jump()
    run.ramps.jump()
    await t._frames(2)
    return run

# A drive through every look: level ground where people walk, nothing on the road or in a ramp, not too much drawn, the air and land of the look.
func country() -> String:
    var found := {}      # look -> [a, b, mile in its middle]
    for r in Game.roads:
        for ends in [[r.a, r.b]]:
            var track: Dictionary = Game.trip_track(Game.route(ends[0], ends[1]))
            for s in track.looks:
                var long := float(s.to) - float(s.from)
                if long > float(found.get(s.look, [0, 0, 0, 0.0])[3]): found[s.look] = [ends[0], ends[1], (float(s.from) + float(s.to)) / 2.0, long]
    var most := 0
    var heaviest := 0
    var where := ""
    for look in S.looks:
        if not found.has(look): return "no road goes through the look %s" % look
        var f: Array = found[look]
        var run: Node = await _start([f[0], f[1]], f[2])
        var sc: Node = run.scenery
        if sc.look_now() != look: return "%s to %s at mile %d should look like %s, not %s" % [f[0], f[1], int(f[2]), look, sc.look_now()]
        if not sc.env.fog_light_color.is_equal_approx(sc.fog_of(look)): return "the air of %s is not its own" % look
        var mpm: float = sc.metres_per_mile
        for k in range(60):      # level where people and cars are, and what lies under a ramp stays under it
            var d: float = float(run.prog) * mpm - 30.0 + k * 11.0
            for x in [-15.0, -9.0, 9.0, 15.0]:
                if not sc.land.bridge(d) and absf(sc.land.height(x, d) - RunLand.LEVEL) > 0.01: return "in %s the land is not level %d m from the middle of the road" % [look, int(absf(x))]
            for r in run.ramps.list:
                var e: Vector2 = run.ramps.edges(r, d)
                if e == Vector2.ZERO: continue
                if sc.land.height((e.x + e.y) / 2.0, d) > RunLand.LEVEL + 0.02: return "in %s the land stands in a ramp at %s" % [look, r.name]
        for o in sc.land.over:      # the banks of a road that crosses over begin beside the ramps and the level strip, and it stands on them
            for x in [-15.0, 15.0, 30.0]:
                if x < 20.0 and sc.land.height(x, o.at) > 0.05: return "in %s an overpass has closed the road" % look
            if sc.land.height(60.0, o.at) < float(S.overpass_high) - 0.3 or sc.land.height(-60.0, o.at) < float(S.overpass_high) - 0.3: return "in %s an overpass ends in the air" % look
        for shape in sc.pools:
            var p: Dictionary = sc.pools[shape]
            for i in range(int(p.cap)):
                var at: Transform3D = p.mm.get_instance_transform(i)
                if at.basis.x == Vector3.ZERO or absf(at.origin.x) < 0.5 or absf(at.origin.x - RunLand.TWIN) < 0.5: continue      # unused, or across the road: bridges
                var half: float = absf(at.basis.x.x) * p.foot.x + absf(at.basis.z.x) * p.foot.y
                if absf(at.origin.x) < RunScenery.ROAD_HALF + 0.15: return "in %s a %s stands on the road, %.1f m from its middle" % [look, shape, at.origin.x]
                if at.origin.x > 0.0 and absf(at.origin.x) < 60.0 and half < 3.0 and run.ramps.takes(-at.origin.z, at.origin.x, 0.0): return "in %s a %s stands in a ramp" % [look, shape]
        for k in range(4):
            var st: Dictionary = sc.stats()
            for shape in sc.pools:      # whatever is standing in view is drawn, and places nobody uses are not sent to the graphics chip
                for q in ([sc.pools[shape], sc.pools[shape].thin] if sc.pools[shape].has("thin") else [sc.pools[shape]]):
                    for i in range(int(q.cap)):
                        if i >= int(q.top) and q.until[i] >= float(run.prog) * mpm - float(S.keep_behind): return "in %s a %s in view is not drawn" % [look, shape]
                    if q.mm.visible_instance_count != int(q.top): return "in %s the count of %s is wrong" % [look, shape]
            if int(st.triangles) > int(S.most_triangles): return "%d triangles of scenery at once in %s; the limit is %d (CFG.scenery.most_triangles)" % [int(st.triangles), look, int(S.most_triangles)]
            heaviest = maxi(heaviest, int(st.triangles))
            if int(st.in_view) > most:
                most = int(st.in_view)
                where = look
            run.prog = minf(run.miles - 1.0, run.prog + 120.0 / mpm)
            await t._frames(1)
        if most > int(S.most_drawn): return "%d models are in view at once in %s; the limit is %d (CFG.scenery.most_drawn)" % [most, look, int(S.most_drawn)]
        t.main.go("garage")
        await t._frames(1)
    print("TRIP country: every look driven through, level beside the road, nothing on the road or in a ramp, at most %d models (%s) and %d triangles of scenery drawn at once" % [most, where, heaviest])
    return ""

# The landmarks in data/world.json stand at their own mile on their own side, whichever way the road is driven.
func landmarks() -> String:
    var seen := 0
    var kinds := {}
    for r in Game.roads:
        var marks: Array = r.get("landmarks", [])
        if marks.is_empty(): continue
        var fresh := marks.filter(func(m): return not kinds.has(m.kind))      # one road for every kind is enough
        if fresh.is_empty(): continue
        for back in [false, true]:
            var run: Node = await _start([r.b, r.a] if back else [r.a, r.b], 1.0)
            if run.run.legs.size() != 1: continue
            var sc: Node = run.scenery
            for m in marks:
                kinds[m.kind] = true
                var what: Dictionary = S.marks[String(m.kind)]
                var d: float = (float(r.miles) - float(m.at) if back else float(m.at)) * sc.metres_per_mile
                if what.has("river") or what.has("raised"):
                    var water: Array = (sc.land.rivers + sc.land.raised).filter(func(q): return q.name == m.name)
                    if water.is_empty(): return "there is no room for %s on %s %s-%s%s" % [m.name, r.hwy, r.a, r.b, ", driving back" if back else ""]
                    var from: float = float(water[0].at) - float(water[0].half) if water[0].has("at") else float(water[0].from)
                    var to: float = float(water[0].at) + float(water[0].half) if water[0].has("at") else float(water[0].to)
                    if absf((from + to) / 2.0 - d) > 361.0: return "%s is %d m from its mile" % [m.name, int(absf((from + to) / 2.0 - d))]
                    for x in run.ramps.list:
                        if float(x.from) < to and float(x.to) > from: return "a ramp leaves from the bridge at %s" % m.name
                    run.prog = (from - 40.0) / sc.metres_per_mile
                    sc.jump()
                    await t._frames(2)
                    for k in range(int(from), int(to), 12):      # nothing but deck beside the road, water under it, and a piece of deck every few metres
                        if sc.land.height(20.0, k) > -1.0: return "there is land under the bridge at %s" % m.name
                        if not sc.land.wet(60.0, k) and not sc.land.wet(-60.0, k): return "there is no water at %s" % m.name
                    for shape in ["deck", "legs"] + ([String(what.river.over)] if what.has("river") and what.river.has("over") else []):
                        if not sc.pools.has(shape) or float(sc.pools[shape].live_to) < from: return "the bridge at %s has no %s" % [m.name, shape]
                if what.get("parts", []).is_empty():
                    seen += 1
                    continue
                var near: Array = sc.spots.filter(func(q): return q.name == m.name)
                if near.is_empty(): return "%s on %s %s-%s does not stand anywhere%s (there is no room for it at mile %s)" % [m.name, r.hwy, r.a, r.b, ", driving back" if back else "", str(m.at)]
                for q in near:
                    if absf(float(q.d) - d) > 260.0: return "%s stands %d m from its mile" % [m.name, int(absf(float(q.d) - d))]
                var first: Dictionary = what.parts[0]
                var side := (1.0 if String(m.side) == "sea" else (-1.0 if String(m.side) == "left" else 1.0) * (-1.0 if back else 1.0)) * float(first.get("side", 1.0))      # "sea": the same way round both ways
                if not bool(first.get("across", false)) and not near.any(func(q): return signf(float(q.x)) == side): return "%s stands on the wrong side of the road" % m.name
                seen += 1
    print("TRIP landmarks: %d stand at their mile, on their side, both ways" % seen)
    return ""

# Rain, snow, dust and mist come where a look has them, cost nothing where the air is clear, wet the road and never darken the day.
func air() -> String:
    for look in S.looks:
        var w: Dictionary = S.looks[look].get("weather", {})
        for k in w:
            if not RunWeather.KINDS.has(k) or w[k].size() != 2: return "the weather of %s is not understood: %s" % [look, k]
        if float(S.looks[look].sun_energy) * (1.0 - float(S.air.dims)) + float(S.looks[look].ambient) < 1.0: return "%s is too dark to see the dead in when it rains" % look
    for h in S.hours:
        if float(h.sun) < 0.5 or float(h.warm) > 0.4: return "the hour %s is too dark or too red" % h.name
    var run: Node = await _start(["PDX", "SEA"], 80.0)
    var sky: RunWeather = run.scenery.weather
    for k in RunWeather.KINDS:
        for look in sky.has: sky.has[look] = {k: 1.0}
        await t._frames(2)
        if not sky.node.visible or sky.amount(k) < 0.2: return "there is no %s when there should be" % k
        for other in RunWeather.KINDS:
            if other != k and sky.amount(other) > 0.0: return "%s came with the %s" % [other, k]
        if k == "rain" and (run.scenery.land._wet < 0.2 or not run.get_children().any(func(c): return c is RunSound and c.place == "amb_rain")): return "rain does not wet the road or cannot be heard"
    for look in sky.has: sky.has[look] = {}
    await t._frames(2)
    if sky.node.visible: return "clear air is still being drawn"
    print("TRIP air: rain, snow, dust and mist come and go")
    return ""

# A depot without a big city round it has a small town to arrive at, whichever way it is reached.
func places() -> String:
    var fewest := 99
    var seen := 0
    for r in Game.roads:
        if seen >= 12: break
        if float(Game.towns[r.b].get("metro", 0.0)) > 0.0 or not Game.towns[r.b].depot: continue
        seen += 1
        var run: Node = await _start([r.a, r.b], 1.0)
        var length: float = run.miles * run.scenery.metres_per_mile
        var near: int = run.scenery.spots.filter(func(q): return float(q.d) > length - 270.0 and not q.across).size()
        fewest = mini(fewest, near)
        if near < 4: return "%s is nearly empty: %d things stand round its depot" % [Game.towns[r.b].name, near]
    print("TRIP places: %d small towns looked at, at least %d things round each depot" % [seen, fewest])
    return ""
