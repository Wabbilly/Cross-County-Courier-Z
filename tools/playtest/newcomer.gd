extends "res://scripts/trip_test.gd"
# Plays a brand new save from the title screen until two loads are delivered, the way the trip test does, and writes down every first-time hint in the
# order it shows, with a picture of each (the depot's own screens are in menus.tscn):
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
#       res://tools/playtest/newcomer.tscn -- --out=/tmp/newcomer [--seed=N] [--loads=2] [--old=5000] [--burst=trailer]
# --burst: six pictures of that hint, three frames apart. Nothing is drawn between the pictures, so it is quick. --old=miles starts from a save that has driven that far and knows nothing of hints:
# no beginner hint may show then.

var out := "/tmp/newcomer"
var loads := 2
var old := -1.0
var burst := ""
var clock := 0.0
var had := {}
var shots := 0
var busy := false
var secs_in_runs := 0.0

func _ready() -> void:
    var sd := 7
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--seed="): sd = int(a.trim_prefix("--seed="))
        if a.begins_with("--loads="): loads = int(a.trim_prefix("--loads="))
        if a.begins_with("--burst="): burst = a.trim_prefix("--burst=")
        if a.begins_with("--old="): old = float(a.trim_prefix("--old="))
    DirAccess.make_dir_recursive_absolute(out)
    seed(sd)
    Game.new_game(Game.start_town)
    if old >= 0.0:
        Game.state.erase("hints")
        Game.state.stats.miles = old
        Game.state.runs = 20
        Game.save_game()
        Game.load_game()
    main = load("res://scripts/main.gd").new()
    add_child(main)
    main.go("title")
    if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
    _play.call_deferred()

func _play() -> void:
    await _frames(20)
    await _snap("title")
    _press("Start" if old < 0.0 else "Jump back in")
    await _frames(6)
    seen.race = true      # (nothing is forced: the road brings what it brings)
    var done := 0
    for attempt in range(8):
        var how := await _trip()
        print("NEWCOMER load %d: %s %s" % [attempt + 1, how, error])
        if error != "": break
        if how == "delivered": done += 1
        if done >= loads: break
    print("NEWCOMER hints in order: ", ", ".join(had.keys()), "; %d loads delivered, %d minutes on the road" % [done, int(secs_in_runs / 60.0)])
    get_tree().quit()

func _process(dt: float) -> void:
    clock += dt
    if main == null or not is_instance_valid(main.current): return
    if main.screen == "run" and main.current.get("over") == "": secs_in_runs += dt
    if busy: return
    if main.screen == "run" and main.current.get("hud") and main.current.hud.has("hints"):
        var h = main.current.hud.hints
        if h.id != "" and h.modulate.a > 0.95 and not had.has(h.id): _note(h.id, h.says)
    elif main.screen in ["garage", "map"] and main.current.get("sheet") != null:
        for c in main.current.sheet.get_children():
            if c is Hints.Line and not had.has(c.h.id): _note(c.h.id, c.says)

func _note(id: String, says: String) -> void:
    had[id] = clock
    if says != "": print("HINT %-10s %s  | %s, %d s in" % [id, says, main.screen, int(clock)])
    await _snap(id)
    for i in range(5 if id == burst else 0):
        await _frames(3)
        await _snap("%s_%d" % [id, i + 2])

func _snap(what: String) -> void:
    if DisplayServer.get_name() == "headless": return
    busy = true
    RenderingServer.render_loop_enabled = true
    for i in range(3): await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shots, what])
    shots += 1
    RenderingServer.render_loop_enabled = false
    busy = false
