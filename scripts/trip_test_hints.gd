extends RefCounted
# The trip test's checks of what the hints chat built (batch B6): the switches in Settings, calling a run off and dropping a load by their buttons,
# and few words during a run. Run by scripts/trip_test.gd;  --only=hints  runs just these, --only=hints_quit one of them.

var t: Node
var travel: RefCounted

func _init(test: Node) -> void:
    t = test
    travel = load("res://scripts/trip_test_travel.gd").new(test)

func run(one := "") -> String:
    for check in ["words", "messages", "switches", "quit", "drop", "road", "old", "menu", "save_up", "boss", "title"]:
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
    for l in RunMsg.LOOK:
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
    var mine: Dictionary = t._test_job(t._spots()[0], "DFW")
    mine.merge({"from": "FLG", "pay": 600.0}, true)
    var local: Dictionary = t._test_job(t._spots()[1], "DFW")
    local.from = "ABQ"
    Game.state.cargo = [mine, local]
    Game.state.cash = 500.0
    t.main.go("garage")
    await t._frames(3)
    var g: Node = t.main.current
    g._pick(local.slot)
    await t._frames(2)
    if t._buttons_named("Drop it") > 0 or t._buttons_named("Take it off") != 1: return "a load from this depot costs a fee to leave"
    g._pick(mine.slot)
    await t._frames(2)
    var bad: String = t._menu_ok("a load to drop", g.frame.sheet, g.frame.open_rect())
    if bad != "": return bad
    var fee: float = Game.drop_fee(mine)
    if fee != 60.0 or not t._press("Drop it, %s" % UI.money(fee)): return "no drop button with the fee on it (%s)" % UI.money(fee)
    await t._frames(2)
    if Game.state.cargo.size() != 2: return "one tap dropped the load"
    g._pick("")      # looking elsewhere takes it back
    g._pick(mine.slot)
    await t._frames(2)
    if t._buttons_named("Tap again") > 0: return "the drop button stays armed when you leave the page"
    t._press("Drop it")
    await t._frames(2)
    if not t._press("Tap again: drop it for %s" % UI.money(fee)): return "no second tap to drop a load"
    if Game.state.cargo.size() != 1 or float(Game.state.cash) != 500.0 - fee: return "dropping it left %d loads and $%d" % [Game.state.cargo.size(), int(Game.state.cash)]
    print("TRIP drop button: %s for a $600 load, two taps; free where it was taken on" % UI.money(fee))
    return ""

# ---------- first-time hints (note N37)
func _hint_run(depart := false) -> Node:      # an empty road, a stock car, no zombies
    Game.new_game("FLG")
    t._open_gates()
    Game.pending_run = Game.route("FLG", "ABQ")
    Game.pending_run.merge({"gas_paid": 0.0, "depart": depart}, true)
    t.main.go("run")
    await t._frames(3)
    var run: Node = t.main.current
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for kind in run.pickups.timers: run.pickups.timers[kind] = 1e9
    return run

func _wait_for(run: Node, id: String, secs := 12.0) -> bool:      # until that hint is on screen
    for i in range(int(secs * 30.0)):
        if run.hud.hints.id == id and run.hud.hints.modulate.a > 0.9: return true
        await t._frames(1)
    return false

func _gone(run: Node, secs := 8.0) -> bool:
    for i in range(int(secs * 30.0)):
        if run.hud.hints.id == "": return true
        await t._frames(1)
    return false

