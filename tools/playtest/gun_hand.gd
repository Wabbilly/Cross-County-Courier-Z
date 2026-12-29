extends Node
# For a new car: where the driver's hand can be with his own handgun, seen from his seat (`cabin.pistol` and `pistol_ahead` in the car's file). It tries places round a first one, lets him shoot from each, and
# lists those where the gun and his arm touch nothing: first the ones with the most room on every side, with the gun about as far in the picture as in the first car. The trip test then looks at the one you take: --only=car_pistol
#   godot --headless --path . --fixed-fps 30 res://tools/playtest/gun_hand.tscn -- --drive=<id>      about two minutes
#   --at=0.46,1.24,-0.55,0.95   round this place (otherwise the first car's, measured from the driver's eye)      --step=0.01   closer together      --fit=win:4,roof:4   with these parts on
const KICKS := [0.0, 0.1, 0.25, 0.5, 0.75, 1.0]
const FIRST := Vector3(0.39, -0.245, -0.207)      # the first car's: from the driver's eye to his hand
var at := []
var step := 0.02
var fit := ""
var run: Node

func go(_to: String) -> void: pass

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--at="): at = Array(a.trim_prefix("--at=").split_floats(","))
        if a.begins_with("--step="): step = float(a.trim_prefix("--step="))
        if a.begins_with("--fit="): fit = a.trim_prefix("--fit=")
    _go.call_deferred()

func _go() -> void:
    get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP      # a phone's picture
    seed(7)
    Game.new_game("FLG")
    Game.state.cash = 99999.0
    Game.state.settings.hints = false
    Game.buy_part("handgun", 1)
    for pair in fit.split(",", false):
        for k in range(1, int(pair.get_slice(":", 1)) + 1): Game.buy_part(pair.get_slice(":", 0), k)
    Game.state.gas = Game.tank_gal()
    Game.pending_run = Game.route("FLG", "ABQ")
    run = load("res://tools/playtest/probe_run.gd").new()
    run.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(run)
    run.calm = true
    for e in [run.race, run.roadblock, run.packs]: e.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    run.speed = Game.top_speed()
    run.prog = 60.0
    run.bend.flat = true
    run.cam_view = Game.cams().map(func(c): return c.get("on_car", "")).find("cabin")
    var rig: CarRig = run.rig
    var crew: CrewRig = rig.crew
    for i in range(95):      # he takes it out and sits back. What he shoots at is behind him, so that `pistol_ahead` decides where he points it
        if i >= 20: crew.driver_gun(rig.body.global_transform * Vector3(-3.0, 1.0, -4.0))
        await get_tree().process_frame
    get_tree().paused = true
    var body: Transform3D = rig.body.global_transform.affine_inverse()
    var eye := Vector3(rig.car.cams.Driver.at[0], rig.car.cams.Driver.at[1], rig.car.cams.Driver.at[2])
    if at.size() < 4: at = [eye.x + FIRST.x, eye.y + FIRST.y, eye.z + FIRST.z, 0.95]
    var others := []      # what he sees of the car round there: [its triangles, from the car to it, its name]
    for m in rig.find_children("*", "MeshInstance3D", true, false):
        if not m.is_visible_in_tree() or (m.layers & CarRig.SEEN.cabin & ~1) == 0: continue
        if String(m.name).begins_with("Crew_Driver_ArmL") or ["Driver_Handgun", "Glass", "Crack", "Shards", "Flash", "Driver_Holster"].any(func(w): return w in String(m.name)): continue
        var to: Transform3D = (body * m.global_transform).affine_inverse()
        if ((body * m.global_transform) * m.get_aabb()).intersects(AABB(eye - Vector3(0.1, 0.5, 0.65), Vector3(1.0, 0.75, 0.75))): others.append([m.mesh.generate_triangle_mesh(), to, String(m.name)])
    var free := {}      # places where nothing touches: [steps from the first one] -> [the place, muzzle and inner end of the gun on the screen]
    var touched := {}
    var tried := 0
    for x in range(-4, 5): for y in range(-3, 4): for z in range(-3, 4): for th in range(-1, 2):
        var p := [at[0] + x * step, at[1] + y * step, at[2] + z * step, at[3] + th * 0.05]
        rig.car.cabin.pistol = p.slice(0, 3)
        rig.car.cabin.pistol_ahead = p[3]
        tried += 1
        var hit := _touches(rig, crew, body, others)
        if hit[0] == "": free[[x, y, z, th]] = [p, hit[1], hit[2]]
        else: touched[hit[0]] = int(touched.get(hit[0], 0)) + 1
    var names := touched.keys()
    names.sort_custom(func(a, b): return touched[a] > touched[b])
    print("GUN HAND %s: %d of %d places touch nothing. In the way: %s" % [rig.car.id, free.size(), tried, ", ".join(names.slice(0, 5).map(func(n): return "%s (%d)" % [n, touched[n]]))])
    var good := free.keys().filter(func(k): return free[k][1] >= 20.0 and free[k][2] <= 390.0 * 0.27 and free[k][2] >= 390.0 * 0.2)
    var room := {}
    for k in good:
        room[k] = 0
        for axis in range(4): for d in [-1, 1]:
            var n: Array = k.duplicate()
            n[axis] += d
            if free.has(n): room[k] += 1
    good.sort_custom(func(a, b): return room[a] > room[b] or (room[a] == room[b] and absi(a[0]) + absi(a[1]) + absi(a[2]) < absi(b[0]) + absi(b[1]) + absi(b[2])))
    for k in good.slice(0, 12): print("  \"pistol\": [%.3f, %.3f, %.3f], \"pistol_ahead\": %.2f      free on %d of 8 sides, muzzle at %.0f, the gun to %.0f of 390" % (free[k][0] + [room[k], free[k][1], free[k][2]]))
    if good.is_empty(): print("  none of them shows the gun as well as in the first car: start somewhere else with --at=")
    get_tree().quit()

# What the gun or his arm goes through while it kicks ("" = nothing), and how far left its muzzle and how far right the gun gets on the screen.
func _touches(rig: CarRig, crew: CrewRig, body: Transform3D, others: Array) -> Array:
    var gun: MeshInstance3D = crew.guns.driver.node
    var left := 1e9
    var right := 0.0
    for kick in KICKS:
        for i in range(2):
            crew.dg_want = 2.0
            crew.guns.driver.k = kick
            crew.update(0.0001)
        left = minf(left, run.cam.unproject_position(crew.muzzle("driver")).x)
        for i in range(8): right = maxf(right, run.cam.unproject_position(gun.global_transform * gun.get_aabb().get_endpoint(i)).x)
        for part in [gun, crew.DR.arms[0].hand, crew.DR.arms[0].lo]:
            for m in ([part] if part is MeshInstance3D else []) + part.find_children("*", "MeshInstance3D", true, false):
                if not m.is_visible_in_tree() or "Flash" in String(m.name): continue
                var f: PackedVector3Array = (body * m.global_transform) * m.mesh.get_faces()
                for o in others:
                    var g: PackedVector3Array = o[1] * f
                    for i in range(g.size()):
                        if not (o[0] as TriangleMesh).intersect_segment(g[i], g[i + 1 if i % 3 < 2 else i - 2]).is_empty(): return [o[2], left, right]
    return ["", left, right]
