class_name CarFeel
extends Node3D
# What makes the car feel like a ton and a half of steel: it leans, dives, squats and swings its tail, the camera trails it, knocks
# shake the picture, and the tires leave dust, smoke and marks. Nothing here changes who gets hurt or how fast the car goes: scripts/run.gd
# decides that and calls tick() once a frame, after the car has moved. Every number is in CFG.feel.
# The shake and the phone's buzz can be switched off in the save: Game.state.settings.shake and .vibrate.

var run: Node
var F: Dictionary = Game.CFG.feel
var rng := RandomNumberGenerator.new()      # its own dice: looks never change how a run plays out
# the body on its springs, each [now, how fast it is moving]: radians, and metres for the heave
var roll := [0.0, 0.0]
var pitch := [0.0, 0.0]
var heave := [0.0, 0.0]
var yaw := 0.0
var last_vx := 0.0
var last_v := 0.0
var side_g := 0.0               # smoothed acceleration, m/s2: sideways, and along the road
var along_g := 0.0
# the camera
var follow_x := 0.0
var fov := 0.0                  # degrees wider than the camera's own
var back := 0.0                 # metres further behind the car
var trauma := 0.0               # 0..1, how hard the picture is being shaken
var clock := 0.0
var noise := FastNoiseLite.new()
# effects
var dust: CPUParticles3D
var tire: CPUParticles3D
var flames: Array[CPUParticles3D] = []
var lamps: Array[MeshInstance3D] = []
var lamp_mat: StandardMaterial3D
var skids: MultiMesh
var skid_node: MultiMeshInstance3D
var skid_i := 0
var skid_at := 0.0
var metres := 0.0
var streaks: MultiMeshInstance3D

func setup(r: Node) -> void:
    run = r
    rng.randomize()
    noise.frequency = 1.0
    follow_x = run.car_x
    last_v = float(Game.CFG.world_speed) * run.speed
    dust = _puffs(int(F.dust.amount), 0.9, 3.0, 2.4)
    tire = _puffs(int(F.smoke.amount), 0.7, 2.2, 2.2)
    tire.color = Color(0.86, 0.86, 0.88)
    for side in [-1.0, 1.0]:      # nitrous: a blue-white tongue out of each tailpipe
        var pipe: Vector3 = run.rig.car.size.pipes
        var f := Fx.fire(run.rig.body, Vector3(pipe.x, pipe.y, side * pipe.z), 0.22)
        (f.mesh as QuadMesh).material.billboard_keep_scale = false      # (all of one size)
        f.amount = 14
        f.lifetime = 0.16
        f.rigid()
        f.emission_box_extents = Vector3(0.02, 0.03, 0.03)
        f.direction = Vector3(-1, 0.05, 0)
        f.spread = 5.0
        f.gravity = Vector3.ZERO
        f.initial_velocity_min = 5.0
        f.initial_velocity_max = 8.0
        var g := Gradient.new()
        g.set_color(0, Color(0.4, 0.6, 1.0, 0.4))
        g.add_point(0.4, Color(0.15, 0.3, 1.0, 0.3))
        g.set_color(g.get_point_count() - 1, Color(0.6, 0.25, 0.1, 0.0))
        f.color_ramp = g
        f.emitting = false
        f.visible = false
        flames.append(f)
    _lamps()
    _skids()
    _streaks()

func _puffs(amount: int, life: float, small: float, grow_to: float) -> CPUParticles3D:
    var p := Fx.cloud(self, Vector3.ZERO, small, amount)
    p.lifetime = life
    p.emission_box_extents = Vector3(run.size.out + 0.01, 0.05, 0.2)
    p.spread = 16.0
    p.gravity = Vector3(0, 0.8, 0)
    var grow := Curve.new()
    grow.max_value = maxf(1.0, grow_to)
    grow.add_point(Vector2(0, 0.5))
    grow.add_point(Vector2(1, grow_to))
    p.scale_amount_curve = grow
    var fade := Gradient.new()
    fade.set_color(0, Color(1, 1, 1, 0.0))
    fade.add_point(0.08, Color(1, 1, 1, 0.42))
    fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
    p.color_ramp = fade
    p.emitting = false
    p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return p

func _lamps() -> void:
    lamp_mat = StandardMaterial3D.new()
    lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lamp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    lamp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    lamp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    lamp_mat.albedo_texture = Fx.puff_material().albedo_texture
    lamp_mat.albedo_color = Color(1.0, 0.12, 0.05)
    var L: Dictionary = run.rig.car.size.lamps
    for side in [-1.0, 1.0]:
        var m := MeshInstance3D.new()
        var q := QuadMesh.new()
        q.size = L.size
        m.mesh = q
        m.material_override = lamp_mat
        m.rotation.y = -PI / 2.0
        m.position = Vector3(L.at.x, L.at.y, side * L.at.z)
        m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        m.visible = false
        run.rig.body.add_child(m)
        lamps.append(m)

