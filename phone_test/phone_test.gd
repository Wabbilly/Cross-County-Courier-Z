extends Node
# Only in the test app on the phone (export preset "iOS Test", feature "phonetest") or when asked for on a computer:  -- --phone-test
# The normal game has no trace of it: scripts/main.gd does not load it without the feature, and the "iOS" export leaves the folder out.
#   - the readout: frames a second now and the worst lately, frame time, what the renderer draws, memory, the build. A tap hides it, a tap on FPS brings it back
#   - a log, one line a second, and every frame over 25 ms by itself with what happened in it (watch.gd): user://perf/log-<when>.csv
#   - the test ride (ride.gd), started with a button:  its results go to user://perf/ride-<when>.txt and .json
#   - the first launch check (first.gd): opens the app a few times, with and without what the phone keeps of it, and compares the first minutes
# On a computer, to try it:  godot --path . -- --phone-test        the ride straight away (or the ground check: --ride-ground):  -- --phone-test --ride [--ride-secs=0.2 --ride-quit --ride-only=full,boss]
# The first launch check there: once with  -- --phone-test --first  and then so often as it says with  -- --phone-test --screen=title --intro

const CFG := preload("res://phone_test/phone_cfg.gd")
const First := preload("res://phone_test/first.gd")

var main: Node                 # scripts/main.gd: the screens
var watch := preload("res://phone_test/watch.gd").new()
var complaints := preload("res://phone_test/complaints.gd").new()      # what the engine and the scripts say is wrong
var said_t := 0.0
var said_n := 0
var his := "no answer yet"     # his own music, last time (his_music())
var build := "unknown"
var stamp := ""                # when this session started, for the file names
var last := 0                  # ticks of the last frame, microseconds
var recent: Array = []         # [when, milliseconds] of the frames of the last seconds
var second := {"n": 0, "ms": 0.0, "worst": 0.0, "game": 0.0, "draw": 0.0}
var show_t := 0.0
var log_file: FileAccess
var ride: Node
var take := Callable()         # the ride listens to every frame here: func(ms)
var t_begin := 0               # this frame: when the game began to work on it
var t_game := 0                # ... when every script was done with it
var game_ms := 0.0             # the last frame: the game's own work (scripts, positions, animation)
var stood_said := false
var stood := 0.0               # how long the car behind the title has stood still for the garage (scripts/draw_ahead.gd), ms
var draw_ms := 0.0             # ... and handing the picture to the graphics chip. What is left of the frame is waiting, for the chip or for the display
var happened := ""             # ... and what happened in it
var skip := 2                  # frames not to count: after coming back from the background a "frame" is as long as the break was
var loading := false          # the ride is building a scene in this frame: a long one is no surprise
var layer: CanvasLayer
var panel: PanelContainer
var text: Label
var dot: Button
var buttons: HBoxContainer
var check: Button
var before_after: Button
var launch: Button
var glove: Node
var first := {}                # what this start of the app is for in the first launch check, or {}