# Every hint on the road: it comes when its thing happens, once, under the gauges, never over a control, and a danger beats it.
func _road() -> String:
    var run: Node = await _hint_run(true)
    var h: RunHints = run.hud.hints
    await t._frames(20)
    if h.id != "": return "a hint shows while the car is still on the ramp"
    run.ramp_drive.skip()
    if not await _wait_for(run, "steer"): return "the first run does not say how to steer"
    # where it stands: right under the gauges, clear of every control and high enough to be seen
    var r: Rect2 = h.face()
    r.position += h.global_position
    var hud: RunHud = run.hud_ctl
    if r.position.y < hud.top_origin().y + 50.0 + hud.top_height() or r.end.y > hud.size.y * 0.25 or r.position.x < 0.0 or r.end.x > hud.size.x: return "the hint is at %s" % str(r)
    for at in [r.position, r.end, r.get_center()]:
        if hud.widget_at(at) != "": return "the hint covers the %s" % hud.widget_at(at)
    if t.get_tree().paused: return "a hint pauses the run"
    # a warning wins at once, and the hint comes back after it
    run._say("LOW FUEL · TAKE THIS EXIT", 1.0)
    await t._frames(2)
    if h.modulate.a > 0.0: return "a hint and a warning are on screen together"
    var up: float = h.up
    await t._frames(15)
    if h.up > up + 0.05: return "a hint's time runs out behind a warning"
    if not await _wait_for(run, "steer", 3.0): return "the hint does not come back after the warning"
    # on the gun there is no wheel: the line goes, and comes back with the wheel
    run._swap_seat()
    if not await _gone(run, 0.5) and h.id == "steer": return "the steering hint stays up on the gun"
    if Hints.seen("steer"): return "a steering hint nobody could follow counts as read"
    Hints.mark("swap")
    run._swap_seat()
    if not await _wait_for(run, "steer", 8.0): return "the steering hint does not come back with the wheel"
    # doing it ends it, and then it is seen
    run.hud_ctl.down["wheel"] = true
    for i in range(75):
        run.car_tx = run.car_x + (1.5 if run.car_x < 0.0 else -1.5)
        await t._frames(1)
    run.hud_ctl.down["wheel"] = false
    if h.id == "steer" or not Hints.seen("steer"): return "steering does not end the steering hint (%s up %.2f did %.2f turned %.2f msg %s)" % [h.id, h.up, h.did, h.turned, run.hud.msg.text]
    if not await _wait_for(run, "fire", 20.0): return "the first run does not say how to shoot (%s)" % h.id
    run.fire_held = true
    await t._frames(60)
    run.fire_held = false
    if not Hints.seen("fire") or not await _wait_for(run, "brake", 15.0): return "the first run does not say how to brake (%s, %s)" % [h.id, str(Game.state.hints)]
    run.brake = 1.0
    await t._frames(50)
    run.brake = 0.0
    if not Hints.seen("brake"): return "braking does not end the braking hint"
    if not await _wait_for(run, "push", 15.0): return "the first run does not say how to go faster (%s, %s)" % [h.id, str(Game.state.hints)]
    run.push = 1.0
    await t._frames(60)
    run.push = 0.0
    if not Hints.seen("push"): return "going faster does not end the hint about it"
    # the rest, each staged
    var stage := {
        "grab": func(run):
            run._spawn(false, "L")
            run.zs[-1].hp = 1e6      # (or his partner has shot him before anything can be said)
            run._grab(run.zs[-1], Game.CFG.small, -1.0),
        "gas": func(run): Game.state.gas = Game.tank_gal() * 0.1,
        "ammo": func(run): Game.state.ammo = 60.0,
        "raider": func(run):
            run.raiders.spawn("bike")
            run.raiders.first().tg.hp = 1e6
            for p in run.raiders.first().people: p.hp = 1e6,
        "sway": func(run): run.hud.hints.tell("sway"),
        "nitro": func(run): run._boost(),
        "swap": func(run): run._swap_seat(),
        "roadblock": func(run): run.roadblock.at_miles = run.prog + run.mi_per_sec * 9.0,
        "closed": func(run):
            var r_: Dictionary = {}
            for x in run.ramps.list:
                if r_.is_empty() and x.kind == "off" and not RunBlocks.open(x) and float(x.at) > run.exits.metre() + 260.0: r_ = x
            travel._jump(run, (float(r_.at) - 220.0) / run.ramps.mpm)}
    var basics: Array = Game.state.hints.duplicate()
    for id in stage:
        run = await _hint_run()
        h = run.hud.hints
        Game.state.hints = (basics + stage.keys()).filter(func(k): return k != id)
        run.calm = id != "roadblock"
        stage[id].call(run)
        if not await _wait_for(run, id): return "nothing explains \"%s\" the first time (%s, %s)" % [id, h.id, run.hud.msg.text]
        if id == "grab" and run.hud.msg.text != "": return "the first grab shows a hint and a warning"
        if not await _gone(run, 45.0) or not Hints.seen(id): return "the hint \"%s\" does not end (up %.1f, %s)" % [id, h.up, run.hud.msg.text]
        if run.hud.msg.text == "" and id == "grab" and run.zs.any(func(z): return z.st == "grab"):
            await t._frames(3)
            if not run.hud.msg.text.contains("SWERVE"): return "after the hint nothing says to swerve"
        var again := false
        stage[id].call(run)
        for i in range(60):
            await t._frames(1)
            again = again or h.id == id
        if again: return "the hint \"%s\" came twice" % id
    # with a trailer, an exit that can be taken, and a race
    run = await travel._set_out("FLG", "OKC", ["OKC"], 3)
    Game.state.hints = Hints.all().map(func(x): return x.id).filter(func(x): return x != "exit")
    travel._to_exit(run, 200.0)
    if not await _wait_for(run, "exit"): return "the first exit he can take has no hint"
    Game.state.cargo = [t._test_job("trailer", "OKC")]
    run = await _hint_run()
    Game.state.cargo = [t._test_job("trailer", "ABQ")]
    t.main.go("run")
    await t._frames(3)
    run = t.main.current
    run.calm = true
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    Game.state.hints = Hints.all().map(func(x): return x.id).filter(func(x): return x != "trailer")
    if not await _wait_for(run, "trailer", 16.0): return "the first trailer has no hint"
    # switched off, nothing shows
    Game.state.settings.hints = false
    Game.state.hints = []
    run = await _hint_run()
    Game.state.settings.hints = false
    await t._frames(90)
    if run.hud.hints.id != "": return "hints show although they are switched off"
    var longest := ""
    for x in Hints.all():
        var says := Hints.text(x)
        if says.length() > longest.length(): longest = says
        if says.contains("%d") or Array(says.split(" ")).size() > 10: return "the hint %s reads: %s" % [x.id, says]
        if not UiIcons.has(x.icon) and not UI.ICONS.has(x.icon) and not x.icon in ["pump", "star", "trailer", "trunk"]: return "the hint %s has no sign" % x.id
    if UI.text_width(longest, 18, "bold") > 330.0: return "too long for a phone: %s" % longest
    print("TRIP hints: %d on the road and %d in the menus; one at a time, a warning wins, once each" % [Game.CFG.hints.road.size(), Game.CFG.hints.menu.size()])
    return ""

