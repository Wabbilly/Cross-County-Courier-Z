extends SceneTree
# Renders every kind of road sign from the front, one PNG each, for looking at them closely and for the Dev Tool's "Highway signs" card.
#   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/view_signs.gd -- --out=/tmp/signs
# The signs are drawn by the game's own code (scripts/run_signs.gd, scripts/sign_kit.gd).

const SIGNS := {
    "shield": [{"kind": "shield", "hwy": "I-40", "heading": "EAST"}, 12.0, 4.6, 10.5],
    "shield_3": [{"kind": "shield", "hwy": "I-269", "heading": "NORTH"}, 12.0, 4.6, 10.5],
    "shield_us": [{"kind": "shield", "hwy": "US-93", "heading": "NORTH"}, 12.0, 4.6, 10.5],
    "shield_state": [{"kind": "shield", "hwy": "SR-89", "heading": "SOUTH"}, 12.0, 4.6, 10.5],
    "shield_turnpike": [{"kind": "shield", "hwy": "FL Turnpike", "heading": "SOUTH"}, 12.0, 4.6, 10.5],
    "shield_nj_turnpike": [{"kind": "shield", "hwy": "NJ Turnpike", "heading": "SOUTH"}, 12.0, 4.6, 10.5],
    "shield_parkway": [{"kind": "shield", "hwy": "Garden State Parkway", "heading": "SOUTH"}, 12.0, 4.6, 10.5],
    "shield_expressway": [{"kind": "shield", "hwy": "AC Expressway", "heading": "EAST"}, 12.0, 4.6, 10.5],
    "advance": [{"kind": "advance", "name": "Winslow", "num": "253", "depot": false, "says": "1 MILE"}, 5.6, 6.4, 13.5],
    "exit": [{"kind": "exit", "name": "Winslow", "num": "253", "depot": false}, 8.0, 6.2, 13.5],
    "gore": [{"kind": "gore", "name": "Winslow", "num": "253", "depot": false}, 9.4, 2.4, 5.5],
    "advance_depot": [{"kind": "advance", "name": "Albuquerque", "num": "159A", "depot": true, "open": true, "says": "1/2 MILE"}, 5.6, 6.4, 13.5],
    "exit_depot": [{"kind": "exit", "name": "Albuquerque", "num": "159A", "depot": true, "open": true, "hwy": "I-40", "heading": "EAST", "control": "Amarillo"}, 2.2, 5.6, 25.0],
    "shut_board": [{"kind": "advance", "name": "Winslow", "num": "253", "depot": false, "says": "1 MILE", "shut": {"says": "CLOSED", "sign": "board", "salt": 1}}, 5.0, 6.9, 15.0],
    "shut_bent": [{"kind": "exit", "name": "Grants", "num": "85", "depot": false, "shut": {"says": "NO EXIT", "sign": "bent", "salt": 5}}, 7.4, 6.7, 15.5],
    "shut_burnt": [{"kind": "exit", "name": "Truth or Consequences", "num": "79", "depot": false, "shut": {"says": "INFECTED", "sign": "burnt", "salt": 3}}, 7.4, 6.7, 15.5],
    "shut_crossed": [{"kind": "advance", "name": "Laguna", "num": "114", "depot": false, "says": "1 MILE", "shut": {"says": "CLOSED", "sign": "crossed", "salt": 8}}, 5.0, 6.9, 15.0],
    "shut_gore": [{"kind": "gore", "name": "Winslow", "num": "253", "depot": false, "shut": {"says": "CLOSED", "sign": "board", "salt": 1}}, 9.4, 3.0, 6.5],
    "guide": [{"kind": "guide", "name": "Barstow", "hwy": "I-40", "heading": "WEST", "then": {"hwy": "I-15", "heading": "SOUTH", "control": "Los Angeles"}}, 0.0, 5.4, 21.0],
    "welcome": [{"kind": "welcome", "st": "NM", "name": "New Mexico"}, 0.0, 5.4, 21.0],
    "welcome_2": [{"kind": "welcome", "st": "TN", "name": "Tennessee"}, 0.0, 5.4, 21.0],
    "mileage": [{"kind": "mileage", "rows": [{"name": "Winslow", "miles": 46}, {"name": "Gallup", "miles": 179}, {"name": "Albuquerque", "miles": 319}]}, -5.6, 5.4, 12.5],
    "speed": [{"kind": "speed", "limit": 75}, 11.5, 3.6, 8.0],
    "marker": [{"kind": "marker", "miles": 260}, 10.7, 2.9, 6.5],
}

func _initialize() -> void:
    _go.call_deferred()

func _go() -> void:
    await process_frame
    var out := "/tmp/signs"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
    DirAccess.make_dir_recursive_absolute(out)
    var game: Node = root.get_node("Game")
    var view := SubViewport.new()
    view.size = Vector2i(640, 480)
    view.msaa_3d = Viewport.MSAA_4X
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(view)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.background_mode = Environment.BG_COLOR
    env.environment.background_color = Color("b9c4cc")
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color("b8bcc4")
    env.environment.ambient_light_energy = 0.75
    view.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-35, 25, 0)
    sun.light_energy = 1.5
    view.add_child(sun)
    var floor_ := MeshInstance3D.new()
    floor_.mesh = PlaneMesh.new()
    floor_.mesh.size = Vector2(200, 60)
    floor_.material_override = StandardMaterial3D.new()
    floor_.material_override.albedo_color = Color("8f8467")
    view.add_child(floor_)
    var cam := Camera3D.new()
    cam.fov = 20.0
    view.add_child(cam)
    var signs = load("res://scripts/run_signs.gd").new()
    signs.font = load(String(game.CFG.signs.font))
    signs.heavy = load(String(game.CFG.signs.font_heavy))
    for id in SIGNS:
        var d: Array = SIGNS[id]
        var mi := MeshInstance3D.new()
        mi.mesh = signs.draw(d[0], hash(id)).done()
        view.add_child(mi)
        var wide := float(d[3])
        var back := wide / 2.0 / tan(deg_to_rad(10.0)) * 480.0 / 640.0
        cam.position = Vector3(float(d[1]), float(d[2]), back)
        cam.look_at(Vector3(float(d[1]), float(d[2]), 0))
        for i in range(3): await process_frame
        await RenderingServer.frame_post_draw
        view.get_texture().get_image().save_png("%s/%s.png" % [out, id])
        print("SIGN %s: %d triangles" % [id, mi.mesh.surface_get_array_len(0) / 3])
        mi.queue_free()
    signs.free()
    quit()
