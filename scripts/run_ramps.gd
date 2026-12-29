class_name RunRamps
extends Node3D
# The ramps of a run: the way off at every exit and depot, and the ways back on. One geometry for all of them, whether they are driven
# past or driven on. Every number is in Game.CFG.ramps.
#
# A ramp is laid out on the straight, flat road of the rules: metres along the trip ("m") and metres across from the centre line. An exit
# opens a lane beside the road over "taper" metres, keeps it for "lane" metres, leaves the road at its nose ("at") and curves away for
# "long" metres while it climbs, drops or stays level. An on-ramp is the same thing the other way round: it comes in, joins at its nose,
# runs beside the road and closes. What anything that drives on one needs to know:
#   list                    every ramp of the trip in driving order: {kind "off" | "on", at, from, to, depot, town, name, num, rise, ...}
#   opens(r), ends(r)       the metre where it starts and where it ends (also r.from and r.to)
#   gone(r)                 the metre where a car on it should be out of sight, before its end melts into the land
#   edges(r, m)             its left and right edge there, metres from the centre line (Vector2.ZERO where there is no ramp)
#   height(r, m)            how high it is above the road there (below: negative)
#   place(r, m, across)     where a car stands on it and how it is turned; across 0 = left edge, 1 = right edge
#   next_off(m, depot)      the next exit (or the next depot's exit) from metre m on
# Like everything in a run these are on the straight road: use run.bend.point() for where it is seen.
# Each ramp is one mesh, so one draw call: gravel, asphalt, paint, banks, guardrails and their posts (RunBend.paint() makes it follow the road).

const ROAD_HALF := 7.4

var run: Node
var C: Dictionary = Game.CFG.ramps
var list := []
var asked_often := false       # the scenery is building (remember): then takes() only looks at the ramps round the place
var near_by := []
var near_at := INF
var mpm := 15.0
var road: Node3D
var queue := []                  # ramps still to be built, nearest first
var standing := []               # [ramp, its mesh]
var blocks := RunBlocks.new()    # what shuts the exits nobody can use, and the lamps at those that are open (scripts/run_blocks.gd)
var edge := ROAD_HALF - 0.1      # a ramp's surface starts just under the road's own edge, so there is no seam

# ---------- which ramps a trip has
static var none := false        # roads without ramps, for the Dev Tool's pictures of the country
func setup(r: Node) -> void:
    run = r
    mpm = Game.trip_mpm(run.run)
    road = Node3D.new()
    add_child(road)
    list = plan(run.run, run.track) if not none else []
    queue = list.duplicate()
    add_child(blocks)
    blocks.setup(self)

func plan(trip: Dictionary, t: Dictionary) -> Array:
    var total := float(t.miles) * mpm
    var out := []
    for i in range(t.towns.size()):      # the depots come first: they always have their exit
        var town: Dictionary = t.towns[i]
        if Game.towns[town.town].depot:
            out.append(_ramp("off", float(town.at) * mpm - float(C.depot_before), true, {"town": town.town, "name": Game.towns[town.town].name, "num": String(town.get("num", "")), "last": i == t.towns.size() - 1}))
    var ons := [_ramp("on", float(C.start_at), false, {"town": trip.stops[0], "name": "", "num": "", "last": false, "start": true})]      # the way a trip starts
    for e in t.get("turns", []) + t.exits:      # (turns: the last way off before a boss)
        var x := _ramp("off", float(e.at) * mpm, false, {"town": "", "name": String(e.name), "num": String(e.num), "last": false, "turn": not e.has("road")})
        if e.has("road"): x.merge({"road": e.road, "exit": e.exit})      # (which exit of the country it is: scripts/run_blocks.gd)
        if _room(out + ons, x): out.append(x)
    out.sort_custom(func(a, b): return float(a.at) < float(b.at))
    # the way back on, as far past an exit as both need to curve out and in again
    for x in out:
        if bool(x.last): continue
        var on := _ramp("on", float(x.at) + float(C.long) * 2.0 + float(C.on_gap), bool(x.depot), {"town": x.town, "name": x.name, "num": x.num, "last": false})
        if float(on.to) < total - float(C.depot_before) and _room(out + ons, on) and not RunLand.crosses(t, float(on.from), float(on.to), mpm): ons.append(on)      # (a big river has the right of way: the bridge needs the room)
    out.append_array(ons)
    out.sort_custom(func(a, b): return float(a.from) < float(b.from))
    for x in out: x.rise = _rise(x)
    return out

