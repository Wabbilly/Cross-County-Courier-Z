class_name EnemyRig
extends Node3D
# One raider vehicle from assets/enemies/ (raider bike, raider technical, rammer), built from its GLB and its entry in
# enemies_rig.json. Vehicle space: x forward, y up, z toward its own right; the rig turns the model to face -Z like the car.
# It knows the three damage looks (ok, damaged, wrecked), spins the wheels, aims the truck's gun, swings the bike's bat,
# drops the rammer's plow, and keeps the crew's hands and feet on what they hold (LimbIK).

const RIG_PATH := "res://assets/enemies/enemies_rig.json"
const STATES := ["ok", "damaged", "wrecked"]

static var _rigs := {}

var kind := ""
var def := {}
var model: Node3D
var body: Node3D
var by_name := {}
var state := "ok"
var wheels: Array = []
var steers: Array = []
var limbs: Array = []
var rest := {}             # node name -> its rest transform, for parts that sag or move
var bump_t := 0.0
var flash: Node3D
var flash_t := 0.0
var fires: Array = []
var smoke: CPUParticles3D
var shadow: MeshInstance3D
var facing := 1.0          # 1 = same way as the car, -1 = coming head-on

static func rig_data() -> Dictionary:
    if _rigs.is_empty() and FileAccess.file_exists(RIG_PATH):
        var parsed = JSON.parse_string(FileAccess.get_file_as_string(RIG_PATH))
        if parsed is Dictionary:
            _rigs = parsed
    return _rigs

# k is a key of enemies_rig.json: "bike", "technical", "van", "rammer" and so on. Returns null if the model is missing.
static func make(k: String) -> EnemyRig:
    var data := rig_data()
    if not data.has(k):
        return null
    var path := "res://assets/enemies/%s" % String(data[k].file)
    if not ResourceLoader.exists(path):
        return null
    var r := EnemyRig.new()
    r.kind = k
    r.def = data[k]
    var scene: Node3D = load(path).instantiate()
    r.add_child(scene)
    r.model = scene
    scene.rotation.y = PI / 2.0
    r._index(scene)
    r._setup()
    return r

func _index(n: Node) -> void:
    by_name[String(n.name)] = n
    if n is MeshInstance3D:
        n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # one flat shadow under it instead (cheap on a phone)
    for c in n.get_children():
        _index(c)

# Where one node sits in another's space, both inside this model (works before the model is in the tree).
static func between(home: Node3D, n: Node3D) -> Transform3D:
    return _up(home).affine_inverse() * _up(n)

static func _up(n: Node) -> Transform3D:
    var t := Transform3D.IDENTITY
    while n is Node3D and not n is EnemyRig:
        t = (n as Node3D).transform * t
        n = n.get_parent()
    return t

# Someone is off the vehicle: he is no longer drawn or posed.
func lose(crew_node: String) -> void:
    for n in [crew_node, crew_node + "_Limbs", crew_node + "_Seated"]:
        if part(n): part(n).visible = false
    var his := part(crew_node)
    limbs = limbs.filter(func(l): return l.crew != his)

func part(n: String) -> Node3D:
    return by_name.get(n)

func _setup() -> void:
    body = part("Body")
    for n in def.hidden:
        if part(n): part(n).visible = false
    for n in by_name:
        if n.begins_with("Wheel_") and def.pieces.has(n):
            wheels.append(by_name[n])
        if n.begins_with("Steer_") and def.pieces.has(n):
            steers.append(by_name[n])
    for c in def.crew:
        var crew_node := part(c.node)
        if crew_node == null:
            continue
        for l in c.limbs:
            var limb := LimbIK.make(l, crew_node, body, part)
            if not limb.is_empty():
                limbs.append(limb)
    for s in def.sag_when_damaged:
        if part(s.node): rest[s.node] = part(s.node).transform
    for n in ["Gun_Yaw", "Gun_Pitch", "Pillion_Swing", "Ram", "Fork", "Body"]:
        if part(n): rest[n] = part(n).transform
    flash = part("Muzzle_Flash")
    var box: Array = def.get("footprint", [])
    shadow = MeshInstance3D.new()
    var quad := PlaneMesh.new()
    quad.size = Vector2(float(box[0]), float(box[1])) if box.size() == 2 else _footprint()
    shadow.mesh = quad
    quad.size *= 1.25      # the soft edge eats into it
    var sm := Fx.puff_material()
    sm.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
    sm.vertex_color_use_as_albedo = false
    sm.albedo_color = Color(0, 0, 0, 0.6)
    shadow.material_override = sm
    shadow.position.y = 0.03
    shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(shadow)
    # its parts swap with the one far mesh each at their own distance: that one stays until the last of them is there, or half a truck would be missing for a moment
    for n in ["Far", "Far_Wrecked", "Far_Trailer", "Far_Trailer_Wrecked"]:
        if part(n): (part(n) as GeometryInstance3D).visibility_range_begin -= length() * 0.5

