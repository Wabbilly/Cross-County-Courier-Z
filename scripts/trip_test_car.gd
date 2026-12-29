extends RefCounted
# The trip test's checks of the car itself, made by the "car" chat of batch B6: the driver's view (the mirror, and nothing cutting through it)
# the bolt-on extras (nothing sunk into the car, whatever else is fitted) and the trailer in the garage.
# Run by scripts/trip_test.gd;  --only=car  runs just these, --only=car_mirror and so on a single one.

var t: Node

func _init(test: Node) -> void:
    t = test

func run(one := "") -> String:
    for check in (["_mirror", "_extras", "_trailer", "_guns", "_swap", "_seat", "_pistol"] if one == "" else ["_" + one]):
        var before: Dictionary = Game.state.duplicate(true)
        Game.state.at = "FLG"
        var shape := t.get_window().content_scale_aspect
        t.get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP      # (a test with no screen has a square one: this makes it a phone's, 390 by 844)
        var error: String = await call(check)
        t.get_window().content_scale_aspect = shape
        Game.state = before
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- tools
# Does any triangle of a mesh reach into a box? Both are brought into the box's own space. Returns the first point inside, or INF.
static func cuts(mi: MeshInstance3D, box: AABB, to_box: Transform3D) -> Vector3:
    var x := to_box * mi.global_transform
    var near := (x * mi.get_aabb())
    if not near.intersects(box): return Vector3.INF
    var f := mi.mesh.get_faces()
    var walls: Array[Plane] = [Plane(Vector3.RIGHT, box.end.x), Plane(Vector3.LEFT, -box.position.x), Plane(Vector3.UP, box.end.y), Plane(Vector3.DOWN, -box.position.y), Plane(Vector3.BACK, box.end.z), Plane(Vector3.FORWARD, -box.position.z)]
    for i in range(0, f.size(), 3):
        var p := PackedVector3Array([x * f[i], x * f[i + 1], x * f[i + 2]])
        for w in walls:
            if p.is_empty(): break
            p = Geometry3D.clip_polygon(p, w)
        if not p.is_empty(): return p[0]
    return Vector3.INF

# Fits and breaks the car as tools/playtest/parts.gd does: {"win": 3} for parts, "ws" / "dw" for glass, "hood" for that panel.
func _dress(rig: CarRig, fit: Dictionary, glass := {}, dmg := {}) -> void:
    for s in Game.state.fit: Game.state.fit[s] = int(fit.get(s, 0))
    Game.state.glass = glass
    Game.state.dmg = dmg
    Game.state.health = Game.max_health()
    rig.apply()

