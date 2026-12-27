class_name RunBlast
extends Node3D
# Everything in a run that blows up looks like this (note N57; Billy, Dec 27: darker, blacker, deeper, and light on the engine): the rockets, the fuel in the road, the big
# hauler's mines and his end. Every puff begins as fire and turns to black smoke by itself, so no bright fire is laid over a bright road.
# All the puffs of every blast are one mesh and one draw call, and only while something is going off. What a phone feels is how often they cover the screen, not how many
# there are: the wider a blast is, the fewer and the bigger its puffs. Nothing is made while a run is on: the burnt patches and the light on the road are used over and over.
# Places are on the straight road of the rules: x across, -z ahead. Numbers: CFG.blast (scripts/rockets_cfg.gd). It has its own dice: none of this changes how a run plays out.

static var paint: ShaderMaterial

var run: Node
var C: Dictionary = Game.CFG.blast
var field: MultiMeshInstance3D
var puffs: Array = []          # {p, v, size, grow, t, life, hot, solid, pick, wait, road, close, key}
var marks: Array = []          # burnt road: {node, p, t, r}, in the order they were made
var lights: Array = []         # the light running out over the road: {node, p, t, r}
var next_mark := 0
var next_light := 0
var rng := RandomNumberGenerator.new()
var peak := 0                  # most puffs drawn at once (tests)

func setup(r: Node) -> void:
    run = r
    if paint == null:
        paint = ShaderMaterial.new()
        paint.shader = load("res://scripts/blast.gdshader")
        paint.set_shader_parameter("billow", load("res://assets/fx/billow.png"))
    field = MultiMeshInstance3D.new()
    field.multimesh = MultiMesh.new()
    field.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    field.multimesh.use_custom_data = true
    field.multimesh.use_colors = true      # (red = how high over the road it is)
    var q := QuadMesh.new()
    q.size = Vector2.ONE
    q.material = paint
    field.multimesh.mesh = q
    field.multimesh.instance_count = int(C.most)
    field.multimesh.visible_instance_count = 0
    field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    field.custom_aabb = AABB(Vector3(-60, -10, -200), Vector3(120, 80, 260))
    field.visible = false
    add_child(field)
    for i in range(int(C.marks)): marks.append({"node": _flat(false), "p": Vector3.ZERO, "t": INF, "r": 1.0})
    for i in range(3): lights.append({"node": _flat(true), "p": Vector3.ZERO, "t": INF, "r": 1.0})

# Something round that lies on the road: a burnt patch, or the light that runs out from a blast.
func _flat(shining: bool) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    var q := PlaneMesh.new()
    q.size = Vector2(2, 2)
    n.mesh = q
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    if shining:
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        m.no_depth_test = true
        var c := Gradient.new()
        c.set_color(0, Color(1, 0.8, 0.45, 0.55))
        c.add_point(0.72, Color(1, 0.55, 0.2, 0.35))
        c.add_point(0.93, Color(1, 0.75, 0.4, 0.95))
        c.set_color(c.get_point_count() - 1, Color(1, 0.6, 0.2, 0.0))
        var g := GradientTexture2D.new()
        g.fill = GradientTexture2D.FILL_RADIAL
        g.fill_from = Vector2(0.5, 0.5)
        g.fill_to = Vector2(0.5, 0.0)
        g.gradient = c
        m.albedo_texture = g
    else:
        m.albedo_texture = Fx.puff_material().albedo_texture
        m.albedo_color = Color(0.015, 0.012, 0.01, 0.0)
        m.render_priority = -1      # (on the road: under every smoke)
    n.material_override = m
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.visible = false
    add_child(n)
    run.bend.hold(n)
    return n

