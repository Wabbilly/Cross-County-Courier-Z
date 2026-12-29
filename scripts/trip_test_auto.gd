extends RefCounted
# The trip test's check of auto-pick (note N52, scripts/auto_pick.gd): what it takes, that it fills once a visit and never takes anything off, the switch and
# its save fields, and that the next step stays clear.   -- --trip-test --only=auto   or one stage:  --only=auto_visit

var t: Node      # trip_test.gd
var depot: RefCounted

func _init(test: Node) -> void:
    t = test
    depot = load("res://scripts/trip_test_depot.gd").new(test)

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["rule", "visit", "switch", "steps", "saves"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        if error != "": return "auto-pick, %s: %s" % [check, error]
    Game.state = before
    Game.gates_changed()
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _player(at := "FLG") -> void:      # a new player who has the guided start behind him: that one picks the very first load itself (scripts/trip_test_guide.gd)
    Game.new_game(at, false, true)
    Game.state.guide = ""

func _parts(n: int) -> void:      # owns so many upgrades
    var cash: float = Game.state.cash
    Game.state.cash = 99999.0
    for slot in ["gun", "engine", "belt", "sight", "gloves", "shades", "handgun"].slice(0, n): Game.buy_part(slot, 1)
    Game.state.cash = cash

func _ids(jobs: Array) -> Array:
    var out: Array = jobs.map(func(j): return int(j.id))
    out.sort()
    return out

func _garage(open := {}) -> Node:
    t.main.go("garage", open)
    await t._frames(3)
    return t.main.current

# While the player is new: only loads done in one drive, the best paid ones the same way. Nothing easy: the fewest fuel stops, no trailer. Later: the best paid set.
func _rule() -> String:
    var count := {"easy": 0, "none easy": 0, "later": 0}
    var towns: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot)
    for i in range(70):
        seed(9100 + i)
        _player(towns[i % towns.size()])
        t._open_gates()
        Game.refresh_board()
        if i % 5 == 4: Game.state.board = Game.state.board.filter(func(j): return not Early.easy(j))
        var easy: Array = Game.state.board.filter(func(j): return Early.easy(j) and Boards.fits(j))      # (some are only for another car of yours)
        var before := JSON.stringify(Game.state)
        var got := AutoPick.picks()
        if JSON.stringify(Game.state) != before: return "asking what it would pick changes the car"
        if not easy.is_empty():
            count["easy"] += 1
            if got.is_empty(): return "nothing picked at %s with %d easy loads" % [Game.state.at, easy.size()]
            for j in got: if not Early.easy(j): return "a new car gets the %s to %s, %d miles" % [j.name, j.dest, int(j.miles)]
            var best := 0.0
            var pay := 0.0
            for j in easy: best = maxf(best, float(j.pay))
            for j in got: pay += float(j.pay)
            if pay < best: return "$%d picked, one easy load alone pays $%d" % [int(pay), int(best)]
        else:
            var can: Array = Game.state.board.filter(func(j): return Spots.of(j) != "trailer" and Boards.fits(j))
            if can.is_empty() != got.is_empty() or got.size() > 1: return "%d picked of %d without an easy one" % [got.size(), can.size()]
            if got.is_empty(): continue
            count["none easy"] += 1
            for j in can:
                var a: int = Game.job_reach(j).stops.size()
                var b: int = Game.job_reach(got[0]).stops.size()
                if a < b or (a == b and float(j.pay) > float(got[0].pay)): return "a load with fewer stops or better pay was passed over"
        _parts(5)
        if _ids(AutoPick.picks()) != _ids(Depot.best_fill()): return "with 5 upgrades it is not the best paid set"
        count["later"] += 1
    if count["none easy"] < 5: return "hardly any board without an easy load: %s" % str(count)
    print("TRIP auto-pick: %s boards; a new car only gets loads done in one drive, or the one with the fewest stops" % str(count))
    return ""

