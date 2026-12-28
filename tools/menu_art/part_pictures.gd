extends SceneTree
# The headlight guns, the four front ends and the four machine guns cut out for the garage's pegboard, taken from the game's own car file (parts.py does the rest in Blender).
#   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/menu_art/part_pictures.gd -- /tmp/out
# then, for each: convert headgun_1.png -trim +repage -resize 250x150 -quality 88 assets/ui/parts/headgun_1.webp      (front ends: -resize 326x200; machine guns gun_0.png to gun_3.png: -resize 326x170)
func _initialize() -> void:
    var out: String = OS.get_cmdline_user_args()[0]
    var car: Node3D = load("res://assets/cars/muscle/road_runner_z.glb").instantiate()
    for i8 in range(12):
        var tier := i8 % 4 + 1
        var front := i8 >= 4 and i8 < 8
        var mg := i8 >= 8
        var vp := SubViewport.new()
        vp.size = Vector2i(708, 456)
        vp.transparent_bg = true
        vp.msaa_3d = Viewport.MSAA_4X
        vp.own_world_3d = true
        vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
        root.add_child(vp)
        var gun: Node3D = car.find_child(("Front_T%d" if front else "HeadlightGun_T%d_R") % tier, true, false).duplicate()
        gun.position = Vector3(-2.79, -0.6, 0.0) if front else Vector3(-2.79, -0.737, -0.405)
        if mg:
            gun.free()
            gun = (car.find_child("Gun_Pitch", true, false) as Node3D).duplicate()
            for n in gun.find_children("*", "Node3D", true, false):
                if n.name.begins_with("Flash") or n.name.begins_with("FX_"): n.visible = false
                if n.name.begins_with("Gun_T"): n.visible = n.name.begins_with("Gun_T%d" % tier)
            gun.position = Vector3(-0.38, 0.0, 0.0)
        gun.visible = true
        vp.add_child(gun)
        for l in [[Vector3(-0.9, 0.7, 0.3), 2.6, Color("ffe6c4")], [Vector3(-0.4, -0.9, 0.0), 1.3, Color("a8c0e0")], [Vector3(-0.2, 2.6, 0.0), 1.6, Color.WHITE]]:
            var d := DirectionalLight3D.new()
            d.rotation = l[0]
            d.light_energy = l[1]
            d.light_color = l[2]
            vp.add_child(d)
        var env := WorldEnvironment.new()
        env.environment = Environment.new()
        env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.environment.ambient_light_color = Color("8a8580")
        env.environment.ambient_light_energy = 1.0
        vp.add_child(env)
        var cam := Camera3D.new()
        cam.projection = Camera3D.PROJECTION_ORTHOGONAL
        cam.size = 0.95 if mg else (1.4 if front else 0.24)
        vp.add_child(cam)
        cam.look_at_from_position(Vector3(3.0, 0.55, 0.0) if front else (Vector3(-0.7, 0.9, 2.2) if mg else Vector3(0.55, 0.3, 0.75)), Vector3(-0.005, 0, 0))
        cam.current = true
        for i in range(4): await process_frame
        await RenderingServer.frame_post_draw
        vp.get_texture().get_image().save_png("%s/%s_%d.png" % [out, "gun" if mg else ("front" if front else "headgun"), tier - int(mg)])
        vp.queue_free()
    quit()
