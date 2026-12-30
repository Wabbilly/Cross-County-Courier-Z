class_name RunBlocks
extends Node3D
# Which exits are shut and which are open, so that it can be seen at full speed (note N25). Only a depot's exit can be taken, and the last one
# before a boss. Every other ramp has a blockade across it just past the fork, and a board nailed to its signs (scripts/run_signs.gd asks
# mark()). An exit that is open has lamps down its lane, flares and a green beacon in the fork, and clean signs.
# Steering at a closed exit does nothing: the car's edge of the road is the same as everywhere (right() in scripts/run_exits.gd), and nothing of
# a blockade comes nearer than CFG.blocks.near, so it slides past on the shoulder. A soft wall: no bump, no damage.
#
# What stands where is picked once for the whole country, not per trip: picks() walks every road of data/world.json, so an exit looks the same
# on every trip and from both directions. Every ramp has the same plan, so a model (tools/scenery_pipeline/models_exits.py) is built right on it:
# x = metres from the middle of the highway, z = 0 at the nose. One mesh and one material each, so one draw call; the same for the lamps.
# It belongs to the ramps (scripts/run_ramps.gd sets it up and moves it).

static var _picks := {}
static var _index := {}
static var _meshes := {}
static var _mats := {}
static var _lamp_mat: ShaderMaterial

var ramps: RunRamps
var C: Dictionary = Game.CFG.blocks
var road: Node3D
var queue := []
var standing := []      # [its ramp, node, how big it is]

func setup(of: RunRamps) -> void:
    ramps = of
    road = Node3D.new()
    add_child(road)
    queue = _todo()

func _todo() -> Array: return ramps.list.filter(func(r): return r.kind == "off" and (open(r) or not mark(r).is_empty()))

static func open(r: Dictionary) -> bool: return bool(r.depot) or bool(r.get("turn", false))

func tick() -> void:
    var car: float = float(ramps.run.prog) * ramps.mpm
    road.position.z = car
    while not queue.is_empty() and float(queue[0].from) - car < float(C.see_ahead):
        var r: Dictionary = queue.pop_front()
        if float(r.at) + 90.0 > car - 20.0:
            var n := _stand(r)
            standing.append([r, n, n.mesh.get_aabb()])
    for s in standing:
        if float(s[0].at) + 90.0 < car - 25.0: s[1].queue_free()
    standing = standing.filter(func(s): return float(s[0].at) + 90.0 >= car - 25.0)
    for s in standing:      # the shader bends it with the road: say where that puts it, so that no camera (the mirror is one too) draws it for nothing
        var box: AABB = s[2]
        var off: Vector3 = ramps.run.bend.at(s[1].position.z + box.position.z + box.size.z / 2.0 + car)
        s[1].custom_aabb = AABB(box.position + off, box.size).grow(float(C.grow) + box.size.z * 0.06)

func jump() -> void:      # a test moved the car down the road
    for s in standing: s[1].queue_free()
    standing.clear()
    queue = _todo()
    tick()

func _stand(r: Dictionary) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    if open(r):
        n.mesh = lamps(r)
        n.material_override = lamp_material()
    else:
        var p := mark(r)
        n.mesh = mesh(p.kind)
        n.material_override = material(bool(index()[p.kind].leaf), p.tint)
        n.position.z = -float(r.at)
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.set_meta("at", float(r.at))
    road.add_child(n)
    return n

# How far right something that drives beside the car may go at a metre of the trip, so it does not drive through a blockade (INF = anywhere).
func room(m: float, half: float) -> float:
    for s in standing:
        if open(s[0]): continue
        var past := m - float(s[0].at)
        if past > float(C.squeeze[0]) and past < float(C.squeeze[1]): return float(C.near) - half
    return INF

# ---------- which exit has what
static func mark(r: Dictionary) -> Dictionary:      # {kind, says, sign, tint} of a closed exit's ramp, {} of any other
    return picks().get("%d:%d" % [int(r.road), int(r.exit)], {}) if r.has("road") else {}

static func forget() -> void: _picks = {}      # (the world was read again)

