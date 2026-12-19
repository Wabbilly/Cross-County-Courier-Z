class_name RunCabin
extends RefCounted
# What lives in the cockpit while the driver's view is on: the gauges, the mirror, the wipers and what hits the windscreen, the tags that
# swing, and how his head moves. The model is Cabin_* in the car file (drawn from his seat only, see CarRig.ON_CABIN). Nothing here runs,
# and the mirror's camera does not draw, in any other view. Numbers: CFG.cabin.

var run: Node
var rig: CarRig
var K: Dictionary = Game.CFG.cabin
var on := false
var rng := RandomNumberGenerator.new()      # its own dice: looks never change how a run plays out
var clock := 0.0
var needles := {}               # dial -> where its needle is, 0..1
# the head, in car space: how far it has moved from its place (along, up, across), how far it turns to look at something, and leans
var head := Vector3.ZERO
var head_v := Vector3.ZERO
var glance := 0.0
var roll := 0.0
# the windscreen
var glass: Transform3D          # its plane in car space: x along the bottom (driver's side to the gun side), y up the glass, z out of it
var blood: MultiMeshInstance3D
var drops := []                 # {at, r, turn, age}, newest last
var wipe_t := 99.0              # seconds since the wipers set off
var wipe_a := 0.0
var wiper_rest := {}
var tags := Vector2.ZERO        # the pair of tags under the mirror: swing along and across, and how fast
var tags_v := Vector2.ZERO
# the mirror
var eye_in: SubViewport
var eye_cam: Camera3D
var mirror_n := 0

func setup(r: Node) -> void:
    run = r
    rig = run.rig
    rng.randomize()
    var n := rig.part("Cabin_Glass_ws") as MeshInstance3D
    if n == null: return
    var low := []
    var high := []
    for p in n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: (low if p.y < 1.2 else high).append(p)
    low.sort_custom(func(a, b): return a.z < b.z)
    high.sort_custom(func(a, b): return a.z < b.z)
    var along: Vector3 = (low[1] - low[0]).normalized()
    var up: Vector3 = ((high[0] + high[1]) * 0.5 - (low[0] + low[1]) * 0.5).normalized()
    glass = Transform3D(Basis(along, up, along.cross(up)), low[0])
    if glass.basis.z.x < 0.0: glass.basis.z = -glass.basis.z
    for id in ["Wiper_L", "Wiper_R"]: wiper_rest[id] = rig.part(id).transform
    _mirror()