func _ready() -> void:
    name = "PhoneTest"
    main = get_parent()
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = -1000
    build = FileAccess.get_file_as_string("res://build.txt").strip_edges()
    stamp = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
    DirAccess.make_dir_recursive_absolute(CFG.DIR)
    _tidy()
    log_file = FileAccess.open("%s/log-%s.csv" % [CFG.DIR, stamp], FileAccess.WRITE)
    note("# build %s" % build)
    first = First.plan()
    if not first.is_empty():
        Game.CFG.warm.draw.on = first.todo[0].way == "now"      # (the title comes after this: scripts/main.gd)
        note("# first launch check, start %d of %d: %s, %s" % [first.done.size() + 1, first.done.size() + first.todo.size(), "emptied before" if first.todo[0].fresh else "opened again", First.WAYS[first.todo[0].way]])
    OS.add_logger(complaints)
    for line in phone_lines(): note("# " + line)
    var again: bool = FrameRate.high_now() and FrameRate.high_next()      # the 120 check was asked for last time
    if again: FrameRate.ask(false)      # (once only: the start after this one is a normal one)
    note("seconds,screen,fps,avg_ms,worst_ms,game_ms,draw_ms,draw_calls,triangles,memory_mb,video_mb")
    var end := Last.new()
    end.phone = self
    end.process_mode = Node.PROCESS_MODE_ALWAYS
    end.process_priority = 100000
    add_child(end)
    glove = Glove.new()
    glove.phone = self
    glove.process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().root.add_child.call_deferred(glove)
    watch.start(main)
    var runs: Node = load("res://phone_test/run_log.gd").new()      # the road director's notes about the runs Billy drives himself
    runs.phone = self
    add_child(runs)
    RenderingServer.frame_post_draw.connect(_drawn)
    _build()
    if again: start_ride.call_deferred("fast")
    elif not first.is_empty(): start_ride.call_deferred("first")
    if OS.get_cmdline_user_args().has("--first"): first_launch.call_deferred()
    if OS.get_cmdline_user_args().has("--ride"): start_ride.call_deferred("ride")
    if OS.get_cmdline_user_args().has("--ride-ground"): start_ride.call_deferred("ground")

class Last extends Node:      # runs after every other script
    var phone
    func _process(_dt: float) -> void:
        phone.t_game = Time.get_ticks_usec()
        phone.game_ms = (phone.t_game - phone.t_begin) / 1000.0
        phone.draw_ms = 0.0
        phone.watch.look()
        phone.t_game = Time.get_ticks_usec()      # (looking is not the game's work, and not the picture's)

func _drawn() -> void: draw_ms = (Time.get_ticks_usec() - t_game) / 1000.0

# What it runs on, for the top of every log.
func phone_lines() -> Array:
    var size := DisplayServer.window_get_size()
    return ["phone %s, %s %s, %d processors" % [OS.get_model_name(), OS.get_name(), OS.get_version(), OS.get_processor_count()],
        "graphics %s, %s, renderer %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), RenderingServer.get_current_rendering_method()],
        "screen %dx%d at %.0f a second, the app asks for %d, safe area %s" % [size.x, size.y, DisplayServer.screen_get_refresh_rate(), 120 if FrameRate.high_now() else 60, str(DisplayServer.get_display_safe_area())],
        "app %s, Low Power Mode %s, your own music %s" % ["debug" if OS.is_debug_build() else "release", power(), his_music()]]

# Low Power Mode, as far as an app like this can tell: a screen that can do 120 says 60 while it is on.
func power() -> String:
    if not OS.get_model_name() in CFG.FAST_SCREENS: return "not known on this device"
    return "ON" if DisplayServer.screen_get_refresh_rate() < 100.0 else "off"

# Is his own music on, as the part in the iPhone app says (tools/ios/your_music.cpp)? The first answer comes a moment after the start, so it is also noted whenever it changes.
func his_music() -> String: return {"1": "on", "0": "off"}.get(OS.get_environment(Music.YOURS), "no answer yet")

func note(line: String) -> void:
    if log_file: log_file.store_line(line)

func _tidy() -> void:      # the oldest logs go
    var files := Array(DirAccess.get_files_at(CFG.DIR)).filter(func(f): return f != CFG.RUNS_FILE)
    files.sort_custom(func(a, b): return FileAccess.get_modified_time(CFG.DIR.path_join(a)) > FileAccess.get_modified_time(CFG.DIR.path_join(b)))
    for f in files.slice(CFG.KEEP_FILES): DirAccess.remove_absolute(CFG.DIR.path_join(f))
    if not DirAccess.dir_exists_absolute(CFG.PICTURES): return
    files = Array(DirAccess.get_files_at(CFG.PICTURES))
    files.sort()      # (their names begin with when they were taken)
    for f in files.slice(0, maxi(0, files.size() - CFG.PICTURES_KEPT)): DirAccess.remove_absolute(CFG.PICTURES.path_join(f))