static func picks() -> Dictionary:      # "index of the road : index of the exit on it" -> what is there
    if not _picks.is_empty(): return _picks
    var B: Dictionary = Game.CFG.blocks
    var near := {}      # town -> what stands at the nearest exit of every road that starts there
    for i in range(Game.roads.size()):
        var road_: Dictionary = Game.roads[i]
        var exits: Array = road_.get("exits", [])
        if exits.is_empty(): continue
        var trip := {"stops": [road_.a, road_.b], "to": road_.b, "miles": float(road_.miles), "legs": [{"to": road_.b, "hwy": road_.hwy, "miles": float(road_.miles), "road": i}]}
        var t: Dictionary = Game.trip_track(trip)
        var last := []
        for k in range(exits.size()):
            var rng := RandomNumberGenerator.new()
            rng.seed = hash("closed %s %s %s" % [road_.hwy, exits[k].name, exits[k].get("num", "")])
            var look := ""
            for l in t.looks:
                if float(exits[k].at) <= float(l.to):
                    look = l.look
                    break
            var tier: int = int(Game.regions.span_at(trip, float(exits[k].at)).tier)
            var taken := last.slice(-int(B.apart))
            if k < int(B.apart): taken = taken + near.get(road_.a, [])
            if k >= exits.size() - int(B.apart): taken = taken + near.get(road_.b, [])
            var kind := _roll(rng, weights(look, tier), taken, last.slice(-1))
            last.append(kind)
            var says := _roll(rng, _at_tier(B.says, tier), [], [])
            _picks["%d:%d" % [i, k]] = {"kind": kind, "says": says, "sign": _roll(rng, B.sign, [], []), "tint": _tint(B.set[kind].get("tint", "ffffff"), look, rng), "salt": rng.randi() % 100000, "look": look, "tier": tier}
        near[road_.a] = near.get(road_.a, []) + last.slice(0, 1)
        near[road_.b] = near.get(road_.b, []) + last.slice(-1)
    return _picks

static func weights(look: String, tier: int) -> Dictionary:
    var out := {}
    var B: Dictionary = Game.CFG.blocks
    for id in B.set:
        var b: Dictionary = B.set[id]
        if b.get("in", {}).has(look): out[id] = float(b["in"][look])
        elif not b.get("only", false): out[id] = float(b.often[tier - 1])
    return out

static func _at_tier(from: Dictionary, tier: int) -> Dictionary:
    var out := {}
    for k in from: out[k] = float(from[k][tier - 1])
    return out

# One of them by weight; none of "not_these" if anything else is left, and never one of "never".
static func _roll(rng: RandomNumberGenerator, from: Dictionary, not_these: Array, never: Array) -> String:
    var pool := from.keys().filter(func(k): return not not_these.has(k) and float(from[k]) > 0.0)
    if pool.is_empty(): pool = from.keys().filter(func(k): return not never.has(k))
    var sum := 0.0
    for k in pool: sum += float(from[k])
    var dice := rng.randf() * sum
    for k in pool:
        dice -= float(from[k])
        if dice <= 0.0: return k
    return pool[-1]

static func _tint(how, look: String, rng: RandomNumberGenerator) -> Color:
    if how is Array: return Color(String(how[rng.randi() % how.size()]))
    if not String(how) in ["rock", "ground", "soil"]: return Color(String(how))
    var L: Dictionary = Game.CFG.scenery.looks.get(look, {})
    var c = L.get(how, "a09080")
    return Color(String(c[rng.randi() % c.size()] if c is Array else c))

# ---------- the models
static func index() -> Dictionary:
    if _index.is_empty(): _index = JSON.parse_string(FileAccess.get_file_as_string("res://data/exit_models.json"))
    return _index

static func mesh(id: String) -> Mesh:
    if not _meshes.has(id): _meshes[id] = load("res://assets/exits/%s.res" % id)
    return _meshes[id]

static func material(leaf: bool, tint: Color) -> ShaderMaterial:
    var key := "%s %s" % [leaf, tint.to_html()]
    if not _mats.has(key):
        var kind := "shader %s" % leaf
        if not _mats.has(kind):
            var sh := Shader.new()
            var code: String = load("res://scripts/exit_block.gdshader").code
            sh.code = code.replace("//LEAF//", "#define LEAF") if leaf else code
            _mats[kind] = sh
        var m := ShaderMaterial.new()
        m.shader = _mats[kind]
        m.set_shader_parameter("bend_map", RunBend.texture())
        m.set_shader_parameter("solid", RunLand.pic("solid"))
        if leaf: m.set_shader_parameter("leaf", RunLand.pic("leaf"))
        m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
        _mats[key] = Haze.add(m)
    return _mats[key]

