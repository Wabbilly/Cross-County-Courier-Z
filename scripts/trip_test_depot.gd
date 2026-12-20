extends RefCounted
# The trip test's check of the way through a depot (claude/build-depot-prompt.md in the project). One stage per thing:  -- --trip-test --only=depot_after

var t: Node      # trip_test.gd

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["after", "paint", "tickets", "fill", "rough", "ads"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        if error != "": return "depot, %s: %s" % [check, error]
    Game.state = before
    t._open_gates()
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- helpers
func _fresh(at := "ABQ", cash := 600.0) -> void:
    Game.new_game(at)
    t._open_gates()
    Game.state.cash = cash

func _named(text: String) -> Button:      # the button a player would call that, pressable or not
    for b in t._all_buttons(t.main.current, []):
        if (b.text + " " + b.accessibility_name).to_lower().contains(text.to_lower()): return b
    return null

func _main_button() -> Button:      # the yellow one
    var big: Array = t._all_buttons(t.main.current, []).filter(func(b): return b.custom_minimum_size.y == 62.0)
    return big[0] if big.size() == 1 else null

# Ends a run from Flagstaff to Albuquerque without driving it, with these lines on its tally and this much picked up on the road.
func _end(kind: String, events := [], cash := 0.0) -> RunSummary:
    var r: Dictionary = Game.plan_drive("ABQ").run
    r.gas_paid = 0.0
    Game.pending_run = r
    t.main.go("run")
    await t._frames(3)
    var run: Node = t.main.current
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.raiders.plan.clear()
    run.prog = run.miles * (1.0 if kind == "arrive" else 0.4)
    run.over = kind
    run.events = events
    Game.state.cash = float(Game.state.cash) + cash
    run._summary()
    await t._frames(3)
    for c in run.hud.mid.get_parent().get_children():
        if c is RunSummary: return c
    return null

# ---------- after a run Service comes first, whatever happened; one tag for what the rest of the cash buys
func _after() -> String:
    for kind in ["arrive", "wreck", "gas", "quit"]:
        for hurt in [false, true]:
            _fresh("FLG", 900.0)
            Game.state.cargo = [t._test_job("trunk", "ABQ"), t._test_job("seat", "OKC")] if hurt else []
            if hurt: Game.state.merge({"health": 30.0, "ammo": 100.0}, true)
            var s: RunSummary = await _end(kind)
            var b := _main_button()
            if b == null or not b.accessibility_name.to_lower().begins_with("service"): return "the main button after %s is not Service" % kind
            var bill := Depot.bill()
            if bill > 0.0 and not b.accessibility_name.contains(UI.money(bill)): return "Service does not say it costs %s: %s" % [UI.money(bill), b.accessibility_name]
            if hurt and bill <= 0.0: return "a hurt car costs nothing"
            var on := _named("Drive on")
            if (on != null) != (not Game.state.cargo.is_empty() or Game.state.trip != ""): return "Drive on after %s with %d loads" % [kind, Game.state.cargo.size()]
            if on == null and _named("Next run") == null: return "no way past Service after %s" % kind
            # the tag: something on sale, paid for with what Service leaves
            var it := Depot.afford()
            if not it.is_empty() and float(it.cost) > float(Game.state.cash) - bill: return "the tag offers what Service's bill leaves no cash for"
            if (_named("You can buy") != null) == it.is_empty(): return "the tag and what can be bought disagree"
            var bad: String = t._menu_ok("after " + kind, s.frame.sheet, Rect2(0, 0, 390, 300))
            if bad != "": return bad
            b.pressed.emit()
            await t._frames(4)
            if t.main.screen != "garage" or t.main.current.tab != "service": return "Service after %s opens %s" % [kind, t.main.screen]
    # fixing everything leads on to the jobs, and then to the map
    Game.state.merge({"health": 30.0, "cash": 900.0, "cargo": []}, true)
    t.main.current.refresh()
    await t._frames(2)
    if not t._press("Fix, fuel and reload") or Depot.bill() > 0.0: return "Service did not put everything right"
    await t._frames(2)
    if not _main_button().accessibility_name.begins_with("Pick jobs"): return "Service leads to \"%s\", not the jobs" % _main_button().accessibility_name
    # what a late or battered load loses stands beside it, in as many words as it takes
    _fresh("FLG", 900.0)
    Game.state.cargo = [t._test_job("trunk", "ABQ"), t._test_job("seat", "ABQ")]
    Game.state.cargo[0].cond = 40.0
    Game.state.cargo[1].due = -1.0
    var sum_: RunSummary = await _end("arrive")
    var d: Dictionary = sum_.sum.delivered[0]
    if sum_._cuts(d) != ["damaged -%d%%" % int(round((1.0 - Game.cond_share(d)) * 100.0))] or not String(sum_._cuts(sum_.sum.delivered[1])[0]).contains("late -"): return "the board does not say why a load paid less: %s" % str(sum_._cuts(d))
    # the tag takes you to the part it names, and nothing is offered to a poor man
    _fresh("FLG", 380.0)
    await _end("arrive")
    var it := Depot.afford()
    if it.is_empty() or not t._press("You can buy"): return "no tag with $380 and a whole car"
    await t._frames(4)
    var g: Node = t.main.current
    if t.main.screen != "garage" or g.sel != it.gid or g._open_slot(it.gid) != it.slot or g._picked(it.slot) != int(it.i): return "the tag does not open the %s" % it.name
    _fresh("FLG", 20.0)
    await _end("arrive")
    if _named("You can buy") != null: return "the tag offers something for $20"
    # a regional part counts where it is sold
    _fresh("ABQ", 100000.0)
    for slot in Game.CFG.slots: Game.state.owned[slot] = range(Game.CFG.slots[slot].parts.size())
    if Depot.afford().get("extra", "") != Game.regions.sells("ABQ", "part"): return "with every part bought the tag does not name the region's own"
    Game.state.extras = [Game.regions.sells("ABQ", "part")]
    if not Depot.afford().is_empty(): return "the tag names something that is owned"
    print("TRIP after a run: Service first with its price, going on is the small button, and one tag for what the rest of the cash buys")
    return ""

# ---------- one paint page: everything owned first wherever it came from, the rest locked with where it is sold; owned exclusives fit at any depot
func _paint() -> String:
    _fresh("ABQ", 5000.0)
    for i in range(Game.CFG.paints.size()):      # every colour is on the page, once
        var n := 0
        for g in GaragePaint.groups("color"): n += g[1].filter(func(it): return it.key == i).size()
        if n != 1: return "%s hangs on the paint page %d times" % [Game.CFG.paints[i].name, n]
        if UI.text_width(String(Game.CFG.paints[i].name).trim_prefix("Factory "), 13, "bold") > (390.0 - 12.0) / 5.0 - 5.0: return "%s is too long for its tile" % Game.CFG.paints[i].name
    var liveries := 0
    for g in GaragePaint.groups("livery"): liveries += g[1].size()
    if liveries != Game.CFG.liveries.size() + 1: return "%d liveries on the page" % liveries
    for c in [["paint", "Turquoise", "ABQ"], ["livery", "Surfline", "LAX"], ["paint", "Flamingo", "ORL"], ["livery", "Midnight", "NYC"]]:
        _fresh("SLC", 5000.0)
        t.main.go("garage", {"tab": "custom"})
        await t._frames(3)
        var g: Node = t.main.current
        g.open_paint(c[0], c[1])
        await t._frames(2)
        var b := _main_button()
        var sold := Depot.only_in(c[0], c[1])
        if not b.disabled or not b.accessibility_name.begins_with(sold): return "%s in Salt Lake City says \"%s\"" % [c[1], b.accessibility_name]
        if _named("%s, %s" % [c[1], sold]) == null: return "the tile of %s does not say where it is sold" % c[1]
        Game.state.at = c[2]      # where it is sold it can be bought on the spot
        g.refresh()
        await t._frames(2)
        if _main_button().disabled or not t._press("Buy " + String(Game.extra_def(c[0], c[1]).name)): return "%s cannot be bought in %s" % [c[1], c[2]]
        await t._frames(2)
        if not Game.extra_owned(c[0], c[1]): return "%s was not bought" % c[1]
        Game.set_paint(0)
        Game.set_livery("")
        Game.state.at = "DEN"      # and anywhere else it is among yours and goes back on for nothing
        g.refresh()
        await t._frames(2)
        var first: Array = GaragePaint.groups("color" if c[0] == "paint" else "livery")[0]
        if first[0] != "Yours" or not first[1].any(func(it): return it.id == c[1]): return "%s is not among yours in Denver" % c[1]
        var cash: float = Game.state.cash
        if not t._press("Paint it" if c[0] == "paint" else "Put it on") or not g._extra_on(c[0], c[1]) or float(Game.state.cash) != cash: return "%s cannot be put back on for free in Denver" % c[1]
    # bolt-on parts: the region's own and yours from the others on one page, each with its region
    _fresh("DFW", 5000.0)
    Game.state.extras = ["skull", "flaps"]
    t.main.go("garage", {"tab": "custom"})
    await t._frames(3)
    var g: Node = t.main.current
    if _named("Texas and Oklahoma: exclusives") == null: return "the tag on the car does not name the region's exclusives"
    g._pick("extras")
    await t._frames(2)
    if not t._press("Cow skull, yours"): return "a part from another region does not show in Dallas"
    await t._frames(2)
    if not t._press("Put it on") or not Game.state.extras_on.has("skull"): return "a part from another region cannot be fitted in Dallas"
    await t._frames(2)
    if not t._press("Take it off") or Game.state.extras_on.has("skull"): return "it cannot be taken off again"
    await t._frames(2)
    if not t._press("Bluebonnet") or g.sel != "paint": return "the region's paint does not open on the paint page"
    for id in Game.CFG.extras:      # nothing on the page is cut off by its width
        if UI.text_width(Depot.only_in("part", id), 18, "bold") > 310.0: return "too long: " + Depot.only_in("part", id)
    print("TRIP paint page: %d colours and %d liveries, each in one place; what is yours goes on free anywhere, the rest says where it is sold and is bought there" % [Game.CFG.paints.size(), liveries])
    return ""

# ---------- jobs on the map: a ticket for every one on the board at its town, taken there with the Jobs tab's own checks, and never offered twice
func _tickets() -> String:
    var seen := 0
    var shared := 0
    var taken := 0
    var refused := 0
    for k in range(24):
        _fresh(["FLG", "ABQ", "DEN", "DFW", "OKC", "CHI", "ATL", "SEA"][k % 8])
        Game.state.gates = [] if k % 3 == 0 else Game.state.gates
        Game.gates_changed()
        Game.refresh_board()
        if k % 4 == 1:
            for j in Game.state.board:
                if Game.take_job(int(j.id)): break
        t.main.go("map", {"town": Game.state.at})      # (nothing picked)
        await t._frames(4)
        var m: Node = t.main.current
        m._select("", false)
        await t._frames(4)
        var on_map := {}
        for q in m.jobs.tickets:
            if q.jobs.size() > 1: shared += 1
            for j in q.jobs:
                if on_map.has(int(j.id)): return "a job has two tickets"
                if j.dest != q.town or q.on != Game.state.cargo.has(j): return "the ticket for the %s is wrong" % j.name
                on_map[int(j.id)] = true
        for j in Game.state.board + Game.state.cargo:
            if not on_map.has(int(j.id)): return "the %s to %s has no ticket in %s" % [j.name, j.dest, Game.state.at]
            seen += 1
        for q in m.jobs.tickets:
            for p in m.jobs.tickets:
                if p != q and p.town == q.town and p.on == q.on: return "two tickets for one town"
        # each of them: a tap on its ticket, its job, and Accept exactly when the Jobs tab would load it
        for j in Game.state.board.duplicate():
            if not Game.state.board.has(j): continue
            m._select("", false)
            await t._frames(3)
            var q: Array = m.jobs.tickets.filter(func(x): return x.town == j.dest and not x.on)
            m.card.visible = false
            m.legend.visible = false
            m._tap(m._to_screen(m._town_pos(j.dest)) + q[0].at)
            await t._frames(3)
            m.legend.visible = true
            if m.sel != j.dest: return "the ticket in %s opens %s" % [j.dest, m.sel]
            if m.jobs.at_town.size() > 1:
                if not t._press("%s, %s" % [j.name, String(Game.SLOT_NAME[j.slot]).to_lower()]): return "the %s is not in the drawer" % j.name
                await t._frames(3)
            var can: bool = Game.slot_job(j.slot) == null and Game.job_reach(j).ok
            var same: bool = m.jobs.focus.name == j.name and m.jobs.focus.slot == j.slot      # (two alike: either will do)
            if same and (_named("Accept") != null) != Depot.can_take(m.jobs.focus): return "Accept and the range rule disagree about the %s to %s" % [j.name, j.dest]
            if not can: refused += 1
            if can and k % 2 == 0 and same:
                var id := int(m.jobs.focus.id)
                var bad: String = t._menu_ok("a job on the map", m.sheet, m.frame.open_rect())
                if bad != "": return bad
                if not t._press("Accept"): return "no way to accept the %s" % j.name
                await t._frames(4)
                if not Game.state.cargo.any(func(c): return int(c.id) == id) or Game.state.board.any(func(c): return int(c.id) == id): return "Accept did not load the %s" % j.name
                if not m.drops.has(j.dest) or (_named("Drive to") == null and _named(" first") == null): return "after Accept the map does not lead to %s" % j.dest
                if Game.jobs_along(j.dest).any(func(c): return int(c.id) == id): return "a job taken on the map is offered again on the way"
                if m.full_range != Game.full_range(): return "the map's range is out of date after a trailer"
                taken += 1
    if shared == 0 or taken < 10 or refused == 0: return "the boards tested nothing: %d shared, %d taken, %d refused" % [shared, taken, refused]
    print("TRIP jobs on the map: %d jobs each with one ticket, %d tickets shared, %d taken there, %d refused as on the Jobs tab" % [seen, shared, taken, refused])
    return ""

# ---------- fill the car: only empty spots, the range rule, everything on time when driven the way the map leads, what is on board no later
func _fill() -> String:
    var sizes := [0, 0, 0, 0]
    var slowest := 0
    for k in range(60):
        _fresh(["FLG", "ABQ", "DEN", "DFW", "OKC", "CHI", "ATL", "SLC", "STL", "LAX"][k % 10])
        Game.refresh_board()
        if k % 3 == 2:
            for j in Game.state.board:
                if Game.take_job(int(j.id)): break
        var on: Array = Game.state.cargo.duplicate()
        var before := JSON.stringify(Game.state)
        var was := _drive_round()
        var at := Time.get_ticks_msec()
        var picks := Depot.best_fill()
        slowest = maxi(slowest, Time.get_ticks_msec() - at)
        sizes[picks.size()] += 1
        if JSON.stringify(Game.state) != before: return "asking what fits changes the car"
        var single := 0.0      # at least as good as the best load that fits by itself
        for j in Game.state.board:
            if on.is_empty() and Depot.can_take(j): single = maxf(single, float(j.pay))
        var pay := 0.0
        for j in picks: pay += float(j.pay)
        if pay < single: return "%s: %s pays less than one load for %s" % [Game.state.at, UI.money(pay), UI.money(single)]
        Depot.take(picks)
        for j in picks:
            if not Game.state.cargo.has(j): return "the %s was picked but the range rule turns it down" % j.name
        if Game.state.cargo.size() != on.size() + picks.size() or not on.all(func(j): return Game.state.cargo.has(j)): return "filling the car took something off it"
        var now := _drive_round()
        for j in picks:
            if Game.days_late(j, now.get(int(j.id), INF)) > 0.0: return "the %s from %s to %s is late when driven as the map leads" % [j.name, Game.state.at, j.dest]
        for j in on:
            if Game.late_share(j, now[int(j.id)]) < Game.late_share(j, was[int(j.id)]) - 0.001: return "a load on board gets there later"
    if sizes[2] + sizes[3] < 20: return "hardly ever more than one load: %s" % str(sizes)
    # the button, the picks on the map, leaving one out, taking the rest
    for k in range(40):
        _fresh("OKC" if k % 2 == 0 else "ABQ")
        Game.refresh_board()
        if Depot.best_fill().size() >= 2: break
    var picks := Depot.best_fill()
    t.main.go("garage", {"tab": "jobs"})
    await t._frames(3)
    if not t._press("Fill the car"): return "no button on the Jobs tab"
    await t._frames(5)
    if t.main.screen != "map" or not Game.state.cargo.is_empty(): return "the button loads something before asking"
    var m: Node = t.main.current
    var bad: String = t._menu_ok("the picks", m.sheet, m.frame.open_rect())
    if bad != "": return bad
    for j in picks:
        if not m.chain.has(String(j.dest)) or _named("Leave out %s" % j.name) == null: return "the pick for %s is not shown" % j.dest
    if not t._press("Leave out %s" % picks[0].name): return "a pick cannot be left out"
    await t._frames(3)
    var take := _main_button()
    if take == null or not take.accessibility_name.begins_with("Take it" if picks.size() == 2 else "Take both"): return "no button to take the rest"
    take.pressed.emit()
    await t._frames(4)
    if Game.state.cargo.has(picks[0]) or Game.state.cargo.size() != picks.size() - 1: return "what was left out came along, or the rest did not (%d on board)" % Game.state.cargo.size()
    if _named("Drive to") == null: return "after taking them the map does not lead on"
    print("TRIP fill the car: %s of 60 boards gave 0, 1, 2 and 3 loads, all in range and on time, nothing on board moved or later; %d ms at most" % [str(sizes), slowest])
    return ""

# Drives everything on board home on paper, always to the drop the map opens on. {job id: day it gets there}
func _drive_round() -> Dictionary:
    var keep: Dictionary = Game.state
    Game.state = Game.state.duplicate(true)
    var days := {}
    var n := 0
    while not Game.state.cargo.is_empty() and n < 12:
        n += 1
        var run: Dictionary = Game.plan_drive(String(Game.drops()[0].town))
        if run.kind == "far": break
        Game.state.day = float(run.marks.filter(func(q): return q.town == run.run.to)[0].day)
        Game.state.at = String(run.run.to)
        for j in Game.state.cargo.duplicate():
            if j.dest == Game.state.at:
                days[int(j.id)] = float(Game.state.day)
                Game.state.cargo.erase(j)
    Game.state = keep
    return days

# ---------- setting off in rough shape: one card, red gauges, fixing or driving on; with jobs on the way it is the same card; it never blocks
func _cards() -> Array: return t.main.current.get_children().filter(func(c): return c is MapAlong)

func _set_up(shape: Dictionary, along: bool) -> bool:      # a depot with (or without) a job on the way to the load's drop, and the map open on it
    for k in range(80):
        seed(4000 + k)
        _fresh(["DEN", "DFW", "OKC", "ABQ"][k % 4], 5000.0)
        Game.refresh_board()
        var best = null
        for j in Game.state.board:
            if Game.job_reach(j).ok and (best == null or float(j.miles) > float(best.miles)): best = j
        if best == null: continue
        Game.take_job(int(best.id))
        if Game.jobs_along(best.dest).is_empty() == along: continue
        Game.state.merge(shape, true)
        t.main.go("map", {"town": String(best.dest)})
        await t._frames(5)
        return true
    return false

func _rough() -> String:
    var full: float = float(Game.CFG.ammo_max)
    for c in [[{"health": 90.0, "ammo": full}, 0], [{"health": 30.0, "ammo": full}, 1], [{"health": 100.0, "ammo": full * 0.4}, 1], [{"health": 49.0, "ammo": full * 0.49}, 2], [{"health": 51.0, "ammo": full * 0.51}, 0]]:
        for along in [false, true]:
            if not await _set_up(c[0], along): return "no board to try it on"
            t._press("Drive to")
            await t._frames(3)
            var want: bool = c[1] > 0 or along
            if _cards().size() != (1 if want else 0): return "%d cards with %s and jobs on the way %s" % [_cards().size(), str(c[0]), along]
            if not want:
                if t.main.screen != "run": return "nothing to say, and the car does not leave"
                continue
            if _cards()[0].rough.size() != c[1] or _cards()[0].rows.is_empty() == along: return "the card shows %d gauges with %s" % [_cards()[0].rough.size(), str(c[0])]
            if c[1] == 0: continue
            # fixing: what is low is full again, for what the button said, and the car leaves at once
            var cash: float = Game.state.cash
            var cost := 0.0
            for r in Depot.rough(): cost += float(r.cost)
            var b: Button = t._all_buttons(_cards()[0], []).filter(func(x): return x.custom_minimum_size.y == 62.0)[0]
            if not b.accessibility_name.contains(UI.money(cost)): return "the button does not say %s: %s" % [UI.money(cost), b.accessibility_name]
            var loads: int = Game.state.cargo.size()
            if along:
                t._press("Add ")
                await t._frames(3)
                b = t._all_buttons(_cards()[0], []).filter(func(x): return x.custom_minimum_size.y == 62.0)[0]
            b.pressed.emit()
            await t._frames(4)
            if t.main.screen != "run": return "%s does not drive" % b.accessibility_name
            if not Depot.rough().is_empty(): return "the car still leaves in rough shape"
            if absf(cash - cost - float(Game.pending_run.gas_paid) - float(Game.state.cash)) > 1.5: return "fixing cost %.1f, not %.1f" % [cash - float(Game.state.cash) - float(Game.pending_run.gas_paid), cost]
            if Game.state.cargo.size() != loads + (1 if along else 0): return "the job on the way was not loaded"
    # driving anyway, as it is
    if not await _set_up({"health": 20.0, "ammo": 0.0}, false): return "no board"
    t._press("Drive to")
    await t._frames(3)
    if not t._press("Drive anyway"): return "no way to drive anyway"
    await t._frames(4)
    if t.main.screen != "run" or float(Game.state.health) != 20.0: return "Drive anyway does not just drive"
    # short of cash it offers what that buys; with nothing it only drives
    for cash in [40.0, 0.0, -90.0]:
        if not await _set_up({"health": 20.0, "ammo": 100.0}, false): return "no board"
        Game.state.cash = cash
        t._press("Drive to")
        await t._frames(3)
        var big: Array = t._all_buttons(_cards()[0], []).filter(func(x): return x.custom_minimum_size.y == 62.0)
        if big.size() != 1 or big[0].disabled or big[0].accessibility_name.begins_with("Drive anyway") != (cash < 1.0): return "with %s the card offers \"%s\"" % [UI.money(cash), big[0].accessibility_name]
        big[0].pressed.emit()
        await t._frames(4)
        if t.main.screen != "run" or (cash > 0.0 and float(Game.state.health) <= 20.0): return "with %s the car does not leave, or not fixed as far as it goes" % UI.money(cash)
    print("TRIP rough shape: one card for low health, low ammo and jobs on the way; it fixes for its price, offers what the cash buys, and always lets you drive")
    return ""

# ---------- the two things an ad gives: a free fill per row and visit, and the boosted take after a run. Only when asked for, for everyone, and not at
# all while the store is off.
func _watch(to_the_end := true) -> void:      # sits through the stand-in ad
    await t.get_tree().create_timer(0.6).timeout
    if Store.card == null: return
    if to_the_end: Store.card.get_child(0).get_child(0).get_child(0).get_child(2).pressed.emit()
    await t._frames(3)

func _ads() -> String:
    var mode: String = Store.mode
    var seconds: float = Game.CFG.store.mock_seconds
    Game.CFG.store.mock_seconds = 0.2
    Store.mode = "off"
    _fresh("ABQ", 100.0)
    Game.state.merge({"health": 30.0, "gas": 2.0, "ammo": 50.0}, true)
    t.main.go("garage", {"tab": "service"})
    await t._frames(3)
    if _named("Free") != null: return "free fills show with the store off"
    _fresh("FLG", 100.0)
    Game.state.cargo = [t._test_job("trunk", "ABQ")]
    await _end("arrive")
    await t._frames(60)
    if _named("your take") != null: return "the boosted take shows with the store off"
    Store.mode = "mock"
    for bought in [false, true]:      # with and without Remove ads
        _fresh("ABQ", 100.0)
        Game.state.settings["no_ads"] = bought
        Game.state.merge({"health": 30.0, "gas": 2.0, "ammo": 50.0}, true)
        Game.state.dmg["hood"] = 1.0
        t.main.go("garage", {"tab": "service"})
        await t._frames(3)
        var ads0: int = Store.shown.rewarded
        for row in [["health", "Health"], ["gas", "Gas"], ["ammo", "Ammo"]]:
            var b := _named("Free %s" % row[0])
            if b == null or b.disabled: return "no free fill for %s" % row[0]
            b.pressed.emit()
            if Depot.rows().filter(func(r): return r.id == row[0])[0].share >= 1.0: return "%s is filled before the ad was watched" % row[1]
            await _watch()
            var now: Dictionary = Depot.rows().filter(func(r): return r.id == row[0])[0]
            if now.share < 1.0 or now.cost >= 0.5 or float(Game.state.cash) != 100.0: return "the ad did not fill %s for free" % row[1]
            if _named("Free %s" % row[0]) != null: return "a full row still offers a free fill"
        if Store.shown.rewarded != ads0 + 3: return "%d ads for three fills" % (Store.shown.rewarded - ads0)
        # used up for this visit, also after closing the game; back at the next depot
        Game.state.merge({"health": 30.0, "gas": 2.0, "ammo": 50.0}, true)
        Game.save_game()
        Game.state.free_used = []
        if not Game.load_game() or Game.state.free_used.size() != 3: return "closing the game gives the free fills back"
        t.main.current.refresh()
        await t._frames(2)
        for row in ["health", "gas", "ammo"]:
            if _named("Free %s" % row) == null or not _named("Free %s" % row).disabled: return "the free fill for %s can be used twice in one visit" % row
        Game.state.at = "FLG"
        await _end("arrive")
        if not Game.state.free_used.is_empty(): return "the next depot has no free fills"
    var old: Dictionary = Game.state.duplicate(true)      # a save from before them
    old.erase("free_used")
    if Game._repaired(old).free_used != []: return "an older save does not load"
    # the boosted take: everything earned, once, after the total has counted up; never less for a bigger haul
    var last := 0.0
    for haul in range(40, 8000, 10):
        var b := Depot.boost(haul)
        if float(b.plus) < last: return "a haul of %d gets less than a smaller one" % haul
        last = b.plus
        var says := 2.0 if b.name.begins_with("Double") else float(b.name.trim_prefix("x"))
        if haul + float(b.plus) < haul * says - 2.0: return "%s of %d gives only %d" % [b.name, haul, int(b.plus)]
    if not Depot.boost(20.0).is_empty(): return "an ad for next to nothing"
    for kind in ["arrive", "wreck", "gas"]:
        for earned in [0.0, 1200.0]:
            _fresh("FLG", 500.0)
            if kind == "arrive" and earned > 0.0: Game.state.cargo = [t._test_job("trunk", "ABQ")]
            var s: RunSummary = await _end(kind, ["Wrecked a rammer: +$160", "Won the street race: +$80", "Beat The Harvester: +$960", "Roadblock ambush"] if earned > 0.0 else ["Lost the street race: -$60"], earned)
            var want: float = earned
            for d in s.sum.delivered: want += float(d.net)
            if absf(s.haul - want) > 0.5: return "%s: the haul is %.0f, not %.0f" % [kind, s.haul, want]
            var b: Button = s.taking
            if want <= 0.0:
                if b != null: return "an ad is offered after %s with nothing earned" % kind
                continue
            if b == null or not b.disabled: return "the boost can be pressed before the total has counted up"
            await t._frames(50)
            if b.disabled or _main_button() == null or not _main_button().accessibility_name.begins_with("Service"): return "after %s: the boost is not there, or took Service's place" % kind
            var bad: String = t._menu_ok("the boosted take", s.frame.sheet, Rect2(0, 0, 390, 300))
            if bad != "": return bad
            var cash: float = Game.state.cash
            b.pressed.emit()
            await _watch()
            var plus: float = Depot.boost(want).plus
            if absf(float(Game.state.cash) - cash - plus) > 0.5: return "%s: the boost paid %.0f, not %.0f" % [kind, float(Game.state.cash) - cash, plus]
            if not is_instance_valid(s.taking) or not s.taking.disabled: return "the take can be boosted twice"
            s.taking.pressed.emit()
            await _watch()
            if absf(float(Game.state.cash) - cash - plus) > 0.5: return "the take was boosted twice"
            if t._small_text(s) != "": return "too small to read: " + t._small_text(s)
    # broke and in rough shape: the card before the road sends you to the free fills
    if not await _set_up({"health": 20.0, "ammo": 100.0}, false): return "no board"
    Game.state.cash = 0.0
    t._press("Drive to")
    await t._frames(3)
    if not t._press("Service. free fills"): return "the card does not lead to the free fills"
    await t._frames(4)
    if t.main.screen != "garage" or t.main.current.tab != "service": return "it leads to the %s" % t.main.screen
    Store.mode = mode
    Game.CFG.store.mock_seconds = seconds
    print("TRIP reward ads: a free fill for each row once a visit, kept in the save; the take boosted once, everything earned counted; only when pressed, also with Remove ads, none with the store off")
    return ""