# ---------- note N27: the whole mirror is on a phone's screen, under what the HUD says and over the road, whatever his head does; nothing on the car reaches into
# it; every raider that comes up behind shows in it, big enough to be told apart
func _mirror() -> String:
    var cabin: int = t._cam_named("cabin")
    Game.state.settings.cam = cabin
    var run: Node = await t._stage()
    run.cam_view = cabin
    var rig: CarRig = run.rig
    var C: RunCabin = run.cams.cabin
    await t._frames(30)
    var glass := rig.part("Cabin_Mirror_Glass") as MeshInstance3D
    var shell := rig.part("Cabin_Mirror") as MeshInstance3D
    if glass == null or shell == null or C.mirror == null: return "the car has no mirror for the driver"
    var most := 0.0      # how far it strays
    var still := C.glass_rect()
    var screen: Vector2 = run.hud_ctl.size
    if still.size.x < 200.0 or still.size.y < 50.0: return "the mirror is only %d by %d on the screen" % [still.size.x, still.size.y]
    if still.position.x < 0.0 or still.end.x > screen.x: return "the mirror hangs off the screen: %s of %s" % [still, screen]
    if still.position.y < run.hud_ctl.top_origin().y + run.hud_ctl.top_height() + 128.0: return "the mirror is behind the raiders' bar (its top is at %d)" % still.position.y      # (the bar ends 74 under the gauges, and a phone's notch pushes it down by up to 51)
    if still.end.y > run.cam.unproject_position(run.cam.global_position + Vector3(0, 0, -400.0)).y - 20.0: return "the mirror hangs into the road"
    # inside the windscreen, whatever the car does: lane changes, brakes, a hit, his own gun out of the window
    Game.buy_part("handgun", 1)
    rig.apply()
    var z0: float = run.car_x
    for i in range(240):
        run.car_tx = z0 + [0.0, 6.0, -6.0, 0.0][(i / 24) % 4] if i < 120 else z0
        run.brake = 1.0 if i in range(130, 160) else 0.0
        if i == 165: run.feel.hit("ram_big", 0.0)
        if i == 180: t._put(run, false, "L", run.car_x - 4.0, -6.0)
        await t._frames(1)
        for c in C.back_corners():
            var p: Vector3 = C.glass.affine_inverse() * rig.body.global_transform.affine_inverse() * shell.global_transform * c
            if p.z > -0.002: return "the mirror pokes out through the windscreen by %.0f mm (frame %d)" % [(p.z + 0.002) * 1000.0, i]
        var r := C.glass_rect()
        most = maxf(most, absf(r.get_center().x - still.get_center().x))
        if r.position.x < -20.0 or r.end.x > screen.x + 34.0: return "the mirror leaves the screen when his head moves: %s (frame %d)" % [r, i]
    if C.back < 0.9: return "he never sat back with his handgun out, so the mirror was not tried with it"
    run.zs.clear()
    # nothing reaches into it: every window guard, roof, engine, front end and state of the glass
    var tried := 0
    var states := [[{}, {}, {}]]
    for slot in ["win", "roof", "engine", "front"]:
        for i in range(1, Game.CFG.slots[slot].parts.size()): states.append([{slot: i}, {}, {}])
    for g in [0.6, 1.0]: states.append([{"win": 3}, {"ws": g, "dw": g}, {"hood": g}])
    for s in states:
        _dress(rig, s[0], s[1], s[2])
        await t._frames(2)
        var box := shell.get_aabb().merge(shell.global_transform.affine_inverse() * glass.global_transform * glass.get_aabb())
        box.size.y = 0.034      # (not the stalk: that ends in the header)
        for n in rig.find_children("*", "MeshInstance3D", true, false):
            if (n.layers & CarRig.ON_CABIN) == 0 or not n.is_visible_in_tree() or C.mirror == n or C.mirror.is_ancestor_of(n): continue
            var at := cuts(n, box, shell.global_transform.affine_inverse())
            if at != Vector3.INF: return "%s cuts into the mirror at %s with %s" % [n.name, at, str(s)]
        tried += 1
    _dress(rig, {})
    # who comes up behind is in the picture
    var sizes := []
    for e in [["bike", 25.0, 24.0], ["bike_smg", 25.0, 24.0], ["technical", 40.0, 22.0], ["flatbed", 40.0, 22.0], ["rammer", 40.0, 22.0]]:
        var r = run.raiders.spawn_pack(1, {"quiet": true, "kinds": [e[0]]}).bikes[0] if String(e[0]).begins_with("bike") else run.raiders._add(e[0], {"quiet": true})
        for i in range(6):
            r.x = run.car_x
            r.z = float(e[1]) + 2.6
            r.node.visible = true
            r.node.position = Vector3(r.x, 0.0, r.z)
            await t._frames(1)
        if not r.rig.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.is_visible_in_tree() and (m.layers & C.eye_cam.cull_mask) != 0): return "the mirror does not draw a %s" % e[0]
        var low := C.in_glass(run.bend.point(Vector3(r.x, 0.0, r.z)))
        var top := C.in_glass(run.bend.point(Vector3(r.x, 2.0, r.z)))
        if low.x < 0.05 or low.x > 0.95 or low.y > 1.05 or top.y < -0.1: return "a %s %d m behind is not in the mirror: feet at %s, head at %s" % [e[0], e[1], low, top]
        var tall: float = (low.y - top.y) * still.size.y
        if tall < float(e[2]): return "a %s %d m behind is only %.0f high in the mirror" % [e[0], e[1], tall]
        sizes.append("%s %d at %d m" % [e[0], tall, e[1]])
        if not run.hud_ctl.threats().any(func(q): return q.side == "B"): return "the HUD does not mark a %s behind" % e[0]
        r.node.queue_free()
        for l in [run.raiders.cars, run.raiders.event, run.raiders.packs]: l.clear()
        run.zs.clear()
    # switched away, it is back where the car file has it
    run.cam_view = 0
    await t._frames(3)
    if not C.mirror.transform.is_equal_approx(C.mirror_rest): return "the mirror does not go back to its place when you leave the driver's view"
    Game.state.settings.cam = 0
    print("TRIP mirror: %d by %d, all of it on the screen, strays %d at most, inside the glass and clear of everything in %d states of the car; 2 m of height in it: %s" % [still.size.x, still.size.y, most, tried, ", ".join(sizes)])
    return ""

# ---------- note N39: the bolt-on extras stand on the car and not in it. Every edge of every one of them is tried against every part of the car near it, with each front end,
# hood, engine and headlight gun that could be in the way, with the hood and the trunk open, and against each other
const SINK := 0.004          # a foot or a plate may settle this deep into a curved panel
const THROUGH := {"sidepipes": ["Body", "Body_Shell", "Fender_FL_Skin", "Fender_FR_Skin", "Fender_FL_Mesh", "Fender_FR_Mesh", "EngineBay"]}      # the pipes do come out of the car

func _edges(mi: MeshInstance3D) -> PackedVector3Array:
    var seen := {}
    var out := PackedVector3Array()
    var f := mi.mesh.get_faces()
    for i in range(0, f.size(), 3):
        for k in range(3):
            var a := f[i + k].snapped(Vector3.ONE * 0.0001)
            var b := f[i + (k + 1) % 3].snapped(Vector3.ONE * 0.0001)
            var key := [a, b] if a < b else [b, a]
            if seen.has(key): continue
            seen[key] = true
            out.append(f[i + k])
            out.append(f[i + (k + 1) % 3])
    return out

var _solid := {}      # mesh -> its triangles, ready to be hit