# Saves from before the hints: with miles behind them no beginner hint shows; a new one starts with none seen; what is seen survives saving.
func _old() -> String:
    for miles in [0.0, 40.0, 5000.0]:
        var s: Dictionary = Game.state.duplicate(true)
        s.erase("hints")
        s.settings.erase("hints")
        s.stats.miles = miles
        var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
        f.store_string(JSON.stringify(s))
        f.close()
        if not Game.load_game(): return "a save from before the hints does not load"
        if not Hints.on(): return "an old save starts with the hints off"
        for id in ["steer", "brake", "fire", "grab", "gas", "ammo", "swap", "job", "parts"]:
            if Hints.seen(id) != (miles > 0.0): return "a save with %d miles %s told about \"%s\"" % [int(miles), "is still" if miles > 0.0 else "is not", id]
        if Hints.seen("closed") or Hints.seen("mine") or Hints.seen("push"): return "a hint for something new is counted as seen"
        if Hints.seen("raider") != (miles > 300.0): return "at %d miles raiders are%s known" % [int(miles), "" if miles < 300.0 else " not"]
    Hints.mark("closed")
    Game.save_game()
    Game.load_game()
    if not Hints.seen("closed"): return "a hint that was seen is forgotten by the save"
    t.main.go("garage")
    await t._frames(3)
    t.main.current._pick("settings")
    await t._frames(2)
    if not t._press("Hints") or Hints.on(): return "Settings cannot switch the hints off"
    await t._frames(2)
    if not t._press("Show them again") or not Game.state.hints.is_empty() or not Hints.on(): return "Settings cannot show the hints again"
    print("TRIP old saves: 40 miles and no beginner hint; Settings switches hints off and shows them again")
    return ""