# Switched to or away from the driver's view.
func show(yes: bool) -> void:
    if yes == on: return
    on = yes
    rig.crew.from_seat = yes
    if eye_in: eye_in.render_target_update_mode = SubViewport.UPDATE_DISABLED
    if not yes:
        if rig.smoke: (rig.smoke.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 1.0
        for id in wiper_rest: rig.part(id).transform = wiper_rest[id]
        drops.clear()
        wipe_t = 99.0
        head = Vector3.ZERO
        head_v = Vector3.ZERO
        return
    var now := _readings()
    for k in now: needles[k] = now[k]
    parts()

# Which of the cockpit's loose parts are showing: what the glass, the shutters and the wear of the car ask for.
func parts() -> void:
    var ws: int = Game.glass_state("ws")
    var side: int = Game.glass_state("dw")
    var wear: int = Game.wear()
    var shut: bool = int(rig.look.get("win", 0)) == 3
    for e in [["Cabin_Glass_ws", ws < 2], ["Cabin_Crack_ws", ws == 1], ["Cabin_Shards_ws", ws == 2], ["Cabin_Glass_df", side < 2], ["Cabin_Shards_df", side == 2],
            ["Cabin_Holes_1", wear >= 1 and ws < 2], ["Cabin_Holes_2", wear >= 2 and ws < 2], ["Cabin_Louvres", shut]]:
        var n := rig.part(e[0])
        if n: n.visible = e[1]
    if rig.smoke: (rig.smoke.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = float(K.smoke)      # it blows straight at him: thin enough to drive through
    if blood: blood.visible = ws < 2 and not drops.is_empty()

# ---------- every frame
func tick(dt: float) -> void:
    if not on or dt <= 0.0: return
    clock += dt
    parts()
    _dials(dt)
    _head(dt)
    _tags(dt)
    _wipe(dt)
    mirror_n += 1
    if eye_in and mirror_n % int(K.mirror.every) == 0:
        var m := rig.part("Cabin_Mirror_Glass")
        eye_cam.global_transform = Transform3D(Basis.looking_at(Vector3(float(K.mirror.turn), float(K.mirror.look), 1.0)), Vector3(m.global_position.x, m.global_position.y, (RunTrailer.Z1 + 0.2) if run.trailer else 3.2))      # from behind the car, or behind the trailer: a trailer would fill it
        eye_in.render_target_update_mode = SubViewport.UPDATE_ONCE

func _readings() -> Dictionary:
    var share: float = run.speed / maxf(0.1, Game.top_speed())
    var gears: Array = Game.SOUND_MIX.engine.gears
    var g := 0
    while g < gears.size() - 1 and share > float(gears[g + 1]): g += 1
    var top: float = float(gears[g + 1]) if g < gears.size() - 1 else float(gears[g]) + float(Game.SOUND_MIX.engine.top_span)
    var low: float = float(K.revs.change_down) if g > 0 else float(K.revs.idle)
    var revs := lerpf(low, float(K.revs.change_up), clampf((share - float(gears[g])) / (top - float(gears[g])), 0.0, 1.2))
    var dead: bool = run.over in ["gas", "wreck"]
    var boost: Dictionary = Game.part("boost")
    var bottle := 0.0
    if float(boost.power) > 0.0:
        bottle = 1.0
        if run.boost_t > 0.0: bottle = run.boost_t / maxf(0.01, float(boost.seconds))
        elif run.boost_cool > 0.0: bottle = 1.0 - run.boost_cool / maxf(0.01, float(boost.cooldown))
    var hurt: float = clampf(1.0 - float(Game.state.health) / Game.max_health(), 0.0, 1.0)
    return {"speed": run.speed * float(Game.CFG.world_speed) * 2.237 / 120.0, "tach": 0.0 if dead else revs, "fuel": float(Game.state.gas) / Game.tank_gal(),
        "temp": lerpf(float(K.temp[0]), float(K.temp[1]), hurt), "oil": 0.0 if dead else lerpf(float(K.oil[0]), float(K.oil[1]), hurt) * lerpf(0.6, 1.0, clampf(revs * 1.6, 0.0, 1.0)),
        "nos": bottle, "ammo": float(Game.state.ammo) / float(Game.CFG.ammo_max)}

func _dials(dt: float) -> void:
    var now := _readings()
    for k in now:
        needles[k] = lerpf(float(needles.get(k, 0.0)), clampf(float(now[k]), 0.0, 1.06), minf(1.0, dt * float(K.needle)))
        var n := rig.part("Cabin_Needle_" + k)
        if n == null: continue
        var big: bool = k in ["speed", "tach"]
        var shiver: float = sin(clock * 47.0 + n.get_index()) * float(K.shiver) * clampf(run.speed + run.feel.trauma * 6.0, 0.0, 4.0)
        n.rotation.z = -deg_to_rad((-135.0 if big else -120.0) + (270.0 if big else 240.0) * needles[k] + shiver)

# His head: thrown outward by a lane change and forward by the brakes, knocked about by hits, and never quite still.
func _head(dt: float) -> void:
    var H: Dictionary = K.head
    var f: CarFeel = run.feel
    var pull: float = f.side_g + run.bend.curve * pow(run.road_v(), 2.0)
    var to := Vector3(clampf(-f.along_g * float(H.nod), -float(H.most.x), float(H.most.x)), 0.0, clampf(-pull * float(H.lean), -float(H.most.z), float(H.most.z)))
    head_v += ((to - head) * float(H.stiff) - head_v * float(H.damp)) * dt
    head += head_v * dt
    var fast := clampf(run.road_v() / float(Game.CFG.world_speed), 0.0, 1.4)
    head.y = (f.noise.get_noise_1d(clock * float(H.quick)) + 0.5 * f.noise.get_noise_1d(clock * float(H.quick) * 2.7 + 30.0)) * float(H.bob) * fast
    var gun: bool = rig.crew.dg > 0.0 and rig.crew.dg_want > 0.0
    glance = lerpf(glance, deg_to_rad(float(H.glance)) if gun else 0.0, minf(1.0, dt * float(H.glance_quick)))
    roll = lerpf(roll, clampf(-run.car_vx * float(H.tilt), -0.06, 0.06), minf(1.0, dt * 6.0))

func _tags(dt: float) -> void:
    var n := rig.part("Cabin_Charm")
    if n == null: return
    var f: CarFeel = run.feel
    var push: Vector2 = Vector2(f.along_g * 0.035, -f.side_g * 0.035) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.02 * run.speed
    tags_v += ((push - tags) * float(K.tags.stiff) - tags_v * float(K.tags.damp)) * dt
    tags = (tags + tags_v * dt).clamp(Vector2(-0.9, -0.9), Vector2(0.9, 0.9))
    n.rotation = Vector3(tags.y, 0.0, tags.x)

# ---------- the windscreen
# Something burst on the bumper: blood across the glass, and the wipers go. Where there is no glass left it comes straight in: nothing to wipe.
func splat(big: bool) -> void:
    if not on or Game.glass_state("ws") == 2: return
    if blood == null: _blood()
    for i in range(int(K.blood.big if big else K.blood.small)):
        drops.append({"at": Vector2(rng.randf_range(0.05, 0.8), rng.randf_range(0.08, 0.72)), "r": rng.randf_range(0.025, 0.075) * (1.5 if big and i == 0 else 1.0), "turn": rng.randf() * TAU, "age": 0.0})
    while drops.size() > int(K.blood.most): drops.pop_front()
    if wipe_t > float(K.wiper.wait) + float(K.wiper.time) * int(K.wiper.sweeps): wipe_t = 0.0

func _blood() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var ring := func(c: Vector2, r: float, rough: float, n: int) -> void:
        var pts := []
        for k in range(n): pts.append(c + Vector2.from_angle(TAU * k / n) * r * (1.0 + rough * sin(k * 1.9) + rough * 0.7 * sin(k * 3.1 + 1.0)))
        for k in range(n):
            for p in [c, pts[k], pts[(k + 1) % n]]: st.add_vertex(Vector3(p.x, p.y, 0.0))
    ring.call(Vector2.ZERO, 1.0, 0.2, 20)
    for i in range(5): ring.call(Vector2.from_angle(i * 1.35 + 0.4) * (1.45 + 0.28 * (i % 3)), 0.3 - 0.045 * i, 0.12, 8)
    for i in range(3): ring.call(Vector2(-0.3 + 0.33 * i, -1.1 - 0.28 * (i % 2)), 0.13, 0.1, 6)      # it starts to run
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = st.commit()
    mm.instance_count = int(K.blood.most)
    blood = MultiMeshInstance3D.new()
    blood.multimesh = mm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.vertex_color_use_as_albedo = true
    blood.material_override = m
    blood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    blood.layers = CarRig.ON_CABIN
    blood.transform = glass.translated_local(Vector3(0, 0, -0.008))
    rig.body.add_child(blood)

func _wipe(dt: float) -> void:
    var W: Dictionary = K.wiper
    wipe_t += dt
    var x: float = (wipe_t - float(W.wait)) / float(W.time)
    var was := wipe_a
    wipe_a = float(W.sweep) * 0.5 * (1.0 - cos(TAU * x)) if x > 0.0 and x < float(W.sweeps) else 0.0
    if was != wipe_a:
        for id in wiper_rest:
            var r: Transform3D = wiper_rest[id]
            rig.part(id).transform = Transform3D(Basis(glass.basis.z, wipe_a) * r.basis, r.origin)
    if blood == null: return
    # a blade takes what it passes over, the rest dries and goes by itself
    var mm := blood.multimesh
    var keep := []
    for d in drops:
        d.age += dt
        for id in wiper_rest:
            var from: Vector3 = glass.affine_inverse() * (wiper_rest[id] as Transform3D).origin
            var away: Vector2 = d.at - Vector2(from.x, from.y)
            var a := away.angle()
            if away.length() < float(W.reach) and a >= minf(was, wipe_a) - 0.06 and a <= maxf(was, wipe_a) + 0.06 and was != wipe_a: d.age = 99.0
        if d.age < float(K.blood.dries): keep.append(d)
    drops = keep
    for i in range(mm.instance_count):
        if i >= drops.size():
            mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
            continue
        var d: Dictionary = drops[i]
        var run_down: float = minf(d.age * 0.012, 0.05)
        mm.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, d.turn) * Basis.from_scale(Vector3(d.r, d.r, 1.0)), Vector3(d.at.x, d.at.y - run_down, 0.0)))
        mm.set_instance_color(i, Color(0.24, 0.012, 0.01, 0.82 * (1.0 - smoothstep(0.6, 1.0, d.age / float(K.blood.dries)))))

