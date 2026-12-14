extends Node
# Swaps between the three screens: garage (home), map, run.

var current: Node
var screen := ""

func _ready() -> void:
    var want := "garage"
    for a in OS.get_cmdline_user_args():       # testing hook:  -- --screen=map --shot=/tmp/x.png
        if a.begins_with("--screen="):
            want = a.trim_prefix("--screen=")
    for a in OS.get_cmdline_user_args():       # writes the parts catalogue as JSON, for the Dev Tool's copy:  -- --dump-parts=/tmp/parts.json
        if a.begins_with("--dump-parts="):
            var f := FileAccess.open(a.trim_prefix("--dump-parts="), FileAccess.WRITE)
            f.store_string(JSON.stringify({"start_cash": Game.CFG.start_cash, "mpg": Game.CFG.mpg, "groups": Game.CFG.groups, "slots": Game.CFG.slots, "stances": Game.CFG.stances}))
            f.close()
            get_tree().quit()
            return
    go(want)
    if OS.get_cmdline_user_args().has("--trip-test"):      # scripted full trip, see scripts/trip_test.gd
        add_child(load("res://scripts/trip_test.gd").new())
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
    var after := 30
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--frames="):
            frames = int(a.trim_prefix("--frames="))
        if a.begins_with("--after="):
            after = int(a.trim_prefix("--after="))
    for i in range(frames):
        await get_tree().process_frame
    if current.has_method("test_hook"):
        current.test_hook()
        for i in range(after):
            await get_tree().process_frame
    await RenderingServer.frame_post_draw
    if OS.get_cmdline_user_args().has("--stats"):      # what the renderer drew this frame
        print("STATS screen=%s draw_calls=%d triangles=%d objects=%d" % [screen,
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
    get_viewport().get_texture().get_image().save_png(path)
    get_tree().quit()
