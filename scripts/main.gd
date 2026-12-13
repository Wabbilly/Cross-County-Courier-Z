extends Node
# Swaps between the three screens: garage (home), map, run.

var current: Node
var screen := ""

func _ready() -> void:
    var want := "garage"
    for a in OS.get_cmdline_user_args():       # testing hook:  -- --screen=map --shot=/tmp/x.png
        if a.begins_with("--screen="):
            want = a.trim_prefix("--screen=")
    go(want)
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--shot="):
            _shot(a.trim_prefix("--shot="))

func go(name: String) -> void:
    if current:
        current.queue_free()
    screen = name
    if name == "run" and Game.pending_run.is_empty():
        Game.pending_run = Game.route(Game.state.at, "ABQ")
    match name:
        "map": current = load("res://scripts/map_screen.gd").new()
        "run": current = load("res://scripts/run.gd").new()
        _: current = load("res://scripts/garage.gd").new()
    add_child(current)

func _shot(path: String) -> void:
    var frames := 40
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--frames="):
            frames = int(a.trim_prefix("--frames="))
    for i in range(frames):
        await get_tree().process_frame
    if current.has_method("test_hook"):
        current.test_hook()
        for i in range(30):
            await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png(path)
    get_tree().quit()