# ---------- what others call
# All a blast that reaches r metres looks like: the flash, the fire that turns to smoke, sparks, a burnt patch on the road and the light running out over it.
# share = less than 1 for each of several side by side. o: wait = seconds from now; road = how much of the road's speed it comes back with (1 = it stands on the road);
# close = right by the car (a mine), so it is thinned out only at the camera; air = off the road, so nothing burns there; sparks = how many.
func boom(at: Vector3, r: float, share := 1.0, o := {}) -> void:
    var seen: Vector3 = run.bend.point(at + Vector3(0, 0.12 * r, 0))
    run.shots.puff(seen, Vector3.ZERO, 0.84 * r, 2.7 * r, 0.088, Color(1.0, 0.88, 0.66, 0.85 if share > 0.75 else 0.62), float(o.get("road", 1.0)) > 0.5, true)      # the flash
    go(at, r, share, o)
    if not o.has("air") and at.z < -8.0:      # (beside the car it would lie over it)
        var l: Dictionary = lights[next_light]
        next_light = (next_light + 1) % lights.size()
        l.p = Vector3(at.x, 0.12, at.z)
        l.r = r
        l.t = 0.0
    Fx.sparks(run, seen, run.road_v() if o.has("close") else 14.0, int(o.get("sparks", 46.0 * share)))

# Every zombie within so many metres of a blast goes with it, all of them in one go. (Raiders and a boss are for whoever set it off to see to.) Returns how many.
func kill(at: Vector3, reach: float) -> int:
    var who := []
    for z in run.zs:
        if z.has("veh") or z.st == "dead": continue
        if Vector2(z.x - at.x, z.z - at.z).length() < reach: who.append(z)
    run.blown(who, at, reach)
    return who.size()

# The fire and the smoke alone (o as in boom()).
func go(at: Vector3, r: float, share := 1.0, o := {}) -> void:
    share *= float(C.more[clampi(Quality.level, 0, C.more.size() - 1)])      # a phone that is short of breath gets less of it
    var k := r / 6.0
    var s := pow(k, 0.85)      # (a big one is made of slightly smaller lumps for its size, or it looks like cotton wool)
    # the fireball: rolls outwards and up, the lumps in front are the first to go black
    var many := maxi(4, int(round(lerpf(13.0, 11.0, clampf(k - 0.8, 0.0, 1.0)) * share)))
    for i in range(many):
        var a := TAU * i / many + rng.randf_range(-0.25, 0.25)
        var far := sqrt((i + 0.5) / many) if i % 2 == 0 else sqrt(rng.randf()) * 0.7
        var d := Vector3(cos(a * 2.4), 0, sin(a * 2.4)) * far
        _add(at + d * r * 0.24 + Vector3(0, rng.randf_range(0.5, 1.5) * k, 0), d * r * 1.6 + Vector3(0, rng.randf_range(2.0, 7.0) * k * (1.25 - far * 0.6), 0),
            rng.randf_range(1.7, 2.5) * s, 2.5 * s, rng.randf_range(0.5, 0.78), rng.randf_range(1.0, 1.35) - far * 0.3, 0.97, 0.0, o)
    # the black column that climbs out of it
    for i in range(maxi(2, int(round(5 * share)))):
        _add(at + Vector3(rng.randf_range(-0.25, 0.25) * r, rng.randf_range(0.8, 1.8) * k, rng.randf_range(-0.2, 0.2) * r), Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(9.0, 15.0), 0) * k,
            rng.randf_range(1.7, 2.4) * s, 2.3 * s, rng.randf_range(0.7, 1.0), rng.randf_range(0.35, 0.6), 0.9, 0.03 + 0.025 * i, o)
    # low and flat, out over the road: dust and soot
    var low := maxi(2, int(round(6 * share)))
    for i in range(low):
        var a := TAU * (i + rng.randf()) / low
        var d := Vector3(cos(a), 0, sin(a))
        _add(at + d * r * 0.45 + Vector3(0, 0.5 * k, 0), d * r * 1.5 + Vector3(0, 0.6, 0), 1.2 * s, 1.9 * s, rng.randf_range(0.42, 0.62), 0.12, 0.6, 0.0, o)
    if o.has("air"): return
    var m: Dictionary = marks[next_mark]
    next_mark = (next_mark + 1) % marks.size()
    m.p = Vector3(at.x, 0.045, at.z)
    m.r = r * 0.62
    m.t = 0.0