# What was complained about: each kind once in the log, the moment it is first heard, and all of it counted in a file of its own.
func _complaints(dt: float) -> void:
    for what in complaints.new_ones(where()): note("# %s at %.1f s, %s: %s" % [complaints.kinds[what].type, Time.get_ticks_usec() / 1e6, where(), what])
    said_t -= dt
    if said_t > 0.0 or complaints.count() == said_n: return
    said_t = CFG.WORST_SECS
    said_n = complaints.count()
    var f := FileAccess.open("%s/errors-%s.txt" % [CFG.DIR, stamp], FileAccess.WRITE)
    if f: f.store_string("build %s\n%s" % [build, complaints.told()])

static func draws() -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
static func tris() -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
static func video_mb() -> float: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
static func memory_mb() -> float: return OS.get_static_memory_usage() / 1048576.0      # (the engine only counts this in a debug app: 0 in a release one)

# Where the player is, in a word or two for the log.
func where() -> String:
    var s: String = main.get("screen") if main.get("screen") is String else "?"
    if s == "run" and is_instance_valid(main.current) and main.current is Node3D and main.current.get("run") is Dictionary:
        var r = main.current
        s += " %s-%s mile %d %s" % [Game.state.at, r.run.get("to", "?"), int(r.prog), ("gunner" if r.mode == "gun" else String(Game.cams()[r.cam_view].name).to_lower())]
        if r.raiders and not r.raiders.cars.is_empty(): s += " raiders %d" % r.raiders.cars.size()
        s += " zombies %d" % r.zs.size()
    return s

func why(ms: float) -> String:      # the last frame: who took the time, and what was going on
    var letters: int = watch.letters() - watch.had
    return "scripts %.0f, drawing %.0f, waiting %.0f. %s%s%s" % [game_ms, draw_ms, maxf(0.0, ms - game_ms - draw_ms), "nothing moves, and something is got ready for a run. " if DrawAhead.unseen() else "", happened,
            ", %d new letters" % letters if letters > 0 else ""]

func _exit_tree() -> void:
    glove.queue_free()
    watch.stop()
    OS.remove_logger(complaints)

func long_frame(ms: float) -> bool:      # sticks out from the frames around it
    var sum := 0.0
    for q in recent: sum += float(q[1])
    return ms > CFG.SPIKE_MS and ms > CFG.SPIKE_TIMES * sum / maxi(1, recent.size())

func _process(_dt: float) -> void:
    var now := Time.get_ticks_usec()
    var ms := (now - last) / 1000.0
    last = now
    t_begin = now
    happened = watch.told()
    _complaints(ms / 1000.0)
    if DrawAhead.holds(): stood = DrawAhead.at_work.held * 1000.0      # (counts from when the car can be seen)
    elif stood > 0.0 and not stood_said:
        stood_said = true
        note("# the car behind the title stood still for %.1f s while the garage got ready" % (stood / 1000.0))
    if his_music() != his:
        his = his_music()
        note("# your own music %s at %.1f s, %s" % [his, now / 1e6, where()])
    if ms > CFG.AWAY_MS and last > ms * 1000.0 and not recent.is_empty() and not loading:
        note("# away for %.1f s, %s" % [ms / 1000.0, where()])
        skip = 3
        recent.clear()
        if ride: ride.broken = true
        return
    loading = false
    if skip > 0:
        skip -= 1
        return
    recent.append([now, ms])
    while not recent.is_empty() and now - int(recent[0][0]) > CFG.WORST_SECS * 1e6: recent.pop_front()
    if take.is_valid(): take.call(ms)
    if long_frame(ms): note("# long frame %.0f ms at %.1f s, %s: %s" % [ms, now / 1e6, where(), why(ms)])
    second.n += 1
    second.ms += ms
    second.game += game_ms      # (of the frame before this one, which is the one ms is about)
    second.draw += draw_ms
    second.worst = maxf(second.worst, ms)
    if second.ms >= 1000.0:
        note("%.1f,%s,%.1f,%.2f,%.1f,%.2f,%.2f,%d,%d,%.0f,%.0f" % [now / 1e6, where(), 1000.0 * second.n / second.ms, second.ms / second.n, second.worst, second.game / second.n, second.draw / second.n, draws(), tris(), memory_mb(), video_mb()])
        second = {"n": 0, "ms": 0.0, "worst": 0.0, "game": 0.0, "draw": 0.0}
        watch.had = watch.letters()
        if log_file: log_file.flush()
    show_t -= ms / 1000.0
    if show_t <= 0.0:
        show_t = CFG.SHOW_EVERY
        if panel.visible: text.text = reading()

