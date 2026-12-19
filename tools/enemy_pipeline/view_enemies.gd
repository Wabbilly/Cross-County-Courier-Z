extends SceneTree
# Pictures of one enemy as the game shows it (EnemyRig, the game's renderer), in its three damage looks from a few sides:
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x480 -s tools/enemy_pipeline/view_enemies.gd -- <kind> <out.png> [yaws] [distance] [states] [look height]
# yaws: comma list in degrees (0 = from behind). states: comma list of ok, damaged, wrecked, far, limp (the crew lying beside it, folded by the
# rig's ragdoll data), apart (every loose part pulled away), aim_left, aim_right, hit_left, hit_right, pose_<name>,
# and for the boss: open (doors, ramp, hatch, trailer bent), weak_damaged, weak_destroyed; for men on foot: run.

func _init() -> void:
    _go.call_deferred()

func _go() -> void:
    var a := OS.get_cmdline_user_args()
    var kind := a[0]
    var yaws := (a[2] if a.size() > 2 else "35,215").split(",")
    var dist := float(a[3]) if a.size() > 3 else 6.0
    var states := (a[4] if a.size() > 4 else "ok,damaged,wrecked").split(",")
    var high := float(a[5]) if a.size() > 5 else 1.0
    var world := Node3D.new()
    root.add_child(world)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("b9a98c")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("d8d4cc")
    env.ambient_light_energy = 0.55
    var we := WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, 35, 0)
    sun.light_energy = 1.2
    world.add_child(sun)
    var floor_ := MeshInstance3D.new()
    floor_.mesh = PlaneMesh.new()
    floor_.mesh.size = Vector2(60, 60)
    var fm := StandardMaterial3D.new()
    fm.albedo_color = Color("4a4845")
    floor_.material_override = fm
    world.add_child(floor_)
    var cam := Camera3D.new()
    cam.fov = 40
    world.add_child(cam)
    cam.make_current()
    var shots: Array[Image] = []
    var rig_script = load("res://scripts/enemy_rig.gd")
    for st in states:
        var rig = rig_script.make(kind)
        world.add_child(rig)
        await process_frame
        rig.drive(0.016, 0.1)
        if st == "damaged" or st == "wrecked":
            rig.set_state("damaged", null)
        if st == "wrecked":
            for w in rig.def.get("weak_spots", []): load("res://scripts/enemy_parts.gd").weak(rig, w.node, "destroyed")
            rig.set_state("wrecked", null)
        _act(rig, st)
        for y in yaws:
            var r := deg_to_rad(float(y))
            var d := dist * (8.0 if st == "far" else 1.0)
            cam.fov = 40.0 / (8.0 if st == "far" else 1.0)
            var to := Vector3(2.1, 0.2, 0.3) if st == "limp" else Vector3(0, high, 0)      # the crew lies on its right
            cam.position = to + Vector3(sin(r) * d, d * (0.5 if st == "limp" else 0.22), cos(r) * d)
            cam.look_at(to)
            for i in range(3): await process_frame
            await RenderingServer.frame_post_draw
            shots.append(root.get_texture().get_image())
            print("VIEW %s %s %s: %d draw calls, %d triangles" % [kind, st, y, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
        rig.queue_free()
        await process_frame
    var w := shots[0].get_width()
    var h := shots[0].get_height()
    var cols := yaws.size()
    var sheet := Image.create(w * cols, h * states.size(), false, shots[0].get_format())
    for i in range(shots.size()):
        sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
    sheet.save_png(a[1])
    quit()

func _act(rig, st: String) -> void:
    var parts = load("res://scripts/enemy_parts.gd")
    if st.begins_with("aim_"):
        var guns: int = rig.def.aim.size() if rig.def.aim is Array else 1
        for g in range(guns):
            parts.aim(rig, rig.model.global_transform * Vector3(1.0, 1.0, -4.0 if st == "aim_left" else 4.0), g)
        rig.shot()
        rig.flash_t = 99.0
    elif st.begins_with("hit_"):
        parts.side(rig, st.trim_prefix("hit_"))
        parts.swing(rig, "rest", "bat_hit", 1.0)
    elif st.begins_with("pose_"):
        for i in range(rig.def.poses.size()):
            parts.pose(rig, rig.def.poses.keys()[i], st.trim_prefix("pose_"))
    elif st == "open":
        for n in rig.def.motions: parts.move(rig, n, 1.0)
        parts.bend(rig, 0.35)
    elif st.begins_with("weak_"):
        for w in rig.def.weak_spots: parts.weak(rig, w.node, st.trim_prefix("weak_"))
    elif st == "run":
        parts.run_legs(rig, 0.9)
    elif st == "apart":
        for b in rig.def.breakables:
            parts.loosen(rig, b.node)
            var n: Node3D = rig.part(b.node)
            n.global_position += rig.model.global_transform.basis * Vector3(b.c0[0], 0.3, b.c0[2]).normalized() * 0.5
    rig.pose_crew()
    if st == "limp":
        for i in range(rig.def.crew.size()):
            parts.unseat(rig, rig.def.crew[i].node)
            _lay(rig, rig.def.crew[i], i)

# Folds one person at the joints, from the ragdoll data only.
const FOLD := {"Chest": [0.3, 0.2, -0.45], "Head": [0.2, 0.5, 0.5], "LeftUpperArm": [-1.5, 0, 0.6], "LeftLowerArm": [0, 0, -1.6], "RightUpperArm": [1.2, 0, -1.0], "RightLowerArm": [0, 0, -0.9],
    "LeftUpperLeg": [-0.3, 0, 1.2], "LeftLowerLeg": [0, 0, 1.5], "RightUpperLeg": [0.5, 0, -0.2], "RightLowerLeg": [0, 0, 0.5]}

func _lay(rig, c: Dictionary, i: int) -> void:
    var at := {}
    var v := func(a) -> Vector3: return Vector3(a[0], a[1], a[2])
    for b in c.ragdoll:
        var n: Node3D = rig.part(b.node)
        if b.parent == null:
            at[b.bone] = rig.model.global_transform * Transform3D(Basis.from_euler(Vector3(1.4 if i % 2 else -1.3, i * 1.7, 0.0)), Vector3(-1.0 + i * 1.4, 0.16, 1.9 + (i % 2) * 0.4))
        else:
            var turn: Basis = Basis.from_euler(v.call(FOLD.get(b.bone, [0, 0, 0])), EULER_ORDER_XYZ) * Basis.from_euler(v.call(b.neutral), EULER_ORDER_XYZ)
            at[b.bone] = at[b.parent] * Transform3D(turn, v.call(b.joint_in_parent)) * Transform3D(Basis.IDENTITY, -v.call(b.joint))
        n.global_transform = at[b.bone]
        if b.pieces.size() > 1:
            rig.part(b.pieces[1]).global_transform = at[b.bone] * Transform3D(Basis.from_euler(v.call(c.foot_on_shin.turn), EULER_ORDER_XYZ), v.call(c.foot_on_shin.at))