func _ramp(kind: String, at: float, depot: bool, more: Dictionary) -> Dictionary:
    var r := {"kind": kind, "at": at, "depot": depot, "lane": float(C.lane_on) if kind == "on" else float(C.lane_depot if depot else C.lane), "taper": float(C.taper_on if kind == "on" else C.taper), "rise": 0.0}
    r.merge(more)
    r.from = at - float(r.lane) - float(r.taper) if kind == "off" else at - float(C.long)
    r.to = at + float(C.long) if kind == "off" else at + float(r.lane) + float(r.taper)
    return r

# Two ramps may not meet: the lane of one has to open after the other has curved well clear of the road.
func _room(taken: Array, x: Dictionary) -> bool:
    for r in taken:
        if near_from(x) < near_to(r) and near_to(x) > near_from(r): return false
        if r.kind != x.kind and float(x.from) < float(r.to) and float(x.to) > float(r.from):      # one going out, one coming in: they must not cross
            var off: Dictionary = r if r.kind == "off" else x
            var on: Dictionary = x if r.kind == "off" else r
            if float(on.at) > float(off.at) and float(on.from) < float(off.to) - 1.0: return false
    return true

func near_from(r: Dictionary) -> float: return float(r.from) if r.kind == "off" else float(r.at) - float(C.clear_after)
func near_to(r: Dictionary) -> float: return float(r.at) + float(C.clear_after) if r.kind == "off" else float(r.to)

# Up, down or level: by the dice, but never down where there is water beside the road, and level in the swamp.
# A depot stands at the top of its ramps (scripts/run_depot.gd): both climb, by the same, and stay up.
func _rise(r: Dictionary) -> float:      # (the same at a place on every trip)
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("ramp %s %s %s" % [r.kind, r.name, r.num]) if not r.depot else hash("ramp " + String(r.town))
    rng.randi()
    var dice := rng.randf()
    var high := rng.randf_range(float(C.rise[0]), float(C.rise[1]))
    var m: Array = run.scenery.mix_at(float(r.at) / mpm)
    for look in [m[0], m[1]]:
        if C.level_looks.has(look) or (Game.CFG.scenery.looks.has(look) and not Game.CFG.scenery.looks[look].get("water", {}).is_empty()): return 0.0
    if dice < float(C.up) or r.depot: return high
    return -high if dice < float(C.up) + float(C.down) else 0.0

# ---------- its shape
func opens(r: Dictionary) -> float: return float(r.from)
func ends(r: Dictionary) -> float: return float(r.to)

func gone(r: Dictionary) -> float:      # the last metre that still looks like a road: a car that drives out is gone by here, one that comes in appears here
    return float(r.at) + (float(C.long) - float(C.fade)) * (1.0 if r.kind == "off" else -1.0)

func _past(r: Dictionary, m: float) -> float:      # metres from the nose, away from the road (negative beside it)
    return m - float(r.at) if r.kind == "off" else float(r.at) - m

func _drift(s: float) -> float:      # how far it has curved away, s metres past the nose: a bend, then straight on
    if s <= 0.0: return 0.0
    var turn := float(C.radius) * float(C.most_turn)
    return s * s / (2.0 * float(C.radius)) if s < turn else turn * turn / (2.0 * float(C.radius)) + (s - turn) * float(C.most_turn)

func edges(r: Dictionary, m: float) -> Vector2:
    if m < float(r.from) or m > float(r.to): return Vector2.ZERO
    var s := _past(r, m)
    var wide := float(C.width) * smoothstep(0.0, 1.0, clampf((s + float(r.lane) + float(r.taper)) / float(r.taper), 0.0, 1.0))
    var lean := minf(maxf(s, 0.0) / float(C.radius), float(C.most_turn))
    var left := edge + _drift(s)
    return Vector2(left, left + wide * sqrt(1.0 + lean * lean))      # (as wide across its own direction as it is beside the road)

func height(r: Dictionary, m: float) -> float:      # up over a crest and down behind it, or down into a cut
    var s := _past(r, m)
    if float(r.rise) == 0.0 or s <= float(C.rise_after): return 0.0
    var up := smoothstep(float(C.rise_after), float(C.rise_by), s)
    if r.depot: return float(r.rise) * up
    # its end comes back to the level of the land: a climbing one over its crest, a dropping one in the last metres, where it has melted into the country
    up *= 1.0 - smoothstep(float(C.crest) if float(r.rise) > 0.0 else float(C.long) - float(C.end_bank), float(C.long), s)
    return float(r.rise) * up

