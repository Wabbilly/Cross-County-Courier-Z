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
    for b in t._all_buttons(t.main.current, []):
        if not (b.text + " " + b.accessibility_name).to_lower().contains(name.to_lower()) or b.disabled or not b.is_visible_in_tree(): continue
        var at: Vector2 = b.get_viewport().get_screen_transform() * b.get_global_transform_with_canvas() * (b.size * 0.5)
        for down in [true, false]:
            t._touch(0, at, down)
            await t._frames(2)
        return true
    return false

func run() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var ear := Ear.new()
    OS.add_logger(ear)
    var error := await _pages(ear)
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
        if not ear.heard.is_empty(): return "taps: \"%s\" makes the engine complain: %s" % [name, ear.heard[0]]
    print("TRIP taps: %d taps with a finger on every page, no engine error" % taps)
    return ""
