class_name RunGunView
extends RefCounted
# What you see from the gunner's seat (note N28). Two views, on the eye button, remembered in the save (settings.gun_cam):
#   "shoulder"  over his shoulder: he hangs half out of the window, the camera is behind his head, over the roof or beside the car
#   "seat"      his own eyes, inside, framed by the window, the roof's edge and the pillars, with his hands on the gun
# Each is an entry in CFG.gun_cams. This says where the camera is (spot), how his body sits for it (CrewRig.lean), and which parts of the car
# are drawn from there (CarRig.SEEN). Car space: x forward, y up, z toward the gun side, metres. s and c are the gun's aim: s = 1 along the
# car to the front, c = 1 straight out.

var run: Node
var mix := 0.0                  # 0 = the first view, 1 = the second; slides when you change
var gx := 0.0                   # where along the car the gun is, for the camera
var dry := 0.0                  # 0..1: out of belt ammo, his handgun is up instead
var liner: MeshInstance3D       # the cloth under the roof
var liner_y := 0.0
var duck := 0.0                 # how far he keeps his head down under a beaten-in roof
var roof_state := 0             # the roof it was last hung for

func setup(r: Node) -> void:
    run = r
    liner = MeshInstance3D.new()
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 1.0
    liner.material_override = m
    liner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    liner.layers = CarRig.ON_SEAT
    run.rig.body.add_child(liner)
    _headliner(float(Game.CFG.headliner.y))
    for id in ["Gun_Pitch", "Gun_FeedCover", "Gun_ChargeHandle"]:      # this close, the low sun turned the top of the gun into a white mirror
        var n = run.rig.part(id)
        if not (n is MeshInstance3D): continue
        for i in range(n.mesh.get_surface_count()):
            var steel = n.get_active_material(i)
            if not (steel is BaseMaterial3D) or steel.roughness >= 0.75: continue
            steel = steel.duplicate()
            steel.roughness = 0.85
            steel.metallic = minf(steel.metallic, 0.4)
            n.set_surface_override_material(i, steel)
    var saved = Game.state.get("settings", {}).get("gun_cam", 0)
    run.gun_view = clampi(int(saved), 0, cams().size() - 1) if saved is float or saved is int else 0
    mix = float(run.gun_view)

# The roof seen from inside is bare painted steel with a gap round it, which nobody saw before. The seat gets a cloth headliner: one mesh, only drawn there.
# y is where it hangs: lower over a roof that has been beaten in.
func _headliner(y: float) -> void:
    liner_y = y
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var H: Dictionary = Game.CFG.headliner
    var cloth := Color(String(H.cloth))
    var seam := Color(String(H.seam))
    var wide := float(H.z)
    var n := int(H.panels)
    for i in range(n * 2 + 1):      # cloth and the seams across it, taking turns
        var mid := lerpf(float(H.x[0]), float(H.x[1]), float(i / 2 + (i % 2) * 0.5) / n)
        var half := 0.004 if i % 2 == 0 else (float(H.x[1]) - float(H.x[0])) / n * 0.5 - 0.004
        for p in [Vector2(-half, -wide), Vector2(half, wide), Vector2(half, -wide), Vector2(-half, -wide), Vector2(-half, wide), Vector2(half, wide)]:
            st.set_color(seam if i % 2 == 0 else cloth)
            st.set_normal(Vector3.DOWN)
            st.add_vertex(Vector3(mid + p.x, y, p.y))
    # a rubber seal over the window, a trim in the gap between the front pillar and the window frame, and a cap on the frame's open corner
    var dark := Color(String(H.seal))
    var top := Vector3(float(H.x[1]), float(H.y), wide)
    _strip(st, Vector3(float(H.x[0]), float(H.y) - 0.008, wide - 0.004), top - Vector3(0, 0.008, 0.004), 0.013, dark)
    for bar in H.trim: _strip(st, Vector3(bar[0], bar[1], bar[2]), Vector3(bar[3], bar[4], bar[5]), float(bar[6]), dark)
    liner.mesh = st.commit()

# How low the cloth has to hang to stay under the roof: the lowest the sheet above it comes down to, dents and all (the camera is under CFG's "least").
func _under_roof() -> float:
    var H: Dictionary = Game.CFG.headliner
    var y := float(H.y)
    var roof: Node3D = run.rig.part("Roof")
    if roof is MeshInstance3D and roof.mesh and Game.zone_state("roof") > 0:
        for si in range(roof.mesh.get_surface_count()):
            for v in roof.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
                var p: Vector3 = roof.transform * v
                if absf(p.z) < 0.75 and p.x > float(H.x[0]) - 0.15 and p.x < float(H.x[1]) + 0.15: y = minf(y, p.y - 0.006)      # (its corners lie a little outside the cloth)
    return maxf(y, float(H.least))