func place(r: Dictionary, m: float, across := 0.5) -> Transform3D:
    var e := edges(r, m)
    var a := edges(r, clampf(m - 1.0, float(r.from), float(r.to)))
    var b := edges(r, clampf(m + 1.0, float(r.from), float(r.to)))
    var ahead := Vector3(lerpf(b.x, b.y, across) - lerpf(a.x, a.y, across), height(r, m + 1.0) - height(r, m - 1.0), -2.0)
    return Transform3D(Basis.looking_at(ahead, Vector3.UP), Vector3(lerpf(e.x, e.y, across), height(r, m), -m))

func start() -> Dictionary:      # the ramp the trip starts on
    for r in list:
        if r.get("start", false): return r
    return {}

func far_end(r: Dictionary) -> float:      # where it is over, with the yard of a depot it leads to
    return maxf(float(r.to), float(r.at) + float(Game.CFG.depot.to) + 16.0) if r.kind == "off" and r.depot else float(r.to)

func yards() -> Array:      # the plots of the depots, for the land to lie level under (see pads in scripts/run_land.gd)
    var p := RunDepot.plot().grow(16.0)
    return list.filter(func(r): return r.kind == "off" and r.depot).map(func(r): return {"d": float(r.at) + p.get_center().y, "x": p.get_center().x, "rd": p.size.y / 2.0, "rx": p.size.x / 2.0})

func next_off(m: float, depot := false) -> Dictionary:
    for r in list:
        if r.kind == "off" and float(r.at) > m and (bool(r.depot) or not depot): return r
    return {}

# Is this spot beside the road needed by a ramp? (posts, trees, wrecks and guardrails keep out; "room" = how much more space they want)
func takes(m: float, x: float, room := 4.0) -> bool:
    if x < 0.0: return false
    var these := _round(m) if asked_often else list
    if these.is_empty(): return false
    for r in these:
        if m < float(r.from) - 8.0 or m > float(r.to) + 12.0: continue
        var e := edges(r, clampf(m, float(r.from), float(r.to)))
        var bank := absf(height(r, m)) * float(C.bank) + float(C.gravel)
        if e.x < ROAD_HALF + 1.5 and x > ROAD_HALF - 1.0 and x < ROAD_HALF + 3.0: return true      # nothing stands in the mouth of it
        if x > e.x - bank - room and x < e.y + bank + room: return true
    var plot := RunDepot.plot()      # and the yard the ramp leads to
    for r in these:
        if r.kind == "off" and r.depot and m > float(r.at) + plot.position.y - 14.0 and m < float(r.at) + plot.end.y + 14.0 and x > plot.position.x - 16.0 - room and x < plot.end.x + 12.0 + room: return true
    return false

# The ramps within 60 m of a place, with all they take up. The scenery asks takes() for every post of a fence while it builds, mostly where there is none.
func _round(m: float) -> Array:
    if absf(m - near_at) > 60.0:
        near_at = m
        var plot := RunDepot.plot()
        near_by = list.filter(func(r): return m > float(r.from) - 68.0 and m < float(r.to) + 72.0 or m > float(r.at) + plot.position.y - 74.0 and m < float(r.at) + plot.end.y + 74.0)
    return near_by

func remember(on: bool) -> void:      # (only as long as it builds: run_boss.gd moves the road later)
    asked_often = on
    near_at = INF

# Where the ground has to open for a ramp that goes down, for the strip of land from metre a to metre b: from x to x (Vector2.ZERO = nowhere).
func cut(a: float, b: float) -> Vector2:
    for r in list:
        if float(r.rise) >= 0.0 or b < float(r.from) or a > float(r.to): continue
        var out := Vector2(INF, -INF)
        for m in [a, (a + b) / 2.0, b]:
            var q := bank_at(r, clampf(m, float(r.from), float(r.to)))
            if height(r, m) < -0.02 or absf(height(r, a)) + absf(height(r, b)) > 0.02: out = Vector2(minf(out.x, q.x), maxf(out.y, q.y))
        if out.y > out.x: return out
    return Vector2.ZERO

func bank_at(r: Dictionary, m: float) -> Vector2:      # where its banks meet the level ground
    var e := edges(r, m)
    var b := absf(height(r, m)) * float(C.bank) + float(C.gravel)
    return Vector2(e.x - b, e.y + b)

