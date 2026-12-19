extends Node
# Pictures of the models as the game draws them: rows of them on plain ground in the light of a look.
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1400x900 res://tools/scenery_pipeline/view_models.tscn -- --out=/tmp/m.jpg --models=sage,rocks --look=red_rock
var out := "/tmp/m.jpg"
var names := []
var look := "red_rock"
var tint := "ffffff"
var high := 0.45

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--models="): names = Array(a.trim_prefix("--models=").split(","))
        if a.begins_with("--look="): look = a.trim_prefix("--look=")
        if a.begins_with("--tint="): tint = a.trim_prefix("--tint=")
        if a.begins_with("--high="): high = float(a.trim_prefix("--high="))
    if names.is_empty(): names = RunScenery.models().keys()
    var L: Dictionary = Game.CFG.scenery.looks[look]
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(L.sky_horizon)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(L.get("shade", L.sky_top))
    env.ambient_light_energy = float(L.ambient)
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_white = float(Game.CFG.scenery.white)
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-float(L.get("sun_high", 0.95)), 0.55, 0)
    sun.light_color = Color(L.sun)
    sun.light_energy = float(L.sun_energy)
    add_child(sun)
    RunBend.texture().update(Image.create(RunBend.N, 1, false, Image.FORMAT_RGBAF))
    var cols := int(ceil(sqrt(names.size() * 1.7)))
    var i := 0
    for id in names:
        var info: Dictionary = RunScenery.models()[id]
        for v in range(1, int(info.variants) + 1):
            var big := maxf(Vector3(info.hi[0] - info.lo[0], info.hi[1] - info.lo[1], info.hi[2] - info.lo[2]).length(), 0.5)
            var k := 8.0 / big
            var mm := MultiMesh.new()
            mm.transform_format = MultiMesh.TRANSFORM_3D
            mm.use_colors = true
            mm.use_custom_data = true
            mm.mesh = RunScenery.mesh(id)
            mm.instance_count = 1
            mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(-62)) * Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
            mm.set_instance_color(0, Color.WHITE)
            mm.set_instance_custom_data(0, RunScenery.pack(Color(tint), v, i % 12))
            var n := MultiMeshInstance3D.new()
            n.multimesh = mm
            n.custom_aabb = AABB(Vector3(-99, -99, -999), Vector3(999, 999, 1999))
            n.material_override = RunScenery.material(bool(info.leaf), true, 5000.0)
            n.position = Vector3((i % cols) * 8.0, 0, (i / cols) * 10.0)
            add_child(n)
            var l := Label3D.new()
            l.text = "%s %d  %d tris" % [id, v, int(info.tris)]
            l.pixel_size = 0.02
            l.position = n.position + Vector3(0, -0.6, 3.6)
            l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
            l.modulate = Color.BLACK
            add_child(l)
            i += 1
    var rows := (i - 1) / cols + 1
    var g := MeshInstance3D.new()
    g.mesh = PlaneMesh.new()
    g.mesh.size = Vector2(900, 900)
    var gm := StandardMaterial3D.new()
    gm.albedo_color = Color(L.ground)
    g.material_override = gm
    g.position.y = -0.02
    add_child(g)
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    cam.size = maxf(rows * 10.0 * sin(high) + 8.0, cols * 8.0 * 900.0 / 1400.0)
    cam.far = 900
    add_child(cam)
    var mid := Vector3((cols - 1) * 4.0, 1.5, (rows - 1) * 5.0)
    cam.position = mid + Vector3(0, sin(high), cos(high)) * 200.0
    cam.look_at(mid)
    for q in range(6): await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_jpg(out, 0.9)
    get_tree().quit()
