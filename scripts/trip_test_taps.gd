extends RefCounted
# The trip test's check of real taps in the menus: every page, touched the way a phone reports it, without one engine error. (The other checks press the buttons
# in code, so they never saw that a page rebuilt under a finger logs an error.)   -- --trip-test --only=taps

class Ear extends Logger:
    var heard := []
    func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array) -> void:
        if type != ERROR_TYPE_WARNING: heard.append("%s:%d %s %s" % [file.get_file(), line, code, rationale])

var t: Node      # trip_test.gd

func _init(test: Node) -> void: t = test

func _tap(name: String) -> bool:
    var at := _place(name)
    if at == Vector2.INF: return false
    await _tap_at(at)
    return true

func _place(name: String) -> Vector2:      # the middle of a button, on the screen
    for b in t._all_buttons(t.main.current, []):
        if not (b.text + " " + b.accessibility_name).to_lower().contains(name.to_lower()) or b.disabled or not b.is_visible_in_tree(): continue
        return b.get_viewport().get_screen_transform() * b.get_global_transform_with_canvas() * (b.size * 0.5)
    return Vector2.INF

func _tap_at(at: Vector2, finger := 0) -> void:
    for down in [true, false]:
        t._touch(finger, at, down)
        await t._frames(2)

func run() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var ear := Ear.new()
    OS.add_logger(ear)
    var error := await _pages(ear)
    if error == "": error = await _twice()
    OS.remove_logger(ear)
    Game.state = before
    Game.gates_changed()
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return error

func _pages(ear: Ear) -> String:
    seed(41)
    Game.new_game("FLG", false, true)
    Guide.skip()
    Game.state.merge({"health": 60.0, "cash": 2000.0}, true)
    t.main.go("garage", {"tab": "jobs"})
    await t._frames(4)
    var taps := 0
    for name in ["Auto-pick", "Auto-pick", "Customize", "Engine", "Back", "Service", "Fix", "Jobs", Spots.title(t._spots()[0]), "Back", "Map", "Jobs", "Customize", "Service"]:
        if not await _tap(name): return "taps: nothing to tap for \"%s\"" % name
        taps += 1
        await t._frames(9)      # (or the next one at this place would not count, see _twice)
        if not ear.heard.is_empty(): return "taps: \"%s\" makes the engine complain: %s" % [name, ear.heard[0]]
    print("TRIP taps: %d taps with a finger on every page, no engine error" % taps)
    return ""

# ----- two quick taps at one place are one (scripts/one_tap.gd), because the second would meet what the first has put there. On the road every tap counts.
func _twice() -> String:
    seed(41)
    Game.new_game("FLG", false, true)
    Guide.skip()
    Game.state.cash = 5000.0
    # the yellow button of Customize leads to a part, and there the yellow one buys it
    t.main.go("garage", {"tab": "custom"})
    await t._frames(12)
    var at := _place("Try the")
    if at == Vector2.INF: return "taps: no part to try"
    for i in range(2): await _tap_at(at)
    await t._frames(4)
    if float(Game.state.cash) != 5000.0: return "taps: two quick taps on Customize buy a part"
    if _place("Buy and fit") == Vector2.INF: return "taps: the first of two quick taps does not count"
    await t._frames(6)
    await _tap_at(_place("Buy and fit"))
    var left: float = Game.state.cash
    if left == 5000.0: return "taps: a tap that comes later does not count"
    # Start over, tapped like mad for most of a second
    t.main.current._pick("settings")
    await t._frames(12)
    at = _place("Start over")
    for i in range(6): await _tap_at(at)
    await t._frames(2)
    if float(Game.state.cash) != left: return "taps: tapping fast on Start over erases the save"
    if _place("erase this save") == Vector2.INF: return "taps: Start over does not ask"
    # two places, one after the other: both count
    await t._frames(12)
    for tab in ["Service", "Jobs"]: await _tap(tab)
    if t.main.current.tab != "jobs": return "taps: a quick tap somewhere else does not count"
    # a stop of the picture, while a page loads, is no time in which anybody could have looked
    var it: OneTap = t.main.get_children().filter(func(n): return n is OneTap)[0]
    var was := OneTap.now
    it._process(0.8)
    if OneTap.now - was > 0.04: return "taps: a page that loads for 0.8 seconds counts as time gone by"
    # on the road FIRE takes every tap, behind the pause menu and once it is over they are one again
    Game.pending_run = Game.route("FLG", "PHX")
    t.main.go("run")
    await t._frames(4)
    var run: Node = t.main.current
    var h: Control = run.hud_ctl
    at = h.get_viewport().get_screen_transform() * h._c_fire()
    for i in range(3):
        t._touch(0, at, true)
        await t._frames(1)
        if not run.fire_held: return "taps: FIRE misses tap %d of three quick ones" % (i + 1)
        t._touch(0, at, false)
        await t._frames(1)
    if not it._on_the_road(): return "taps: a run is not the road"
    run._pause()
    await t._frames(2)
    if it._on_the_road(): return "taps: the pause menu counts as the road"
    t.get_tree().paused = false
    run.over = "arrive"
    if it._on_the_road(): return "taps: a run that is over counts as the road"
    print("TRIP taps: two quick taps at one place are one in the menus, none buys a part or erases the save; on the road each counts")
    return ""
