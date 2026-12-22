extends RefCounted
# The trip test's checks of what the hints chat built (batch B6): the switches in Settings, calling a run off and dropping a load by their buttons,
# and few words during a run. Run by scripts/trip_test.gd;  --only=hints  runs just these, --only=hints_quit one of them.

var t: Node
var travel: RefCounted

func _init(test: Node) -> void:
    t = test
    travel = load("res://scripts/trip_test_travel.gd").new(test)

func run(one := "") -> String:
    for check in ["words", "switches", "quit", "drop"]:
        if one != "" and one != check: continue
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call("_" + check)
        SettingsSheet.pretend_phone = false
        Game.state = before
        Game.gates_changed()
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _sources() -> Array: return Array(DirAccess.get_files_at("res://scripts")).filter(func(f): return f.ends_with(".gd") and not f.begins_with("trip_test"))

# Everything a run can say, read from the scripts: a few words a line, each with a sign that exists.
func _words() -> String:
    var said := []
    var find := RegEx.create_from_string("(?:_say|\\bsay|once|_land|_rear_hit)\\([^\\n]*")
    var quoted := RegEx.create_from_string("\"([^\"]*)\"")
    for f in _sources():
        for m in find.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
            for q in quoted.search_all(m.get_string()):
                var text := q.get_string(1).c_unescape()
                if text != text.to_upper() or text.to_lower() == text: continue      # (a key, not something to read)
                for line in text.split("\n"):
                    var n := Array(line.replace("·", " ").split(" ", false)).size()
                    if n > 6: return "%s says %d words at once: %s" % [f, n, line]
                said.append(text)
    if said.size() < 60: return "only %d messages were found in the scripts" % said.size()
    for l in RunMsg.LOOK + RunMsg.DO:
        if not UiIcons.has(l[1]) and not UI.ICONS.has(l[1]) and not l[1] in ["pump", "check", "cross", "star", "trailer", "trunk"]: return "no such sign: %s" % l[1]
    if RunMsg.look("LOW FUEL · TAKE THIS EXIT").tone != "danger" or RunMsg.look("AMMO +103").tone != "good" or RunMsg.look("SOMETHING NEW").tone != "danger": return "a message has the wrong colour"
    print("TRIP words: %d messages in a run, none over 6 words a line" % said.size())
    return ""

func _switches() -> String:
    for phone in [false, true]:
        SettingsSheet.pretend_phone = phone
        t.main.go("garage")
        await t._frames(3)
        t.main.current._pick("settings")
        await t._frames(2)
        if (t._buttons_named("Vibration") > 0) != phone: return "the vibration switch shows %s" % ("nowhere" if phone else "on a computer")
        for s in [["Shake" if phone else "Camera shake", "shake"]] + ([["Vibration", "vibrate"]] if phone else []):
            for want in [false, true]:
                if not t._press(s[0]) or Game.state.settings[s[1]] != want: return "the %s switch does not go %s" % [s[0].to_lower(), "on" if want else "off"]
                await t._frames(2)
                Game.load_game()
                if Game.state.settings[s[1]] != want: return "the %s switch is not saved" % s[0].to_lower()
        var bad: String = t._menu_ok("settings", t.main.current.frame.sheet, t.main.current.frame.open_rect())
        if bad != "": return bad
    print("TRIP switches: camera shake, and vibration on a phone only, saved")
    return ""

# From the pause menu: the fee on the button, one tap only arms it, the second calls the tow truck. Greyed out on a ramp.
func _quit() -> String:
    var run: Node = await travel._set_out("FLG", "OKC", ["OKC"], 3, true)
    run._pause()
    await t._frames(2)
    if t._press("Quit this run"): return "the quit button is alive on the on-ramp"
    run._resume()
    run.ramp_drive.skip()
    await t._frames(3)
    travel._jump(run, 420.0)
    run._pause()
    await t._frames(2)
    if not t._press("Quit this run, %s" % UI.money(Game.tow_fee())): return "the pause menu has no quit button with the fee on it"
    if run.over != "" or not t.get_tree().paused: return "one tap called the run off"
    if not t._press("Tap again: towed to Albuquerque"): return "the second tap does not say where the car is towed"
    if run.over != "quit" or t.get_tree().paused: return "two taps did not call the run off"
    var sum: Dictionary = await travel._arrive(run)
    if sum.get("kind", "") != "quit" or Game.state.at != "ABQ" or Game.state.cargo.size() != 1: return "quitting ended %s in %s" % [sum.get("kind", ""), Game.state.at]
    run = await travel._set_out("FLG", "OKC", ["OKC"], 3, true)      # changed your mind
    run.ramp_drive.skip()
    await t._frames(3)
    run._pause()
    await t._frames(2)
    t._press("Quit this run")
    if not t._press("Back to the road") or run.over != "" or t.get_tree().paused: return "the way back to the road is gone after one tap on quit"
    print("TRIP quit button: %s on it, two taps, not on a ramp" % UI.money(Game.tow_fee()))
    return ""

func _drop() -> String:
    Game.new_game("ABQ")
    var mine: Dictionary = t._test_job("trunk", "DFW")
    mine.merge({"from": "FLG", "pay": 600.0}, true)
    var local: Dictionary = t._test_job("seat", "DFW")
    local.from = "ABQ"
    Game.state.cargo = [mine, local]
    Game.state.cash = 500.0
    t.main.go("garage")
    await t._frames(3)
    var g: Node = t.main.current
    g._pick("seat")
    await t._frames(2)
    if t._buttons_named("Drop it") > 0 or t._buttons_named("Take it off") != 1: return "a load from this depot costs a fee to leave"
    g._pick("trunk")
    await t._frames(2)
    var bad: String = t._menu_ok("a load to drop", g.frame.sheet, g.frame.open_rect())
    if bad != "": return bad
    var fee: float = Game.drop_fee(mine)
    if fee != 60.0 or not t._press("Drop it, %s" % UI.money(fee)): return "no drop button with the fee on it (%s)" % UI.money(fee)
    await t._frames(2)
    if Game.state.cargo.size() != 2: return "one tap dropped the load"
    g._pick("")      # looking elsewhere takes it back
    g._pick("trunk")
    await t._frames(2)
    if t._buttons_named("Tap again") > 0: return "the drop button stays armed when you leave the page"
    t._press("Drop it")
    await t._frames(2)
    if not t._press("Tap again: drop it for %s" % UI.money(fee)): return "no second tap to drop a load"
    if Game.state.cargo.size() != 1 or float(Game.state.cash) != 500.0 - fee: return "dropping it left %d loads and $%d" % [Game.state.cargo.size(), int(Game.state.cash)]
    print("TRIP drop button: %s for a $600 load, two taps; free where it was taken on" % UI.money(fee))
    return ""