func _add(p: Vector3, v: Vector3, size: float, grow: float, life: float, hot: float, solid: float, wait: float, o: Dictionary) -> void:
    if puffs.size() >= int(C.most): puffs.pop_front()
    puffs.append({"p": p, "v": v, "size": size, "grow": grow, "t": 0.0, "life": life, "hot": hot, "solid": solid, "pick": rng.randf(), "wait": wait + float(o.get("wait", 0.0)), "road": float(o.get("road", 1.0)), "close": o.has("close"), "key": 0.0})

# A tongue of flame on a burning road (thermite, fuel-air): the same puff, small, hot and soon gone. It gives way to a blast that needs the room.
func flame(at: Vector3) -> void:
    if puffs.size() < int(C.most) - 24: _add(at + Vector3(0, 0.5, 0), Vector3(0, rng.randf_range(2.5, 4.5), 0), rng.randf_range(0.9, 1.5), rng.randf_range(0.3, 0.8), rng.randf_range(0.4, 0.7), rng.randf_range(1.2, 1.5), 0.92, 0.0, {})

# ---------- every frame, after whatever may have gone off in it
func tick(dt: float, v: float) -> void:
    for m in marks:
        if m.t == INF: continue
        m.t += dt
        m.p.z += v * dt
        if m.p.z > 14.0:
            m.t = INF
            m.node.visible = false
            continue
        m.node.visible = true
        m.node.position = m.p
        m.node.scale = Vector3.ONE * float(m.r)
        m.node.material_override.albedo_color.a = lerpf(0.78, 0.5, smoothstep(-14.0, 0.0, m.p.z)) * clampf(m.t / 0.12, 0.0, 1.0)      # (lighter under the car, or it looks like nightfall)
    for l in lights:
        if l.t == INF: continue
        l.t += dt
        l.p.z += v * dt
        if l.t > 0.5:
            l.t = INF
            l.node.visible = false
            continue
        l.node.visible = true
        l.node.position = l.p
        l.node.scale = Vector3.ONE * lerpf(0.25, 1.0, 1.0 - pow(1.0 - clampf(l.t / 0.22, 0.0, 1.0), 2.0)) * float(l.r)
        l.node.material_override.albedo_color.a = 1.0 - clampf((l.t - 0.1) / 0.4, 0.0, 1.0)
    if puffs.is_empty():
        field.visible = false
        return
    # moved, the dead ones dropped, and kept with the far ones first: they hardly change places from one picture to the next, so each only moves up a step or two
    var live := []
    for q in puffs:
        q.p.z += v * dt * q.road
        if q.wait > 0.0: q.wait -= dt
        else:
            q.t += dt
            if q.t >= q.life: continue
            q.p += q.v * dt
            q.v *= 1.0 - minf(1.0, dt * 3.4)
        q.key = q.p.z + q.p.y * 0.2
        var k := live.size()
        live.append(q)
        while k > 0 and live[k - 1].key > q.key:
            live[k] = live[k - 1]
            k -= 1
        live[k] = q
    puffs = live
    var mm := field.multimesh
    var eye: Vector3 = get_viewport().get_camera_3d().global_position
    var near := float(C.clear[0])
    var far := float(C.clear[1])
    var i := 0
    for q in puffs:
        if q.wait > 0.0 or not (q.close or q.p.z < -near): continue
        var age: float = q.t / q.life
        var size: float = q.size + q.grow * (1.0 - pow(1.0 - age, 2.2))
        var at: Vector3 = run.bend.point(q.p)
        # thin by the time you get there: you are never driving blind. Of one right by the car, what has come past its nose thins out as well, or it would hide the car
        var clear: float = smoothstep(1.5, 5.0, eye.distance_to(at) - size * 0.4) * (1.0 - 0.8 * smoothstep(-2.5, 2.5, q.p.z)) if q.close else smoothstep(near, far, -q.p.z)
        mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))
        mm.set_instance_color(i, Color(q.p.y / 40.0, 0, 0))
        mm.set_instance_custom_data(i, Color(q.pick, age, q.hot, q.solid * minf(1.0, q.t / 0.03 + 0.4) * clear))
        i += 1
    mm.visible_instance_count = i
    peak = maxi(peak, i)
    field.visible = i > 0