# ---------- every frame
func tick() -> void:
    var car := float(run.prog) * mpm
    road.position.z = car
    while not queue.is_empty() and float(queue[0].from) - car < float(C.see_ahead):
        var r: Dictionary = queue.pop_front()
        if float(r.to) > car - 20.0: standing.append([r, _build(r)])
    for s in standing:
        if float(s[0].to) < car - 25.0: s[1].queue_free()
    standing = standing.filter(func(s): return float(s[0].to) >= car - 25.0)
    blocks.tick()

func jump() -> void:      # a test moved the car down the road
    for s in standing: s[1].queue_free()
    standing.clear()
    queue = list.filter(func(r): return float(r.to) > float(run.prog) * mpm - 20.0)
    tick()
    blocks.jump()

# ---------- building one
func _build(r: Dictionary) -> MeshInstance3D:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var asphalt := Color(String(Game.CFG.scenery.road.asphalt))
    var white := Color(String(C.paint))
    var yellow := Color(String(C.paint_left))
    var step := float(C.step)
    var off: bool = r.kind == "off"
    var n := int(ceil((float(r.to) - float(r.from)) / step))
    var ground := func(m: float) -> Color: return run.scenery.ground_at(m)
    # a row of the cross-section: where every strip starts and ends, and its colours there
    var prev := {}
    for i in range(n + 1):
        var m := minf(float(r.from) + i * step, float(r.to))
        var s := _past(r, m)
        var fade := smoothstep(float(C.long) - float(C.fade), float(C.long) - float(C.end_bank), s) if not r.depot else 0.0      # its far end melts into the country; a depot's runs up to the gate
        var land: Color = ground.call(m)
        var e := edges(r, m)
        var h := height(r, m)
        var q := {"m": m, "s": s, "e": e, "h": h, "land": land, "kind": run.scenery.land.kind_at(m) if float(r.rise) != 0.0 else Vector4.ZERO, "fade": fade, "stone": Color(run.scenery.shoulder_at(m)).lerp(land, fade), "tar": asphalt.lerp(land, fade), "white": white.lerp(land, fade), "yellow": yellow.lerp(land, fade)}
        if i > 0:
            if off: _row(st, r, prev, q)
            else: _row(st, r, q, prev)
        prev = q
    _gore(st, r, asphalt, white)
    _rails(st, r)
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = paint()
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mi.extra_cull_margin = 200.0
    road.add_child(mi)
    return mi

static func paint() -> ShaderMaterial: return RunBend.paint(Color.WHITE, false, false, 1.0, float(Game.CFG.road_shape.relief) * 0.5)

func bit() -> ArrayMesh:      # a piece of ground packed like a ramp, to have it drawn once before the first exit comes (scripts/run_warm.gd)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _quad(st, Vector3.ZERO, Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0), Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE)
    return st.commit()