# In the menus: a line on top of the drawer, one a page, gone the next time.
func _menu() -> String:
    var strips := func() -> Array: return t.main.current.get("sheet").get_children().filter(func(c): return c is Hints.Line and not c.is_queued_for_deletion())
    Game.new_game("FLG")
    t.main.go("garage")
    await t._frames(3)
    if strips.call().size() != 1 or strips.call()[0].h.id != "job": return "a new player's first page has no hint"
    t.main.current.refresh()
    if strips.call().size() != 1: return "the hint does not stay up while the page does"
    t.main.current.open_tab("service")
    await t._frames(2)
    if strips.call().size() != 0: return "a full car gets a hint on Service"
    t.main.current.open_tab("jobs")
    await t._frames(2)
    if strips.call().size() != 0: return "a menu hint came twice"
    Game.state.health = 30.0
    t.main.current.open_tab("service")
    await t._frames(2)
    if strips.call().size() != 1 or strips.call()[0].h.id != "health": return "a hurt car's first visit to Service explains nothing"
    var bad: String = t._menu_ok("service", t.main.current.frame.sheet, t.main.current.frame.open_rect())
    if bad != "": return bad
    t.main.go("map")
    await t._frames(4)
    if strips.call().size() != 1 or strips.call()[0].h.id != "map": return "the empty map explains nothing"
    print("TRIP menu hints: one a page, once")
    return ""