func _flat(count: int, size: Vector2, mat: Material, aabb: AABB) -> MultiMeshInstance3D:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    var q := PlaneMesh.new()
    q.size = size
    mm.mesh = q
    mm.instance_count = count
    for i in range(count): mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
    mm.custom_aabb = aabb
    var n := MultiMeshInstance3D.new()
    n.multimesh = mm
    n.material_override = mat
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.visible = false
    add_child(n)
    return n

func _skids() -> void:
    skid_node = _flat(int(F.skid.count), Vector2(0.24, 1.0), RunBend.paint(Color(0.05, 0.05, 0.06, float(F.skid.dark)), true, true), AABB(Vector3(-300, -200, -20000), Vector3(600, 400, 21000)))
    skids = skid_node.multimesh

# Thin streaks of air rushing past while the nitrous burns.
func _streaks() -> void:
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.albedo_color = Color(1, 1, 1, 0.22)
    var n: int = F.streaks
    streaks = _flat(n, Vector2(0.03, 5.0), m, AABB(Vector3(-20, -5, -60), Vector3(40, 25, 90)))
    for i in range(n):
        var a := rng.randf_range(0.15, 0.85) * PI * (1.0 if i % 2 == 0 else -1.0)      # round the edges of the picture, never in front of the car
        streaks.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, rng.randf() * PI), Vector3(sin(a) * rng.randf_range(4.5, 8.0), 3.4 + cos(a) * rng.randf_range(2.0, 4.0), rng.randf_range(-40.0, 0.0))))

# ---------- knocks
# Something hit the car (the source is one of CFG.damage's). side = -1 left, 1 right, 0 head on.
func hit(source: String, side: float) -> void:
    var k: float = float(F.knock.get(source, 0.0))
    if k <= 0.0: return
    shake(k)
    if source == "rear":
        pitch[1] += k * 1.2
    elif source in ["ram", "ram_big", "roadblock", "wreckage", "junk"]:
        pitch[1] -= k * 1.6
        heave[1] += k * 1.1
    else:
        roll[1] += k * 2.2 * -signf(side)
        yaw += k * 0.08 * signf(side)

# amount 0..1; they add up, to a limit, and die away.
func shake(amount: float) -> void:
    trauma = minf(1.0, trauma + amount)
    if amount >= float(F.buzz_from): Buzz.go(int(40.0 + 160.0 * amount), clampf(amount, 0.2, 1.0))      # (scripts/buzz.gd: never on the thread that draws)

# ---------- every frame
func _spring(s: Array, to: float, stiff: float, damp: float, dt: float) -> void:
    s[1] += ((to - s[0]) * stiff - s[1] * damp) * dt
    s[0] += s[1] * dt

