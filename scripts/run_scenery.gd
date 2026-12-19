class_name RunScenery
extends Node3D
# The world a run drives through: sky, fog, sun, the ground and everything standing beside the road.
# Each stretch of the trip has a "look" (desert, coast, city, farm, forest, mountain, plains, swamp). Which stretch
# has which look comes from Game.trip_track(); what a look is made of, every colour, prop and density, is the table
# Game.CFG.scenery. Nothing about how a region looks is decided in this file.
#
# How it stays cheap on a phone:
#   - the ground is one MultiMesh of strips, each strip tinted for its own spot on the trip (one draw call);
#   - every prop shape is one mesh with its colours in the vertices, drawn through one MultiMesh (one draw call per
#     shape in view, however many trees there are), all sharing one material, none casting shadows;
#   - nothing is moved one by one: the roadside hangs under two nodes that slide past (near, and a slower far layer),
#     and a prop is only written once, when the road ahead is built.
# A change of look happens on the road at its mile: ground strips and props ahead are already in the new look as they
# come into view, mixed over CFG.scenery.blend_metres, and the sky, fog and sun change as the car drives through.

const ROAD_HALF := 7.4          # half the width of the asphalt, the same as in run.gd
const DASH_GAP := 12.0

var run: Node
var S: Dictionary = Game.CFG.scenery
var track := {}
var rng := RandomNumberGenerator.new()
var metres_per_mile := 15.0
var near: Node3D
var far: Node3D
var layers := []                # [{node, drift, to}]  to = how far along the layer props have been placed, metres
var ground: MultiMesh
var ground_rows := 0
var row_colors := PackedColorArray()      # the ground colour of each strip, kept for ground_under_car()
var rows_laid := 0
var row0 := 0.0                 # where ground row 0 starts, road metres
var pools := {}                 # shape -> {mm, node, next, cap, layer, live_to}
var dashes: Node3D
var env: Environment
var sky: ProceduralSkyMaterial
var sun: DirectionalLight3D
var sky_key := ""

func setup(r: Node) -> void:
    run = r
    track = run.track
    metres_per_mile = Game.metres_per_mile(run.miles)
    rng.seed = hash("%s>%s#%d" % [run.run.stops[0], run.run.to, int(Game.state.runs)])
    _build_sky()
    _build_road()
    near = Node3D.new()
    far = Node3D.new()
    add_child(near)
    add_child(far)
    layers = [{"node": near, "drift": 1.0, "to": 0.0, "ahead": float(S.see_ahead_near)}, {"node": far, "drift": float(S.far_drift), "to": 0.0, "ahead": float(S.see_ahead)}]
    _build_ground()
    _build_pools()

# ---------- which look is where
# The look at a mile of the trip: [look, the look it is turning into, how far along that change (0..1)].
func mix_at(mile: float) -> Array:
    var spans: Array = track.looks
    var width := float(track.blend)
    var m := clampf(mile, 0.0, float(track.miles))
    for i in range(spans.size()):
        var s: Dictionary = spans[i]
        if m > float(s.to) and i < spans.size() - 1:
            continue
        if i + 1 < spans.size() and m > float(s.to) - width / 2.0:
            return [s.look, spans[i + 1].look, smoothstep(0.0, 1.0, (m - (float(s.to) - width / 2.0)) / width)]
        if i > 0 and m < float(s.from) + width / 2.0:
            return [spans[i - 1].look, s.look, smoothstep(0.0, 1.0, (m - (float(s.from) - width / 2.0)) / width)]
        return [s.look, s.look, 0.0]
    return [String(S.fallback), String(S.fallback), 0.0]

func look_of(mile: float) -> String:      # the look that has the upper hand at a mile
    var m := mix_at(mile)
    return String(m[1]) if float(m[2]) >= 0.5 else String(m[0])

func look_now() -> String:
    return look_of(run.prog)

func _look(id: String) -> Dictionary:
    return S.looks[id]

func _blend(m: Array, key: String) -> Color:
    return Color(String(_look(m[0])[key])).lerp(Color(String(_look(m[1])[key])), float(m[2]))

func _blend_num(m: Array, key: String) -> float:
    return lerpf(float(_look(m[0])[key]), float(_look(m[1])[key]), float(m[2]))

# ---------- sky, fog and sun
func _build_sky() -> void:
    env = Environment.new()
    env.background_mode = Environment.BG_SKY
    sky = ProceduralSkyMaterial.new()
    var s := Sky.new()
    s.sky_material = sky
    s.radiance_size = Sky.RADIANCE_SIZE_64      # small: the sky is repainted while the look changes
    env.sky = s
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    sun = DirectionalLight3D.new()
    sun.rotation = Vector3(float(S.sun_angle[0]), float(S.sun_angle[1]), 0)
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_max_distance = 60.0
    add_child(sun)