# ---------- the mirror: a small picture of the road behind, drawn every few frames, without the car itself in it
func _mirror() -> void:
    var M: Dictionary = K.mirror
    var m := rig.part("Cabin_Mirror_Glass") as MeshInstance3D
    if m == null or int(M.every) <= 0: return
    eye_in = SubViewport.new()
    eye_in.size = Vector2i(int(M.size[0]), int(M.size[1]))
    eye_in.render_target_update_mode = SubViewport.UPDATE_DISABLED
    eye_in.positional_shadow_atlas_size = 0
    run.add_child(eye_in)
    eye_cam = Camera3D.new()
    eye_cam.cull_mask = 1
    eye_cam.keep_aspect = Camera3D.KEEP_WIDTH
    eye_cam.fov = float(M.fov)
    eye_cam.far = float(M.far)
    eye_in.add_child(eye_cam)
    eye_cam.current = true
    # (the car file keeps no texture layout for plain glass, so each mirror gets a fresh pane). A mirror swaps left and right.
    for e in [[m, 0.0, 1.0], [rig.part("Cabin_DoorMirror_Glass"), 0.35, 0.6]]:
        var pane := e[0] as MeshInstance3D
        if pane == null: continue
        var mat := StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_texture = eye_in.get_texture()
        mat.uv1_scale = Vector3(-float(e[2]), 1, 1)
        mat.uv1_offset = Vector3(float(e[1]) + float(e[2]), 0, 0)
        mat.albedo_color = Color(0.82, 0.87, 0.9)
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        var quad := QuadMesh.new()
        quad.size = Vector2(pane.mesh.get_aabb().size.x, pane.mesh.get_aabb().size.y)
        pane.mesh = quad
        pane.material_override = mat
