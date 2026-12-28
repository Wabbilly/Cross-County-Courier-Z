extends RefCounted
# The trip test's checks of what a run costs and pays: the one ammo multiplier (note N26), the cut for damaged cargo, calling a run off, dropping a load,
# and what a depot does for a broke player. Run by scripts/trip_test.gd;  --only=terms  runs just these.

var t: Node
var travel: RefCounted

func _init(test: Node) -> void:
    t = test
    travel = load("res://scripts/trip_test_travel.gd").new(test)

func run() -> String:
    for check in ["_ammo", "_pay", "_drop", "_broke", "_quit", "_quit_boss"]:
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call(check)
        Game.state = before
        Game.gates_changed()
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _near(a: float, b: float, by := 0.01) -> bool: return absf(a - b) <= by

# One number moves all of it, the price stays per round, warnings go by share, and a save keeps its share of a full bar.
func _ammo() -> String:
    var as_written: Node = load("res://scripts/game.gd").new()      # before the multiplier is worked in
    var fresh: Dictionary = as_written.CFG
    as_written.free()
    var more: float = fresh.ammo_more
    for c in [["reserve", fresh.ammo_max, Game.CFG.ammo_max], ["pack", fresh.pickups.ammo.rounds, Game.CFG.pickups.ammo.rounds], ["broke", fresh.broke.ammo, Game.CFG.broke.ammo]]:
        if not _near(float(c[2]), float(c[1]) * more, 0.51): return "the %s is %s rounds, not %s times %.2f" % [c[0], c[2], c[1], more]
    Game.state.ammo = 0.0
    if not _near(Game.fill_cost().ammo, Game.ammo_max() / 100.0 * float(Game.towns[Game.state.at].ammo)): return "a refill is not charged by the round"
    Game.save_game()
    for share in [0.0, 0.19, 0.5, 1.0]:
        for old in [600.0, 480.0, 0.0]:      # a save from before the field, saves from a build with another multiplier
            var s: Dictionary = Game.state.duplicate(true)
            if old == 600.0: s.erase("ammo_full")
            else: s.ammo_full = old if old > 0.0 else float(Game.CFG.ammo_max)
            var full: float = (600.0 if old == 600.0 else float(s.ammo_full)) * float(Game.car().share.ammo)      # (the field is the first car's reserve, a car holds its share of that)
            s.ammo = full * share
            var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
            f.store_string(JSON.stringify(s))
            f.close()
            if not Game.load_game(): return "a save with another reserve does not load"
            if not _near(float(Game.state.ammo) / Game.ammo_max(), share, 0.001): return "a save at %d%% of %d rounds came back at %d of %d" % [int(share * 100), int(full), int(Game.state.ammo), int(Game.CFG.ammo_max)]
            Game.save_game()
            Game.load_game()
            if not _near(float(Game.state.ammo) / Game.ammo_max(), share, 0.001): return "the ammo creeps when a save is loaded twice"
    print("TRIP ammo: reserve %d, pack %d, broke %d; saves keep their share" % [int(Game.CFG.ammo_max), int(Game.CFG.pickups.ammo.rounds), int(Game.CFG.broke.ammo)])
    return ""

