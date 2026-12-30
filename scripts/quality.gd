class_name Quality
extends Node
# Picks how fine the 3D picture is drawn, by itself, so a slower phone keeps its speed. The dash, the menus and all lettering stay sharp.
# It starts from the phone's model (a first guess: only an iPhone 16 Pro Max has been measured, Dec 19), then watches how runs go: too many late
# frames for a few seconds and it goes one level down. It remembers the level on the phone.
# - The first seconds of driving in a session do not count: right after installing, a phone is busy with other things. On Dec 26 that alone put an iPhone 16 Pro Max
#   at 70% size (up to 62% late frames for 13 seconds in its first run, none in any run after it), and it took 8 good runs to climb one level.
# - After one run without trouble it goes a level up again. If that turns out to be too much, it waits twice as many good runs before the next try, 8 at most.
# - A level kept by an older build of this rule (another "v" in the file) is forgotten.
# On a Mac or PC it does nothing. Numbers: CFG.quality. Testing:  -- --quality=2 (that level, fixed)
# The level is in user://quality.json, not in the save: it belongs to the phone, not to the player's game.

const FILE := "user://quality.json"
static var level := 0
static var fixed := false
static var driven := 0.0       # seconds of driving in this session, as far as the first ones that do not count

var C: Dictionary = Game.CFG.quality
var main: Node
var last := 0
var n := 0
var late := 0
var t := 0.0
var bad := 0                   # slow windows in a row
var good := 0                  # runs without one, at this level
var wait := 1                  # so many of them before it tries a level up
var climbed := false           # this level is such a try
var seen := 0                  # frames of this run that counted, and how many of those were late
var seen_late := 0
var was_run := false
var in_run := false
var slipped := false
var skip := 0
var small: SubViewport         # the 3D picture at another size than the screen, only while one is asked for
var eye: Camera3D              # it sees what the game's camera sees
var glass: CanvasLayer         # and is shown behind the dash and the menus

func _ready() -> void:
    main = get_parent()
    process_mode = Node.PROCESS_MODE_ALWAYS
    var on := OS.has_feature("mobile")
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--quality="):
            fixed = true
            level = int(a.trim_prefix("--quality="))
    if not on and not fixed:
        set_process(false)
        return
    if not fixed: level = _remembered()
    use()
    RenderingServer.frame_pre_draw.connect(_follow)      # after everything has moved

static func guess(model: String) -> int:      # "iPhone17,2": the first number goes up with every generation. "iPad13,18": there the second one matters as well
    for kind in ["iPhone", "iPad"]:
        if not model.begins_with(kind): continue
        var no := model.trim_prefix(kind).split(",")
        for row in Game.CFG.quality.guess[kind]:
            if int(no[0]) > int(row[0]) or (int(no[0]) == int(row[0]) and (row.size() < 3 or int(no[-1]) >= int(row[1]))): return int(row[-1])
        return Game.CFG.quality.levels.size() - 1
    return 0

func _remembered() -> int:
    var kept = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
    if kept is Dictionary and kept.get("model", "") == OS.get_model_name() and int(kept.get("v", 1)) == int(C.v):
        good = int(kept.get("good", 0))
        wait = clampi(int(kept.get("wait", 1)), 1, int(C.wait_most))
        climbed = bool(kept.get("climbed", false))
        return clampi(int(kept.get("level", 0)), 0, C.levels.size() - 1)
    return guess(OS.get_model_name())

func _keep() -> void:
    if fixed: return
    var f := FileAccess.open(FILE, FileAccess.WRITE)
    if f: f.store_string(JSON.stringify({"v": int(C.v), "model": OS.get_model_name(), "level": level, "good": good, "wait": wait, "climbed": climbed}))

func use() -> void:
    level = clampi(level, 0, C.levels.size() - 1)
    var l: Dictionary = C.levels[level]
    draw_at(float(l.scale), bool(l.smooth))