# ---------- saving up for a part (note N36)
func _save_up() -> String:
    var arrive := func(cash: float) -> RunSummary:
        var d = load("res://scripts/trip_test_depot.gd").new(t)
        Game.state.at = "FLG"
        Game.state.cash = cash
        return await d._end("arrive")
    var meters := func() -> int: return t._buttons_named("Saving for the")
    Game.new_game("ABQ")
    t._open_gates()
    if not Savings.pin().is_empty(): return "a new game has something pinned"
    # a tier behind two others: all three count
    var it := {"slot": "plate", "i": 3}
    var parts: Array = Game.CFG.slots.plate.parts
    var all: float = float(parts[1].cost) + float(parts[2].cost) + float(parts[3].cost)
    if Savings.cost(it) != all: return "tier 3 plating costs %s with what comes before it, not %s" % [UI.money(Savings.cost(it)), UI.money(all)]
    Game.state.cash = 400.0
    t.main.go("garage", {"tab": "custom"})
    await t._frames(3)
    if meters.call() != 0: return "a bar shows with nothing pinned"
    t.main.current._open_part("armor", "plate", 3)
    await t._frames(2)
    if not t._press("Save up for the %s" % GarageParts.short("plate", 3)): return "a locked part has no pin"
    await t._frames(2)
    if not Savings.on(it): return "the pin does not stick"
    var bad: String = t._menu_ok("a pinned part", t.main.current.frame.sheet, t.main.current.frame.open_rect())
    if bad != "": return bad
    Game.load_game()
    if not Savings.on(it): return "the pin is not in the save"
    t.main.current._pick("")
    await t._frames(2)
    if meters.call() != 1 or absf(Savings.share() - 400.0 / all) > 0.01 or Savings.ready(): return "Customize shows no bar, or a wrong one (%.2f)" % Savings.share()
    t.main.current._open_part("gun", "gun", 1)      # one at a time
    await t._frames(2)
    t._press("Save up for the %s" % GarageParts.short("gun", 1))
    if Savings.on(it) or not Savings.on({"slot": "gun", "i": 1}): return "a second pin does not take the place of the first"
    await t._frames(2)
    if not t._press("Stop saving for the") or not Savings.pin().is_empty(): return "the pin does not come off"
    # the arrival board: the bar while it is too dear, the tag names it first when it can be paid, never the main button
    Savings.toggle({"slot": "gun", "i": 1})
    var s: RunSummary = await arrive.call(100.0)
    if meters.call() != 1: return "the arrival board has no bar"
    Savings.toggle({"slot": "gun", "i": 1})
    Savings.toggle({"slot": "gun", "i": 1})
    s = await arrive.call(5000.0)
    var tag := Depot.afford()
    if tag.get("slot", "") != "gun" or int(tag.i) != 1 or t._buttons_named("You can buy the %s" % GarageParts.short("gun", 1)) != 1: return "the tag does not name the pinned part first: %s" % str(tag)
    if not Savings.ready(): return "the bar is not full with $5,000"
    var big: Array = t._all_buttons(t.main.current, []).filter(func(b): return b.custom_minimum_size.y == 62.0)
    if big.size() != 1 or not big[0].accessibility_name.begins_with("Service"): return "with a part pinned Service is not the main button"
    if not t._press("You can buy the"): return "the tag does nothing"
    await t._frames(4)
    if t.main.screen != "garage" or t.main.current._open_slot("gun") != "gun" or t.main.current._picked("gun") != 1: return "the tag does not open the pinned part"
    Game.buy_part("gun", 1)
    if not Savings.pin().is_empty(): return "buying the part leaves the pin on"
    # exclusives: a part of this region, a paint of another
    var id: String = Game.regions.sells(Game.state.at, "part")
    if Game.fits_car("part", id):
        Savings.toggle({"extra": "part", "id": id})
        if Savings.cost(Savings.pin()) != float(Game.extra_def("part", id).cost) or Savings.opens().get("extra", "") != id: return "an exclusive part cannot be saved for"
        Game.buy_extra("part", id)
        if not Savings.pin().is_empty(): return "buying an exclusive leaves the pin on"
    var far := ""
    for p in Game.CFG.paints:
        if p.has("cost") and Game.extra_state("paint", String(p.name)) == "elsewhere": far = String(p.name)
    Savings.toggle({"extra": "paint", "id": far})
    if not Savings.on({"extra": "paint", "id": far}) or not Savings.afford(99999.0).is_empty(): return "a paint of another region: %s" % str(Savings.pin())
    s = await arrive.call(9000.0)
    if meters.call() != 1: return "no bar for a paint of another region"
    # old and broken saves
    for was in [null, {}, [], "gun", {"slot": "wings", "i": 2}, {"slot": "gun", "i": 9}, {"slot": "gun", "i": 1}, {"extra": "paint", "id": "No such"}, {"extra": "part", "id": id}]:
        var d: Dictionary = Game.state.duplicate(true)
        if was == null: d.erase("pin")
        else: d.pin = was
        var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
        f.store_string(JSON.stringify(d))
        f.close()
        if not Game.load_game() or Game.state.at != d.at or not Savings.pin().is_empty(): return "a save with the pin %s loads as %s" % [str(was), str(Game.state.get("pin"))]
    print("TRIP saving up: earlier tiers count, one pin, first on the tag, off when bought; old saves have none")
    return ""