# ---------- the lamps of an exit that is open
static func lamp_material() -> ShaderMaterial:
    if _lamp_mat == null:
        _lamp_mat = ShaderMaterial.new()
        _lamp_mat.shader = load("res://scripts/exit_lamps.gdshader")
        _lamp_mat.set_shader_parameter("bend_map", RunBend.texture())
    return _lamp_mat

func lamps(r: Dictionary) -> ArrayMesh:
    var L: Dictionary = C.lamps
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var wood := Color(String(L.post))
    var wire := Color("26241f")
    var high := float(L.high)
    var before := Vector3.INF
    var m := float(r.from) + float(L.from)
    while m <= float(r.at) + float(L.to):
        var foot := Vector3(ramps.edges(r, m).y + float(L.out), ramps.height(r, m), -m)
        var top := foot + Vector3(0, high, 0)
        _bar(st, foot - Vector3(0, 0.3, 0), top + Vector3(0, 0.12, 0), 0.07, wood)
        if before != Vector3.INF:      # a wire from post to post, sagging, with small bulbs on it
            var n := int(L.string) + 1
            var p := before
            for i in range(1, n + 1):
                var f := float(i) / n
                var q := before.lerp(top, f) - Vector3(0, 0.55 * 4.0 * f * (1.0 - f), 0)
                _bar(st, p, q, 0.015, wire)
                if i % 2 == 0: _glow(st, q - Vector3(0, 0.07, 0), float(L.small), Color(String(L.halo)), Color(String(L.bulb)), 0)
                var hung := (p + q) / 2.0      # a pennant between every two
                var half := (q - p) * 0.34
                st.set_color(Color(String(L.flags[i % L.flags.size()])))
                st.set_uv(Vector2.ZERO)
                st.set_uv2(Vector2.ZERO)
                for v in [hung - half, hung + half, hung - Vector3(0, float(L.flag), 0)]: st.add_vertex(v)
                p = q
        _glow(st, top, float(L.size), Color(String(L.halo)), Color(String(L.bulb)), 0)
        before = top
        m += float(L.every)
    # the fork: a beacon on a pole, flares on the ground before it
    var b := float(r.at) + float(L.beacon_at)
    var x: float = (ramps.edges(r, b).x + ramps.ROAD_HALF) / 2.0
    var head := Vector3(x, float(L.beacon_high), -b)
    _bar(st, Vector3(x, -0.3, -b), head, 0.09, wood)
    _glow(st, head, float(L.beacon_size), Color(String(L.beacon)), Color("f0fff4"), 2)
    for s in L.flares:
        var f := float(r.at) + float(s)
        var at := Vector3(maxf(float(C.near), ramps.edges(r, f).x - 0.4), 0.16, -f)
        _bar(st, at - Vector3(0.2, 0.1, 0), at, 0.03, Color("7a2a20"))
        _glow(st, at, 1.0, Color(String(L.flare)), Color("ffffff"), 1)
    return st.commit()

static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, thick: float, c: Color) -> void:      # a thin post or wire: two crossed strips
    var d := (b - a).normalized()
    var u := d.cross(Vector3.BACK if absf(d.z) < 0.8 else Vector3.UP).normalized() * thick
    var w := d.cross(u).normalized() * thick
    for e in [u, w]:
        for v in [a - e, b + e, b - e, a - e, a + e, b + e]:
            st.set_color(c)
            st.set_uv(Vector2.ZERO)
            st.set_uv2(Vector2.ZERO)
            st.add_vertex(v)

static func _glow(st: SurfaceTool, at: Vector3, size: float, halo: Color, core: Color, burn: int) -> void:
    for k in [[halo, size * 0.5, 0.9], [core, size * 0.11, 1.0]]:
        var c: Color = k[0]
        c.a = k[2]
        for v in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
            st.set_color(c)
            st.set_uv(Vector2(v[0], v[1]))
            st.set_uv2(Vector2(k[1], burn))
            st.add_vertex(at)