# How deep the edges of one mesh go into another, at the worst. [metres, where (in the first one's space)]. With a camera only where that is in its picture.
func _into(edges: PackedVector3Array, mi: MeshInstance3D, other: MeshInstance3D, seen_by: Camera3D = null) -> Array:
    var x := other.global_transform.affine_inverse() * mi.global_transform
    var box := other.get_aabb().grow(0.001)
    if not (x * mi.get_aabb()).intersects(box): return [0.0, Vector3.ZERO]
    if not _solid.has(other.mesh): _solid[other.mesh] = other.mesh.generate_triangle_mesh()
    var tm: TriangleMesh = _solid[other.mesh]
    var worst := [0.0, Vector3.ZERO]
    if tm == null: return worst
    for i in range(0, edges.size(), 2):
        var a := x * edges[i]
        var b := x * edges[i + 1]
        if not box.intersects_segment(a, b): continue
        var hit := tm.intersect_segment(a, b)
        if hit.is_empty() or (seen_by != null and not seen_by.is_position_in_frustum(other.global_transform * hit.position)): continue
        var deep := minf(absf((hit.position - a).dot(hit.normal)), absf((hit.position - b).dot(hit.normal)))      # the end that is less far through: a foot's edge that just dips in is shallow
        if deep > worst[0]: worst = [deep, edges[i]]
    return worst

func _extras() -> String:
    var run: Node = await t._stage()
    var rig: CarRig = run.rig
    var ids: Array = Game.CFG.extras.keys().filter(func(q): return Game.fits_car("part", q))
    Game.state.extras_on = ids.duplicate()
    rig.nose_seen = true
    _dress(rig, {})
    await t._frames(2)
    var mine := {}
    for id in ids:
        var n := rig.part("Extra_" + id) as MeshInstance3D
        if n == null or not n.is_visible_in_tree(): return "the %s is not on the car" % id
        mine[id] = [n, _edges(n)]
    if ids.is_empty():      # (a car that no bolt-on fits)
        print("TRIP extras: none of them fits this car")
        return ""
    # on top of each other
    for a in ids:
        for b in ids:
            if a == b: continue
            var d := _into(mine[a][1], mine[a][0], mine[b][0])
            if d[0] > SINK: return "the %s cuts %.0f mm into the %s at %s" % [a, d[0] * 1000.0, b, d[1]]
    # against the car, whatever is fitted
    var states := []
    for i in range(5): states.append([{"front": i, "headgun": i, "engine": i % 4, "plate": i, "roof": i}, {}, 0.0])
    for e in range(4): states.append([{"engine": e}, {"hood": 0.6, "lid": 0.6}, 0.0])
    for a in [0.3, 0.6, 1.0]: states.append([{"front": 2, "engine": 3}, {}, a])
    var deepest := 0.0
    for s in states:
        Game.state.stance = states.find(s) % Game.CFG.stances.size()
        _dress(rig, s[0], {}, s[1])
        rig.nose_out = true
        rig.nose_k = 1.0
        await t._frames(2)
        if s[2] > 0.0:      # the hood and the trunk swing open
            rig.engine_bay(true)
            rig.part("Hood").rotation.z = 0.95 * s[2]
            rig.part("TrunkLid").rotation.z = -1.1 * s[2]
        for other in rig.find_children("*", "MeshInstance3D", true, false):
            if not other.is_visible_in_tree() or (other.layers & CarRig.ON_CAR) == 0 or String(other.name).begins_with("Extra_") or String(other.name).begins_with("Flash_"): continue
            for id in ids:
                if other.name in THROUGH.get(id, []): continue
                var d := _into(mine[id][1], mine[id][0], other)
                deepest = maxf(deepest, d[0])
                if d[0] > SINK: return "the %s is %.0f mm deep in %s at %s, with %s%s" % [id, d[0] * 1000.0, other.name, d[1], str(s[0]), " and the hood and trunk %d%% open" % int(s[2] * 100.0) if s[2] > 0.0 else ""]
    _dress(rig, {})
    rig.part("Hood").rotation.z = 0.0
    rig.part("TrunkLid").rotation.z = 0.0
    var says := "all %d stand on the car, at most %.1f mm into a panel with %d sets of parts round them, hood and trunk open or shut, none in another" % [ids.size(), deepest * 1000.0, states.size()]
    if not mine.has("horns"):      # (a car they do not fit)
        print("TRIP extras: " + says)
        return ""
    # daylight under the horns: from their caps outward, nothing of the car within 2.5 cm below or behind them
    var horns: MeshInstance3D = mine.horns[0]
    for other in rig.find_children("*", "MeshInstance3D", true, false):
        if not other.is_visible_in_tree() or (other.layers & CarRig.ON_CAR) == 0 or String(other.name).begins_with("Extra_"): continue
        var x: Transform3D = other.global_transform.affine_inverse() * horns.global_transform
        if not (x * horns.get_aabb()).grow(0.05).intersects(other.get_aabb()): continue
        var tm: TriangleMesh = other.mesh.generate_triangle_mesh()
        for p in mine.horns[1]:
            if absf(p.z) < 0.16: continue
            for way in [Vector3(0, -0.025, 0), -rig.car.extras.horns.lip_out * 0.025, Vector3(-0.025, 0, 0)]:
                if not tm.intersect_segment(x * p, x * (p + way)).is_empty(): return "a horn all but lies on %s at %s" % [other.name, p]
    # the driver sees the road over them, and the bumper camera does not see them at all
    if (horns.layers & CarRig.ON_NOSE) != 0: return "the horns are in the bumper camera's picture"
    var eye: Array = Game.cams()[t._cam_named("cabin")].at
    for p in mine.horns[1]:
        if absf(p.z) < 0.5 and (p.y - float(eye[1])) / (p.x - float(eye[0])) > -0.07: return "the horns stand in the driver's view of the road (%s)" % p      # (from 18 m ahead of him on, the road is free)
    print("TRIP extras: " + says + "; daylight under the horns")
    return ""