# A four-sided bar from a to b, half its thickness r.
func _strip(st: SurfaceTool, a: Vector3, b: Vector3, r: float, color: Color) -> void:
    var along := (b - a).normalized()
    var u := along.cross(Vector3(0, 0, 1)).normalized()
    var v := along.cross(u)
    for i in range(4):
        var n: Vector3 = [u, v, -u, -v][i]
        var m: Vector3 = [v, -u, -v, u][i]
        var p := [a + (n - m) * r, b + (n - m) * r, b + (n + m) * r, a + (n + m) * r]
        for k in ([0, 1, 2, 0, 2, 3] if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) < 0.0 else [0, 2, 1, 0, 3, 2]):
            st.set_color(color)
            st.set_normal(n)
            st.add_vertex(p[k])

static func cams() -> Array: return Game.CFG.gun_cams
func now() -> Dictionary: return cams()[run.gun_view]

func next() -> void:
    run.gun_view = (run.gun_view + 1) % cams().size()
    Game.state.settings.gun_cam = run.gun_view

# Where a view's camera is and which way it looks: [place in car space, look direction in the world].
func _eye(c: Dictionary) -> Array:
    var s := sin(run.aim.x)
    var o := cos(run.aim.x)
    var along := absf(s)
    var dir: Vector3 = run.guns.aim_dir()
    var at: Vector3
    if c.id == "shoulder":
        var head := Vector3(gx - float(c.head[0]) * s, float(c.head[1]), float(c.head[2]))
        var side: float = float(c.side) * lerpf(0.45, 1.0, along) * lerpf(-1.0, 1.0, smoothstep(-0.8, 0.0, s))      # always the side away from the car, so he never stands in front of the road
        at = head - Vector3(s, 0, o) * lerpf(float(c.back[0]), float(c.back[1]), along) + Vector3(-o, 0, s) * side
        at.y += lerpf(float(c.up[0]), float(c.up[1]), along)
    else:
        at = Vector3(gx - float(c.back) * s, float(c.y) - duck, lerpf(float(c.z[0]), float(c.z[1]), s * s))
    return [at, dir + Vector3(0, float(c.look), 0)]

# The camera for this frame, between the two views while you change: [place, look direction, degrees across], in the world.
func spot(dt: float) -> Array:
    gx = lerpf(gx, -run._rail(), 1.0 - exp(-40.0 * dt))
    mix = move_toward(mix, float(run.gun_view), dt / float(Game.CFG.gun_cam_change))
    dry = move_toward(dry, 1.0 if float(Game.state.ammo) <= 0.0 else 0.0, dt * 3.0)
    var k := smoothstep(0.0, 1.0, mix)
    var a := _eye(cams()[0])
    var b := _eye(cams()[1])
    var at: Vector3 = (a[0] as Vector3).lerp(b[0], k)
    at.z += 0.55 * sin(k * PI) * (1.0 - absf(sin(run.aim.x)))      # in and out through the window, not through the roof
    return [run.rig.body.global_transform * at, (a[1] as Vector3).lerp(b[1], k), lerpf(float(cams()[0].fov), float(cams()[1].fov), k)]

# Which set of parts the camera draws ("" while it is still outside on its way from the driver's seat), and how the gunner sits for it.
func tick(view: float) -> String:
    var crew: CrewRig = run.rig.crew
    crew.lean_k = smoothstep(0.3, 1.0, view)
    if view > 0.0:
        var a: Dictionary = cams()[0].lean
        var b: Dictionary = cams()[1].lean
        for key in a: crew.lean[key] = lerpf(float(a[key]), float(b[key]), smoothstep(0.0, 1.0, mix))
    crew.pistol_k = dry if view > 0.5 else 0.0
    crew.lean_aim = run.aim
    crew.lean_x = gx
    if view > 0.0 and mix > 0.0 and roof_state != Game.zone_state("roof"):
        roof_state = Game.zone_state("roof")
        var y := _under_roof()
        if not is_equal_approx(y, liner_y): _headliner(y)
        duck = maxf(0.0, float(Game.CFG.headliner.y) - y - 0.012)
    return String(cams()[0 if mix < 0.5 else 1].id) if view > 0.8 else ""