# Width (across the road) and length of the vehicle, from its wheel positions.
func _footprint() -> Vector2:
    var half_len := 1.0
    var half_wid := 0.35
    for n in def.pieces:
        if String(n).begins_with("Wheel_"):
            var p: Array = def.pieces[n]
            half_len = maxf(half_len, absf(float(p[0])) + 0.7)
            half_wid = maxf(half_wid, absf(float(p[2])) + 0.3)
    return Vector2(half_wid * 2.0, half_len * 2.0)

func length() -> float:
    return _footprint().y

# ---------- the three looks ----------
func set_state(to: String, debris_parent: Node = null, drift := 0.0) -> void:
    if to == state or not STATES.has(to):
        return
    var level := STATES.find(to)
    state = to
    for d in def.dents:
        if part(d.ok): part(d.ok).visible = level == 0
        if part(d.dented): part(d.dented).visible = level > 0
    for g in def.glass:
        var shows: String = g.shows[level]
        if part(g.ok): part(g.ok).visible = shows == "ok"
        if part(g.cracked): part(g.cracked).visible = shows == "cracked"
    for n in def.overlays_when_damaged:
        if part(n): part(n).visible = level > 0
    for s in def.sag_when_damaged:
        var n := part(s.node)
        if n and rest.has(s.node):
            var r: Array = s.rotation
            n.transform = rest[s.node] * Transform3D(Basis.from_euler(Vector3(r[0], r[1], r[2]), EULER_ORDER_XYZ), Vector3.ZERO)
    for b in def.breakables:
        var at: int = STATES.find(String(b.at))
        var n := part(b.node)
        if at > 0 and at <= level and n and n.visible:
            _drop(n, b, debris_parent, drift)
    if level == 1 and smoke == null:
        smoke = _fx_smoke("FX_Smoke_")
    if level == 2:
        _wreck()

# A part comes off: a copy flies away as Debris and the original is hidden.
func _drop(n: Node3D, b: Dictionary, debris_parent: Node, drift: float) -> void:
    if debris_parent != null and is_inside_tree():
        var d := Debris.new()
        debris_parent.add_child(d)
        d.global_position = n.global_position
        var copy: Node3D = n.duplicate()
        d.add_child(copy)
        copy.global_transform = n.global_transform
        var out: float = signf(float(b.c0[2])) if absf(float(b.c0[2])) > 0.2 else randf_range(-1.0, 1.0)
        d.vel = Vector3(out * randf_range(1.5, 3.5) * facing, randf_range(2.0, 4.0), randf_range(-1.5, 1.5))
        d.spin = Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-7, 7))
        d.drift = drift
        d.life = 6.0
    n.visible = false

func _wreck() -> void:
    for n in by_name:
        if n.begins_with("Crew_") or n.begins_with("Glass_"):
            by_name[n].visible = false
    if flash: flash.visible = false
    var pose: Dictionary = def.wreck_pose
    if body and rest.has("Body"):
        body.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(float(pose.get("rx", 0.0)), 0.0, float(pose.get("rz", 0.0))), EULER_ORDER_XYZ), Vector3(0, float(pose.get("y", 0.0)), 0))
    var burnt: Material = null
    var char_node := part("Mat_Char")
    if char_node is MeshInstance3D and char_node.mesh:
        burnt = char_node.mesh.surface_get_material(0)
    if burnt:
        for n in by_name:
            var m = by_name[n]
            if m is MeshInstance3D and m.mesh and m != char_node:
                var mat: Material = m.mesh.surface_get_material(0)
                if mat == null or mat.resource_name != "tire":
                    m.material_override = burnt
    if smoke:
        smoke.queue_free()
    smoke = _fx_smoke("FX_Fire_", 1.6)
    for n in def.fx:
        if String(n).begins_with("FX_Fire_") and part(n):
            fires.append(Fx.fire(part(n), Vector3.ZERO, 1.3))

func _fx_smoke(prefix: String, size := 1.0) -> CPUParticles3D:
    for n in def.fx:
        if String(n).begins_with(prefix) and part(n):
            return Fx.smoke(part(n), Vector3.ZERO, size)
    return null

# ---------- moving parts ----------
# Call every frame. metres = how far it rolled this frame, steer = -1..1, lean = bike lean in radians (positive leans right).
func drive(dt: float, metres: float, steer := 0.0, lean := 0.0) -> void:
    if state == "wrecked":
        return
    for w in wheels:      # each wheel turns by its own size: its axle height is its radius
        var radius: float = maxf(0.2, float(def.pieces[String(w.name)][1]))
        w.rotation.z -= metres / radius
    for s in steers:
        s.rotation.y = -steer * 0.3
    bump_t += dt * (6.0 + absf(metres) / maxf(dt, 0.001) * 0.25)
    if body and rest.has("Body"):
        var bob := sin(bump_t) * 0.012 + sin(bump_t * 2.3) * 0.006
        body.transform = rest["Body"] * Transform3D(Basis.from_euler(Vector3(lean, 0.0, sin(bump_t * 0.7) * 0.006), EULER_ORDER_XYZ), Vector3(0, bob, 0))
    var fork := part("Fork")
    if fork and rest.has("Fork"):
        fork.transform = rest["Fork"] * Transform3D(Basis.from_euler(Vector3(0.0, -steer * 0.25, 0.0), EULER_ORDER_XYZ), Vector3.ZERO)
    if flash and flash_t > 0.0:
        flash_t -= dt
        flash.visible = flash_t > 0.0
    pose_crew()