# ---------- the audit's trailer: the garage shows the one you will tow. For every trailer type and every load it has: the same body, load, paint and wear as the
# road's, its eye on the same ball, and none when nothing is on the hitch
func _trailer() -> String:
    var seen := 0
    for type in Game.CFG.trailers:
        var look = Game.CFG.trailers[type]
        if not (look is Dictionary and look.has("loads")): continue
        for load_name in (look.loads.keys() if not look.loads.is_empty() else ["Salvaged cars"]):
            for cond in ([100.0, 30.0] if seen == 0 else [100.0]):
                Game.state.cargo = [{"id": 41, "name": load_name, "slot": "trailer", "trailer": type, "person": "", "fragile": false, "from": "FLG", "dest": "ABQ",
                    "miles": 325.0, "pay": 300.0, "due": 99.0, "cond": cond}]
                t.main.go("garage")
                await t._frames(3)
                var shown: Node3D = t.main.current.room.trailer
                if shown == null: return "trailer: the garage shows no %s" % type
                var body := shown.get_child(0) as MeshInstance3D
                var here := [body.mesh, body.material_override, shown.position.z]
                var loaded: Array = Game.state.cargo
                var run: Node = await t._stage()
                Game.state.cargo = loaded
                var road := RunTrailer.new()
                run.add_child(road)
                road.setup(run)
                var same: bool = road.body.mesh == here[0] and road.body.material_override == here[1] and is_equal_approx(road.position.z, here[2])
                road.free()
                if not same: return "trailer: the garage's %s with %s is not the one on the road" % [type, load_name]
                seen += 1
    t.main.go("garage")
    await t._frames(3)
    t.main.current.sel = "trailer"
    t.main.current._look_at_tab()
    if t.main.current.goal.focus != t.main.current.rig.car.garage.views.trailer[3]: return "trailer: the garage does not look at the trailer when its spot is open"
    Game.state.cargo = []
    t.main.current.refresh()
    await t._frames(2)
    if t.main.current.room.trailer != null: return "trailer: it is still there with nothing to tow"
    print("TRIP car: the garage shows the trailer you will tow, %d trailers and loads" % seen)
    return ""

