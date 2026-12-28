class_name RunGunView
extends RefCounted
# What you see from the gunner's seat (note N28). Two views, on the eye button, remembered in the save (settings.gun_cam):
#   "shoulder"  over his shoulder: he hangs half out of the window, the camera is behind his head, over the roof or beside the car
#   "seat"      his own eyes, inside, framed by the window, the roof's edge and the pillars, with his hands on the gun
# Each is an entry in the car's file (scripts/cars, "gunner"), with everything else that is measured on the car. This says where the camera is (spot), how his body sits for it (CrewRig.lean), and which parts of the car
# are drawn from there (CarRig.SEEN). Car space: x forward, y up, z toward the gun side, metres. s and c are the gun's aim: s = 1 along the
# car to the front, c = 1 straight out.
# On a ring in the bed (RunRing) he turns with his gun, so there both places are measured from the middle of the ring, along the barrel, across it and up.

var run: Node
var S: Dictionary               # the car's "gunner": his views, the cloth over him, the camera's way to him
var mix := 0.0                  # 0 = the first view, 1 = the second; slides when you change
var gone := 0.0                 # how far the camera is between the seats, before it is eased
var gx := 0.0                   # where along the car the gun is, for the camera
var dry := 0.0                  # 0..1: out of belt ammo, his handgun is up instead
var liner: MeshInstance3D       # the cloth under the roof
var liner_y := 0.0
var duck := 0.0                 # how far he keeps his head down under a beaten-in roof
var roof_state := 0             # the roof it was last hung for

func setup(r: Node) -> void:
    run = r
    S = run.rig.car.gunner
    if not S.liner.is_empty(): _hang_liner()      # (a gunner who sits in the open has no roof over him)
    for id in ["Gun_Pitch", "Gun_ChargeHandle"] + range(1, 5).map(func(i): return "Gun_T%d" % i) + range(1, 5).map(func(i): return "Gun_T%d_Cover" % i):      # this close, the low sun turned the top of the gun into a white mirror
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

func _hang_liner() -> void:
    liner = MeshInstance3D.new()
    var m := StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 1.0
    liner.material_override = m
    liner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    liner.layers = CarRig.ON_SEAT
    run.rig.body.add_child(liner)
    _headliner(float(S.liner.y))

# The roof seen from inside is bare painted steel with a gap round it, which nobody saw before. The seat gets a cloth headliner: one mesh, only drawn there.
# y is where it hangs: lower over a roof that has been beaten in.
func _headliner(y: float) -> void:
    liner_y = y
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var H: Dictionary = S.liner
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

# How low the cloth has to hang to stay under the roof: the lowest the sheet above it comes down to, dents and all (the camera is under its "least").
func _under_roof() -> float:
    var H: Dictionary = S.liner
    var y := float(H.y)
    var roof: Node3D = run.rig.part("Roof")
    if roof is MeshInstance3D and roof.mesh and Game.zone_state("roof") > 0:
        for si in range(roof.mesh.get_surface_count()):
            for v in roof.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
                var p: Vector3 = roof.transform * v
                if absf(p.z) < float(H.sheet) and p.x > float(H.x[0]) - 0.15 and p.x < float(H.x[1]) + 0.15: y = minf(y, p.y - 0.006)      # (its corners lie a little outside the cloth)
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

static func cams() -> Array: return Game.car().gunner.views
func now() -> Dictionary: return cams()[run.gun_view]

func next() -> void:
    run.gun_view = (run.gun_view + 1) % cams().size()
    Game.state.settings.gun_cam = run.gun_view

# Where a view's camera is and which way it looks: [place in car space, look direction in the world].
func _eye(c: Dictionary) -> Array:
    if run.guns.ring:
        var h: float = run.guns.ring.swing
        var ahead := Vector3(cos(h), 0.0, sin(h))
        var from: Vector3 = run.rig.car.gun.ring
        var over: Vector2 = CrewRig.over(c.over, run.guns.ring.drawn())
        return [from + ahead * (float(c.at[0]) + over.x) + Vector3(0.0, float(c.at[1]) + over.y, 0.0) + ahead.cross(Vector3.UP) * float(c.at[2]), run.guns.ring.gaze() + Vector3(0, float(c.look), 0)]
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
    run.rig.crew.eye = at if k > 0.5 else Vector3.INF
    at.z += float(S.way.between) * sin(k * PI) * (1.0 - absf(sin(run.aim.x)))      # in and out through the window, not through the roof
    return [run.rig.body.global_transform * at, (a[1] as Vector3).lerp(b[1], k), lerpf(float(cams()[0].fov), float(cams()[1].fov), k)]