# ---------- the boss checklist (note N38)
func _boss() -> String:
    load("res://scripts/trip_test_boss.gd").new(t)._shut_all()
    var fit := func(parts: Dictionary):
        Game.new_game("DEN")
        for slot in parts:
            for i in range(1, int(parts[slot]) + 1):
                Game.state.owned[slot].append(i)
                Game.state.fit[slot] = i
    var comforts := {"engine": 3, "boost": 3, "trans": 3, "wheels": 2, "tank": 2, "handgun": 1, "gloves": 1, "shades": 1, "win": 3}
    fit.call({})
    var first := {}
    for region in Game.regions.guarded():
        if BossReady.chance(region) != 0: return "a stock car is not \"not ready\" for %s" % region
        var buys: Array = BossReady.buys(region)
        if buys.size() != 3 or buys.any(func(b): return not b.gid in ["gun", "armor"]): return "the checklist for %s: %s" % [region, str(buys.map(func(b): return b.name))]
        first[region] = buys[0].name
        if BossReady.share(region) > 0.01: return "a stock car's bar is not empty"
    var before := BossReady.odds("heartland")
    fit.call(comforts)
    if BossReady.odds("heartland") > before or BossReady.chance("heartland") != 0: return "rims, engine and boost make the car look ready for a boss"
    # following the checklist gets the car ready, step by step
    fit.call({})
    var steps := 0
    var spent := 0.0
    while BossReady.chance("heartland") < 2 and steps < 20:
        var b: Dictionary = BossReady.buys("heartland")[0]
        var was := BossReady.odds("heartland")
        Game.state.owned[b.slot].append(int(b.i))
        Game.state.fit[b.slot] = int(b.i)
        if BossReady.odds("heartland") <= was: return "buying the %s does not move the bar" % b.name
        steps += 1
        spent += b.cost
    if steps >= 20: return "the checklist never gets the car ready"
    if BossReady.share("heartland") < 1.0: return "a ready car's bar is not full"
    # the card: a bar, three tiles, and each opens its part
    fit.call({})
    Game.state.cash = 5000.0
    t.main.go("map")
    await t._frames(4)
    var m: Node = t.main.current
    var town: String = Game.towns.keys().filter(func(id): return Game.towns[id].depot and Game.held_by(id) == "heartland")[0]
    m._select(town, false)
    await t._frames(3)
    var buys: Array = BossReady.buys("heartland")
    for b in buys:
        if t._buttons_named("%s, %s" % [b.name, UI.money(b.cost)]) != 1: return "the boss's card does not show the %s" % b.name
    var bad: String = t._menu_ok("a boss's card", m.sheet, m.frame.open_rect())
    if bad != "": return bad
    if not t._press("%s, %s" % [buys[0].name, UI.money(buys[0].cost)]): return "a tile on the boss's card does nothing"
    await t._frames(4)
    if t.main.screen != "garage" or t.main.current._open_slot(buys[0].gid) != buys[0].slot or t.main.current._picked(buys[0].slot) != int(buys[0].i): return "the tile does not open its part"
    print("TRIP boss checklist: %s; ready for danger 3 after %d buys, %s" % [str(first), steps, UI.money(spent)])
    return ""

# ---------- the title screen
func _title() -> String:
    for new_ in [true, false]:
        Game.new_game("ABQ")
        if not new_:
            Game.state.runs = 3
            Game.state.owned.engine = [0, 1, 2]      # owned, not fitted
            Game.state.owned.plate = [0, 1, 2]
            Game.state.fit.plate = 1
            Game.state.dmg.hood = 1.0
        var state: String = JSON.stringify(Game.state)
        var t0 := Time.get_ticks_msec()
        t.main.go("title")
        var title: TitleScreen = t.main.current
        if t._buttons_named("Start" if new_ else "Jump back in") != 1: return "the title has no %s button" % ("Start" if new_ else "Jump back in")
        if title.opened - t0 > 2000: return "the title took %d ms" % (title.opened - t0)
        await t._frames(60)
        if title.drive == null or not title.drive.is_inside_tree(): return "no car behind the title"
        var l: Dictionary = title.drive.rig.look
        if int(l.engine) != (1 if new_ else 3) or int(l.plate) != (0 if new_ else 2) or int(l.front) != 0: return "the title does not show the best parts owned: %s" % l
        if not title.drive.rig.whole.has("hood"): return "the title shows a broken car"
        if not title.drive.zs.is_empty() or title.drive.raiders.busy(): return "somebody is on the road behind the title"
        await t._frames(120)
        if JSON.stringify(Game.state) != state: return "the title changes the save"
        if t._all_buttons(title, []).filter(func(b): return b.custom_minimum_size.y == 62.0).size() != 1: return "the title does not have one yellow button"
        if not t._press("Settings"): return "the title has no Settings"
        await t._frames(2)
        if t._buttons_named("Sound") != 1 or t._buttons_named("Jump back in") + t._buttons_named("Start,") != 0: return "Settings do not open on the title"
        if t._small_text(title.box) != "" or title.box.get_global_rect().position.y < 60.0: return "Settings do not fit on the title"
        t._press("Done")
        await t._frames(2)
        if not t._press("Start" if new_ else "Jump back in"): return "the title's button is gone after Settings"
        await t._frames(3)
        if t.main.screen != "garage" or not Game.pending_run.is_empty() and Game.pending_run.has("calm"): return "one tap does not lead to the garage"
    var main_: String = FileAccess.get_file_as_string("res://scripts/main.gd")
    for s in ["--screen", "--trip-test", "--shot"]:
        if not main_.contains("\"%s\"" % s): return "%s does not skip the title" % s
    print("TRIP title: Start or Jump back in, the car at its best, one tap to the garage, the save untouched")
    return ""

