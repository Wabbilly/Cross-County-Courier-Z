extends RefCounted
# The trip test's check of the way through a depot (claude/build-depot-prompt.md in the project). One stage per thing:  -- --trip-test --only=depot_after

var t: Node      # trip_test.gd

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["after", "paint"]:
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
    for kind in ["arrive", "wreck", "gas"]:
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
    Game.state.merge({"health": 30.0, "cash": 900.0}, true)
    t.main.current.refresh()
    await t._frames(2)
    if not t._press("Fix, fuel and reload") or Depot.bill() > 0.0: return "Service did not put everything right"
    await t._frames(2)
    if not _main_button().accessibility_name.begins_with("Pick jobs"): return "Service leads to \"%s\", not the jobs" % _main_button().accessibility_name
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