# Once a visit, when the garage opens. What is taken off stays off, also after the app was closed. Never a load on board swapped or moved.
func _visit() -> String:
    var filled := 0
    for i in range(12):
        seed(9300 + i)
        _player(["FLG", "ABQ", "PHX", "LAS"][i % 4])
        if i % 3 == 0: _parts(6)
        var want := _ids(AutoPick.picks())
        var g := await _garage()
        if _ids(Game.state.cargo) != want: return "opening the garage loaded %s, not %s" % [str(_ids(Game.state.cargo)), str(want)]
        if want.is_empty(): continue
        filled += want.size()
        var j: Dictionary = Game.state.cargo[0]
        var rest: int = Game.state.cargo.size() - 1
        g._pick(j.slot)
        await t._frames(2)
        if not t._press("Take it off"): return "a picked load cannot be taken off"
        await t._frames(2)
        if Game.state.cargo.size() != rest: return "taking one off left %d" % Game.state.cargo.size()
        g.refresh()
        g.open_tab("service")
        g.open_tab("jobs")
        await _garage()
        if Game.state.cargo.size() != rest: return "what was taken off came back when the garage opened again"
        Game.save_game()
        if not Game.load_game(): return "the save does not load"
        await _garage()
        if Game.state.cargo.size() != rest: return "what was taken off came back after closing the app"
        if not AutoPick.on() or not Game.state.auto.done: return "the save forgot that this visit was filled"
    if filled < 12: return "it hardly loaded anything (%d)" % filled
    # a load on board stays where it is, and the next visit fills the rest
    seed(9400)
    _player("FLG")
    Game.state.auto.done = true
    var mine: Dictionary = t._test_job("trunk", "ABQ")
    Game.state.cargo = [mine]
    Game.pending_run = Game.route("FLG", "PHX")
    var sum := Game.finish_run("arrive", {"driven": float(Game.pending_run.miles), "stop": "PHX"})
    if Game.state.cargo.size() != 1 or not sum.delivered.is_empty(): return "the run itself loads something"
    if not AutoPick.due(): return "a new visit is not filled"
    await _garage({"tab": "service"})
    var there = Game.slot_job(mine.slot)
    if there == null or int(there.id) != int(mine.id) or float(there.pay) != float(mine.pay): return "the load on board was swapped"
    if AutoPick.due(): return "the garage opened and the visit does not count as filled"
    # after a wreck: Save the load puts the cargo back and moves the car first
    _player("FLG")
    Game.state.cargo = [t._test_job("trunk", "OKC")]
    Game.pending_run = Game.route("FLG", "OKC")
    sum = Game.finish_run("wreck", {"driven": 330.0})
    if not Game.state.cargo.is_empty() or Game.state.auto.done: return "a wreck screen fills the car"
    if not SaveLoad.take(sum) or Game.state.cargo.size() != 1: return "the load could not be saved"
    await _garage()
    there = Game.slot_job(mine.slot)
    if there == null or there.dest != "OKC": return "the saved load is gone when the garage opens"
    print("TRIP auto-pick: %d loads over 12 visits, once each; taken off stays off, also after closing the app; a load on board and a saved one stay" % filled)
    return ""

# The switch: on for new and old saves, off clears nothing, on fills right away, saved, kept when starting over; off means nothing is ever loaded.
func _switch() -> String:
    seed(9500)
    _player("FLG")
    if not AutoPick.on(): return "a new player starts with it off"
    var g := await _garage()
    var had := _ids(Game.state.cargo)
    if had.is_empty(): return "nothing was picked"
    if t._buttons_named("Auto-pick: on") != 1: return "no switch on Jobs"
    var bad: String = t._menu_ok("jobs picked", g.frame.sheet, g.frame.open_rect())
    if bad != "": return bad
    if not t._press("Auto-pick") or AutoPick.on() or _ids(Game.state.cargo) != had: return "switching it off changed the load"
    await t._frames(2)
    Game.load_game()
    if AutoPick.on(): return "the switch is not saved"
    for j in Game.state.cargo.duplicate(): Game.drop_load(j)
    g = await _garage()
    if not Game.state.cargo.is_empty(): return "switched off, it loads"
    if t._buttons_named("Auto-pick: off") != 1 or t._buttons_named("Load ") == 0: return "off, Jobs is not the page for loading by hand"
    bad = t._menu_ok("jobs by hand", g.frame.sheet, g.frame.open_rect())
    if bad != "": return bad
    if not t._press("Auto-pick") or not AutoPick.on() or Game.state.cargo.is_empty(): return "switching it on does not fill the car right away"
    await t._frames(2)
    # off, over a whole visit and the next one
    t._press("Auto-pick")
    Game.state.cargo = []
    Game.pending_run = Game.route("FLG", "PHX")
    Game.finish_run("arrive", {"driven": float(Game.pending_run.miles), "stop": "PHX"})
    await _garage()
    if not Game.state.cargo.is_empty(): return "off, it loads on the next visit"
    Game.new_game(Game.start_town, true, true)      # Start over keeps the switches
    if AutoPick.on(): return "starting over turns it back on"
    Game.new_game("FLG")
    if AutoPick.on(): return "a test's own game has it on"
    print("TRIP auto-pick switch: off clears nothing, on fills at once, saved and kept when starting over")
    return ""

