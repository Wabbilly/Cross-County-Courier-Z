extends SceneTree
# The parts that look different on a car than on the first one, cut out for the garage's pegboard, taken from the car's own model.
#   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/menu_art/car_parts.gd -- pickup /tmp/out
#   python3 tools/menu_art/car_parts.py /tmp/out assets/cars/pickup/parts        (trims them and makes the files the game loads)
# What is in each picture and from where it is looked at: tools/car_pipeline/<car>/pictures.json, {"front_1": {"show": [parts of the model], "not": [..], "from": [forward, up, toward the gun side]}}.
# A picture is called <slot>_<number>. What a car has no picture of its own for is the common one in assets/ui/parts.
func _initialize() -> void:
    var a := OS.get_cmdline_user_args()
    var car: Dictionary = load("res://scripts/cars/%s.gd" % a[0]).CAR
    var model: Node3D = load(car.model).instantiate()
    root.add_child(model)
    var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/car_pipeline/%s/pictures.json" % a[0]))
    var coat := {"paint": Color(car.paint.color)}
    for k in car.parts.coats: coat[k] = Color(car.parts.coats[k])
    var band: Color = Color(car.comes[0].colors[0]) if not car.comes.is_empty() else Color.WHITE
    for id in list:
        var P: Dictionary = list[id]
        var vp := SubViewport.new()
        vp.size = Vector2i(1304, 1304)
        vp.transparent_bg = true
        vp.msaa_3d = Viewport.MSAA_4X
        vp.own_world_3d = true
        vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
        root.add_child(vp)
        var cam := Camera3D.new()
        cam.projection = Camera3D.PROJECTION_ORTHOGONAL
        vp.add_child(cam)
        var from := Vector3(P.from[0], P.from[1], P.from[2]).normalized()
        cam.look_at_from_position(from * 9.0, Vector3.ZERO)
        var box := Rect2()
        var first := true
        for m in model.find_children("*", "MeshInstance3D", true, false):
            var path := String(model.get_path_to(m)).split("/")
            if m.mesh == null or not Array(path).any(func(n): return n in P.show) or Array(path).any(func(n): return n.begins_with("Cabin_") or P.get("not", []).any(func(p): return n.begins_with(p))): continue
            var q := MeshInstance3D.new()
            q.mesh = m.mesh.duplicate()
            for i in range(q.mesh.get_surface_count()):
                var mat := q.mesh.surface_get_material(i) as BaseMaterial3D
                if mat and coat.has(mat.resource_name): mat = mat.duplicate(); mat.albedo_color = coat[mat.resource_name]; q.set_surface_override_material(i, mat)
            q.transform = _stands(model, m)
            vp.add_child(q)
            for i in range(q.mesh.get_surface_count()):
                for v in q.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
                    var w: Vector3 = cam.transform.affine_inverse() * (q.transform * v)
                    if first: box = Rect2(w.x, w.y, 0, 0); first = false
                    else: box = box.expand(Vector2(w.x, w.y))
        if first: push_error("nothing in the picture " + id); continue
        cam.size = maxf(box.size.x, box.size.y) * 1.04
        cam.position += cam.basis.x * box.get_center().x + cam.basis.y * box.get_center().y
        for l in [[Vector3(-0.9, 0.7, 0.3), 2.6, Color("ffe6c4")], [Vector3(-0.4, -0.9, 0.0), 1.3, Color("a8c0e0")], [Vector3(-0.2, 2.6, 0.0), 1.6, Color.WHITE]]:
            var d := DirectionalLight3D.new()
            d.rotation = l[0] + Vector3(0, atan2(from.x, from.z), 0)      # the lamps stand round the camera, so every part is lit alike
            d.light_energy = l[1]
            d.light_color = l[2]
            vp.add_child(d)
        var env := WorldEnvironment.new()
        env.environment = Environment.new()
        env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.environment.ambient_light_color = Color("8a8580")
        env.environment.ambient_light_energy = 1.0
        vp.add_child(env)
        cam.current = true
        for i in range(4): await process_frame
        await RenderingServer.frame_post_draw
        vp.get_texture().get_image().save_png("%s/%s.png" % [a[1], id])
        vp.queue_free()
    quit()

func _stands(model: Node, m: Node3D) -> Transform3D:
    var t := m.transform
    var n := m.get_parent()
    while n != model:
        if n is Node3D: t = n.transform * t
        n = n.get_parent()
    return t
