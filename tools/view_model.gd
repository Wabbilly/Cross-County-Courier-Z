extends SceneTree
# Renders a model to a PNG from four angles, for checking assets without opening the editor:
#   godot --path . -s tools/view_model.gd -- res://assets/vehicles/roadster.glb /tmp/roadster.png [distance]

func _init() -> void:
    var args := OS.get_cmdline_user_args()
    var dist := float(args[2]) if args.size() > 2 else 6.0
    var world := Node3D.new()
    root.add_child(world)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("5a6068")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color.WHITE
    env.ambient_light_energy = 0.5
    var we := WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-0.9, 0.7, 0)
    world.add_child(sun)
    var model: Node3D = load(args[0]).instantiate()
    world.add_child(model)
    var cam := Camera3D.new()
    world.add_child(cam)
    cam.make_current()
    await process_frame
    var shots: Array[Image] = []
    for yaw in [0.7, 2.4, -2.4, -0.7]:
        cam.position = Vector3(sin(yaw) * dist, dist * 0.42, cos(yaw) * dist) + Vector3(0, 0.6, 0)
        cam.look_at(Vector3(0, 0.6, 0))
        for i in range(4):
            await process_frame
        await RenderingServer.frame_post_draw
        shots.append(root.get_texture().get_image())
    var w := shots[0].get_width()
    var h := shots[0].get_height()
    var sheet := Image.create(w * 2, h * 2, false, shots[0].get_format())
    for i in range(4):
        sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
    sheet.save_png(args[1])
    quit()