# ---------- changing seats: the camera's way there and back, through nothing of the car (trip test: --only=car_swap). Numbers: the car's gunner.way.
# The share of the way it takes to be out of the driver's own seat (until then the cockpit is what is drawn).
func leaves(cabin: bool) -> float: return lerpf(float(S.way.leaves[0]), float(S.way.leaves[1]), smoothstep(0.0, 1.0, mix)) if cabin else 0.5

# How far along it is this frame. k = how much of what is left a camera outside the car makes up in this one.
func step(view: float, goal: float, k: float, cabin: bool) -> float:
    if not cabin or k >= 1.0:
        view = lerpf(view, goal, minf(1.0, k * 1.6))
        gone = view
        return view
    gone = move_toward(gone, goal, run.get_process_delta_time() / float(S.way.secs))
    return smoothstep(0.0, 1.0, gone)

func way(from: Vector3, to: Vector3, view: float, cabin: bool) -> Vector3:
    if view <= 0.0: return from
    if view >= 1.0: return to
    var W: Dictionary = S.way
    var car: Transform3D = run.rig.body.global_transform
    var a := car.affine_inverse() * from
    var b := car.affine_inverse() * to
    if run.guns.ring: return car * _from_above(a, b, view, cabin)
    var seat := smoothstep(0.0, 1.0, mix)      # 1 = to his eyes, 0 = to over his shoulder
    var along := smoothstep(0.45, 0.9, absf(sin(run.aim.x)))      # 1 = the gun points along the car
    var p: Vector3
    if cabin:      # across the cabin first, then on from there: to his eyes, or out of the window and up
        var out := _at(W.via[0]).lerp(_at(W.via[1]), smoothstep(-0.2, -0.7, sin(run.aim.x)))
        var via := out.lerp(_at(W.across), seat)
        var cut := lerpf(float(W.turn[0]), float(W.turn[1]), seat)
        p = a.lerp(via, view / cut) if view < cut else via.lerp(b, (view - cut) / (1.0 - cut))
    else:      # round outside the gun side instead of through the roof. It is level with the window before it goes in, so it comes between his arms;
        # with the gun along the car his arms are in front of the window, so there it comes down from above
        p.x = lerpf(a.x, b.x, smoothstep(0.0, float(W.level), view))
        p.y = lerpf(a.y, b.y, smoothstep(0.0, float(W.down), view)) + along * seat * float(W.over) * (smoothstep(0.2, 0.7, view) - smoothstep(float(W.down), 1.0, view))
        p.z = lerpf(a.z, b.z, smoothstep(0.0, float(W.level), view)) + float(W.round) * sin(PI * minf(1.0, view / lerpf(1.0, float(W.down), along * seat)))
    var near_frame := 1.0 - smoothstep(0.5, 1.0, absf(p.z - float(W.frame[0])) / float(W.frame[1]))
    if p.y < float(W.top): p.y = lerpf(p.y, minf(p.y, float(W.sill)), near_frame * minf(1.0, (1.0 - view) * 50.0))
    return car * p

# To a gunner in the open: up over the car and down to him, because nothing stands over him in any tier. Out of the driver's seat it goes by his own window first.
func _from_above(a: Vector3, b: Vector3, view: float, cabin: bool) -> Vector3:
    var top := b + Vector3(0.0, float(S.way.over), 0.0)
    if cabin:
        var out := _at(S.way.via[0])
        var cut := float(S.way.turn[0])
        if view < cut: return a.lerp(out, view / cut)
        a = out
        view = (view - cut) / (1.0 - cut)
    var up := a.lerp(top, 0.5)
    up.y = maxf(up.y, top.y)
    if cabin: up = Vector3(a.x, top.y, a.z)
    return a.bezier_interpolate(up, top, b, view)

# He can be looking anywhere when you take over, so the view turns there the short way round.
func face(cam: Camera3D, chase_look: Vector3, dir: Vector3, view: float) -> void:
    var a := cam.global_position.direction_to(chase_look)
    var yaw := atan2(a.x, -a.z)
    yaw += angle_difference(yaw, atan2(dir.x, -dir.z)) * view
    var up := lerpf(atan2(a.y, Vector2(a.x, a.z).length()), atan2(dir.y, Vector2(dir.x, dir.z).length()), view)
    cam.look_at(cam.global_position + Vector3(sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up)))

static func _at(v: Array) -> Vector3: return Vector3(v[0], v[1], v[2])