func _go_name() -> String:
    var b: Button = depot._main_button()
    return b.accessibility_name if b else "(none)"

# The next step: Service leads to Jobs while there is something new to see, then to the map. "Pick jobs" only where nothing is on board. The one line, once.
func _steps() -> String:
    var strips := func() -> Array: return t.main.current.sheet.get_children().filter(func(c): return c is Hints.Line and not c.is_queued_for_deletion()).map(func(c): return c.h.id)
    for hints in [true, false]:
        seed(9600)
        _player("FLG")
        Game.state.settings.hints = hints
        var g := await _garage({"tab": "service"})
        if Game.state.cargo.is_empty(): return "nothing was picked"
        if not _go_name().begins_with("See your loads"): return "after Service the next step is \"%s\"" % _go_name()
        t._press("See your loads")
        await t._frames(2)
        if g.tab != "jobs" or strips.call() != ["auto"]: return "Jobs says %s the first time (hints %s)" % [str(strips.call()), hints]
        if not _go_name().begins_with("Open the map"): return "with the car loaded the next step is \"%s\"" % _go_name()
        g.open_tab("service")
        await t._frames(2)
        if not _go_name().begins_with("Open the map"): return "the second time Service leads to \"%s\"" % _go_name()
        g.open_tab("jobs")
        await t._frames(2)
        if strips.call().has("auto"): return "the line about auto-pick came twice"
        t._press("Open the map")
        await t._frames(5)
        var m: Node = t.main.current
        for j in Game.state.cargo:
            if not m.drops.has(j.dest): return "the map does not show the pick for %s as on board" % j.dest
        if not _go_name().begins_with("Drive to"): return "the map's next step is \"%s\"" % _go_name()
        m._select("", false)
        await t._frames(4)
        if t._buttons_named("Pick jobs") > 0: return "the map says Pick jobs with the car loaded"
    # nothing on board and the garage not opened yet: the map does not say Pick jobs either
    _player("FLG")
    t.main.go("map")
    await t._frames(5)
    if not _go_name().begins_with("Load the car"): return "the map before the garage says \"%s\"" % _go_name()
    # everything taken off: by hand from here on
    await _garage()
    for j in Game.state.cargo.duplicate(): Game.drop_load(j)
    await _garage({"tab": "service"})
    if not _go_name().begins_with("Pick jobs"): return "with everything taken off Service leads to \"%s\"" % _go_name()
    print("TRIP auto-pick steps: Service, your loads, the map; the line comes once, also with hints off")
    return ""

# Saves from before have it on and get the empty spots filled; a broken field does no harm.
func _saves() -> String:
    for broken in [null, "x", {"done": true}, {"done": true, "picked": 3, "seen": true}]:
        seed(9700)
        Game.new_game("FLG")
        var mine: Dictionary = t._test_job("trunk", "ABQ")
        Game.state.cargo = [mine]
        Game.state.stats.miles = 4000.0
        Game.state.settings.erase("auto_pick")
        Game.state.auto = broken
        if broken == null: Game.state.erase("auto")
        Game.save_game()
        if not Game.load_game(): return "an older save does not load"
        if not AutoPick.on() or not AutoPick.due(): return "an older save has it %s" % ("off" if not AutoPick.on() else "on, but counts as filled")
        if Hints.seen("auto"): return "an older save is not told"
        var want: int = 1 + AutoPick.picks().size()
        await _garage()
        if Game.state.cargo.size() != want or int(Game.slot_job(mine.slot).id) != int(mine.id): return "an older save's car holds %d loads, not %d" % [Game.state.cargo.size(), want]
    print("TRIP auto-pick saves: older ones have it on, keep their loads and are told once")
    return ""