# ---------- the audit's four machine guns: each tier has a model of its own and only that one is drawn; its muzzle is where the rounds, the flash and the glow are; it costs about
# what the one gun did; grips, handle and hinge are shared, so his hands fit them all; none touches the car, whatever armor is on, however it points; and the garage shows the one tried on
const GUN_TRIS := 1850      # (the one gun they all shared had 1,329 in 7 surfaces, without its charging handle)
const GUN_CALLS := 7
func _guns() -> String:
    var run: Node = await t._stage()
    var rig: CarRig = run.rig
    var sizes := []
    if rig.car.gun.kind == "partner":      # four rifles in his hands instead. (That none of them touches the car is worked out from the design: tools/car_pipeline/convertible)
        for g in range(4):
            _dress(rig, {"gun": g})
            await t._frames(2)
            var wrong := _gun_shown(rig, g + 1)
            if wrong != "": return wrong
            var n: MeshInstance3D = rig.part("Gun_T%d" % (g + 1))
            var tris: int = n.mesh.get_faces().size() / 3 + rig.part("Mag_T%d" % (g + 1)).mesh.get_faces().size() / 3
            var ends: float = n.position.x + n.get_aabb().end.x
            if tris > GUN_TRIS * 2 or n.mesh.get_surface_count() > GUN_CALLS: return "rifle %d has %d triangles in %d surfaces" % [g + 1, tris, n.mesh.get_surface_count()]
            if absf(ends - float(rig.car.gun.rifles[g].muzzle)) > 0.03: return "rifle %d ends %.3f m ahead of its grip, but its rounds leave at %.3f" % [g + 1, ends, float(rig.car.gun.rifles[g].muzzle)]
            sizes.append([tris, n.mesh.get_surface_count(), snappedf(ends, 0.01)])
        var tried_on := await _tried_on()
        if tried_on != "": return tried_on
        print("TRIP rifles: four models, [triangles, surfaces, muzzle] %s; the garage shows the one you try on" % [sizes])
        return ""
    for g in range(4):
        _dress(rig, {"gun": g})
        await t._frames(2)
        var wrong := _gun_shown(rig, g + 1)
        if wrong != "": return wrong
        for id in ["Gun_Pitch", "Gun_FeedCover", "Gun_ChargeHandle"]: if rig.part(id) == null or not rig.part(id).is_visible_in_tree(): return "machine gun %d has no %s" % [g + 1, id]
        var tris := 0
        var calls := 0
        var ahead := 0.0
        var pivot: MeshInstance3D = rig.part("Gun_Pitch")
        for n in [pivot, rig.part("Gun_T%d" % (g + 1)), rig.part("Gun_T%d_Cover" % (g + 1))]:
            tris += n.mesh.get_faces().size() / 3
            calls += n.mesh.get_surface_count()
            if n != pivot: ahead = maxf(ahead, (pivot.global_transform.affine_inverse() * n.global_transform * n.get_aabb()).end.x)
        if tris > GUN_TRIS or calls > GUN_CALLS: return "machine gun %d has %d triangles in %d surfaces" % [g + 1, tris, calls]
        if absf(ahead - rig.mg_reach()) > 0.006: return "machine gun %d ends %.3f m ahead of its pivot, but its rounds leave at %.3f" % [g + 1, ahead, rig.mg_reach()]
        if rig.crew.mg_tip().distance_to(pivot.global_transform * Vector3(ahead, 0, 0)) > 0.01: return "machine gun %d: the tracers do not start at its muzzle" % (g + 1)
        if rig.part("Flash_Gun").position.x < ahead: return "machine gun %d: its flash is inside the barrel" % (g + 1)
        sizes.append([tris, calls, snappedf(ahead, 0.01)])
    for a in range(4): for b in range(a): if absf(sizes[a][2] - sizes[b][2]) < 0.05: return "machine guns %d and %d are the same length" % [b + 1, a + 1]
    # clear of the car: every edge of the gun against every panel near it. Stowed, and swung round as far as it goes at both ends of its rail, level and aimed up (where CrewRig
    # lifts it off his hands). Aimed down it sinks on purpose, out of his eyes' way, so that is not looked at. The rail's own clamps run in the slot of the carriage under it.
    run.process_mode = Node.PROCESS_MODE_DISABLED
    var tried := 0
    var poses := [[0.5, 0.0, 0.0], [0.35, -0.1, 0.3], [0.0, -PI / 2.0, 0.3], [-0.72, -2.9, 0.3]]
    for i in range(7): poses.append([clampf(sin(PI / 2.0 - PI * i / 6.0) * 0.75, -1.0, 0.35), -PI * i / 6.0, 0.0])
    var ring: RunRing = run.guns.ring
    if ring:      # all the way round: as far down as it gets there, level where it can be, and up
        poses.clear()
        for i in range(36): for up in [ring.low_at(TAU * i / 36.0), maxf(0.0, ring.low_at(TAU * i / 36.0)), float(rig.car.gun.tilt[1])]: poses.append([0.0, -TAU * i / 36.0, up])
    for armor in range(5):
        _dress(rig, {"win": armor, "plate": armor, "roof": armor, "front": armor, "gun": 0})
        var car := []
        for m in rig.find_children("*", "MeshInstance3D", true, false):
            var path := String(rig.get_path_to(m))
            if m.is_visible_in_tree() and (m.layers & CarRig.ON_CAR) and (String(m.name).begins_with("Ring") or not ["Gun_", "Crew_", "Flash", "FX_", "Seat_", "Gunner_", "Driver_", "Wheel", "Crack"].any(func(w): return w in path)): car.append([m, m.mesh.generate_triangle_mesh()])
        for g in range(4):
            Game.state.fit.gun = g
            rig.apply()
            for pose in poses:
                if not ring:
                    rig.part("Gun_Carriage").position.x = pose[0]
                    run.win.position.y = run.win_y - (0.0 if pose == poses[0] else float(rig.car.crew.window_drop))      # (the window comes down before the gun swings out)
                rig.part("Gun_Yaw").rotation.y = pose[1]
                rig.part("Gun_Pitch").rotation.z = pose[2]
                rig.part("Gun_Pitch").position.y = maxf(0.0, rig.crew.grips_over(pose[2])) if not ring else rig.crew.pitch_y0
                tried += 1
                for id in ["Gun_T%d" % (g + 1), "Gun_T%d_Cover" % (g + 1)]:
                    var n: MeshInstance3D = rig.part(id)
                    var faces: PackedVector3Array = n.mesh.get_faces()
                    for c in car:
                        var x: Transform3D = c[0].global_transform.affine_inverse() * n.global_transform
                        if not (x * n.get_aabb()).intersects(c[0].get_aabb()): continue
                        for i in range(faces.size()):
                            var hit: Dictionary = c[1].intersect_segment(x * faces[i], x * faces[i + 1 if i % 3 < 2 else i - 2])
                            if hit.is_empty(): continue
                            if not ring and c[0].name == "Body" and absf((rig.body.global_transform.affine_inverse() * c[0].global_transform * hit.position).z - rig.car.crew.door.rail.y) < 0.037: continue
                            var told := "machine gun %d is in the car's %s at %s (armor %d, rail %.2f, swing %.0f, tilt %.2f)" % [g + 1, c[0].name, (rig.body.global_transform.affine_inverse() * c[0].global_transform * hit.position).snapped(Vector3.ONE * 0.001), armor, pose[0], rad_to_deg(pose[1]), pose[2]]
                            if not OS.get_cmdline_user_args().has("--all"): return told
                            print("GUNS ", told)
                            break
    var tried_on := await _tried_on()
    if tried_on != "": return tried_on
    print("TRIP machine guns: four models, [triangles, surfaces, muzzle] %s; clear of the car in %d poses with every armor; the garage shows the one you try on" % [sizes, tried])
    return ""

func _tried_on() -> String:      # in the garage, without buying it
    t.main.go("garage", {"tab": "custom", "part": {"gid": "gun", "slot": "gun", "i": 1}})
    await t._frames(3)
    var garage: Node = t.main.current
    for g in range(4):
        garage.trying = true
        garage.choice["gun"] = g
        garage._show_car()
        var wrong := _gun_shown(garage.rig, g + 1)
        if wrong != "": return "garage: " + wrong
        if GarageParts.picture("gun", g) == null: return "garage: no picture of machine gun %d" % (g + 1)
    return ""

