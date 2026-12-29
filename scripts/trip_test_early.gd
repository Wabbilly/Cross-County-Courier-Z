extends RefCounted
# The trip test's check of the first hours (note N49, scripts/early.gd): short jobs on every board, the load that is picked for a new player, part pay on
# the way, and what the board after a run and the tag say.   -- --trip-test --only=early   or one stage:  --only=early_part

var t: Node      # trip_test.gd
var depot: RefCounted

func _init(test: Node) -> void:
    t = test
    depot = load("res://scripts/trip_test_depot.gd").new(test)

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["boards", "pick", "part", "screens", "tag", "turn", "saves", "walk"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        if error != "": return "early, %s: %s" % [check, error]
    Game.state = before
    Game.gates_changed()
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _depots() -> Array: return Game.towns.keys().filter(func(id): return Game.towns[id].depot)

# Every board has its short jobs, each done in one drive on the stock tank; the long haul still pays the most of what stays or leads home.
func _boards() -> String:
    var C: Dictionary = Game.CFG.early.short
    var bare := []
    var most := 0
    var pay := []
    for at in _depots():
        Game.new_game(at)
        var tier: int = Game.regions.tier_of(at)
        var tank := Game.tank_gal() * Game.mpg()
        var near: Array = _depots().filter(func(id): return id != at and Game.depot_miles(at, id) >= float(Game.CFG.job_min_miles) and Game.depot_miles(at, id) <= tank and Game.regions.tier_of(id) <= tier and Game.distances(at).dist.has(id))
        for i in range(12):
            Game.refresh_board()
            var easy: Array = Game.state.board.filter(func(j): return Early.easy(j))
            most = maxi(most, Game.state.board.size())
            if near.is_empty():
                if not bare.has(at): bare.append(at)
            elif easy.size() < int(C.jobs[tier - 1]): return "%s has %d short jobs, not %d" % [at, easy.size(), int(C.jobs[tier - 1])]
            for j in easy:
                if not Game.job_reach(j).ok or not Game.job_reach(j).stops.is_empty() or j.slot == "trailer": return "%s to %s is not done in one drive" % [at, j.dest]
                if at == "FLG": pay.append(float(j.pay))
            var ids: Array = Game.state.board.map(func(j): return int(j.id))
            for id in ids: if ids.count(id) > 1: return "two jobs with one number at %s" % at
            var long: Array = Game.state.board.filter(func(j): return j.long)
            for j in Game.state.board:
                if long.size() == 1 and j.id != long[0].id and not Game.outward(at, j.dest) and float(j.pay) > float(long[0].pay): return "at %s a job that stays pays more than the long haul" % at
    pay.sort()
    print("TRIP short jobs: on every board but %s, at most %d jobs on one, in Flagstaff they pay $%d to $%d" % [str(bare), most, int(pay[0]), int(pay[-1])])
    return ""

# A new player's Jobs page opens on the best paid short one; once enough parts are owned it goes by pay again. (Auto-pick is off here: scripts/trip_test_auto.gd.)
func _pick() -> String:
    var shown := 0
    for i in range(14):
        seed(4000 + i)
        Game.new_game(["FLG", "PHX", "LAS", "ABQ", "SAF"][i % 5])
        t.main.go("garage")
        await t._frames(3)
        var want: Dictionary = Early.pick()
        if want.is_empty(): return "nothing is picked in %s" % Game.state.at
        if Game.state.board.any(func(j): return Early.easy(j) and float(j.pay) > float(want.pay)): return "a better paid short job was passed over"
        var g: Node = t.main.current
        if g._filling() != Spots.of(want): return "Jobs opens on the %s, the load is for the %s" % [g._filling(), Spots.of(want)]
        if not t._press("Load"): return "no Load button"
        await t._frames(2)
        if Game.slot_job(Spots.of(want)) == null or int(Game.slot_job(Spots.of(want)).id) != int(want.id): return "the yellow button loads something else"
        if not Early.pick().is_empty(): return "it still picks with a load on board"
        if not Game.plan_drive(want.dest).run.fuel.is_empty(): return "the first drive needs a fuel stop"
        shown += 1
    Game.new_game("FLG")
    Game.state.cash = 99999.0
    for slot in ["gun", "engine", "belt", "sight", "gloves"]:
        if not Early.leads(): return "it stops before %d upgrades" % int(Game.CFG.early.lead_until)
        Game.buy_part(slot, 1)
    if Early.leads() or not Early.pick().is_empty(): return "it goes on after %d upgrades" % int(Game.CFG.early.lead_until)
    print("TRIP first load: the yellow button takes the best paid short one %d times of %d, until %d upgrades are owned" % [shown, shown, int(Game.CFG.early.lead_until)])
    return ""

func _arrive(at: String) -> Dictionary:      # drives there without driving
    Game.pending_run = Game.route(Game.state.at, at)
    return Game.finish_run("arrive", {"driven": float(Game.pending_run.miles), "stop": at})

func _loaded(pay := 1000.0) -> Dictionary:      # Flagstaff to Oklahoma City, by way of Albuquerque and Amarillo
    Game.new_game("FLG")
    t._open_gates()
    Game.state.cash = 0.0
    var j: Dictionary = t._test_job("trunk", "OKC")
    j.pay = pay
    Game.state.cargo = [j]
    return j

# Part of the pay on the way, never more than its share, never twice for the same ground, and the same money in all.
func _part() -> String:
    var share: float = Game.CFG.early.part_pay
    var j := _loaded()
    var got := []
    for at in ["ABQ", "AMA"]:
        var had: float = Game.state.cash
        var sum := _arrive(at)
        if sum.parts.size() != 1 or absf(float(Game.state.cash) - had - float(sum.parts[0].amount)) > 0.01: return "%s paid %s and the cash went from %d to %d" % [at, str(sum.parts), int(had), int(Game.state.cash)]
        var closer := 1.0 - Game.depot_miles(at, "OKC") / Game.depot_miles("FLG", "OKC")
        if absf(Early.paid(j) - 1000.0 * share * closer) > 2.6: return "%.0f%% of the way there it has paid $%d" % [closer * 100.0, int(Early.paid(j))]
        got.append(int(sum.parts[0].amount))
    # back and forth pays nothing more
    var at_most: float = Game.state.cash
    _arrive("ABQ")
    _arrive("AMA")
    if float(Game.state.cash) != at_most: return "driving back and forth paid $%d" % int(float(Game.state.cash) - at_most)
    j.due = 99.0
    var last := _arrive("OKC")
    if absf(float(Game.state.cash) - 1000.0) > 0.01 or absf(float(last.delivered[0].net) - (1000.0 - at_most)) > 0.01: return "in all it paid $%d, $%d of it at the drop" % [int(Game.state.cash), int(last.delivered[0].net)]
    # damaged and late: the cuts are on all of it
    j = _loaded()
    _arrive("AMA")
    j.cond = 30.0
    j.due = float(Game.state.day) - 3.0
    _arrive("OKC")
    var want := roundf(1000.0 * Game.cond_share({"cond": 30.0}) * maxf(float(Game.CFG.late_floor), 1.0 - Game.days_late({"due": j.due}, Game.state.day) * float(Game.CFG.late_fee_per_day)))
    if absf(float(Game.state.cash) - want) > 0.01: return "late and damaged it paid $%d in all, not $%d" % [int(Game.state.cash), int(want)]
    # not after a tow, and a wreck takes only what was still to come
    for kind in ["wreck", "gas", "quit"]:
        j = _loaded()
        Game.state.cash = 1000.0
        Game.pending_run = Game.route("FLG", "OKC")
        var sum: Dictionary = Game.finish_run(kind, {"driven": 500.0})
        if not sum.parts.is_empty() or float(Game.state.cash) != 1000.0 - Game.tow_fee(): return "a part was paid after %s" % kind
    # dropping it gives the part back, at another depot and where it came from
    j = _loaded()
    _arrive("ABQ")
    var part := Early.paid(j)
    if Game.drop_fee(j) != 100.0 + part: return "dropping it costs $%d, with $%d paid on the way" % [int(Game.drop_fee(j)), int(part)]
    _arrive("FLG")
    Game.drop_load(j)
    if float(Game.state.cash) != 0.0 or Early.paid(j) != 0.0 or not Game.state.board.has(j): return "taken home and off, it keeps $%d" % int(Game.state.cash)
    # what an ad saves after a wreck is worth what is still to come
    j = _loaded()
    _arrive("ABQ")
    part = Early.paid(j)
    Game.pending_run = Game.route("ABQ", "OKC")
    var wreck: Dictionary = Game.finish_run("wreck", {"driven": 100.0})
    if absf(SaveLoad.pay(wreck) - (1000.0 - part)) > 0.01 or absf(SaveLoad.worth(wreck) - (1000.0 * Game.cond_share({"cond": 50.0}) - part)) > 0.01: return "the saved load is worth $%d" % int(SaveLoad.worth(wreck))
    print("TRIP part pay: $1,000 to Oklahoma City pays %s on the way and the rest there; never twice, not after a tow, given back when dropped" % str(got))
    return ""

# The board after a fuel stop says what was paid and what is still on the car; the map says it before you go.
func _screens() -> String:
    Game.new_game("FLG")
    t._open_gates()
    var j: Dictionary = t._test_job("trunk", "OKC")
    j.pay = 1000.0
    Game.state.cargo = [j]
    t.main.go("map")
    await t._frames(6)
    var m: Node = t.main.current
    if m.sel != "OKC": return "the map does not open on the drop"
    var says := []
    for b in t._all_buttons(m, []): says.append(b.text + b.accessibility_name)
    var part := Early.part(j, "ABQ")
    if not says.any(func(s): return s.contains("Albuquerque") and s.contains("+%s" % UI.money(part))): return "the stop at Albuquerque does not say it pays %s: %s" % [UI.money(part), str(says)]
    if not says.any(func(s): return s.contains("Drive to Oklahoma City") and s.contains("Albuquerque")): return "the Drive button does not say where the first stop is: %s" % str(says)
    var s: RunSummary = await depot._end("arrive")
    if not s.cash_now.text.contains("%s on board" % UI.money(1000.0 - part)): return "the board says \"%s\"" % s.cash_now.text
    if s.haul < part or s.net <= 0.0: return "the part is not in the total"
    if UI.text_width(s.cash_now.text, s.cash_now.get_theme_font_size("font_size"), "chalk") > s.cash_now.size.x + 1.0: return "\"%s\" is cut off" % s.cash_now.text
    # the most there can be: every spot full and a big sum
    Game.state.at = "FLG"
    Game.state.cash = 12000.0
    Game.state.cargo = t._spots().map(func(s): return t._test_job(s, "AMA" if s == "trailer" else "OKC"))
    for x in Game.state.cargo: x.pay = 3500.0
    s = await depot._end("arrive")
    if s.sum.parts.size() != Game.state.cargo.size() or s.sum.parts.is_empty(): return "%d loads paid %d parts" % [Game.state.cargo.size(), s.sum.parts.size()]
    if UI.text_width(s.cash_now.text, s.cash_now.get_theme_font_size("font_size"), "chalk") > s.cash_now.size.x + 1.0: return "\"%s\" is cut off" % s.cash_now.text
    var bad: String = t._menu_ok("after a fuel stop", s.frame.sheet, Rect2(0, 0, 390, 300))
    if bad != "": return bad
    print("TRIP fuel stop: the map says \"+%s\", the board \"%s\"" % [UI.money(part), s.cash_now.text])
    return ""

# The upgrade that is named leaves money for the next stop. A pinned one is the player's own wish and may take all of it.
func _tag() -> String:
    var keep: float = Game.CFG.early.keep
    for cash in [120.0, 260.0, 270.0, 350.0, 500.0, 900.0, 3000.0]:
        Game.new_game("FLG")
        Game.state.cash = cash
        var it := Depot.afford()
        if not it.is_empty() and cash - Depot.bill() - float(it.cost) < keep: return "with $%d it names the %s for $%d" % [int(cash), it.name, int(it.cost)]
        if it.is_empty() and cash - Depot.bill() - keep >= 120.0: return "with $%d it names nothing" % int(cash)
    Game.state.cash = 240.0
    Savings.toggle({"slot": "wheels", "i": 1})
    if Depot.afford().get("slot", "") != "wheels": return "a pinned part he can pay for is not named"
    print("TRIP upgrade tag: leaves $%d after Service, a pinned part comes first" % int(keep))
    return ""

# A save from before: loads without the new field, a job without its miles.
func _saves() -> String:
    Game.new_game("ABQ")
    t._open_gates()
    var j: Dictionary = t._test_job(t._spots()[0], "OKC")
    j.merge({"from": "FLG", "miles": Game.depot_miles("FLG", "OKC"), "pay": 800.0}, true)
    var bare: Dictionary = t._test_job(t._spots()[1], "OKC")
    bare.erase("miles")
    Game.state.cargo = [j, bare]
    Game.state.cash = 77.0
    Game.save_game()
    if not Game.load_game() or Game.state.cargo.size() != 2 or float(Game.state.cash) != 77.0: return "an older save did not load as it was"
    if Early.paid(Game.state.cargo[0]) != 0.0 or Early.owed(Game.state.cargo[0]) != 800.0: return "an older load owes %d" % int(Early.owed(Game.state.cargo[0]))
    if Early.part(Game.state.cargo[1], "AMA") != 0.0: return "a load that does not say how far it goes pays a part"
    _arrive("AMA")
    var paid := Early.paid(Game.state.cargo[0])
    Game.save_game()
    if not Game.load_game() or paid <= 0.0 or Early.paid(Game.state.cargo[0]) != paid: return "what a load has paid is not saved"
    return ""

# "Hard swerving hurts your load" waits until the player knows what swerving is for.
func _walk() -> String:
    Game.new_game("FLG")
    Game.state.hints = Hints.all().map(func(h): return h.id).filter(func(id): return not id in ["grab", "sway"])
    Game.pending_run = Game.route("FLG", "ABQ")
    t.main.go("run")
    await t._frames(5)
    var run: Node = t.main.current
    run.calm = true
    run.hud.hints.tell("sway")
    if run.hud.hints.now("sway"): return "the load is mentioned before the first zombie was shaken off"
    Hints.mark("grab")
    if not run.hud.hints.now("sway"): return "after that it is not mentioned at all"
    t.main.go("garage")
    await t._frames(3)
    return ""

# Jobs opens on whichever spot the picked load is for, close to the open back seat too: all three placards stay on the screen and apart when the car is turned.
func _turn() -> String:
    Game.new_game("FLG")
    t.main.go("garage")
    await t._frames(3)
    var g = t.main.current
    var jobs: Array = g.spots.filter(func(s): return s[4] == "jobs")
    var behind := 0
    for open in Spots.ids():
        g.open_tab("jobs")
        g._pick(open)
        await t._frames(3)
        var free: Rect2 = g.frame.open_rect()
        for pitch in [0.12, 0.4, 0.8]:
            for k in range(36):
                g.goal.yaw = TAU * k / 36.0
                g.goal.pitch = pitch
                g._place_camera(1.0)
                g._place_tags()
                var shown := []
                for s in jobs:
                    var b: Button = g.pins[s[0]]
                    if g.cam.is_position_behind(g.rig.at(s[2])): behind += 1
                    if not b.visible: return "the %s tag is gone with the %s open (turn %d)" % [s[1], open, k]
                    var r := Rect2(b.position, b.size)
                    if not free.encloses(r): return "the %s tag is off the screen with the %s open (turn %d)" % [s[1], open, k]
                    for o in shown:
                        if r.intersects(o): return "two tags overlap with the %s open (turn %d)" % [open, k]
                    shown.append(r)
    if behind == 0 and Game.state.car == Cars.FIRST: return "no spot ever went behind the camera, so this proves nothing"
    print("TRIP tags on Jobs: all three stay on the screen all the way round, %d times with a spot behind the camera" % behind)
    return ""