# The 3D picture at this share of the screen's own pixels each way. Not with the viewport's own scaling_3d_scale: that sends the picture through
# another path of the renderer, which washes the colours out (seen Dec 19). Here it is drawn just as before, only smaller, and stretched.
func draw_at(share: float, smooth := true) -> void:
    var root := get_viewport()
    var fine := Viewport.MSAA_2X if smooth else Viewport.MSAA_DISABLED
    if is_equal_approx(share, 1.0):
        if small:
            small.queue_free()
            glass.queue_free()
            small = null
            glass = null
        root.disable_3d = false
        root.msaa_3d = fine
        return
    if small == null:
        small = SubViewport.new()
        small.own_world_3d = false
        small.handle_input_locally = false
        small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
        add_child(small)
        small.world_3d = root.find_world_3d()
        eye = Camera3D.new()
        small.add_child(eye)
        glass = CanvasLayer.new()
        glass.layer = -100
        var pane := TextureRect.new()
        pane.set_anchors_preset(Control.PRESET_FULL_RECT)
        pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        pane.stretch_mode = TextureRect.STRETCH_SCALE
        pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
        pane.texture = small.get_texture()
        glass.add_child(pane)
        add_child(glass)
    small.msaa_3d = fine
    root.msaa_3d = Viewport.MSAA_DISABLED
    root.disable_3d = true
    small.set_meta("share", share)
    _follow()

func _follow() -> void:
    if small == null: return
    var want := Vector2i(Vector2(DisplayServer.window_get_size()) * float(small.get_meta("share")))
    if want.x > 0 and small.size != want: small.size = want
    var cam := get_viewport().get_camera_3d()
    if cam == null: return
    eye.global_transform = cam.global_transform
    for k in ["projection", "keep_aspect", "fov", "size", "near", "far", "cull_mask", "h_offset", "v_offset", "frustum_offset", "environment", "attributes"]:
        if eye.get(k) != cam.get(k): eye.set(k, cam.get(k))
    if not eye.current: eye.current = true

func step(by: int) -> void:
    if by > 0 and climbed: wait = mini(wait * 2, int(C.wait_most))      # it had only just come up here
    climbed = by < 0
    level += by
    good = 0
    bad = 0
    skip = int(C.settle)
    use()
    _keep()

func _process(_dt: float) -> void:
    var now := Time.get_ticks_usec()
    var ms := (now - last) / 1000.0
    last = now
    if fixed: return
    var running: bool = main.screen == "run" and not get_tree().paused
    if running != was_run:
        was_run = running
        skip = int(C.settle)
        _fresh()
    if in_run and main.screen != "run": over()      # (a pause is still the same run)
    in_run = main.screen == "run"
    if not running: return
    if skip > 0:
        skip -= 1
        return
    frame(ms)

# A run is over: how did it go at this level?
func over() -> void:
    var clean := seen > 0 and float(seen_late) / seen < float(C.clean_share)
    if slipped: good = 0
    elif seen >= int(C.enough) and clean:
        good += 1
        if climbed:      # the level it tried is fine
            climbed = false
            wait = 1
    slipped = false
    seen = 0
    seen_late = 0
    if good >= wait and level > 0: step(-1)
    else: _keep()

func _fresh() -> void:
    n = 0
    late = 0
    t = 0.0

# One frame of a run. Single long ones (loading, a message from another app) do not count; a steady trickle of late ones does.
func frame(ms: float) -> void:
    if ms > float(C.ignore_ms): return
    if driven < float(C.grace):
        driven += ms / 1000.0
        return
    n += 1
    t += ms
    seen += 1
    if ms > float(C.late_ms):
        late += 1
        seen_late += 1
    if t < float(C.window) * 1000.0: return
    if float(late) / n > float(C.late_share):
        bad += 1
        slipped = true
    else: bad = 0
    _fresh()
    if bad >= int(C.windows) and level < C.levels.size() - 1: step(1)