func _gun_shown(rig: CarRig, tier: int) -> String:
    var names := rig.find_children("Gun_T*", "MeshInstance3D", true, false).filter(func(n): return n.is_visible_in_tree()).map(func(n): return String(n.name))
    names.sort()
    return "" if not names.is_empty() and names.all(func(n): return n.begins_with("Gun_T%d" % tier)) else "the car shows %s with machine gun %d on" % [names, tier]

# ---------- the audit's U9: changing seats, the camera goes through nothing of the car, there and back, from every driving camera to both of the gunner's views, wherever the
# gun points. Two things count: a part between where it was and where it is a frame later, and a part inside its near edge (cut open, with a look into it).
func _swap() -> String:
    var hits := {}      # part -> [how often, the first time]
    var tried := 0
    for fit in [{}, {"win": 4, "roof": 4, "plate": 4, "gun": 3}, {"win": 3, "roof": 3, "gun": 2}]:
        var run: Node = await t._stage()
        run.bend.flat = true
        _dress(run.rig, fit)
        await t._frames(5)
        var solid := []      # [mesh, triangles]
        for m in run.rig.find_children("*", "MeshInstance3D", true, false):
            if m.layers & ~1 and m.is_visible_in_tree() and not "Flash" in m.name and not String(m.name).begins_with("Crack_") and not String(m.name).begins_with("FX_") and m.mesh: solid.append([m, m.mesh.generate_triangle_mesh()])
        for c in range(Game.cams().size()):
            for g in range(RunGunView.cams().size()):
                for a in ([Vector2(0.0, -0.03), Vector2(1.4, -0.03), Vector2(-1.2, -0.03)] + ([Vector2(3.0, -0.03), Vector2(-2.4, -0.2)] if run.guns.ring else []) if fit.is_empty() else [Vector2(0.3, -0.03)]):
                    run.cam_view = c
                    run.gun_view = g
                    run.gunview.mix = float(g)
                    for i in range(25):
                        run.zs.clear()
                        await t._frames(1)
                    for way in ["in", "out"]:
                        run._swap_seat()
                        tried += 1
                        var was := Vector3.INF
                        for i in range(26):
                            run.zs.clear()
                            run.aim = a
                            await t._frames(1)
                            var at: Vector3 = run.cam.global_position
                            var size: Vector2 = run.cam.get_viewport().get_visible_rect().size
                            var ends := [run.cam.project_position(size * 0.5, run.cam.near)]
                            for q in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]: ends.append(run.cam.project_position(size * q, run.cam.near))
                            for p in (solid if run.view > 0.005 and run.view < 0.995 else []):      # (on its way: what the two seats themselves show is looked at elsewhere)
                                if (p[0].layers & run.cam.cull_mask & ~1) == 0 or not p[0].is_visible_in_tree(): continue
                                var inv: Transform3D = p[0].global_transform.affine_inverse()
                                var how := ""
                                if was != Vector3.INF and not p[1].intersect_segment(inv * run.rig.body.global_transform * was, inv * at).is_empty(): how = "goes through"
                                elif ends.any(func(e): return not p[1].intersect_segment(inv * at, inv * e).is_empty()): how = "cuts into"
                                if OS.get_cmdline_user_args().has("--where") and how != "": print("SWAP where %s %s %s view %.3f near %.2f: %s" % [String(p[0].name), way, i, run.view, run.cam.near, ends.map(func(e): return "" if p[1].intersect_segment(inv * at, inv * e).is_empty() else str((run.rig.body.global_transform.affine_inverse() * p[0].global_transform * p[1].intersect_segment(inv * at, inv * e).position).snapped(Vector3.ONE * 0.001)))])
                                if how == "": continue
                                var id := String(p[0].name)
                                if not hits.has(id): hits[id] = [0, "%s %s, %s, from %s to %s, aim %s, frame %d at %s, parts %s" % [how, id, way, Game.cams()[c].name, RunGunView.cams()[g].name, a, i, (run.rig.body.global_transform.affine_inverse() * at).snapped(Vector3.ONE * 0.01), fit]]
                                hits[id][0] += 1
                            was = run.rig.body.global_transform.affine_inverse() * at
    if OS.get_cmdline_user_args().has("--all"): for id in hits: print("SWAP %d times: %s" % hits[id])
    if not hits.is_empty(): return "changing seats the camera %s" % hits.values()[0][1]
    print("TRIP seats: changing them %d times, from every camera to both views and back, the camera goes through nothing of the car" % tried)
    return ""