func _weather() -> void:
    var m := mix_at(run.prog)
    env.fog_light_color = _blend(m, "fog")
    env.fog_density = _blend_num(m, "fog_density")
    env.ambient_light_energy = _blend_num(m, "ambient")
    sun.rotation.y = float(S.sun_angle[1]) + run.bend.heading
    sun.light_color = _blend(m, "sun")
    sun.light_energy = _blend_num(m, "sun_energy")
    var steps := maxf(1.0, float(S.sky_steps))      # the sky itself changes in a few steps, not every frame
    var stepped := [m[0], m[1], roundf(float(m[2]) * steps) / steps]
    var key := "%s>%s:%.3f" % stepped
    if key != sky_key:
        sky_key = key
        sky.sky_top_color = _blend(stepped, "sky_top")
        sky.sky_horizon_color = _blend(stepped, "sky_horizon")
        sky.ground_horizon_color = _blend(stepped, "fog")
        sky.ground_bottom_color = _blend(stepped, "ground")

# ---------- the road itself (the same everywhere)
func _slab(wide: float, pos: Vector3, color: String, relief := 0.0) -> void:      # its edges fall exactly on the points the bend is known at, so nothing painted on it sinks in
    var mi := MeshInstance3D.new()
    mi.mesh = RunBend.strip(wide, RunBend.STEP * (RunBend.N - 1))
    mi.material_override = RunBend.paint(Color(color), false, false, 1.0, relief)
    mi.position = pos + Vector3(0, 0, RunBend.BACK - RunBend.STEP * (RunBend.N - 1) / 2.0)
    mi.custom_aabb = AABB(Vector3(-300, -200, -450), Vector3(600, 400, 900))
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)

func _build_road() -> void:
    var c: Dictionary = S.road
    var relief := float(Game.CFG.road_shape.relief)
    _slab(ROAD_HALF * 2, Vector3.ZERO, c.asphalt, relief)
    _slab(0.18, Vector3(-ROAD_HALF + 0.35, 0.02, 0), c.line_left)
    _slab(0.18, Vector3(ROAD_HALF - 0.35, 0.02, 0), c.line_right)
    dashes = Node3D.new()
    add_child(dashes)
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    var dash := BoxMesh.new()
    dash.size = Vector3(0.16, 0.02, 3.2)
    mm.mesh = dash
    mm.instance_count = 3 * 60
    for i in range(60):
        for l in range(3):
            mm.set_instance_transform(i * 3 + l, Transform3D(Basis(), Vector3(-3.7 + 3.7 * l, 0.012, -620.0 + i * DASH_GAP)))
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.material_override = RunBend.paint(Color(String(c.dashes)))
    mm.custom_aabb = AABB(Vector3(-300, -200, -700), Vector3(600, 400, 900))
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    dashes.add_child(mmi)

# ---------- the ground: strips across the road, each in the colour of its own mile
func _multimesh(mesh: Mesh, count: int, parent: Node3D) -> MultiMeshInstance3D:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = mesh
    mm.instance_count = count
    var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
    for i in range(count):
        mm.set_instance_transform(i, hidden)
        mm.set_instance_color(i, Color.WHITE)
    var length := float(Game.CFG.world_speed) * float(Game.CFG.run_max_sec) * 1.3 + float(S.see_ahead)      # the longest a run's road can get
    mm.custom_aabb = AABB(Vector3(-float(S.ground_width), -200, -length), Vector3(float(S.ground_width) * 2.0, 600, length + 200.0))
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mmi)
    return mmi

func _build_ground() -> void:
    var unit := BoxMesh.new()
    unit.size = Vector3(1, 0.1, 1)
    ground_rows = int(ceil((float(S.see_ahead) + float(S.see_behind)) / float(S.row))) + 3
    var node := _multimesh(unit, ground_rows * 3, near)
    node.material_override = RunBend.paint(Color.WHITE, false, false, 1.0, float(Game.CFG.road_shape.relief))
    ground = node.multimesh
    row_colors.resize(ground_rows)