# Full pay down to 75%, then less and less; late and damaged both count; the state on arrival is what counts, not after the depot's care.
func _pay() -> String:
    var C: Dictionary = Game.CFG.cargo
    if Game.cond_share({"cond": 100.0}) != 1.0 or Game.cond_share({"cond": C.full_pay}) != 1.0: return "a load at %d%% does not pay in full" % int(C.full_pay)
    var last := 1.0
    for cond in [74.0, 50.0, 25.0, 1.0, 0.01]:
        var s: float = Game.cond_share({"cond": cond})
        if s >= last or s < float(C.worst): return "a load at %s%% pays %.2f" % [cond, s]
        last = s
    if not _near(last, float(C.worst)): return "a nearly ruined load pays %.2f, not %.2f" % [last, float(C.worst)]
    var paid := []
    for c in [[100.0, "", 0.0], [75.0, "", 0.0], [37.5, "", 0.0], [37.5, "helpless", 0.0], [37.5, "", 2.0]]:
        Game.state.at = "FLG"
        Game.state.cash = 1000.0
        var j: Dictionary = t._test_job("trunk", "ABQ")
        j.merge({"pay": 1000.0, "cond": c[0], "person": c[1]}, true)
        Game.pending_run = Game.route("FLG", "ABQ")
        j.due = float(Game.state.day) + Game.run_days(Game.pending_run.miles) - c[2]
        Game.state.cargo = [j]
        var sum: Dictionary = Game.finish_run("arrive", {"driven": Game.pending_run.miles})
        var want := roundf(1000.0 * Game.cond_share({"cond": c[0]}) * (1.0 - c[2] * float(Game.CFG.late_fee_per_day)))
        if sum.delivered.size() != 1 or not _near(sum.delivered[0].net, want) or not _near(float(Game.state.cash) - 1000.0, want): return "a load at %d%%, %d days late, paid %s, not %d" % [int(c[0]), int(c[2]), str(sum.delivered), int(want)]
        if not _near(sum.delivered[0].cond_share, Game.cond_share({"cond": c[0]})) or sum.delivered[0].cond != c[0]: return "the delivery does not say what the damage cost"
        paid.append(int(want))
    print("TRIP pay: $1,000 for 100%%, 75%%, 37%%, a hurt passenger, 37%% and two days late: %s" % str(paid))
    return ""

# One taken on here goes back on the board for free. One from elsewhere costs a fee, on the tab if need be, and is gone.
func _drop() -> String:
    var here: Dictionary = t._test_job("trunk", "ABQ")
    var far: Dictionary = t._test_job("seat", "PHX")      # (in a car with two spots the first two share one: nothing here looks at where they are)
    far.merge({"id": 5, "from": "LAX", "pay": 800.0}, true)
    var cheap: Dictionary = t._test_job("trailer", "PHX")
    cheap.merge({"id": 6, "from": "LAX", "pay": 90.0}, true)
    Game.state.at = "FLG"
    here.merge({"id": 4, "from": "FLG"}, true)
    Game.state.cargo = [here, far, cheap]
    Game.state.cash = 30.0
    Game.state.trip = "PHX"
    var board: int = Game.state.board.size()
    if not Game.drop_load(here) or float(Game.state.cash) != 30.0 or Game.state.board.size() != board + 1 or Game.state.cargo.size() != 2: return "a load taken on here does not come off for free"
    if Game.drop_fee(far) != 80.0 or Game.drop_fee(cheap) != float(Game.CFG.drop.least): return "dropping costs $%d and $%d" % [int(Game.drop_fee(far)), int(Game.drop_fee(cheap))]
    if not Game.drop_load(far) or float(Game.state.cash) != -50.0 or Game.state.board.size() != board + 1 or Game.state.cargo.size() != 1: return "dropping a load from elsewhere did not charge the fee or put it back on the board"
    if Game.state.trip != "PHX": return "the trip was called off with another load still going there"
    if not Game.drop_load(cheap) or Game.state.trip != "" or not Game.state.cargo.is_empty(): return "nothing goes there any more, but the trip is still on"
    if Game.drop_load(far) or float(Game.state.cash) != -75.0: return "a load that is not on board was dropped"
    Game.save_game()
    if not Game.load_game() or float(Game.state.cash) != -75.0 or not Game.state.cargo.is_empty(): return "a dropped load came back with the save"
    print("TRIP drop: free here, $80 for an $800 load from elsewhere, $25 for a small one, on the tab")
    return ""