# ---------- in his own seat, while he drives: the edge of the roof is right over the driver's eyes, and it used to be cut open in more than half of all pictures.
# First steering and braking, then his head in every place a hit, a brake and a swerve can throw it, with the hardest shake there is: nothing of the car is in the lens
func _seat() -> String:
    var run: Node = await t._stage()
    run.cam_view = t._cam_named("cabin")
    for i in range(420):
        run.car_tx = [0.0, 5.0, -5.0][(i / 40) % 3]
        run.brake = 1.0 if i in range(130, 160) else 0.0
        await t._frames(1)
        var h := _in_the_lens(run) if i > 5 else ""
        if h != "": return "driving about, the driver's view cuts into %s (picture %d)" % [h, i]
    var most: Vector3 = Game.CFG.cabin.head.most * 1.2      # (his head swings a little past its limit)
    var tried := 0
    for at in [[{}, 0.0], [{"win": 3, "roof": 2}, 0.0], [{"win": 4, "roof": 4}, 0.0], [{}, 1.0], [{"win": 4, "roof": 4}, 1.0]]:      # what is on the car, and whether he sits back with his own gun out
        var fit: Dictionary = at[0]
        _dress(run.rig, fit)
        for way in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1)]:
            for i in range(300 if at[1] == 0.0 else 150):
                run.feel.trauma = 1.0
                run.feel.clock = i * 0.0371
                run.cams.cabin.clock = i * 0.0917
                run.cams.cabin.head = most * way
                run.cams.cabin.head_v = Vector3.ZERO
                run.cams.cabin.back = at[1]
                run.cams.cabin.back_v = 0.0
                run._camera(0.0)
                var h := _in_the_lens(run)
                if h != "": return "a hard hit throws the driver's view into %s (head %s, shake %d, %s%s)" % [h, way, i, fit, ", sat back" if at[1] > 0.0 else ""]
                tried += 1
    print("TRIP driver's seat: his view stays clear of the car in %d places a hit can throw his head to" % tried)
    return ""

# ---------- his own handgun, through his eyes (Billy, Dec 28). His view used to turn to the left when he shot, and that made it hard to drive. Now he sits back until he sees the gun: the road ahead and the
# wheel stay in the middle all the way there and back, the gun is in the picture beside the road and not over it, and neither it nor his arm goes through anything while it kicks, whatever is fitted
func _pistol() -> String:
    var cabin: int = t._cam_named("cabin")
    var run: Node = await t._stage()
    run.cam_view = cabin
    var rig: CarRig = run.rig
    var crew: CrewRig = rig.crew
    var C: RunCabin = run.cams.cabin
    _dress(rig, {"handgun": 1})
    await t._frames(40)
    var screen: Vector2 = run.hud_ctl.size
    var car := func() -> Transform3D: return rig.body.global_transform.affine_inverse()
    var where := func() -> Array:      # on the screen: the road far ahead, and the wheel's hub
        return [run.cam.unproject_position(run.cam.global_position + Vector3(0, 0, -400.0)), run.cam.unproject_position(rig.part("Steering_Wheel").global_position)]
    var still: Array = where.call()
    var eye: Vector3 = car.call() * run.cam.global_position
    var was := eye
    var strays := [0.0, 0.0]
    var aimed := -1
    for i in range(330):      # it comes out, he shoots, and once there is nothing left to shoot at it goes away again
        if i < 100 and crew.driver_gun(rig.body.global_transform * Vector3(6.0 - i * 0.08, 1.0, -4.0)) and aimed < 0: aimed = i
        if i in [60, 80]: crew.shot("driver")
        await t._frames(1)
        var now: Array = where.call()
        for k in range(2):
            strays[k] = maxf(strays[k], absf(now[k].x - screen.x * 0.5))
            if absf(now[k].x - screen.x * 0.5) > [4.0, 8.0][k]: return "with his own gun out, %s is %.0f to the side of the middle of his view (picture %d)" % [["the road ahead", "the wheel"][k], now[k].x - screen.x * 0.5, i]
        var at: Vector3 = car.call() * run.cam.global_position
        if at.distance_to(was) > 0.02: return "his head jumps %.0f mm in one picture as he sits back (picture %d)" % [at.distance_to(was) * 1000.0, i]
        was = at
        if i == 99:
            if aimed < 0 or C.back < 0.98: return "he does not sit back with his own gun out (%.2f, on aim: %d)" % [C.back, aimed]
            if absf(now[0].y - still[0].y) > 10.0: return "sitting back moves the horizon by %.0f" % (now[0].y - still[0].y)
            if at.x > eye.x - 0.05: return "he sits back only %.0f mm" % ((eye.x - at.x) * 1000.0)
    if C.back > 0.02 or crew.dg > 0.0 or was.distance_to(eye) > 0.03: return "he does not sit up again when his gun is away (%.2f)" % C.back
    # switching to his eyes in the middle of it: he sits back already. From outside the gun is out in the open, as ever
    var side := func(n: int) -> void:
        for i in range(n):
            crew.driver_gun(rig.body.global_transform * Vector3(4.0, 1.0, -4.0))
            await t._frames(1)
    run.cam_view = 0
    await side.call(60)
    if (car.call() * rig.part("Driver_Handgun").global_position).z > -0.85: return "from behind the car his handgun is not out of the window"
    run.cam_view = cabin
    await side.call(2)
    if C.back < 0.99: return "switching to his eyes while he shoots, he still has to sit back (%.2f)" % C.back
    # the gun in the picture, and what it touches. The game stands still for it
    await side.call(40)
    var wide := 0.0      # how far into the picture it reaches, as a share of it
    var tried := 0
    for fit in [{}, {"gloves": 1}, {"win": 1}, {"win": 2}, {"win": 3, "roof": 3, "front": 3, "engine": 2}, {"win": 4, "roof": 4, "front": 4, "engine": 3, "gloves": 1}]:
        _dress(rig, fit.merged({"handgun": 1}))
        await side.call(3)
        run.process_mode = Node.PROCESS_MODE_DISABLED
        var gun: MeshInstance3D = crew.guns.driver.node
        var arm: Dictionary = crew.DR.arms[0]
        var mine := [gun]
        for n in [arm.hand, arm.lo, arm.up]:
            for m in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false): if m.is_visible_in_tree(): mine.append(m)
        var others := []      # what he sees of the car. (Not the holster: it is on the hip his arm hangs beside)
        for m in rig.find_children("*", "MeshInstance3D", true, false):
            if m.is_visible_in_tree() and (m.layers & CarRig.SEEN.cabin & ~1) != 0 and not m in mine and not ["Glass", "Crack", "Shards", "Flash", "Driver_Holster"].any(func(w): return w in String(m.name)): others.append(m)
        var edges := mine.map(func(m): return _edges(m))
        for kick in [0.0, 0.1, 0.25, 0.5, 0.75, 1.0]:
            crew.dg_want = 1.0
            crew.guns.driver.k = kick
            crew.update(0.0001)
            for i in range(mine.size()):
                for o in others:
                    var d := _into(edges[i], mine[i], o, run.cam if mine[i] == arm.up else null)      # (his upper arm is out of the picture beside him, and may lean on the seat there)
                    if d[0] > SINK: return "%s goes %.0f mm into %s while he shoots, seen from his seat (kick %.2f, %s)" % [mine[i].name, d[0] * 1000.0, o.name, kick, fit]
            var box := Rect2(run.cam.unproject_position(gun.global_position), Vector2.ZERO)
            for i in range(8): box = box.expand(run.cam.unproject_position(gun.global_transform * gun.get_aabb().get_endpoint(i)))
            var tip: Vector2 = run.cam.unproject_position(crew.muzzle("driver"))
            if tip.x < 8.0 or box.get_center().x < 24.0: return "his own gun is at the very edge of his view: its muzzle at %s, the gun %s (kick %.2f, %s)" % [tip, box, kick, fit]
            if box.end.x > screen.x * 0.3: return "his own gun reaches %.0f of %.0f across his view" % [box.end.x, screen.x]
            if kick == 0.0 and box.position.y < where.call()[0].y + 30.0: return "his own gun stands up over the road: its top is at %.0f, the horizon at %.0f" % [box.position.y, where.call()[0].y]
            wide = maxf(wide, box.end.x / screen.x)
            tried += 1
        # nothing of the car is in front of it
        var from: Vector3 = run.cam.global_position
        var free := 0
        for i in range(0, edges[0].size(), 2):
            if _clear(from, from.lerp(gun.global_transform * edges[0][i], 0.99), others): free += 1
        if free < edges[0].size() * 0.3: return "only %d%% of his own gun can be seen from his seat with %s" % [free * 200 / edges[0].size(), fit]
        run.process_mode = Node.PROCESS_MODE_INHERIT
    run.cam_view = 0
    await t._frames(3)
    if C.back != 0.0: return "his head stays back when you leave his view"
    print("TRIP own gun: he sits back %.0f mm to see it, the road stays within %.0f and the wheel within %.0f of the middle of the screen, there and back; it takes the left %d%% of the picture and touches nothing in %d looks, whatever is fitted" % [-float(C.back_by[0]) * 1000.0, ceilf(strays[0]), ceilf(strays[1]), ceili(wide * 100.0), tried])
    return ""

