extends SceneTree
# Renders the car's crew to a PNG for checking hands and gear without opening the editor (roof and glass off):
#   godot --path . -s tools/view_crew.gd -- /tmp/crew.png
# Six pictures: driving, a hard turn each way, the gunner on the grips, gloves and sunglasses fitted, the driver's handgun out.
# Needs a display, so on a server run it under xvfb-run with --rendering-driver opengl3. Uses the autoloads, not your save.

func _init() -> void:
    _run(OS.get_cmdline_user_args())

func _shot(cam: Camera3D, from: Vector3, at: Vector3) -> Image:
    cam.position = from
    cam.look_at(at)
    for i in range(3):
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _run(args: PackedStringArray) -> void:
    await process_frame
    var world := Node3D.new()
    root.add_child(world)
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("5a6068")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color.WHITE
    env.ambient_light_energy = 0.55
    var we := WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-0.9, 0.7, 0)
    world.add_child(sun)
    var look := {"front": 0, "plate": 0, "win": 0, "roof": 0, "engine": 1, "fuel": 0, "rim": 1, "stance": 1, "paint": "#3d7fbf", "livery": "",
        "trunk": "", "seat": "", "driver_handgun": true, "gunner_handgun": false, "gloves": false, "shades": false}
    var rig: Node3D = load("res://scripts/car_rig.gd").new()      # loaded here, not named as a type: the game scripts need the autoloads, which a -s script compiles before
    world.add_child(rig)
    rig.apply(look)
    rig.cutaway()
    var cam := Camera3D.new()
    cam.fov = 32.0
    world.add_child(cam)
    cam.make_current()
    var crew = rig.crew
    var body: Node3D = rig.part("Body")
    var bx := func(p: Vector3) -> Vector3: return body.global_transform * p      # a point in car space
    var shots: Array[Image] = []
    for i in range(20): await process_frame
    shots.append(await _shot(cam, bx.call(Vector3(1.35, 1.5, 0.0)), bx.call(Vector3(0.3, 1.02, -0.05))))
    for st in [1.0, -1.0]:
        crew.steer = st
        crew.steer_goal = st
        for i in range(14): await process_frame
        shots.append(await _shot(cam, bx.call(Vector3(1.2, 1.4, -0.4)), bx.call(Vector3(0.35, 1.03, -0.4))))
    crew.steer = 0.0
    crew.steer_goal = 0.0
    var yaw: Node3D = rig.part("Gun_Yaw")
    yaw.rotation.y = -PI / 2.0
    for i in range(40): await process_frame
    var grips: Vector3 = (rig.part("Gun_Pitch") as Node3D).global_transform * Vector3(-0.3, 0.0, 0.0)
    shots.append(await _shot(cam, grips + body.global_transform.basis * Vector3(-0.55, 0.3, -0.35), grips))
    yaw.rotation.y = 0.0
    look.gloves = true
    look.shades = true
    rig.apply(look)
    rig.cutaway()
    for i in range(40): await process_frame
    shots.append(await _shot(cam, bx.call(Vector3(1.35, 1.5, 0.0)), bx.call(Vector3(0.3, 1.02, -0.05))))
    var side: Vector3 = rig.global_transform * Vector3(-4.0, 1.0, -1.0)
    for i in range(70):
        crew.driver_gun(side)
        await process_frame
    shots.append(await _shot(cam, bx.call(Vector3(0.9, 1.45, -1.75)), bx.call(Vector3(0.25, 1.12, -0.85))))
    var w := shots[0].get_width()
    var h := shots[0].get_height()
    var sheet := Image.create(w * 3, h * 2, false, shots[0].get_format())
    for i in range(shots.size()):
        sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % 3) * w, (i / 3) * h))
    sheet.save_png(args[0] if args.size() > 0 else "crew.png")
    quit()