# Which set of parts the camera draws ("" while it is still outside on its way from the driver's seat), and how the gunner sits for it.
func tick(view: float, cabin := false) -> String:
    var crew: CrewRig = run.rig.crew
    crew.lean_k = smoothstep(0.3, 1.0, view)
    if view < 0.3: crew.eye = Vector3.INF
    if view > 0.0:
        var a: Dictionary = cams()[0].lean
        var b: Dictionary = cams()[1].lean
        for key in a: crew.lean[key] = lerpf(float(a[key]), float(b[key]), smoothstep(0.0, 1.0, mix))      # (none on a ring: there he sits still and the ring turns)
    crew.pistol_k = dry if view > 0.5 else 0.0
    crew.climbing = cabin and run.guns.ring != null and view > 0.0 and view < 0.9
    crew.lean_aim = run.aim
    crew.lean_x = gx
    if liner and view > 0.0 and mix > 0.0 and roof_state != Game.zone_state("roof"):
        roof_state = Game.zone_state("roof")
        var y := _under_roof()
        if not is_equal_approx(y, liner_y): _headliner(y)
        duck = maxf(0.0, float(S.liner.y) - y - 0.012)
    return String(cams()[0 if mix < 0.5 else 1].id) if view > 0.8 or cabin else ""

# For the tests: which parts of his arms are inside the gun-side doors, the rail, the front pillar or his own head, and how deep in metres: [[part, depth, where in car space]].
static var _tops := {}      # the height of the doors' top over a grid of x and z
static func arms_in_door(rig: CarRig) -> Array:
    var to_car := rig.body.global_transform.affine_inverse()
    if not _tops.has(rig):
        _tops.clear()
        var grid := {}
        for n in rig.model.find_children("*", "MeshInstance3D", true, false):
            if not (String(n.name).begins_with("Door_FR") or String(n.name).begins_with("Door_RR") or String(n.name).begins_with("DoorHole_FR") or String(n.name).begins_with("DoorHole_RR") or String(n.name) in ["Body", "Body_Shell"]) or not n.is_visible_in_tree(): continue
            var shape: TriangleMesh = n.mesh.generate_triangle_mesh()
            var t: Transform3D = (to_car * n.global_transform).affine_inverse()
            for x in range(-130, 100, 2):
                for z in range(70, 102):
                    var hit := shape.intersect_segment(t * Vector3(x * 0.01, 1.07, z * 0.01), t * Vector3(x * 0.01, 0.7, z * 0.01))
                    if not hit.is_empty(): grid[Vector2i(x, z)] = maxf(float(grid.get(Vector2i(x, z), 0.0)), (t.affine_inverse() * (hit.position as Vector3)).y)
        _tops[rig] = grid
    var out := []
    for n in rig.model.find_children("Crew_Gunner_Arm*", "MeshInstance3D", true, false):
        if not n.is_visible_in_tree(): continue
        var deep := 0.0
        var where := Vector3.ZERO
        var t: Transform3D = to_car * n.global_transform
        for si in range(n.mesh.get_surface_count()):
            for v in n.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
                var p: Vector3 = t * v
                var top: float = float(_tops[rig].get(Vector2i(roundi(p.x * 50.0) * 2, roundi(p.z * 100.0)), 0.0))
                if top - p.y > deep:
                    deep = top - p.y
                    where = p
        if deep > 0.004: out.append([String(n.name), deep, where.snapped(Vector3.ONE * 0.01)])
    # the rail and the front pillar are thinner than an arm, so those are measured the other way round: from the middle of the arm
    var door: Dictionary = rig.car.crew.door
    for arm in rig.crew.GN.arms:
        for bar in [] if door.is_empty() else [["rail", Vector3(door.rail_ends[0], door.rail.x, door.rail.y), Vector3(door.rail_ends[1], door.rail.x, door.rail.y), 0.035], ["pillar", door.pillar[0], door.pillar[1], 0.04]]:
            for half in [[arm.el.lerp(arm.sh, 0.75), arm.el, "upper"], [arm.el, arm.el.lerp(arm.wrist, 0.75), "fore"]]:
                var near := Geometry3D.get_closest_points_between_segments(half[0], half[1], bar[1], bar[2])
                var gap: float = near[0].distance_to(near[1])
                if gap < float(bar[3]): out.append(["%s arm %s in the %s" % [half[2], "L" if arm.s < 0.0 else "R", bar[0]], float(bar[3]) - gap, near[0].snapped(Vector3.ONE * 0.01)])
        for half in [[arm.el.lerp(arm.sh, 0.6), arm.el, "upper"], [arm.el, arm.wrist, "fore"]]:
            var head: Vector3 = rig.crew.head_at()
            var gap := Geometry3D.get_closest_point_to_segment(head, half[0], half[1]).distance_to(head)
            if gap < 0.13: out.append(["%s arm %s in his head" % [half[2], "L" if arm.s < 0.0 else "R"], 0.13 - gap, head.snapped(Vector3.ONE * 0.01)])
    return out