func pose_crew() -> void:
    if state == "wrecked":
        return
    for l in limbs:
        LimbIK.solve(l)

# The technical's gun: swing it to point at a place in the world. Returns the muzzle's world position.
func aim_gun(at: Vector3) -> Vector3:
    var yaw := part("Gun_Yaw")
    var pitch := part("Gun_Pitch")
    if yaw == null or pitch == null:
        return global_position + Vector3(0, 1.8, 0)
    var local: Vector3 = (yaw.get_parent() as Node3D).global_transform.affine_inverse() * at - yaw.position
    yaw.rotation.y = atan2(-local.z, local.x)      # 0 = barrel forward, +PI/2 = out its left side
    var flat := Vector2(local.x, local.z).length()
    pitch.rotation.z = clampf(atan2(local.y - 0.15, maxf(flat, 0.5)), -0.25, 0.3)
    var muzzle := part("FX_Muzzle")
    return muzzle.global_position if muzzle else pitch.global_position

func shot() -> void:
    if flash:
        flash.visible = true
        flash_t = 0.05

# The bike pillion's bat arm. wind 0 = resting, 1 = wound back over the shoulder; hit 1 = swung out at the car.
func swing(wind: float, hit: float) -> void:
    var s := part("Pillion_Swing")
    if s == null:
        return
    s.rotation_order = EULER_ORDER_XYZ      # the poses are the Dev Tool's XYZ angles
    var a := Vector3(0.55, 0.0, 0.3).lerp(Vector3(-0.5, 0.2, 0.75), clampf(wind, 0.0, 1.0)).lerp(Vector3(1.85, -0.5, -0.25), clampf(hit, 0.0, 1.0))
    s.rotation = a

func show_bottle(on: bool) -> void:
    if part("Weapon_Bottle"): part("Weapon_Bottle").visible = on
    if part("Weapon_Bat"): part("Weapon_Bat").visible = not on

# The rammer's plow: carried (0) or dropped for the charge (1).
func ram(down: float) -> void:
    var r := part("Ram")
    if r and rest.has("Ram"):
        r.transform = rest["Ram"] * Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -0.1 * clampf(down, 0.0, 1.0)), EULER_ORDER_XYZ), Vector3.ZERO)

# Turn the whole vehicle round to come head-on (the rammer's charge from the front).
func face(same_way: bool) -> void:
    facing = 1.0 if same_way else -1.0
    model.rotation.y = PI / 2.0 if same_way else -PI / 2.0

# It catches fire where it lies, without the burnt look of a full wreck.
func burn() -> void:
    for n in by_name:
        if String(n).begins_with("FX_Fire") and by_name[n] is Node3D: fires.append(Fx.fire(by_name[n], Vector3.ZERO, 0.8, 5.0))

# Two red lamps at the back that light up when it brakes. Where they sit is in CFG, for the bodies of the raider truck in the rig file (brake_lamps: x, y and z of the right one, and their size).
var lamps: MeshInstance3D
func brake(on: bool) -> void:
    var k: Dictionary = def if def.has("brake_lamps") else Game.CFG.raiders.kinds.get(kind, {})
    if lamps == null:
        if not on or not k.has("brake_lamps"): return
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        for s in [-1.0, 1.0]:
            var b := BoxMesh.new()
            b.size = Vector3(0.06, float(k.brake_lamps.size[1]), float(k.brake_lamps.size[0]))
            st.append_from(b, 0, Transform3D(Basis.IDENTITY, Vector3(float(k.brake_lamps.at[0]), float(k.brake_lamps.at[1]), float(k.brake_lamps.at[2]) * s)))
            var halo := QuadMesh.new()      # and a glow round each, so they read from a distance
            halo.size = Vector2(1.5, 1.2)
            st.append_from(halo, 0, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(float(k.brake_lamps.at[0]) - 0.12, float(k.brake_lamps.at[1]), float(k.brake_lamps.at[2]) * s)))
        lamps = MeshInstance3D.new()
        lamps.mesh = st.commit()
        var m := Fx.puff_material(true)
        m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
        m.vertex_color_use_as_albedo = false
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
        m.albedo_color = Color(1.0, 0.16, 0.08)
        lamps.material_override = m
        lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        body.add_child(lamps)
    lamps.visible = on and state != "wrecked"

# The engine bellows: thick smoke out of the stacks for a moment.
var stacks: Array = []
func roar(secs: float) -> void:
    if stacks.is_empty():
        for n in by_name:
            if String(n).begins_with("FX_Exhaust"):
                var p := Fx.smoke(by_name[n], Vector3.ZERO, 0.9, 16)
                p.lifetime = 0.9
                p.emitting = false
                stacks.append(p)
    for p in stacks: p.emitting = true
    if is_inside_tree():
        get_tree().create_timer(secs).timeout.connect(func():
            if is_instance_valid(self):
                for p in stacks: p.emitting = false)