func reading() -> String:
    if recent.is_empty(): return build
    var now := Time.get_ticks_usec()
    var n := 0
    var sum := 0.0
    var worst := 0.0
    for q in recent:
        worst = maxf(worst, q[1])
        if now - int(q[0]) < 1000000:
            n += 1
            sum += float(q[1])
    var ms := sum / maxi(1, n)
    var mem := "%d MB" % int(memory_mb()) if memory_mb() > 0.0 else "%d MB pictures" % int(video_mb())
    var lines := "%d fps   worst %d\n%.1f ms   worst %.0f\ngame %.1f   draw %.1f\n%d draws   %dk tris\n%s\n%s" % [roundi(1000.0 / maxf(0.01, ms)), roundi(1000.0 / maxf(0.01, worst)), ms, worst, game_ms, draw_ms, draws(), tris() / 1000, mem, build]
    lines += "\nLow Power Mode %s" % power()
    if OS.has_environment(Music.YOURS): lines += "\nyour music %s" % his_music()
    if complaints.count() > 0: lines += "\n%d complaints" % complaints.count()
    return (ride.heading() + "\n" + lines) if ride else lines

# ---------- the readout
func _build() -> void:
    layer = CanvasLayer.new()
    layer.layer = 120
    layer.name = "Readout"
    add_child(layer)
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.0, 0.0, 0.0, 0.62)
    box.set_corner_radius_all(6)
    box.set_content_margin_all(6)
    panel = PanelContainer.new()
    panel.add_theme_stylebox_override("panel", box)
    layer.add_child(panel)
    var col := VBoxContainer.new()
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(col)
    text = Label.new()
    text.add_theme_font_size_override("font_size", 12)
    text.add_theme_font_override("font", UI.font("body"))      # (its letters are ready: the engine's own font would be made letter by letter, and the readout would stop the picture it measures)
    text.add_theme_color_override("font_color", Color(0.8, 1.0, 0.75))
    text.text = build
    col.add_child(text)
    buttons = HBoxContainer.new()
    col.add_child(buttons)
    buttons.add_child(button("Test ride", func(): start_ride("ride")))
    buttons.add_child(button("%d min" % int(CFG.LONG_MINUTES), func(): start_ride("long")))
    check = button("120 check", _fast)
    col.add_child(check)
    before_after = button("Ground check", func(): start_ride("ground"))
    col.add_child(before_after)
    launch = button("First launch", first_launch)
    col.add_child(launch)
    panel.gui_input.connect(func(ev: InputEvent):
        if ev is InputEventMouseButton and ev.pressed: hide_it(true))
    dot = button("FPS", func(): hide_it(false))
    dot.visible = false
    dot.modulate.a = 0.5
    layer.add_child(dot)
    _place()
    get_viewport().size_changed.connect(_place)

func _place() -> void:      # on the left edge, under the gauges and above the fire button
    var h := get_viewport().get_visible_rect().size.y
    panel.position = Vector2(4.0, h * 0.27)
    dot.position = Vector2(4.0, h * 0.27)