# Nothing of these stands between two places.
func _clear(from: Vector3, to: Vector3, meshes: Array) -> bool:
    for m in meshes:
        var x: Transform3D = m.global_transform.affine_inverse()
        if not m.get_aabb().intersects_segment(x * from, x * to): continue
        if not _solid.has(m.mesh): _solid[m.mesh] = m.mesh.generate_triangle_mesh()
        if _solid[m.mesh] != null and not (_solid[m.mesh] as TriangleMesh).intersect_segment(x * from, x * to).is_empty(): return false
    return true

# What of the car the driver's camera draws and cuts into: anything between its eye and the front of its picture ("" = nothing).
func _in_the_lens(run: Node) -> String:
    var cam: Camera3D = run.cam
    var eye := cam.global_position
    var size := cam.get_viewport().get_visible_rect().size
    var near := []
    for p in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]: near.append(cam.project_position(p, cam.near * 1.02))
    var lines := [[near[0], near[2]], [near[1], near[3]]]
    for i in range(4): lines.append_array([[eye, near[i]], [near[i], near[(i + 1) % 4]]])
    for m in run.rig.find_children("*", "MeshInstance3D", true, false):
        if (m.layers & cam.cull_mask & ~1) == 0 or not m.is_visible_in_tree(): continue
        var id := String(m.name)
        if id.begins_with("Glass_") or id.begins_with("Crack_") or "Flash" in id: continue
        var inv: Transform3D = m.global_transform.affine_inverse()
        var box: AABB = m.get_aabb().grow(0.02)
        if not box.has_point(inv * eye) and not near.any(func(q): return box.has_point(inv * q)): continue
        if not _solid.has(m.mesh): _solid[m.mesh] = m.mesh.generate_triangle_mesh()
        for l in lines:
            if not (_solid[m.mesh] as TriangleMesh).intersect_segment(inv * l[0], inv * l[1]).is_empty(): return id
    return ""
