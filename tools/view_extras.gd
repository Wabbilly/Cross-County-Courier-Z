extends SceneTree
# Takes a picture of every bolt-on extra (scripts/car_extras.gd) for its tile in the garage, see-through behind it.
#   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/view_extras.gd -- --out=assets/ui
# Run it again after changing an extra.

const FROM := {"horns": Vector3(1.0, 0.45, 0.35), "airhorn": Vector3(0.8, 0.5, -0.9), "flaps": Vector3(-1.0, 0.25, -0.75), "sidepipes": Vector3(-0.35, 0.35, 1.0)}      # where the camera stands; the rest are seen from behind
const ONE_SIDE := ["flaps", "sidepipes"]

func _initialize() -> void:
    _go.call_deferred()

func _go() -> void:
    await process_frame
    var out := "res://assets/ui"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
    var view := SubViewport.new()
    view.size = Vector2i(220, 130)
    view.transparent_bg = true
    view.msaa_3d = Viewport.MSAA_8X
    view.own_world_3d = true
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(view)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color("c8c4bc")
    env.environment.ambient_light_energy = 0.7
    view.add_child(env)
    var sun := DirectionalLight3D.new()
    view.add_child(sun)
    var cam := Camera3D.new()
    cam.projection = Camera3D.PROJECTION_ORTHOGONAL
    view.add_child(cam)
    var extras: GDScript = load("res://scripts/car_extras.gd")
    for id in root.get_node("Game").CFG.extras:
        var mi := MeshInstance3D.new()
        mi.mesh = extras.mesh(id)
        mi.material_override = extras.paint()
        view.add_child(mi)
        var box: AABB = mi.mesh.get_aabb()
        var dir: Vector3 = FROM.get(id, Vector3(-1.0, 0.62, 0.45)).normalized()
        var mid := box.get_center()
        if id in ONE_SIDE:      # a pair: one of them fills the picture, the other is left out of it
            mid.z = box.end.z * 0.93
            mid.x += 0.0
        cam.look_at_from_position(mid + dir * 4.0, mid)
        sun.look_at_from_position(dir + Vector3(0.2, 1.2, 0.5), Vector3.ZERO)
        var wide := 0.0
        var high := 0.0
        for i in range(8):
            var p := box.get_endpoint(i)
            if id in ONE_SIDE and p.z < 0.0: p.z = mid.z - 0.12
            var q := cam.global_transform.affine_inverse() * p
            wide = maxf(wide, absf(q.x))
            high = maxf(high, absf(q.y))
        cam.size = maxf(high * 2.0, wide * 2.0 * 130.0 / 220.0) * 1.03
        cam.near = 0.1
        for i in range(4): await process_frame
        await RenderingServer.frame_post_draw
        view.get_texture().get_image().save_webp("%s/extra_%s.webp" % [out, id], false)
        mi.free()
    quit()
