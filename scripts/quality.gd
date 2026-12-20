class_name Quality
extends Node
# Picks how fine the 3D picture is drawn, by itself, so a slower phone keeps its speed. The dash, the menus and all lettering stay sharp.
# It starts from the phone's model (a first guess: only an iPhone 16 Pro Max has been measured, Dec 19), then watches how runs go: too many late
# frames for a few seconds and it goes one level down. It remembers the level on the phone, and after some good runs tries one level up again.
# On a Mac or PC it does nothing. Numbers: CFG.quality. Testing:  -- --quality=2 (that level, fixed)
# The level is in user://quality.json, not in the save: it belongs to the phone, not to the player's game.

const FILE := "user://quality.json"
static var level := 0
static var fixed := false

var C: Dictionary = Game.CFG.quality
var main: Node
var last := 0
var n := 0
var late := 0
var t := 0.0
var bad := 0                   # slow windows in a row
var good := 0                  # runs without one, at this level
var was_run := false
var slipped := false
var skip := 0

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

static func guess(model: String) -> int:      # "iPhone17,2": the first number goes up with every generation
    if not model.begins_with("iPhone"): return 0
    var gen := int(model.trim_prefix("iPhone").get_slice(",", 0))
    for pair in Game.CFG.quality.guess:
        if gen >= int(pair[0]): return int(pair[1])
    return Game.CFG.quality.levels.size() - 1

func _remembered() -> int:
    var kept = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
    if kept is Dictionary and kept.get("model", "") == OS.get_model_name():
        good = int(kept.get("good", 0))
        return clampi(int(kept.get("level", 0)), 0, C.levels.size() - 1)
    return guess(OS.get_model_name())

func _keep() -> void:
    if fixed: return
    var f := FileAccess.open(FILE, FileAccess.WRITE)
    if f: f.store_string(JSON.stringify({"model": OS.get_model_name(), "level": level, "good": good}))

func use() -> void:
    level = clampi(level, 0, C.levels.size() - 1)
    var l: Dictionary = C.levels[level]
    var vp := get_viewport()
    vp.scaling_3d_scale = float(l.scale)
    vp.msaa_3d = Viewport.MSAA_2X if l.smooth else Viewport.MSAA_DISABLED

func step(by: int) -> void:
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
        if running: slipped = false
        elif main.screen != "run":      # a run is over: how did it go at this level?
            good = 0 if slipped else good + 1
            if good >= int(C.try_up_after) and level > 0: step(-1)
            else: _keep()
    if not running: return
    if skip > 0:
        skip -= 1
        return
    frame(ms)

func _fresh() -> void:
    n = 0
    late = 0
    t = 0.0

# One frame of a run. Single long ones (loading, a message from another app) do not count; a steady trickle of late ones does.
func frame(ms: float) -> void:
    if ms > float(C.ignore_ms): return
    n += 1
    t += ms
    if ms > float(C.late_ms): late += 1
    if t < float(C.window) * 1000.0: return
    if float(late) / n > float(C.late_share):
        bad += 1
        slipped = true
    else: bad = 0
    _fresh()
    if bad >= int(C.windows) and level < C.levels.size() - 1: step(1)