func _lay_row(k: int) -> void:
    var row := float(S.row)
    var d := row0 + (k + 0.5) * row
    var m := mix_at(d / metres_per_mile)
    var slot := (k % ground_rows) * 3
    var width := float(S.ground_width)
    ground.set_instance_color(slot, _blend(m, "ground"))
    row_colors[k % ground_rows] = _blend(m, "ground")
    ground.set_instance_transform(slot + 1, Transform3D(Basis.from_scale(Vector3(ROAD_HALF * 2 + 3.0, 1, row)), Vector3(0, -0.08, -d)))
    ground.set_instance_color(slot + 1, _blend(m, "shoulder"))
    # open water beside the road (the coast): it fades in and out of the ground colour as the look changes
    var wa: Dictionary = _look(m[0]).get("water", {})
    var wb: Dictionary = _look(m[1]).get("water", {})
    var w: Dictionary = wb if (wa.is_empty() or float(m[2]) >= 0.5) and not wb.is_empty() else wa
    var cut: Vector2 = run.ramps.cut(d - row / 2.0, d + row / 2.0) if w.is_empty() else Vector2.ZERO
    if cut != Vector2.ZERO:      # a ramp drops away here: the land stops at the edges of its cut
        ground.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(cut.x + width / 2.0, 1, row)), Vector3((cut.x - width / 2.0) / 2.0, -0.12, -d)))
        ground.set_instance_transform(slot + 2, Transform3D(Basis.from_scale(Vector3(width / 2.0 - cut.y, 1, row)), Vector3((cut.y + width / 2.0) / 2.0, -0.12, -d)))
        ground.set_instance_color(slot + 2, _blend(m, "ground"))
        return
    if w.is_empty():
        ground.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(width, 1, row)), Vector3(0, -0.12, -d)))
        ground.set_instance_transform(slot + 2, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
        return
    var share := 1.0
    if wa.is_empty(): share = float(m[2])
    elif wb.is_empty(): share = 1.0 - float(m[2])
    var reach := width / 2.0 - float(w.from)
    # the ground strip stops where the water starts, so the two never overlap (overlapping flat faces flicker far off on a phone)
    ground.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(width - reach, 1, row)), Vector3(-float(w.side) * reach / 2.0, -0.12, -d)))
    ground.set_instance_transform(slot + 2, Transform3D(Basis.from_scale(Vector3(reach, 1, row)), Vector3(float(w.side) * (float(w.from) + reach / 2.0), -0.12, -d)))
    ground.set_instance_color(slot + 2, _blend(m, "ground").lerp(Color(String(w.color)), share))

# ---------- props: one MultiMesh per shape this trip can meet
func _props_of(look: String) -> Array:
    return _look(look).props + S.everywhere

func _build_pools() -> void:
    var most := {}      # shape -> the most there can be standing at once
    var where := {}     # shape -> which layer it lives on
    var seen := {}
    for s in track.looks:
        if seen.has(s.look):
            continue
        seen[s.look] = true
        var here := {}
        for p in _props_of(s.look):
            where[p.shape] = 1 if bool(p.get("far", false)) else 0
            var window := float(layers[int(where[p.shape])].ahead) + float(S.see_behind)
            here[p.shape] = float(here.get(p.shape, 0.0)) + float(p.per_100m) * window / 100.0
        for shape in here:
            most[shape] = maxf(float(most.get(shape, 0.0)), float(here[shape]))
    for shape in most:
        var cap := int(ceil(float(most[shape]) * 1.15)) + 4      # a little spare: the count per stretch is random
        var layer: Dictionary = layers[int(where[shape])]
        var node := _multimesh(RunShapes.build(S.shapes[shape]), cap, layer.node)
        node.material_override = RunBend.paint() if int(where[shape]) == 0 else RunBend.paint(Color.WHITE, false, false, 0.0)
        pools[shape] = {"mm": node.multimesh, "node": node, "next": 0, "cap": cap, "layer": int(where[shape]), "live_to": -INF}

func _place(p: Dictionary, layer: Dictionary, d: float, look: Dictionary) -> void:
    var pool: Dictionary = pools[p.shape]
    var side: float = float(p.side) if p.has("side") else (-1.0 if rng.randf() < 0.5 else 1.0)
    var x := rng.randf_range(float(p.x[0]), float(p.x[1]))
    var water: Dictionary = look.get("water", {})
    if not water.is_empty() and side == float(water.side):      # nothing stands in the sea
        x = minf(x, float(water.from) - 4.0)
    if run.ramps.takes(d, side * x): return      # keep the ramps clear (scripts/run_ramps.gd)
    var size := rng.randf_range(float(p.size[0]), float(p.size[1]))
    var yaw := deg_to_rad(rng.randf_range(-float(p.turn), float(p.turn))) if p.has("turn") else rng.randf() * TAU
    if bool(p.get("face_road", false)):      # its front (the shape's -x side) looks at the road from either side
        yaw = (0.0 if side > 0.0 else PI) + deg_to_rad(rng.randf_range(-float(p.get("turn", 0.0)), float(p.get("turn", 0.0))))
    var stand := Basis(Vector3.UP, yaw)
    if p.has("lean"):
        stand = Basis(Vector3.BACK, rng.randf_range(-float(p.lean), float(p.lean))) * Basis(Vector3.RIGHT, rng.randf_range(-float(p.lean), float(p.lean))) * stand
    stand = stand * Basis.from_scale(Vector3(size, 1.0 if bool(p.get("flat", false)) else size, size))
    var i: int = pool.next
    pool.next = (i + 1) % int(pool.cap)
    pool.mm.set_instance_transform(i, Transform3D(stand, Vector3(side * x, 0, -d)))
    var jitter := 1.0 + rng.randf_range(-1.0, 1.0) * float(S.tint_jitter)
    var tint := Color(String(p.tint[rng.randi() % p.tint.size()]))
    pool.mm.set_instance_color(i, Color(tint.r * jitter, tint.g * jitter, tint.b * jitter))
    pool.live_to = maxf(float(pool.live_to), d)