# One slice of the ramp between two rows; a is the one nearer to the open end of the lane, b the one further out on the ramp.
func _row(st: SurfaceTool, r: Dictionary, a: Dictionary, b: Dictionary) -> void:
    var g := float(C.gravel)
    var beside: bool = float(b.s) <= 0.5
    # banks from the gravel's edge to the level ground (a level ramp has none): land, so they have its grain
    if float(r.rise) != 0.0 and (absf(a.h) > 0.005 or absf(b.h) > 0.005):
        for side in [0, 1]:
            var out := -1.0 if side == 0 else 1.0
            var ia := (float(a.e.x) if side == 0 else float(a.e.y)) + out * g
            var ib := (float(b.e.x) if side == 0 else float(b.e.y)) + out * g
            var oa := ia + out * absf(a.h) * float(C.bank)
            var ob := ib + out * absf(b.h) * float(C.bank)
            var dark := 0.86 if side == 0 else 0.94
            var ca := Color(Color(a.land) * dark, 0.0)
            var cb := Color(Color(b.land) * dark, 0.0)
            var la := Color(a.land, 0.0)
            var lb := Color(b.land, 0.0)
            _quad(st, Vector3(ia, float(a.h) - 0.03, a.m), Vector3(ib, float(b.h) - 0.03, b.m), Vector3(ob, -0.074, b.m), Vector3(oa, -0.074, a.m), ca, cb, lb, la, float(C.bank_soft), a.kind, b.kind)
            if float(r.rise) < 0.0:      # the land is opened in straight strips (cut): this closes what is left between them and the curved bank
                var w := out * float(C.apron)
                _quad(st, Vector3(oa, -0.074, a.m), Vector3(ob, -0.074, b.m), Vector3(ob + w, -0.076, b.m), Vector3(oa + w, -0.076, a.m), la, lb, lb, la, 0.0, a.kind, b.kind)
    # gravel on either side, not under the surface (two sheets so close together would flicker far off), then the surface, then its lines
    if not beside: _strip(st, a, b, float(a.e.x) - g, float(a.e.x) + 0.06, float(b.e.x) - g, float(b.e.x) + 0.06, -0.024, "stone")
    _strip(st, a, b, float(a.e.y) - 0.06, float(a.e.y) + g, float(b.e.y) - 0.06, float(b.e.y) + g, -0.024, "stone")
    _strip(st, a, b, a.e.x, a.e.y, b.e.x, b.e.y, -0.008, "tar")
    if float(a.e.y) - edge > 0.6: _strip(st, a, b, float(a.e.y) - 0.5, float(a.e.y) - 0.32, float(b.e.y) - 0.5, float(b.e.y) - 0.32, 0.014, "white")
    if float(a.s) >= 0.0: _strip(st, a, b, float(a.e.x) + 0.2, float(a.e.x) + 0.38, float(b.e.x) + 0.2, float(b.e.x) + 0.38, 0.014, "yellow")
    # beside the open lane the road's edge line is broken: the surface covers it and wide dots take its place
    if beside and float(a.e.y) - edge > 1.2:
        _strip(st, a, b, ROAD_HALF - 0.56, ROAD_HALF - 0.14, ROAD_HALF - 0.56, ROAD_HALF - 0.14, 0.035, "tar")
        if int(floor(minf(a.m, b.m) / float(C.step))) % 2 == 0: _strip(st, a, b, ROAD_HALF - 0.5, ROAD_HALF - 0.2, ROAD_HALF - 0.5, ROAD_HALF - 0.2, 0.048, "white")

func _strip(st: SurfaceTool, a: Dictionary, b: Dictionary, al: float, ar: float, bl: float, br: float, y: float, color: String) -> void:
    _quad(st, Vector3(al, float(a.h) + y, a.m), Vector3(bl, float(b.h) + y, b.m), Vector3(br, float(b.h) + y, b.m), Vector3(ar, float(a.h) + y, a.m), a[color], b[color], b[color], a[color])

# Four corners given as (across, up, metres along), a and d at one row, b and c at the next. Faces up whichever way round the ramp is built. soft = how much of the
# light it takes as level ground does. A bank has colours without alpha, and tells what kind of land it is at either row (scripts/road.gdshader).
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color, soft := 0.0, here := Vector4.ZERO, there := Vector4.ZERO) -> void:
    var p := [Vector3(a.x, a.y, -a.z), Vector3(b.x, b.y, -b.z), Vector3(c.x, c.y, -c.z), Vector3(d.x, d.y, -d.z)]
    var k := [ca, cb, cc, cd]
    for t in [[0, 1, 2], [0, 2, 3]]:
        var n: Vector3 = (p[t[2]] - p[t[0]]).cross(p[t[1]] - p[t[0]])      # Godot's front is clockwise
        if n.length_squared() < 1e-9: continue
        var order: Array = t if n.y >= 0.0 else [t[0], t[2], t[1]]
        n = (n.normalized() * (1.0 if n.y >= 0.0 else -1.0)).lerp(Vector3.UP, soft).normalized()
        for i in order:
            var kind := here if i == 0 or i == 3 else there
            st.set_normal(n)
            st.set_color(k[i])
            st.set_uv(Vector2(kind.x, kind.y))
            st.set_uv2(Vector2(kind.z, kind.w))
            st.add_vertex(p[i])