func tick(dt: float, v: float, braking: float) -> void:
    if dt <= 0.0: return
    clock += dt
    var calm: float = 1.0 - 0.7 * run.view      # in the gunner's seat the body moves less, so the sights stay usable
    var vx: float = run.car_vx
    side_g = lerpf(side_g, (vx - last_vx) / dt, minf(1.0, dt * 18.0))
    along_g = lerpf(along_g, (v - last_v) / dt, minf(1.0, dt * 14.0))
    last_vx = vx
    last_v = v
    var fast := clampf(v / float(Game.CFG.world_speed), 0.0, 1.5)
    var off: bool = run.exits.on_shoulder()      # wheels on the shoulder
    # ----- the body
    var pull: float = run.bend.curve * v * v * float(F.bend)      # held in a bend it leans out of it all the way round
    var bump := (noise.get_noise_1d(clock * 9.0) * float(F.bump.road) + (noise.get_noise_1d(clock * 23.0 + 50.0) * float(F.bump.shoulder) if off else 0.0)) * fast
    for i in range(2):      # two small steps: stiff springs stay calm at 30 frames a second
        _spring(roll, clampf(-(side_g + pull) * float(F.roll), -float(F.roll_max), float(F.roll_max)), float(F.stiff), float(F.damp), dt / 2.0)
        _spring(pitch, clampf(along_g * float(F.pitch), -float(F.pitch_max), float(F.pitch_max)), float(F.stiff), float(F.damp), dt / 2.0)
        _spring(heave, bump, float(F.stiff) * 1.6, float(F.damp), dt / 2.0)
    var body: Node3D = run.rig.body
    body.rotation = Vector3(clampf(roll[0], -0.14, 0.14) * calm, 0.0, clampf(pitch[0], -0.1, 0.1) * calm)
    body.position.y = run.rig.stand(int(Game.state.stance)).z + clampf(heave[0], -0.07, 0.12) * calm
    var swing := atan2(vx, maxf(v, 9.0)) * float(F.yaw) + side_g * float(F.yaw_lead)      # the nose goes first, the tail follows
    yaw = lerpf(yaw, -clampf(swing, -float(F.yaw_max), float(F.yaw_max)) * calm, minf(1.0, dt * float(F.yaw_quick)))
    run.rig.rotation = Vector3(0.0, yaw, 0.0)
    # ----- the camera
    follow_x = lerpf(follow_x, run.car_x, 1.0 - exp(-float(F.cam.follow) * dt))
    var boosting: bool = run.boost_t > 0.0 and run.over == ""
    fov = lerpf(fov, float(F.cam.fov_boost) if boosting else clampf((fast - 1.0) * float(F.cam.fov_speed), -float(F.cam.fov_speed), 4.0) + float(F.cam.fov_push) * run.throttle, minf(1.0, dt * (5.0 if boosting else 2.2)))
    back = lerpf(back, clampf(along_g * float(F.cam.back), -1.0, 1.6), minf(1.0, dt * 3.0))
    trauma = maxf(0.0, trauma - dt * float(F.calm_down))
    # ----- tires
    var hard: bool = absf(vx) > float(Game.CFG.swerve_speed) * 1.05 and absf(side_g) > 6.0
    var locked := braking > 0.7 and v > 14.0
    var wheels := Vector3(run.car_x + yaw * run.size.rear, 0.12, run.size.rear + 0.05)
    dust.emitting = off and v > 5.0
    if dust.emitting:
        var c: Color = run.scenery.ground_under_car().lightened(0.5)
        dust.position = wheels
        dust.color = Color(c.r, c.g, c.b, 1.0) * 1.5
        _wind(dust, v)
    tire.emitting = (hard or locked) and not off
    tire.position = wheels
    _wind(tire, v)
    metres += v * dt
    skid_node.position.z = metres
    if (hard or locked) and not off and metres - skid_at > 0.8:
        var long := minf(metres - skid_at, 2.0) + 0.15
        skid_at = metres
        for side in [-1.0, 1.0]: mark(run.car_x + yaw * run.size.rear + side * run.size.out, run.size.rear, long, -atan2(vx, maxf(v, 1.0)))
    # ----- lamps, flames, air
    for l in lamps: l.visible = braking > 0.08 and not Game.zone_torn("bumpR")
    lamp_mat.albedo_color.a = clampf(0.55 + braking * 0.45, 0.0, 1.0)
    for f in flames:
        f.visible = boosting
        f.emitting = boosting
    streaks.visible = boosting and run.view < 0.5
    if streaks.visible: streaks.position = Vector3(run.car_x * 0.8, 0.0, fposmod(clock * v * 2.2, 40.0) - 16.0)

func mark(x: float, z: float, long: float, turned: float) -> void:      # a tire mark on the road, this far across and behind the car's middle
    skids.set_instance_transform(skid_i, Transform3D(Basis(Vector3.UP, turned) * Basis.from_scale(Vector3(1, 1, long)), Vector3(x, 0.016, z - metres)))
    skid_i = (skid_i + 1) % skids.instance_count
    skid_node.visible = true

func _wind(p: CPUParticles3D, v: float) -> void:      # puffs stay behind on the road
    p.direction = Vector3(0, 0.12, 1)
    p.initial_velocity_min = v * 0.45
    p.initial_velocity_max = v * 0.8

# Called by the run once it has placed the camera: adds the tilt, the zoom and the shake.
func camera(cam: Camera3D, view: float) -> void:
    var drive := 1.0 - view
    cam.fov = clampf(cam.fov + fov * drive, 30.0, 100.0)
    cam.rotate_object_local(Vector3.BACK, (-run.car_vx * float(F.cam.tilt) - run.bend.curve * float(F.cam.tilt_bend)) * drive)
    if not bool(Game.state.get("settings", {}).get("shake", true)): return
    var rumble := 0.0
    if run.over == "":
        if run.boost_t > 0.0: rumble = float(F.rumble.boost)
        if run.exits.on_shoulder(): rumble = maxf(rumble, float(F.rumble.shoulder) * clampf(run.speed, 0.0, 1.0))
    var s := (trauma * trauma + rumble) * float(F.shake) * lerpf(1.0, 0.45, view)
    if s <= 0.0001: return
    var t := clock * float(F.shake_speed)
    cam.position += cam.basis * Vector3(noise.get_noise_2d(t, 0.0), noise.get_noise_2d(t, 40.0), 0.0) * s * 0.6 * lerpf(1.0, float(run.cams.current().get("jolt", 1.0)), drive)
    cam.rotate_object_local(Vector3.BACK, noise.get_noise_2d(t, 80.0) * s * 0.07)
    cam.rotate_object_local(Vector3.RIGHT, noise.get_noise_2d(t, 120.0) * s * 0.035)