# Builds one cell of roadside (a row's length of one layer) in the look of its own mile. Where the look is changing,
# each prop is drawn from the old look or the new one by the share of the change, so the two thin into one another.
func _build_cell(li: int, d: float) -> void:
    var layer: Dictionary = layers[li]
    var row := float(S.row)
    var m := mix_at((d + row / 2.0) / (metres_per_mile * float(layer.drift)))
    for which in range(2):      # 0 = the look being left, 1 = the look being entered
        var share := 1.0 - float(m[2]) if which == 0 else float(m[2])
        if share <= 0.0 or (which == 1 and m[0] == m[1]):
            continue
        var look: Dictionary = _look(m[which])
        for p in _props_of(m[which]):
            if (1 if bool(p.get("far", false)) else 0) != li:
                continue
            var want := float(p.per_100m) * row / 100.0 * share
            var n := int(floor(want)) + (1 if rng.randf() < want - floor(want) else 0)
            for i in range(n):
                _place(p, layer, d + rng.randf() * row, look)

# ---------- every frame
func tick(_dt: float) -> void:
    var car := float(run.prog) * metres_per_mile      # how far down the road the car is, metres
    var ahead := float(S.see_ahead)
    var behind := float(S.see_behind)
    var row := float(S.row)
    dashes.position.z = fmod(car, DASH_GAP)
    # the ground
    near.position.z = car
    rows_laid = maxi(rows_laid, int(floor((car - behind - row0) / row)) - 1)      # after a jump, start again where the car is
    while row0 + rows_laid * row < car + ahead:
        _lay_row(rows_laid)
        rows_laid += 1
    # the roadside, near and far
    for li in range(layers.size()):
        var layer: Dictionary = layers[li]
        var at := car * float(layer.drift)
        layer.node.position.z = at
        if li == 1:      # the horizon swings round as the road turns
            layer.node.transform = Transform3D(Basis(Vector3.UP, run.bend.heading), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, at))
        layer.to = maxf(float(layer.to), at - behind)
        while float(layer.to) < at + float(layer.ahead):
            _build_cell(li, float(layer.to))
            layer.to = float(layer.to) + row
    for shape in pools:      # a shape with nothing left in view is not drawn at all
        var pool: Dictionary = pools[shape]
        pool.node.visible = float(pool.live_to) > car * float(layers[int(pool.layer)].drift) - behind
    _weather()

# Start again from where the car is now (the start of a run, or a test that jumps down the road).
func jump() -> void:
    var car := float(run.prog) * metres_per_mile
    run.bend.tick(car)
    row0 = -float(S.see_behind) - float(S.row)
    rows_laid = 0
    var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
    for shape in pools:
        var pool: Dictionary = pools[shape]
        for i in range(int(pool.cap)):
            pool.mm.set_instance_transform(i, hidden)
        pool.next = 0
        pool.live_to = -INF
    for layer in layers:
        layer.to = car * float(layer.drift) - float(S.see_behind)
    sky_key = ""
    tick(0.0)

func ground_at(d: float) -> Color:      # the country's colours at a metre of the road (exit ramps blend into them)
    return _blend(mix_at(d / metres_per_mile), "ground")

func shoulder_at(d: float) -> Color:
    return _blend(mix_at(d / metres_per_mile), "shoulder")

func ground_under_car() -> Color:      # the colour of the ground strip the car is on
    var k := int(floor((float(run.prog) * metres_per_mile - row0) / float(S.row)))
    return row_colors[k % ground_rows]

func stats() -> Dictionary:      # for tests and tuning: what is built right now
    var out := {"shapes": 0, "in_view": 0, "props": 0, "triangles": 0}
    for shape in pools:
        var pool: Dictionary = pools[shape]
        out.shapes += 1
        if pool.node.visible:      # only these are drawn: one draw call each
            out.in_view += 1
            out.props += int(pool.cap)
            out.triangles += int(pool.cap) * RunShapes.triangles(pool.mm.mesh)
    return out
