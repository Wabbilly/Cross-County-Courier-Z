extends Node3D
# Pictures of the game's own zombies up close: both bodies at each level of detail, every move, and a row of looks. With --falls also every recorded fall, eight moments of each.
#   xvfb-run -s "-screen 0 1400x900x24" godot --path . --rendering-driver opengl3 --resolution 1300x760 res://tools/playtest/zombies.tscn -- --out=/tmp/zombies [--falls]
var crowd: ZombieCrowd
var cam: Camera3D
var speed := 0.0

func _mat(c: Color, _r := 0.9) -> Material:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    return m
var trailer = null

func _ready() -> void:
    var out := "/tmp/zombies"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
    DirAccess.make_dir_recursive_absolute(out)
    seed(3)
    var we := WorldEnvironment.new()
    we.environment = Environment.new()
    we.environment.background_mode = Environment.BG_COLOR
    we.environment.background_color = Color("b9ab98")
    we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    we.environment.ambient_light_color = Color.WHITE
    we.environment.ambient_light_energy = 0.55
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-45, 35, 0)
    add_child(sun)
    cam = Camera3D.new()
    cam.fov = 30
    add_child(cam)
    crowd = ZombieCrowd.new()
    add_child(crowd)
    crowd.setup(self)
    for n in crowd.get_children(): if n is MultiMeshInstance3D: n.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 50, 100))
    # each level of detail, front and back
    _row([[0, 0, 0.3], [0, 1, 0.3], [0, 2, 0.3], [0, 3, 0.3], [0, 0, 3.4], [1, 0, 0.3], [1, 1, 0.3], [1, 2, 0.3], [1, 3, 0.3], [1, 0, 3.4]], "idle", 1.25)
    await _shot(out + "/levels.png")
    var i := 0
    for clip in ["shamble", "run", "reach", "hang", "hit"]:
        _row(range(9).map(func(k): return [0 if k < 6 else 1, 0, 0.9, (k % 6) / 6.0 if k < 6 else (k - 6) / 3.0]), clip, 1.35)
        await _shot("%s/move_%d_%s.png" % [out, i, clip])
        i += 1
    _row(range(12).map(func(k): return [0 if k < 8 else 1, 0, 0.4, 0.1 * k]), "idle", 1.0)
    await _shot(out + "/looks.png")
    if OS.get_cmdline_user_args().has("--falls"):      # (tools/people_pipeline/bake_falls.gd)
        for b in range(2):
            for kind in ZombieCrowd.kit.falls[b]:
                for k in range(ZombieCrowd.kit.falls[b][kind].size()):
                    _fall(b, ZombieCrowd.kit.falls[b][kind][k])
                    await _shot("%s/fall_%s_%s_%d.png" % [out, ["small", "big"][b], kind, k])
    get_tree().quit()

func _fall(b: int, f: Dictionary) -> void:      # eight moments of one fall, one behind the other
    for c in range(2): for l in range(crowd.mm[c].size()): crowd._show(crowd.mm[c][l], 0)
    for k in range(8):
        var i := mini(int(pow(k / 7.0, 1.5) * (int(f.frames) - 1)), int(f.frames) - 1)
        var p: Vector3 = f.path[i]
        crowd.mm[b][0].set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(p.x - 4.5 + k * 0.55, p.y, p.z)))
        crowd.mm[b][0].set_instance_custom_data(k, Color(f.start + i, f.start + i, 0.0, k * 2.0 + 4.0 + b))
    crowd._show(crowd.mm[b][0], 8)
    cam.position = Vector3(0, 2.2, 15.0)
    cam.look_at(Vector3(0, 1.4, 0))

func _row(list: Array, clip: String, gap: float) -> void:
    for b in range(2):
        for l in range(crowd.mm[b].size()): crowd._show(crowd.mm[b][l], 0)
    for k in range(list.size()):
        var q: Array = list[k]
        var c: Dictionary = ZombieCrowd.kit.bodies[q[0]].clips[clip]
        var m: MultiMesh = crowd.mm[q[0]][q[1]]
        var n := m.visible_instance_count
        var row := int(c.start) + int((q[3] if q.size() > 3 else 0.0) * int(c.frames)) % int(c.frames)
        m.set_instance_transform(n, Transform3D(Basis(Vector3.UP, q[2]), Vector3((k - (list.size() - 1) / 2.0) * gap, 0, 0)))
        m.set_instance_custom_data(n, Color(row, row, 0.0, (k * 2 + 4) * 1.0 + q[0] if q.size() > 3 else 8.0 + q[0]))
        crowd._show(m, n + 1)
    cam.position = Vector3(0, 1.5, 12.2)
    cam.look_at(Vector3(0, 1.1, 0))

func _shot(path: String) -> void:
    await get_tree().process_frame
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png(path)