func button(words: String, what: Callable) -> Button:
    var b := Button.new()
    b.text = words
    b.custom_minimum_size = Vector2(44, 44)
    b.add_theme_font_size_override("font_size", 13)
    b.add_theme_font_override("font", UI.font("bold"))
    b.focus_mode = Control.FOCUS_NONE
    b.pressed.connect(what)
    return b

# While a ride plays, a finger on the glass does nothing to the game (Dec 19: taps opened the map and changed cameras in the middle of it).
# Godot asks the last node of the tree first, and every screen comes in behind this one. So the one that listens hangs behind the whole game (until Dec 29 it did not, and the dash still answered).
class Glove extends Node:
    var phone
    func _input(ev: InputEvent) -> void:
        if phone.ride == null or phone.ride.card: return
        if ev is InputEventScreenTouch or ev is InputEventScreenDrag or ev is InputEventMouse or ev is InputEventKey: get_viewport().set_input_as_handled()

func hide_it(on: bool) -> void:
    panel.visible = not on
    dot.visible = on

# ---------- the test ride
func start_ride(kind: String) -> void:
    if ride: return
    hide_it(false)
    buttons.visible = false
    for b in [check, before_after, launch]: b.visible = false
    ride = load("res://phone_test/ride.gd").new()
    ride.phone = self
    ride.kind = kind
    if kind == "first": ride.plan = first
    add_child(ride)

# The phone looks at the frame rate only when the app starts, so the check needs a fresh start.
func _fast() -> void:
    FrameRate.ask(true)
    check.text = "Now close the app for good\n(swipe it away) and open it\nagain: the check starts by itself"

# The first launch check: the first start is prepared, and the app closes itself.
func first_launch(starts := CFG.FIRST_STARTS) -> void:
    note("# first launch check begins: %s" % First.begin(starts))
    farewell("", {"todo": starts, "done": []})

# What to do next, and then the app is gone. plan: the starts of the first launch check that are left, and those that are done.
func farewell(words: String, plan: Dictionary, fast := 1.0) -> void:
    var over := CanvasLayer.new()
    over.layer = 130
    var back := ColorRect.new()
    back.color = Color(0.05, 0.06, 0.07)
    back.set_anchors_preset(Control.PRESET_FULL_RECT)
    over.add_child(back)
    var l := Label.new()
    l.text = "%sThis closes by itself now.\n\nThen open the app again and leave it alone\nuntil it closes: start %d of %d." % [words, plan.done.size() + 1, plan.done.size() + plan.todo.size()]
    l.set_anchors_preset(Control.PRESET_FULL_RECT)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_size_override("font_size", 20)
    back.add_child(l)
    add_child(over)
    await get_tree().create_timer(CFG.FIRST_SAYS * minf(1.0, fast * 2.0)).timeout
    if log_file: log_file.flush()
    First.close(get_tree())
    if not is_inside_tree(): return
    await get_tree().create_timer(2.0).timeout      # still here: this phone does not let an app close itself. By hand it is as good
    note("# the app did not close by itself")
    l.text = "%sNow close the app for good\n(swipe it away).\n\nThen open it again and leave it alone\nuntil it says so once more: start %d of %d." % [words, plan.done.size() + 1, plan.done.size() + plan.todo.size()]

func ride_over() -> void:
    for b in [check, before_after, launch]: b.visible = true
    ride = null
    take = Callable()
    buttons.visible = true

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
        skip = 3
        recent.clear()
        note("# %s at %.1f s" % [{NOTIFICATION_APPLICATION_FOCUS_IN: "back in front", NOTIFICATION_APPLICATION_RESUMED: "resumed", NOTIFICATION_APPLICATION_FOCUS_OUT: "another app or the system is in front", NOTIFICATION_APPLICATION_PAUSED: "in the background"}[what], Time.get_ticks_usec() / 1e6])
        if log_file: log_file.flush()
        if ride: ride.cut_off(what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED])