# The painted fork between the road and the ramp: surface as long as it is narrow, with chevrons pointing at the traffic (an on-ramp's has none).
func _gore(st: SurfaceTool, r: Dictionary, asphalt: Color, white: Color) -> void:
    var sgn := 1.0 if r.kind == "off" else -1.0
    var at := float(r.at)
    var step := 4.0
    var s := 0.0
    while s < float(C.gore):
        var s1 := minf(s + step, float(C.gore))
        _quad(st, Vector3(edge, -0.012, at + sgn * s), Vector3(edge, -0.012, at + sgn * s1), Vector3(edge + _drift(s1) + 0.1, -0.012, at + sgn * s1), Vector3(edge + _drift(s) + 0.1, -0.012, at + sgn * s), asphalt, asphalt, asphalt, asphalt)
        # its two edges, solid white, meeting at the nose
        _quad(st, Vector3(edge + _drift(s) - 0.3, 0.02, at + sgn * s), Vector3(edge + _drift(s1) - 0.3, 0.02, at + sgn * s1), Vector3(edge + _drift(s1) - 0.02, 0.02, at + sgn * s1), Vector3(edge + _drift(s) - 0.02, 0.02, at + sgn * s), white, white, white, white)
        s = s1
    if r.kind == "on": return
    s = float(C.chevrons_from)
    while s < float(C.gore) - 3.0:
        var l := edge + 0.12
        var right := edge + _drift(s) - 0.3
        var mid := (l + right) / 2.0
        var deep := (right - l) * 0.55
        for x in [l, right]:      # two slanting bars that meet nearest the traffic
            _quad(st, Vector3(x, 0.02, at + s + deep), Vector3(x, 0.02, at + s + deep + 1.3), Vector3(mid, 0.02, at + s + 1.3), Vector3(mid, 0.02, at + s), white, white, white, white)
        s += 8.0

# Guardrails: along the outside from where it leaves the road, along the inside from the end of the fork. A level ramp has only the outside one.
func _rails(st: SurfaceTool, r: Dictionary) -> void:
    var steel := Color(String(C.rail))
    var dark := steel.darkened(0.35)
    for side in [0, 1]:
        if side == 0 and float(r.rise) == 0.0: continue
        var s := float(C.gore) + 14.0 if side == 0 else float(C.rail_from if r.kind == "on" or RunBlocks.open(r) else C.rail_from_shut)      # (a blockade takes the place of its first metres)
        var last := float(C.long) - float(C.fade) * 0.6
        var gap := float(C.rail_post)
        var first := true
        while s + gap <= last:
            var a := _rail_at(r, s, side)
            var b := _rail_at(r, s + gap, side)
            var low := Vector3(0, 0.46, 0) if not first else Vector3(0, 0.05, 0)      # the near end dips to the ground, as real ones do
            _beam(st, a + low, b + Vector3(0, 0.46, 0), 0.32, steel, dark)
            _post(st, b, 0.74, dark)
            first = false
            s += gap

func _rail_at(r: Dictionary, s: float, side: int) -> Vector3:
    var m := float(r.at) + s * (1.0 if r.kind == "off" else -1.0)
    var e := edges(r, clampf(m, float(r.from), float(r.to)))
    return Vector3(e.x - float(C.rail_out) if side == 0 else e.y + float(C.rail_out), height(r, m), -m)

# A W-shaped beam seen from both sides: three faces, the middle one sunk and darker.
func _beam(st: SurfaceTool, a: Vector3, b: Vector3, high: float, light: Color, dark: Color) -> void:
    var out := (b - a).cross(Vector3.UP).normalized()
    for f in [-1.0, 1.0]:
        for k in range(3):
            var y0 := Vector3(0, high * k / 3.0, 0)
            var y1 := Vector3(0, high * (k + 1) / 3.0, 0)
            var o: Vector3 = out * f * (0.05 if k != 1 else 0.02)
            var q := [a + y0 + o, b + y0 + o, b + y1 + o, a + y1 + o]
            var color := light if k != 1 else dark
            for t in [[0, 1, 2], [0, 2, 3]]:
                var order: Array = t if f < 0.0 else [t[0], t[2], t[1]]
                for i in order:
                    st.set_normal(out * f)
                    st.set_color(color)
                    st.add_vertex(q[i])

func _post(st: SurfaceTool, at: Vector3, high: float, color: Color) -> void:
    var w := 0.07
    var c := [Vector3(-w, 0, w), Vector3(w, 0, w), Vector3(w, 0, -w), Vector3(-w, 0, -w)]
    for i in range(4):
        var a: Vector3 = at + c[i]
        var b: Vector3 = at + c[(i + 1) % 4]
        var up := Vector3(0, high, 0)
        var n: Vector3 = (b - a).cross(up).normalized()
        for v in [a, b + up, b, a, a + up, b + up]:
            st.set_normal(n)
            st.set_color(color)
            st.add_vertex(v)
