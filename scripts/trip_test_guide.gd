extends RefCounted
# The trip test's check of the guided start (note N51, scripts/guide.gd, scripts/run_guide.gd): who gets it, its load, every step in the menus and on the road,
# the first upgrade, Skip and closing the app at every step, and runs that end badly.   -- --trip-test --only=guide   or one stage:  --only=guide_road

var t: Node      # trip_test.gd
var depot: RefCounted

func _init(test: Node) -> void:
    t = test
    depot = load("res://scripts/trip_test_depot.gd").new(test)

func run(one := "") -> String:
    if Array(OS.get_cmdline_user_args()).any(func(q): return q.begins_with("--drive=") and q != "--drive=test"): return ""      # (a new player always starts in the first car)
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["who", "board", "menus", "road", "idle", "money", "skip", "closed", "ends"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        UI.pretend_edges = Vector2(-1, -1)
        SettingsSheet.pretend_phone = false
        Guide.just_done = false
        if error != "": return "guide, %s: %s" % [check, error]
    Game.state = before
    Game.gates_changed()
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _player(sd := 9800) -> void:
    seed(sd)
    Game.new_game("FLG", false, true)

func _all(n: Node, what: Callable, out: Array) -> Array:
    if what.call(n) and (not n is CanvasItem or n.is_visible_in_tree()) and not n.is_queued_for_deletion(): out.append(n)
    for c in n.get_children(): _all(c, what, out)
    return out

func _cards() -> Array: return _all(t.main.current, func(n): return n is GuideCard, [])
func _rings() -> Array: return _all(t.main.current, func(n): return n is GuideCard.Ring, [])
func _hints() -> Array: return _all(t.main.current, func(n): return n is Hints.Line and not n is RunHints and n.h.get("id", "") != "guide", [])
func _skips() -> Array: return _all(t.main.current, func(n): return n is Button and n.accessibility_name == "Skip the guide", [])
func _go_name() -> String:
    var b: Button = depot._main_button()
    return b.accessibility_name if b else "(none)"

# What one menu step has to look like: one card with its point on the yellow button, Skip in its place, no hint, nothing cut off or covered.
func _step(what: String, yellow: String, open: Rect2, sheet: Control) -> String:
    var cards := _cards()
    if cards.size() != 1: return "%s: %d cards" % [what, cards.size()]
    if not _hints().is_empty(): return "%s: a hint and a step at once" % what
    if not _go_name().to_lower().begins_with(yellow.to_lower()): return "%s: the next step is \"%s\"" % [what, _go_name()]
    var b: Button = depot._main_button()
    if cards[0].get_index() != b.get_index() - 1 or cards[0].get_parent() != b.get_parent() or _rings().is_empty() or _rings()[0].get_parent() != b: return "%s: the card does not point at the button" % what
    if cards[0]._fs(cards[0].says, GuideCard.LINE, "heavy") < 15 or (cards[0].more != "" and cards[0]._fs(cards[0].more, 17, "bold") < 14): return "%s: too long to read: %s" % [what, cards[0].says]
    var bad: String = t._menu_ok(what, sheet, open)
    if bad != "": return bad
    if _skips().size() != 1: return "%s: %d Skip buttons" % [what, _skips().size()]
    var r: Rect2 = _skips()[0].get_global_rect()
    var want := GuideCard.skip_rect(t.main.current.get_viewport().get_visible_rect().size, UI.safe_edges(b).x)
    if not r.is_equal_approx(want) or r.size.x < 44.0 or r.size.y < 44.0: return "%s: Skip is at %s, not at %s" % [what, str(r), str(want)]
    for o in t._all_buttons(t.main.current, []):
        if o != _skips()[0] and o.get_global_rect().intersects(r.grow(-1.0)): return "%s: Skip lies on \"%s\"" % [what, o.text + o.accessibility_name]
    return ""

# ---------- a new player and nobody else
func _who() -> String:
    _player()
    if Guide.now() != "first": return "a new player does not get it"
    Game.new_game("FLG")
    if Guide.now() != "": return "a test's own game gets it"
    # the test ride and the phone view (tools/playtest/phone_view.sh) start like this and open the garage: no guide, nothing loaded for them
    t.main.go("garage")
    await t._frames(4)
    if AutoPick.on() or not Game.state.cargo.is_empty() or not _cards().is_empty(): return "a test's own game is loaded by auto-pick"
    for path in ["res://phone_test/ride.gd", "res://tools/playtest/phone_view.gd"]:
        if not FileAccess.file_exists(path): continue      # (neither is in the released game)
        for line in FileAccess.get_file_as_string(path).split("\n"):
            if line.contains("new_game(") and line.contains("true"): return "%s starts a player's game: %s" % [path, line.strip_edges()]
    # three older saves: the first one ever kept, one from last week, one with a broken field
    for kind in ["old", "week", "broken"]:
        Game.new_game("FLG")
        Game.state.runs = 0 if kind == "old" else 12
        Game.state.stats.miles = 0.0 if kind == "old" else 3000.0
        Game.state.erase("guide")
        if kind == "old": for k in ["auto", "hints", "pin"]: Game.state.erase(k)
        if kind == "broken": Game.state.guide = "nonsense"
        Game.save_game()
        if not Game.load_game(): return "the %s save does not load" % kind
        for at in [["garage", {"tab": "jobs"}], ["garage", {"tab": "service"}], ["garage", {"tab": "custom"}], ["map", {}]]:
            t.main.go(at[0], at[1])
            await t._frames(4)
            if Guide.now() != "" or not _cards().is_empty() or not _skips().is_empty() or not _rings().is_empty(): return "the %s save meets the guide on %s" % [kind, str(at)]
        Game.pending_run = Game.route("FLG", "PHX")
        t.main.go("run")
        await t._frames(3)
        if t.main.current.guide.on: return "the %s save gets a guided run" % kind
    # Start over in Settings
    t.main.go("garage")
    await t._frames(3)
    t.main.current._pick("settings")
    await t._frames(2)
    t._press("Start over")
    await t._frames(32)
    t._press("Tap again")
    await t._frames(4)
    if Guide.now() != "first" or t.main.screen != "garage" or _cards().size() != 1: return "Start over does not show it again"
    print("TRIP guide: a new player and Start over get it, three older saves and the tests do not")
    return ""

# The load is always there, for the town with no depot on the way, at the pay of any short job.
func _board() -> String:
    var added := 0
    var C: Dictionary = Game.CFG.early.short
    for i in range(80):
        seed(9900 + i)
        Game.new_game("FLG")
        var had: bool = Game.state.board.any(func(j): return j.dest == "PHX" and Early.easy(j))
        _player(9900 + i)
        if Guide.target() != "PHX": return "the first trip goes to %s" % Guide.target()
        var got := Guide.loads()
        if got.is_empty() or got.any(func(j): return j.dest != "PHX" or not Early.easy(j)): return "board %d has no load for Phoenix" % i
        if AutoPick.picks() != got: return "auto-pick takes something else"
        if had: continue
        added += 1
        var j: Dictionary = Game.state.board[-1]
        var plain := Game.job_pay("trunk", "FLG", "PHX", 140.0) * float(C.pay)
        if float(j.pay) > plain * float(C.swing[1]) + 5.0 or float(j.pay) < plain * float(C.swing[0]) - 5.0: return "the load for Phoenix pays $%d, a short job pays about $%d" % [int(j.pay), int(plain)]
        if Game.state.board.any(func(o): return o.long and float(o.pay) < float(j.pay)): return "it pays more than the long haul"
    if float(Game.state.cash) != float(Game.CFG.start_cash): return "a new player starts with $%d" % int(Game.state.cash)
    print("TRIP guide's load: on all of 80 new boards, put there on %d of them, at normal pay" % added)
    return ""

# ---------- the steps between runs, with and without an iPhone's cutout
func _menus() -> String:
    for edges in [Vector2(-1, -1), Vector2(55, 30)]:
        UI.pretend_edges = edges
        _player()
        t.main.go("garage")
        await t._frames(4)
        var g: Node = t.main.current
        if Game.state.cargo.is_empty() or Game.state.cargo.any(func(j): return j.dest != "PHX"): return "the car is loaded with %s" % str(Game.state.cargo.map(func(j): return j.dest))
        var bad := _step("jobs", "Open the map", g.frame.open_rect(), g.sheet)
        if bad != "": return bad
        if not Hints.seen("auto") or not Hints.seen("job"): return "what it says on Jobs will be said again by a hint"
        g._place_tags()      # the placards keep clear of Skip from every side
        for k in range(24):
            g.goal.yaw = TAU * k / 24.0
            g._place_camera(1.0)
            g._place_tags()
            for id in g.pins: if Rect2(g.pins[id].position, g.pins[id].size).intersects(_skips()[0].get_global_rect()): return "a placard lies under Skip"
        g.open_tab("service")
        await t._frames(2)
        if not _cards().is_empty() or _rings().size() != 1: return "on another tab it should only point back at Jobs"
        g.open_tab("jobs")
        await t._frames(2)
        t._press("Open the map")
        await t._frames(6)
        var m: Node = t.main.current
        bad = _step("map", "Drive to Phoenix", m.frame.open_rect(), m.sheet)
        if bad != "": return bad
        m._select("LAS")      # looking at another depot is allowed, and the way back is there
        await t._frames(5)
        if not _hints().is_empty(): return "a hint on the map during the guide"
        m._select("PHX")
        await t._frames(5)
        t._press("Drive to")
        await t._frames(4)
        if t.main.screen != "run": return "Drive brings up something else first"
        var run: Node = t.main.current
        if not run.guide.on or run.race.at_miles >= 0.0 or run.roadblock.at_miles >= 0.0 or not run.raiders.plan.is_empty(): return "the guided run has an event on it"
        # home again
        Game.state.merge({"health": 80.0, "ammo": 600.0}, true)
        run.ramp_drive.skip()
        run.prog = run.miles
        run.over = "arrive"
        run._summary()
        await t._frames(4)
        var s: RunSummary = null
        for c in run.hud.mid.get_parent().get_children(): if c is RunSummary: s = c
        if Guide.now() != "after": return "after the run it is at \"%s\"" % Guide.now()
        bad = _step("after the run", "Service", Rect2(0, 0, 390, 300), s.frame.sheet)
        if bad != "": return bad
        var room: float = t.get_viewport().get_visible_rect().size.y
        if s.frame.col.get_combined_minimum_size().y > room: return "the board after the run does not fit (%d of %d)" % [int(s.frame.col.get_combined_minimum_size().y), int(room)]
        t._press("Service")
        await t._frames(4)
        g = t.main.current
        bad = _step("service", "Fix, fuel and reload", g.frame.open_rect(), g.sheet)
        if bad != "": return bad
        t._press("Fix, fuel and reload")
        await t._frames(3)
        bad = _step("service paid", "Upgrade the car", g.frame.open_rect(), g.sheet)
        if bad != "": return bad
        t._press("Upgrade the car")
        await t._frames(3)
        bad = _step("the upgrade", "Buy and fit it", g.frame.open_rect(), g.sheet)
        if bad != "": return bad
        if Guide.now() != "buy" or t._buttons_named("Rebuilt 440") != 1 or t._buttons_named("Rebuilt .30") != 1: return "it does not offer the next engine and the next gun"
        t._press("Rebuilt .30")
        await t._frames(2)
        var cash: float = Game.state.cash
        t._press("Buy and fit it")
        await t._frames(3)
        if not Game.owns("gun", 1) or Game.owns("engine", 1) or float(Game.state.cash) != cash - 350.0: return "buying the gun left $%d of $%d" % [int(Game.state.cash), int(cash)]
        if Guide.now() != "" or not _cards().is_empty() or not _skips().is_empty() or not _rings().is_empty(): return "it is not gone after the first upgrade"
        if g.guide_says == "" or not _hints().is_empty(): return "it does not say that it is done"
        bad = t._menu_ok("done", g.sheet, g.frame.open_rect())
        if bad != "": return bad
        g.open_tab("jobs")
        await t._frames(2)
        g.open_tab("custom")
        await t._frames(2)
        if g.guide_says != "": return "the last line comes twice"
    print("TRIP guide's menus: Jobs, map, after the run, Service, the upgrade: one card on the one yellow button, Skip always in the same place, also with a cutout")
    return ""

# ---------- the run
func _run() -> Node:
    Game.pending_run = Game.route("FLG", "PHX")
    Game.pending_run.merge({"gas_paid": 0.0, "final": "PHX"}, true)
    t.main.go("run")
    await t._frames(3)
    return t.main.current

# A player who does what it says: every step once, in order, over in time, no other line in between, and the hints it used are not told again.
func _road() -> String:
    var orders := {}
    var grabs := 0
    for k in range(6):
        _player(9850 + k)
        SettingsSheet.pretend_phone = k % 2 == 0
        AutoPick.fill()
        var run: Node = await _run()
        var h: RunHints = run.hud.hints
        var came := []
        var held := 0
        var last := ""
        var lines: Array = Game.CFG.guide.order
        while run.over == "":
            if h.id != "" and not h.id in lines: return "the hint \"%s\" comes in the guided run" % h.id
            if h.id != "" and h.modulate.a > 0.0 and not run.hud.msg.dangers().all(func(x): return x in h.C.beside.get(h.id, [])): return "a step stays up beside a danger"
            held = held + 1 if h.id == last else 0
            if h.id != "" and h.modulate.a > 0.9 and (came.is_empty() or came[-1] != h.id):      # where it stands: under the gauges, clear of Skip and of the exit's card
                came.append(h.id)
                var r := Rect2(h.global_position + h.face().position, h.face().size)
                if r.position.y < run.hud_ctl.top_origin().y + 150.0 or r.end.y > run.hud_ctl.size.y * 0.42 or r.position.x < 0.0: return "the line \"%s\" is at %s" % [h.id, r]
                if r.intersects(run.guide.skip_rect()): return "the line \"%s\" lies on Skip" % h.id
                if run.exits.card and run.exits.card.is_visible_in_tree() and r.intersects(run.exits.card.box().grow(-3.0)): return "the line \"%s\" lies on the exit's card" % h.id
                if h.px() < 16: return "the line \"%s\" is too small" % h.id
            last = h.id
            run.fire_held = h.id in ["fire", "swap"] and held > 20
            t._bot(run, 1.0 / 30.0)
            if h.id == "steer" and held > 15:
                run.hud_ctl.down["wheel"] = true
                run.car_tx = run.car_x + (2.0 if held % 60 < 30 else -2.0)
            else: run.hud_ctl.down["wheel"] = false
            if h.id in ["gun", "back"] and held == 40: run.hud_ctl.tap("swap")
            await t._frames(1)
        var shown: Array = run.guide.shown
        for id in ["steer", "fire", "gun", "swap", "back", "own_exit"]: if shown.count(id) != 1: return "\"%s\" came %d times (%s)" % [id, shown.count(id), str(shown)]
        if shown[-1] != "own_exit" or shown.filter(func(x): return x != "grab") != ["steer", "fire", "gun", "swap", "back", "own_exit"]: return "the order was %s" % str(shown)
        if shown.count("grab") > 1: return "the grab came twice"
        grabs += shown.count("grab")
        for id in ["steer", "fire", "swap"]: if not Hints.seen(id): return "the hint \"%s\" will be told again" % id
        if run.over != "arrive": return "the run ended with %s" % run.over
        orders[str(shown)] = true
    if grabs < 4: return "only %d of 6 runs had somebody to shake off" % grabs
    # what it brings forward is taken off what was due
    _player()
    var run: Node = await _run()
    run.ramp_drive.skip()
    await t._frames(2)
    var clock: float = run.spawn_small
    var n: int = run.zs.size()
    run.side_one(-60.0)
    if run.zs.size() != n + 1 or run.spawn_small < clock + 0.59: return "a zombie is brought forward and the clock does not get its time back"
    # losing focus pauses it, and its time stands still
    var up: float = run.hud.hints.up
    var at: float = run.guide.clock
    run._pause()
    await t._frames(60)
    if run.guide.clock != at or run.hud.hints.up != up: return "it goes on while the game is paused"
    run._resume()
    print("TRIP guided run: six runs, each step once and in order, %d of them with one to shake off; no hint in between" % grabs)
    return ""

# A player who does nothing it says, and one who never comes back to the wheel: every step goes by itself and the run ends as ever.
func _idle() -> String:
    for how in ["nothing", "gun", "hints off"]:
        _player(9870)
        if how == "hints off": Game.state.settings.hints = false
        AutoPick.fill()
        var run: Node = await _run()
        var secs := 0.0
        var longest := 0.0
        while run.over == "" and secs < 200.0:
            if how == "gun" and run.mode == "drive" and run.guide.had.has("gun") and secs > 20.0: run._swap_seat()
            if run.mode == "drive" and how != "nothing": t._bot(run, 1.0 / 30.0)
            longest = maxf(longest, run.hud.hints.up)      # (while a danger stands there the line is away and its time stands still)
            secs += 1.0 / 30.0
            Game.state.health = Game.max_health()
            await t._frames(1)
        if run.over != "arrive": return "with %s the run ended with %s" % [how, run.over]
        if longest > float(Game.CFG.guide.stay) + 0.1: return "with %s one line stood %.1f seconds" % [how, longest]
        if how != "nothing" and not "own_exit" in run.guide.shown: return "with %s nothing said that the car takes the exit" % how      # (whoever does nothing at all has a danger up to the end: they hang on)
        if how == "nothing" and run.guide.shown.any(func(x): return x in ["swap", "back"]): return "he never took the gun and is told how to aim"
    print("TRIP guide ignored: every step goes by itself, the run ends at its depot, also with the hints switched off")
    return ""

# ---------- the first upgrade
func _money() -> String:
    var seen := []
    for cash in [900.0, 351.0, 349.0, 270.0, 210.0, 190.0, 40.0, -80.0]:
        _player()
        Game.state.guide = "after"
        Game.state.cash = cash
        var offer := Guide.offer(cash)
        var names: Array = offer.map(func(p): return p.slot)
        if names != (["engine", "gun"] if cash >= 350.0 else (["belt"] if cash >= 300.0 and names == ["belt"] else (names if cash >= 200.0 and names.size() == 1 else []))): return "$%d offers %s" % [int(cash), str(names)]
        for p in offer:
            if float(p.cost) > cash: return "$%d offers something for $%d" % [int(cash), int(p.cost)]
            for g in Game.groups(): if g.id in Guide.GROUPS and cash < 350.0:
                for slot in g.slots: for i in range(Game.CFG.slots[slot].parts.size()):
                    if Game.part_state(slot, i) == "buy" and float(Game.CFG.slots[slot].parts[i].cost) > float(p.cost): return "with $%d the %s is not the dearest" % [int(cash), p.name]
        # the tag on the board after the run is the same thing, after Service's bill
        Game.state.merge({"health": 80.0, "cash": cash + 30.0}, true)
        var want := Guide.offer(cash + 30.0 - Depot.bill())
        if Depot.afford().get("slot", "") != (want[0].slot if not want.is_empty() else ""): return "the tag names the %s, the guide shows the %s" % [Depot.afford().get("name", "nothing"), want[0].name if not want.is_empty() else "nothing"]
        Game.state.merge({"health": 100.0, "cash": cash}, true)
        t.main.go("garage", {"tab": "service"})
        await t._frames(4)
        var g: Node = t.main.current
        seen.append(names.size())
        if not names.is_empty():
            if not _go_name().begins_with("Upgrade the car"): return "with $%d Service leads to \"%s\"" % [int(cash), _go_name()]
            t._press("Upgrade the car")
            await t._frames(3)
            var bad := _step("$%d" % int(cash), "Buy and fit it", g.frame.open_rect(), g.sheet)
            if bad != "": return bad
            continue
        # nothing in reach: said in a line, out of the way, and back after the next run
        if Guide.now() != "later" or g.guide_says == "" or not _cards().is_empty() or not _skips().is_empty(): return "with $%d it does not wait" % int(cash)
        if depot._main_button() == null or depot._main_button().disabled: return "with $%d there is no way on" % int(cash)
        t.main.go("map")
        await t._frames(4)
        if not _skips().is_empty() or not _rings().is_empty(): return "it is still up while it waits"
        var run: Node = await _run()
        if run.guide.on: return "the second run is guided again"
        Game.finish_run("arrive", {"driven": 140.0, "stop": "PHX"})
        if Guide.now() != "after": return "after the next run it does not come back"
    if not 0 in seen or not 1 in seen or not 2 in seen: return "the sums of money tried nothing: %s" % str(seen)
    # by the part's own page, and a part bought before the first run
    _player()
    Game.state.guide = "buy"
    Game.state.cash = 800.0
    t.main.go("garage", {"tab": "custom", "part": Guide.offer(800.0)[0]})
    await t._frames(4)
    if not _go_name().begins_with("Buy") or _rings().is_empty(): return "the tag's page does not point at its button"
    t._press("Buy and fit it")
    await t._frames(3)
    if Guide.now() != "" or not Game.owns("engine", 1) or t.main.current.guide_says == "": return "bought on its own page the guide does not end"
    _player()
    Game.buy_part("engine", 1)
    if Guide.now() != "first": return "buying before the first run ends it"
    Game.pending_run = Game.route("FLG", "PHX")
    Game.finish_run("arrive", {"driven": 140.0, "stop": "PHX"})
    t.main.go("garage", {"tab": "custom"})
    await t._frames(4)
    if Guide.now() != "" or not _cards().is_empty(): return "he has his first upgrade and is asked to buy one"
    print("TRIP guide's upgrade: engine and gun from $350, below that the dearest part he can pay for, with nothing it waits a run; the board's tag names the same")
    return ""

# ---------- every step again, for Skip and for closing the app
func _to(step: String) -> void:      # puts a new game at a step and shows it
    _player()
    if step in ["map", "road"]: AutoPick.fill()
    if step in ["after", "service", "paid", "buy"]:
        AutoPick.fill()
        if step != "after":
            Game.pending_run = Game.route("FLG", "PHX")
            Game.finish_run("arrive", {"driven": 140.0, "stop": "PHX"})
        if step == "service": Game.state.health = 70.0
        if step == "buy": Game.state.guide = "buy"
        Game.save_game()
    match step:
        "jobs": t.main.go("garage")
        "map": t.main.go("map")
        "road":
            Game.set_off(Game.plan_drive("PHX").run)
            t.main.go("run")
        "after":
            var run: Node = await _run()
            run.ramp_drive.skip()
            run.prog = run.miles
            run.over = "arrive"
            run._summary()
        "service", "paid": t.main.go("garage", {"tab": "service"})
        "buy": t.main.go("garage", {"tab": "custom"})
    await t._frames(6)

const ALL := ["jobs", "map", "road", "after", "service", "paid", "buy"]

func _skip() -> String:
    for step in ALL:
        await _to(step)
        if step == "road":
            var run: Node = t.main.current
            run.ramp_drive.skip()
            for i in range(90): await t._frames(1)
            var r: Rect2 = run.guide.skip_rect()
            if run.hud_ctl.widget_at(r.get_center()) != "skip": return "Skip is not there in the run"
            if not r.is_equal_approx(GuideCard.skip_rect(run.hud_ctl.size, run.hud_ctl.safe_top)): return "Skip is somewhere else in the run"
            for at in [run.hud_ctl._c_swap(), run.hud_ctl._c_fire(), run.hud_ctl._c_eye(), run.hud_ctl._r_pause().get_center()]: if r.has_point(at): return "Skip lies on a control"
        var was: Dictionary = Game.state.duplicate(true)
        if step == "road":
            var run: Node = t.main.current
            t._touch(0, run.hud_ctl.get_viewport().get_screen_transform() * run.guide.skip_rect().get_center(), true)
            await t._frames(2)
            t._touch(0, run.hud_ctl.get_viewport().get_screen_transform() * run.guide.skip_rect().get_center(), false)
            await t._frames(2)
            if run.guide.on or run.hud_ctl.widget_at(run.guide.skip_rect().get_center()) == "skip": return "Skip does nothing in the run"
            if run.hud.hints.id in ["gun", "back", "own_exit"]: return "a step stays up after Skip"
            if run.over != "" or run.get_tree().paused: return "Skip stops the run"
        else:
            if _skips().size() != 1: return "%s has %d Skip buttons" % [step, _skips().size()]
            _skips()[0].pressed.emit()
            await t._frames(3)
        if Guide.now() != "": return "Skip on %s leaves the guide at \"%s\"" % [step, Guide.now()]
        if not _cards().is_empty() or not _rings().is_empty() or not _skips().is_empty(): return "something of it stays up after Skip on %s" % step
        if step != "road":
            if _go_name() == "(none)": return "no next step after Skip on %s" % step
            var now: Dictionary = Game.state.duplicate(true)
            for s in [was, now]: for k in ["guide", "hints", "auto"]: s.erase(k)
            if JSON.stringify(was) != JSON.stringify(now): return "Skip on %s changes something else" % step
        if not Game.load_game() or Guide.now() != "": return "after Skip on %s it comes back" % step
    print("TRIP guide's Skip: at all %d steps, gone for good, nothing else changed" % ALL.size())
    return ""

func _closed() -> String:
    for step in ALL:
        await _to(step)
        if step == "road": for i in range(60): await t._frames(1)
        t.main.go("title")      # (the app opens again)
        await t._frames(2)
        Game.state = {}
        if not Game.load_game(): return "the save made at %s does not load" % step
        t.main.go("garage")
        await t._frames(5)
        var want: String = {"jobs": "first", "map": "first", "road": "first", "after": "after", "service": "after", "paid": "after", "buy": "buy"}[step]
        if Guide.now() != want: return "closed at %s it goes on at \"%s\"" % [step, Guide.now()]
        if _cards().size() != 1 or _skips().size() != 1: return "closed at %s, the garage shows no step" % step
        var b: Button = depot._main_button()
        if b == null or b.disabled: return "closed at %s there is no way on" % step
        if step == "road" and (Game.state.at != "FLG" or Game.state.cargo.is_empty()): return "closed in the run the load is gone"
    print("TRIP guide and closing the app: at all %d steps it goes on where it makes sense" % ALL.size())
    return ""

# A wreck, an empty tank, calling it off: Service, then the upgrade if the cash is there, else after the next run. Never stuck.
func _ends() -> String:
    var hows := {}
    for how in ["wreck", "gas", "quit"]:
        for cash in [350.0, 900.0]:
            _player()
            AutoPick.fill()
            Game.state.cash = cash
            var run: Node = await _run()
            run.ramp_drive.skip()
            run.prog = run.miles * 0.5
            if how == "wreck": Game.state.health = 0.0
            run.over = how
            run._summary()
            await t._frames(5)
            if Guide.now() != "after" or not _go_name().begins_with("Service") or _cards().size() != 1: return "after %s it is at \"%s\", the next step \"%s\"" % [how, Guide.now(), _go_name()]
            var log := []
            for i in range(12):
                if Guide.now() in ["", "later"]: break
                log.append(_go_name())
                depot._main_button().pressed.emit()
                await t._frames(5)
            if not Guide.now() in ["", "later"]: return "after %s with $%d it gets stuck: %s" % [how, int(cash), str(log)]
            hows["%s $%d" % [how, int(cash)]] = Guide.now() if Guide.now() != "" else "bought"
            if depot._main_button() == null or depot._main_button().disabled: return "after %s there is no way on" % how
    print("TRIP guide after a bad run: %s" % str(hows))
    return ""
