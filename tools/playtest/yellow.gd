extends "res://tools/playtest/newcomer.gd"
# A brand new save where only the yellow button is ever pressed, with a picture of every menu on the way (same command as newcomer.tscn):
# --out= --seed= --steps=26
var steps := 26

func _play() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--steps="): steps = int(a.trim_prefix("--steps="))
    await _frames(20)
    await _shot("title")
    Game.state.hints = []      # (this tool opens the garage for a moment before the title; the game does not)
    _press("Start")
    seen.race = true
    var runs_done := 0
    for s in range(steps):
        await _frames(12)
        if main.screen == "run":
            print("YELLOW step %d: driving, %s, cash %d" % [s, str(main.current.run.to), int(Game.state.cash)])
            await _drive(false)
            runs_done += 1
            await _frames(50)
            await _shot("after_run%d" % runs_done)
        else: await _shot("%s_%s" % [main.screen, str(main.current.get("tab")) if main.screen == "garage" else "drive"])
        var y := _yellow()
        if y == null:
            print("YELLOW no yellow button on ", main.screen)
            break
        print("YELLOW step %d on %s: [%s] cash %d day %s" % [s, main.screen, y.accessibility_name, int(Game.state.cash), str(Game.state.day)])
        y.pressed.emit()
    get_tree().quit()

func _yellow() -> Button:
    var all := []
    _buttons(main.current, all)
    for b in all.duplicate():
        if not b.is_visible_in_tree() or b.disabled: all.erase(b)
    all = all.filter(func(b): return b.custom_minimum_size.y == 62.0 and b.get_child_count() > 0)
    return all[-1] if not all.is_empty() else null

func _shot(what: String) -> void: await _snap(what)
func _process(dt: float) -> void: clock += dt