# ---------- what the run says (note N45): never more than three, the newest at the bottom, each gone after its time, the same thing counted, dangers first,
# and in every camera clear of the gauges, the bars, the hints, the raider badges, the exit card and the controls
func _messages() -> String:
    var run: Node = await _hint_run()
    Game.state.settings.hints = false
    await t._frames(20)
    var M: RunMsg = run.hud.msg
    var C: Dictionary = Game.CFG.messages
    M.clear()
    # three at most, in order
    for i in range(6):
        run._say("%s TORN OFF" % "ABCDEF"[i], 2.0)
        await t._frames(3)
        if M.lines.size() > int(C.most): return "%d messages at once" % M.lines.size()
        if M.lines[-1].text != "%s TORN OFF" % "ABCDEF"[i]: return "the newest is not the last"
    await t._frames(20)
    if M.lines.map(func(m): return m.text) != ["D TORN OFF", "E TORN OFF", "F TORN OFF"]: return "left after six: %s" % M.text
    for i in range(1, M.lines.size()):
        if M._spot(M.lines[i]).position.y < M._spot(M.lines[i - 1]).end.y - 1.0: return "a newer one is not below the older one"
        if M._px(M.lines[-1]) <= M._px(M.lines[0]): return "the newest is no bigger than the older ones"
    # each has its time, in seconds: the same at 30 and at 120 frames a second
    for fps in [30.0, 120.0]:
        for what in [["HOOD TORN OFF", 2.0, float(C.stay)], ["TANK FULL", 3.0, 3.0], ["LOW GAS", 2.0, float(C.stay) + float(C.danger_more)], ["3", 0.6, 0.6]]:
            M.clear()
            M.say(what[0], what[1])
            var secs := 0.0
            while not M.lines.is_empty() and secs < 20.0:
                M.tick(1.0 / fps)
                secs += 1.0 / fps
            if absf(secs - float(what[2]) - float(C.fade)) > 0.08: return "\"%s\" of %.1f s is gone after %.2f at %d frames a second" % [what[0], what[1], secs, int(fps)]
    # coming in, no two lie on each other
    M.clear()
    for w in ["A TORN OFF", "B TORN OFF", "C TORN OFF", "D TORN OFF"]:
        M.say(w, 2.0)
        for i in range(5):
            M.tick(1.0 / 60.0)
            for k in range(1, M.lines.size()):
                if M._spot(M.lines[k]).position.y < M._spot(M.lines[k - 1]).end.y - 2.0: return "%s slides over %s" % [M.lines[k].text, M.lines[k - 1].text]
    # the same twice is one line that counts, and it is the newest again
    M.clear()
    for w in ["HOOD TORN OFF", "AMMO +20", "HOOD TORN OFF", "HOOD TORN OFF"]: M.say(w, 2.0)
    if M.lines.size() != 2 or M.lines[-1].n != 3 or not M._says(M.lines[-1]).ends_with("x3"): return "the same thing three times is %s" % str(M.lines.map(func(m): return M._says(m)))
    # one that goes on is one line without a count, and gone soon after it ends
    M.clear()
    for i in range(60):
        M.say("SWERVE HARD", 0.0)
        M.tick(1.0 / 60.0)
    if M.lines.size() != 1 or M.lines[0].n != 1: return "a danger that goes on is said %d times" % M.lines[0].n
    for i in range(60): M.tick(1.0 / 60.0)
    if not M.lines.is_empty(): return "SWERVE stays when nothing hangs on any more"
    # a load going down is one line with the newest number; a count is one line
    for w in ["MEDICINE CRATE 75%", "MEDICINE CRATE 50%"]: M.say(w, 2.2)
    if M.lines.size() != 1 or not M.text.contains("50"): return "a load's condition: %s" % M.text
    M.clear()
    for w in ["3", "2", "1"]: M.say(w, 0.6)
    if M.text != "1": return "a count reads %s" % M.text
    # a danger is not pushed out by anything else, and says so to the hints
    M.clear()
    M.say("LOW GAS", 3.0)
    for i in range(5): M.say("%s TORN OFF" % "ABCDE"[i], 2.0)
    if not M.text.contains("LOW GAS") or M.dangers() != ["pump"]: return "news pushes a danger out: %s" % M.text
    # where they stand, in every camera, with a notch and without, with a bar, a hint and the badges up
    var kept: Vector2 = UI.pretend_edges
    for edges in [Vector2.ZERO, Vector2(55, 30)]:
        UI.pretend_edges = edges
        for v in range(Game.cams().size() + 1):
            run = await _hint_run()
            Game.state.settings.hints = false
            M = run.hud.msg
            var gun: bool = v == Game.cams().size()
            run.cam_view = 0 if gun else v
            if gun: run._swap_seat()
            await t._frames(40)
            run.hud.race.text = "900 m TO GO · 40 m AHEAD"
            for i in range(3): M.say(["FIRE BOTTLE AHEAD · CHANGE LANES", "LOW FUEL · TAKE THIS EXIT", "MEDICINE CRATE 50%"][i], 9.0)
            var h: RunHints = run.hud.hints
            h.set_process(false)      # one that stays up
            h.id = "trailer"
            h.put(Hints.def("trailer"))
            h.modulate.a = 1.0
            await t._frames(3)
            h._place()
            for i in range(20): M.tick(0.05)
            var r := M.area()
            var name_ := "gunner" if gun else String(Game.cams()[v].name)
            var hud: RunHud = run.hud_ctl
            var clear := {"the gauges": Rect2(0, 0, hud.size.x, hud.top_origin().y + 50.0 + hud.top_height()), "the bar": run.hud.race.get_global_rect(), "the hint": Rect2(h.global_position + h.face().position, h.face().size),
                "the wheel": Rect2(hud._c_wheel() - Vector2(77, 77), Vector2(154, 154)), "a badge on the left": Rect2(0, hud.size.y * 0.33 - 34.0, 47, hud.size.y * 0.35),
                "a badge on the right": Rect2(hud.size.x - 47.0, hud.size.y * 0.33 - 34.0, 47, hud.size.y * 0.35), "the seat button": Rect2(hud._c_swap() - Vector2(26, 26), Vector2(52, 52))}
            for what in clear:
                if r.intersects(clear[what]): return "%s camera%s: the messages %s lie on %s %s" % [name_, " with a notch" if edges.x > 0 else "", r, what, clear[what]]
            if M.lines.size() < 2: return "%s camera: room for only %d" % [name_, M.lines.size()]
            if C.views["gun" if gun else name_].has("low") and r.end.y > hud.size.y * 0.33 + 1.0 and r.position.y < hud.size.y * 0.55: return "%s camera: the messages hang down to %d, over the road" % [name_, int(r.end.y)]
    UI.pretend_edges = kept
    print("TRIP messages: never more than three, newest last, gone after their time at 30 and 120 frames a second, doubles counted, clear of everything in 5 cameras and the gunner's")
    return ""