func _broke() -> String:
    var told := []
    for tier in [1, 2, 3, 4]:
        var towns: Array = travel._depots().filter(func(id): return Game.regions.tier_of(id) == tier)
        Game.state.at = towns[0]
        var to: String = ""
        for id in towns: if id != towns[0] and (to == "" or Game.depot_miles(towns[0], id) < Game.depot_miles(towns[0], to)): to = id
        Game.pending_run = Game.route(towns[0], to)
        Game.state.cargo = []
        Game.state.merge({"cash": 0.0, "ammo": 0.0, "health": 1.0}, true)
        Game.finish_run("wreck", {"driven": 0.0})
        var share: float = float(Game.state.health) / Game.max_health()
        if not _near(share, float(Game.CFG.broke.health[Game.regions.tier_of(Game.state.at) - 1]), 0.01): return "a broke car in danger %d leaves at %d%% health" % [tier, int(share * 100)]
        if float(Game.state.ammo) != float(Game.CFG.broke.ammo): return "a broke car in danger %d leaves with %d rounds" % [tier, int(Game.state.ammo)]
        told.append("%d%%" % int(round(share * 100.0)))
        Game.state.at = towns[0]      # with money in hand nobody is patched up
        Game.state.merge({"cash": 5000.0, "ammo": 0.0, "health": 5.0}, true)
        Game.finish_run("gas", {"driven": 0.0})
        if float(Game.state.health) != 5.0 or float(Game.state.ammo) != 0.0: return "a car with money was patched up for free"
    print("TRIP broke: health by danger %s, %d rounds" % [", ".join(told), int(Game.CFG.broke.ammo)])
    return ""

# Off the road for the tow fee, back to the last depot passed, the load still there. Not from a ramp, and only once. From the pause menu too.
func _quit() -> String:
    var run: Node = await travel._set_out("FLG", "OKC", ["OKC"], 3, true)
    if run.can_quit() or run.quit_run() or run.over != "": return "a run can be called off on the on-ramp"
    run.ramp_drive.skip()
    await t._frames(3)
    travel._jump(run, 420.0)      # past Albuquerque
    Game.state.cargo[0].cond = 60.0
    var cash: float = Game.state.cash
    var day: float = Game.state.day
    var costs: Dictionary = run.quit_costs()
    if costs.town != "ABQ" or costs.fee != Game.tow_fee(): return "calling it off would cost %s" % str(costs)
    run._pause()
    await t._frames(2)
    if not t.get_tree().paused: return "the run did not pause"
    if not run.quit_run() or t.get_tree().paused or run.over != "quit": return "the run cannot be called off from the pause menu"
    if run.quit_run(): return "a run was called off twice"
    var sum: Dictionary = await travel._arrive(run)
    if sum.is_empty() or sum.kind != "quit" or Game.state.at != "ABQ": return "calling it off ended %s at %s" % [sum.get("kind", "nowhere"), Game.state.at]
    if not _near(cash - float(Game.state.cash), Game.tow_fee()) or float(Game.state.day) != day + 0.5: return "the tow cost $%d" % int(cash - float(Game.state.cash))
    if Game.state.cargo.size() != 1 or Game.state.trip != "OKC": return "the load or the rest of the trip is gone"
    if float(Game.state.cargo[0].cond) != 60.0 + float(Game.CFG.arrival_restore): return "the depot did not look after the load"
    # going up an exit it is too late
    run = await travel._set_out("FLG", "ABQ", ["ABQ"])
    travel._to_exit(run, 60.0)
    for i in range(200):
        await t._frames(1)
        if run.ramp_drive.doing == "out": break
    if run.ramp_drive.doing != "out" or run.can_quit() or run.quit_run(): return "a run can be called off on the exit ramp"
    await travel._arrive(run)
    print("TRIP quit: from mile 420 back to Albuquerque for $%d, load and trip kept; not on a ramp" % int(Game.tow_fee()))
    return ""

func _quit_boss() -> String:
    var boss = load("res://scripts/trip_test_boss.gd").new(t)
    boss._shut_all()
    var r: Node = await boss._fight("south", 0.45)
    if r.boss.state != "fight": return "no boss fight to turn back from"
    Game.state.cargo = [t._test_job("trunk", Game.state.at)]
    var cash: float = Game.state.cash
    if r.quit_costs().fee != 0.0: return "turning back from a boss says it costs a tow"
    if not r.quit_run() or r.over != "turn": return "calling it off in a boss fight is not turning back (%s)" % r.over
    var sum: Dictionary = await travel._arrive(r)
    if sum.get("kind", "") != "turn" or not Game.held("south") or Game.state.cargo.size() != 1 or float(Game.state.cash) != cash: return "turning back from a boss cost something: %s" % str(sum)
    print("TRIP quit at a boss: turned back with the load, no tow, the road still shut")
    return ""
