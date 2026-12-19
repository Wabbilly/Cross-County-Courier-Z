extends RefCounted
# The trip test's checks of travel and progression (notes N12, N14, N17, N18): regions and gates, pay and boards, what only one region
# sells, free travel, driving past depots, arrivals and departures. Run by scripts/trip_test.gd;  --only=travel  runs just these.

var t: Node

func _init(test: Node) -> void:
    t = test

func run() -> String:
    for check in ["_regions", "_gates", "_boards", "_extras", "_free_travel", "_depart", "_past", "_exit", "_dry", "_no_miss", "_depot", "_each_tier"]:
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call(check)
        Game.state = before
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _depots() -> Array: return Game.towns.keys().filter(func(id): return Game.towns[id].depot)

# ----- danger tiers: every state has one, a trip reads them in order, and they bite: more zombies, tougher, capped with the car's own
func _regions() -> String:
    var wrong: Array = Game.regions.problems()
    if not wrong.is_empty(): return "regions: " + ", ".join(wrong)
    var tiers := {}
    for id in _depots(): tiers[Game.regions.tier_of(id)] = int(tiers.get(Game.regions.tier_of(id), 0)) + 1
    for k in [1, 2, 3, 4]:
        if not tiers.has(k): return "no depot in danger tier %d" % k
    var there: Dictionary = Game.route("FLG", "AMA")
    var back: Dictionary = Game.route("AMA", "FLG")
    var line := 0.0
    for l in Game.trip_track(there).lines:
        if l.to == "TX": line = float(l.at)
    if Game.danger_tier(there, 0.0) != 1 or Game.danger_tier(there, line - 1.0) != 1 or Game.danger_tier(there, line + 1.0) != 2 or Game.danger_tier(there, float(there.miles)) != 2:
        return "the danger does not change at the Texas line"
    if Game.danger_tier(back, 0.0) != 2 or Game.danger_tier(back, float(back.miles) - line + 1.0) != 1: return "the danger does not read backwards"
    # home to the far corner: it never gets there without passing through every step up
    var seen := {}
    for s in Game.regions.spans(Game.route("FLG", "BOS")): seen[int(s.tier)] = true
    if seen.size() != 4: return "Flagstaff to Boston meets tiers %s" % str(seen.keys())
    var last := Vector2.ZERO
    for owned in [0.0, 1.0]:
        for slot in Game.CFG.slots: Game.state.owned[slot] = range(Game.CFG.slots[slot].parts.size()) if owned > 0.0 else [0]
        last = Vector2.ZERO
        for k in [1, 2, 3, 4]:
            var z: Vector2 = Game.zombie_threat(k)
            if z.x < last.x or z.y < last.y: return "tier %d is easier than tier %d" % [k, k - 1]
            if z.x > float(Game.CFG.danger.most.count) + 0.001 or z.y > float(Game.CFG.danger.most.tough) + 0.001: return "tier %d goes past the cap: %s" % [k, str(z)]
            last = z
    if Game.zombie_threat(1) != Vector2(Game.zombie_count_mult(), Game.zombie_tough_mult()): return "home is not as it was"
    # in a run: the same car meets more and tougher zombies past the state line
    Game.state.at = "FLG"
    Game.pending_run = there
    t.main.go("run")
    await t._frames(2)
    var r: Node = t.main.current
    var home := Vector2(r.threat_n, r.threat_t)
    r.prog = line + 2.0
    await t._frames(2)
    if r.threat_n < home.x or r.threat_t < home.y or (r.threat_n == home.x and r.threat_t == home.y): return "a run does not get harder past the line"
    print("TRIP regions: %d regions, depots by danger %s; the Texas line turns 1 into 2 both ways; capped at %.1fx zombies, %.2fx as tough" % [Game.regions.list.size(), str(tiers), float(Game.CFG.danger.most.count), float(Game.CFG.danger.most.tough)])
    return ""

# ----- gates (note N9): a road shut by a gate is shut for everything
func _gates() -> String:
    var regions: Regions = Game.regions
    for i in range(Game.roads.size()):
        if Game.gate_closed(i): return "a road is closed and there is no gate"
    var data := {"regions": regions.list, "gates": [{"id": "test", "a": "AMA", "b": "ABQ", "boss": "hauler"}]}
    var real := {"regions": regions.list, "gates": regions.gates}
    var road := -1
    var chain: Array = Game.route("ABQ", "AMA").stops      # the gate goes on the last road of the way to Amarillo
    data.gates[0].b = chain[-2]
    Game.state.at = "ABQ"
    Game.state.cargo = [t._test_job("trunk", "AMA")]
    var open_way: Dictionary = Game.route("ABQ", "AMA")
    regions.read(data)
    road = regions.road_of(data.gates[0])
    Game.gates_changed()
    var error := _shut(road, open_way)
    regions.read(real)
    Game.state["gates"] = []
    Game.gates_changed()
    if error == "" and Game.route("ABQ", "AMA").legs != open_way.legs: error = "the road did not open again"
    if error != "": return error
    print("TRIP gates: a gate at Amarillo is driven round by routes, boards and the map, moves no load out of reach, tows nobody past it, and opens when beaten")
    return ""

func _shut(road: int, open_way: Dictionary) -> String:
    if road < 0 or not Game.gate_closed(road): return "the test gate does not close its road"
    var uses := func(r: Dictionary) -> bool: return r.legs.any(func(l): return int(l.road) == road)
    var round_way: Dictionary = Game.route("ABQ", "AMA")
    if round_way.is_empty() or uses.call(round_way) or float(round_way.miles) <= float(open_way.miles): return "the route still goes through the gate"
    for at in ["ABQ", "FLG", "OKC"]:
        Game.state.at = at
        for i in range(6):
            Game.refresh_board()
            for j in Game.state.board:
                if uses.call(Game.route(at, j.dest)): return "a job to %s goes through the gate" % j.dest
                if not is_equal_approx(float(j.miles), Game.depot_miles(at, j.dest)): return "a job counts the miles of the closed road"
    Game.state.at = "ABQ"
    var reach: Dictionary = MapRange.reach("ABQ", Game.full_range())
    var a := Vector2(Game.towns[Game.roads[road].a].x, Game.towns[Game.roads[road].a].y)
    var b := Vector2(Game.towns[Game.roads[road].b].x, Game.towns[Game.roads[road].b].y)
    if reach.one.any(func(s): return (s[0] == a and s[1] == b) or (s[0] == b and s[1] == a)): return "the map marks the closed road as in reach"
    # every way to one depot shut: the load for it is left at an open depot instead
    var shut := []
    for e in Game.adj["AMA"]: shut.append({"id": "g%d" % e.road, "a": "AMA", "b": e.to, "boss": "hauler"})
    var job: Dictionary = Game.state.cargo[0]
    Game.regions.read({"regions": Game.regions.list, "gates": shut})
    Game.gates_changed()
    if Game.plan_trip("AMA").kind != "far": return "a depot behind gates can still be picked"
    if job.dest == "AMA" or Game.depot_miles("ABQ", job.dest) == INF: return "a load is stranded behind the gate (%s)" % job.dest
    # a wreck just past a gate tows back, not on
    Game.pending_run = open_way
    Game.state.health = 0.0
    var sum: Dictionary = Game.finish_run("wreck", {"driven": float(open_way.miles) - 1.0})
    if sum.at == "AMA": return "a wreck was towed past the gate"
    Game.state["gates"] = shut.map(func(g): return g.id)
    Game.gates_changed()
    if Game.gate_closed(int(Game.adj["AMA"][0].road)): return "a beaten gate stays shut"
    return ""

# ----- pay and boards: more a mile the farther and the more dangerous, a long haul on every board that this car can finish, and it pays best
func _boards() -> String:
    var rate := func(slot: String, a: String, b: String) -> float: return Game.job_pay(slot, a, b, Game.depot_miles(a, b)) / Game.depot_miles(a, b)
    if Game.job_pay("trunk", "FLG", "PHX", 1200.0) / 1200.0 <= Game.job_pay("trunk", "FLG", "PHX", 300.0) / 300.0: return "a longer haul does not pay more a mile"
    if rate.call("trunk", "FLG", "LAX") <= rate.call("trunk", "FLG", "ABQ"): return "a job into a tougher region pays no more a mile"
    if Game.job_pay("trunk", "BOS", "CLE", 600.0) >= Game.job_pay("trunk", "BOS", "PIT", 600.0): return "going back toward home pays as well as staying out"
    var slots := [["stock", 0], ["big tank", 1]]
    var corners := {}
    var gap := []
    var kept: Dictionary = Game.state.duplicate(true)
    for s in slots:
        Game.state.fit["tank"] = s[1]
        Game.state.owned["tank"] = [0, 1, 2]
        Game.state.fit["roof"] = 0
        Game.state.cargo = []
        for at in _depots():
            Game.state.at = at
            for i in range(4):
                Game.refresh_board()
                var longs: Array = Game.state.board.filter(func(j): return j.long)
                if longs.size() != 1: return "%s has %d long hauls on its board (%s)" % [at, longs.size(), s[0]]
                var l: Dictionary = longs[0]
                if not Game.job_reach(l).ok: return "the long haul from %s to %s cannot be finished on the %s" % [at, l.dest, s[0]]
                if Game.regions.of_town(l.dest).id == Game.regions.of_town(at).id: return "the long haul from %s stays in its region" % at
                if not Game.outward(at, l.dest): corners["%s (%s)" % [at, s[0]]] = true
                var best: Dictionary = l
                var home := 0.0
                for j in Game.state.board:
                    if float(j.pay) > float(best.pay): best = j
                    if not j.long and not Game.outward(at, j.dest): home = maxf(home, float(j.pay))
                if best.id != l.id and not Game.outward(at, best.dest): return "the best money at %s stays home: %s to %s" % [at, best.name, best.dest]
                if at == "FLG" and home > 0.0: gap.append(float(l.pay) / home)
                if at == "FLG" and s[1] == 0 and i == 0: print("TRIP boards: Flagstaff: " + ", ".join(Game.state.board.map(func(j): return "%s%s to %s %d mi $%d" % ["LONG " if j.long else "", j.name, j.dest, int(j.miles), int(j.pay)])))
    Game.state = kept
    gap.sort()
    print("TRIP boards: every depot has one long haul this car can finish, and the best money leads outward; no way further out from %s; at Flagstaff it pays %.1f times the best job that stays" % [str(corners.keys()), gap[gap.size() / 2]])
    return ""

# ----- extras: one region sells each, they are kept, go on and off for free anywhere, do what they say, and no T1 to T4 part needs one
func _extras() -> String:
    for slot in Game.CFG.slots:
        for q in Game.CFG.slots[slot].parts:
            if q.has("region") or q.has("extra"): return "a %s part is tied to a region" % slot
    Game.state.cash = 99999.0
    Game.state.extras = []
    Game.state.extras_on = []
    var shops := {}
    for at in _depots(): shops[Game.regions.of_town(at).id] = at
    var n := 0
    for id in shops:
        Game.state.at = shops[id]
        var r: Dictionary = Game.regions.by_id[id]
        for what in ["part", "paint", "livery"]:
            var thing := String(r.sells.get(what, ""))
            if thing == "": continue
            var elsewhere: String = shops.values()[0] if shops.values()[0] != shops[id] else shops.values()[1]
            Game.state.at = elsewhere
            if Game.extra_state(what, thing) != "elsewhere" or Game.buy_extra(what, thing): return "%s is sold outside %s" % [thing, r.name]
            Game.state.at = shops[id]
            if not Game.buy_extra(what, thing) or Game.extra_state(what, thing) != "owned" or Game.buy_extra(what, thing): return "%s cannot be bought once in %s" % [thing, r.name]
            n += 1
    for id in Game.CFG.extras:
        var gives: String = Game.CFG.extras[id].gives.keys()[0]
        if not is_equal_approx(Game.perk(gives), float(Game.CFG.extras[id].gives[gives])): return "%s does nothing" % id
        Game.fit_extra(id, false)
        if Game.perk(gives) != 1.0: return "%s still works after it came off" % id
        Game.fit_extra(id, true)
    if Game.livery_look("Midnight") != ["Stripes", "#c79a3a"] or Game.look().extras.size() != Game.CFG.extras.size(): return "the car does not show its extras"
    # they survive the save, and a save from before they existed loads
    Game.save_game()
    var was: Array = Game.state.extras.duplicate()
    if not Game.load_game() or Game.state.extras != was or Game.state.extras_on.size() != was.size(): return "extras are lost in the save"
    var old: Dictionary = Game.state.duplicate(true)
    for key in ["extras", "extras_on", "gates", "trip"]: old.erase(key)
    for j in old.cargo + old.board:
        j.erase("long")
        j.erase("special")
    var fixed: Dictionary = Game._repaired(JSON.parse_string(JSON.stringify(old)))
    if fixed.extras != [] or fixed.trip != "" or fixed.gates != [] or float(fixed.cash) != float(old.cash) or fixed.owned.size() != old.owned.size(): return "a save from before the regions does not load whole"
    print("TRIP extras: %d things, each sold in one region only, kept in the save, on and off for free; an older save loads without them" % n)
    return ""

# ----- free travel (note N14): any depot in reach can be driven to, empty or loaded, and the map says what it does to the loads
func _free_travel() -> String:
    Game.state.at = "FLG"
    Game.state.cargo = []
    Game.state.board = []
    Game.state.trip = ""
    Game.state.day = 1.0
    Game.state.fit["tank"] = 0
    Game.state.fit["roof"] = 0
    Game.state.gas = 5.0
    Game.state.cash = 500.0
    # empty: the same reach as the jobs have, nothing paid, gas paid for
    var reach: Dictionary = MapRange.reach("FLG", Game.full_range())
    for id in _depots():
        if id != "FLG" and reach.far.has(id) != (Game.plan_drive(id).kind != "far"): return "the map and the planner disagree about %s" % id
    t.main.go("map")
    await t._frames(3)
    t.main.current._select("LAS", false)
    await t._frames(4)
    if not t._press("Drive here"): return "no Drive here button for a depot with no drop"
    await t._frames(4)
    if t.main.screen != "run" or Game.pending_run.to != "LAS": return "Drive here did not set off"
    var paid := 500.0 - float(Game.state.cash)
    if paid <= 0.0: return "the gas of an empty run is free"
    var before: float = Game.state.cash
    var sum: Dictionary = Game.finish_run("arrive", {"driven": float(Game.pending_run.miles)})
    if sum.at != "LAS" or float(Game.state.cash) != before or not sum.delivered.is_empty() or Game.state.trip != "": return "an empty run did not simply arrive: %s" % str(sum)
    # loaded: the way to a place with no drop stops at the drops on it, and every other load is told what the detour costs it
    Game.state.at = "FLG"
    Game.state.day = 1.0
    Game.state.cargo = [t._test_job("trunk", "ABQ"), t._test_job("seat", "LAX")]
    Game.state.cargo[0].due = 4.0
    Game.state.cargo[1].due = 4.0
    var plan: Dictionary = Game.plan_drive("AMA")
    if plan.run.to != "ABQ" or plan.run.final != "AMA" or plan.marks.map(func(m): return m.town) != ["ABQ", "AMA"]: return "a drop on the way is not a stop: %s" % str(plan.marks)
    var after: Array = Game.after_detour(plan)
    if after[0].late > 0.0 or after[0].day != 2.0: return "the drop on the way is told the wrong day"
    if after[1].late <= 0.0 or after[1].share >= 1.0 or after[1].day <= float(plan.marks[-1].day): return "the detour costs the other load nothing"
    t.main.go("map")
    await t._frames(3)
    t.main.current._select("AMA", false)
    await t._frames(4)
    var words := _words(t.main.current)
    if not words.contains("due day 4") or not words.contains("off"): return "the map does not show what the detour does to the loads"
    if not t._press("Drive to Albuquerque"): return "the way past a drop does not offer the drop"
    await t._frames(4)
    Game.state.cargo[1].cond = 60.0
    sum = Game.finish_run("arrive", {"driven": float(Game.pending_run.miles)})
    if sum.delivered.size() != 1 or Game.state.cargo.size() != 1 or Game.state.trip != "AMA": return "the rest of the trip was forgotten"
    # with a trailer on, the towing range counts
    Game.state.at = "FLG"
    Game.state.trip = ""
    Game.state.cargo = [t._test_job("trailer", "ABQ")]
    if Game.plan_drive("SLC").kind != "far" or Game.plan_drive("SLC").get("after_trailer", "") != "ABQ" or Game.plan_drive("LAX").kind == "far": return "free travel does not use the towing range"
    print("TRIP free travel: an empty drive pays nothing and costs %s of gas, a loaded one stops at the drop on its way and shows the other load late, the towing range holds" % UI.money(paid))
    return ""

# ----- driving past depots, exits, arrivals and departures (notes N17 and N18)
func _set_out(from: String, to: String, jobs := [], tank := 0, depart := false) -> Node:
    Game.state.at = from
    Game.state.trip = ""
    Game.state.cargo = jobs.map(func(d): return t._test_job("trunk", d))
    Game.state.cash = 500.0
    Game.state.fit["tank"] = tank
    Game.state.fit["roof"] = 0
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.set_off(Game.plan_drive(to).run)
    Game.state.gas = Game.tank_gal()
    Game.pending_run.depart = depart
    t.main.go("run")
    await t._frames(2)
    return t.main.current

func _jump(run: Node, mile: float) -> void:      # down the road to this mile, with nothing on it
    run.prog = mile
    for z in run.zs: z.st = "dead"
    for m in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: m.jump()
    for e in [run.race, run.roadblock]: e.at_miles = -1.0
    run.raiders.plan = []

func _to_exit(run: Node, metres: float) -> void:      # this far before the next depot's ramp leaves the road
    _jump(run, (float(run.exits.next.at) - metres) / run.ramps.mpm)

# A run starts on the on-ramp, in front of the mirror camera, and the player has the wheel within a few seconds.
func _depart() -> String:
    var run: Node = await _set_out("FLG", "ABQ", ["ABQ"], 0, true)
    if run.ramp_drive.doing != "in" or not run.takeover.is_valid(): return "a run does not start on the on-ramp"
    if run.car_x < run.ROAD_HALF: return "the car does not start on the ramp but at %.1f m" % run.car_x
    var gas: float = Game.state.gas
    var n := 0
    while run.ramp_drive.doing != "" and n < 300:
        await t._frames(1)
        n += 1
        if not run.zs.filter(func(z): return z.st != "wait" and z.z > -60.0).is_empty(): return "zombies are on the car before the player has the wheel"
    if n < 45 or n > 180: return "the departure takes %.1f seconds" % (n / 30.0)
    if absf(run.car_x - run.LANES[3]) > 0.4 or run.takeover.is_valid() or run.hud_ctl.modulate.a < 1.0 or run.speed < 0.7: return "the player does not get the wheel in a lane at speed (x %.1f, speed %.2f)" % [run.car_x, run.speed]
    if run.prog <= 0.0 or Game.state.gas >= gas or run.prog > 8.0: return "the departure took %.1f miles" % run.prog
    # a tap skips it
    run = await _set_out("FLG", "ABQ", ["ABQ"], 0, true)
    var ev := InputEventMouseButton.new()
    ev.button_index = MOUSE_BUTTON_LEFT
    ev.pressed = true
    run.ramp_drive._unhandled_input(ev)
    await t._frames(2)
    if run.ramp_drive.doing != "" or absf(run.car_x - run.LANES[3]) > 0.6: return "a tap does not skip the departure"
    print("TRIP departure: from the on-ramp into the third lane in %.1f seconds, a tap skips it" % (n / 30.0))
    return ""

# One run goes on past depots. Its events are rolled for every stretch, its days and miles count to where it ends, and it is one run.
func _past() -> String:
    var to := "OKC"
    var run: Node = await _set_out("FLG", to, [to], 3)
    var e: RunExits = run.exits
    if e.depots.size() < 3 or Game.pending_run.to != to: return "Flagstaff to Oklahoma City passes %d depots" % (e.depots.size() - 1)
    if e.kind(e.depots[-1]) != "stop" or e.kind(e.depots[0]) == "stop": return "the stops are not where the drops are"
    var sum_secs := 0.0
    for s in e.parts: sum_secs += Game.run_seconds(float(s.to) - float(s.from))
    if absf(run.miles / run.mi_per_sec - sum_secs) > 0.1: return "a long trip is squeezed into %.0f seconds" % (run.miles / run.mi_per_sec)
    var passed := []
    for i in range(e.depots.size() - 1):
        var d: Dictionary = e.next
        _to_exit(run, 500.0)
        Game.state.gas = Game.tank_gal()
        Game.state.health = Game.max_health()
        var n := 0
        while e.next == d and run.over == "" and n < 900:
            run.car_tx = run.LANES[1]
            await t._frames(1)
            n += 1
        if run.over != "": return "the car took the exit at %s by itself" % d.town
        passed.append(d.town)
        # past the depot the next stretch begins: its own events are rolled
        run.race.at_miles = -1.0
        run.raiders.plan = []
        _jump(run, e.depot_mile(d) - 1.0)
        n = 0
        while run.prog < e.depot_mile(d) + 0.5 and n < 300:
            await t._frames(1)
            n += 1
        if e.at_part != i + 1: return "stretch %d did not begin at %s" % [i + 1, d.town]
    var at: Array = []
    run.race.at_miles = -1.0
    run.raiders.plan = []
    for i in range(60):
        e._roll(1)
        for p in run.raiders.plan: at.append(float(p.at))
        if run.race.at_miles >= 0.0: at.append(run.race.at_miles)
    if at.is_empty() or at.any(func(m): return m < float(e.parts[1].from) or m > float(e.parts[1].to)): return "events of a stretch are rolled outside it"
    var left: Node = run
    _to_exit(run, 400.0)
    run.race.at_miles = -1.0
    run.raiders.plan = []
    var sum: Dictionary = await _arrive(left)
    if sum.is_empty() or Game.state.at != to or sum.delivered.size() != 1 or Game.state.trip != "": return "the long run did not end at its drop: %s" % str(sum)
    var miles := Game.depot_miles("FLG", to)
    if absf(float(sum.driven) - miles) > 1.0: return "%d miles driven count as %d" % [int(miles), int(sum.driven)]
    print("TRIP past depots: Flagstaff to Oklahoma City is one run of %d miles and %.0f seconds past %s, with events rolled for each of its %d stretches" % [int(miles), sum_secs, ", ".join(passed), e.parts.size()])
    return ""

func _arrive(run: Node) -> Dictionary:      # drives on until the summary is up
    var n := 0
    while not run.hud.has("done") and n < 1800:
        await t._frames(1)
        n += 1
    if not run.hud.has("done"): return {}
    for c in run.hud.mid.get_parent().get_children():
        if c is RunSummary: return c.sum
    return {}

# An exit nobody planned: steering into the lane ends the run at that depot, and the rest of the trip stays planned.
func _exit() -> String:
    var run: Node = await _set_out("FLG", "OKC", ["OKC"], 3)
    var d: Dictionary = run.exits.next
    _to_exit(run, 420.0)
    var day: float = Game.state.day
    var n := 0
    var lane := 0.0
    while run.over == "" and n < 900:
        if run.exits.metre() > float(d.at) - 120.0: run.car_tx = 99.0
        await t._frames(1)
        lane = maxf(lane, run.car_x)
        if run.car_x > run.ROAD_HALF and run.exits.right() > run.ROAD_HALF + 2.0 and run.exits.on_shoulder(): return "the exit lane slows the car like the shoulder"
        if run.car_x > run.exits.right() + 0.3: return "the car leaves the far side of the exit lane"
        n += 1
    if run.over != "arrive" or run.exits.taken.get("town", "") != d.town or run.ramp_drive.doing != "out": return "steering into the lane did not take the exit at %s" % d.town
    # the camera lets go, the car drives up the ramp out of sight, nothing can hurt it, and it is over in a few seconds
    var hp: float = Game.state.health
    var stood: Vector3 = Vector3.ZERO
    var still := 0
    n = 0
    while run.ramp_drive.doing == "out" and n < 400:
        await t._frames(1)
        if run.cam.global_position.distance_to(stood) < 0.02: still += 1
        stood = run.cam.global_position
        n += 1
    if n < 60 or n > 240 or still < 30: return "the exit camera stands still for %.1f of %.1f seconds" % [still / 30.0, n / 30.0]
    if run.rig.global_position.distance_to(run.cam.global_position) < 60.0: return "the car is still by the camera at the end"
    if Game.state.health != hp: return "the car was hurt on the exit ramp"
    var sum: Dictionary = await _arrive(run)
    if Game.state.at != d.town or Game.state.trip != "OKC" or Game.state.cargo.size() != 1: return "the depot off the plan did not keep the trip and the load: %s, trip %s" % [Game.state.at, Game.state.trip]
    if absf(float(sum.driven) - Game.depot_miles("FLG", d.town)) > 1.0 or float(Game.state.day) != day + Game.run_days(float(sum.driven)): return "miles and days do not stop at the exit"
    Game.save_game()
    Game.load_game()
    if Game.state.trip != "OKC": return "the rest of the trip is lost in the save"
    await t._frames(60)
    if not t._press("Carry on"): return "the summary does not offer to carry on"
    await t._frames(40)
    if t.main.screen != "map" or t.main.current.sel != "OKC": return "carrying on does not open the rest of the trip"
    if not t._press("Drive to Oklahoma City"): return "the rest of the trip cannot be driven"
    await t._frames(4)
    if t.main.screen != "run" or Game.pending_run.to != "OKC": return "the rest of the trip does not set off"
    # the arrival can be skipped with a tap too
    run = await _set_out("FLG", "ABQ", ["ABQ"])
    _to_exit(run, 120.0)
    n = 0
    while run.over == "" and n < 300:
        await t._frames(1)
        n += 1
    await t._frames(15)
    var ev := InputEventScreenTouch.new()
    ev.pressed = true
    run.ramp_drive._unhandled_input(ev)
    await t._frames(3)
    if not run.hud.has("done"): return "a tap does not skip the arrival"
    print("TRIP exit: steering into the lane at %s ends the run there with the trip still planned, the camera stands still and turns, a tap skips it" % d.town)
    return ""

# A fuel stop can be skipped. The car says so as hard as it can, and then runs dry.
func _dry() -> String:
    var run: Node = await _set_out("FLG", "AMA", ["AMA"])
    var e: RunExits = run.exits
    if Game.pending_run.fuel != ["ABQ"] or e.kind(e.next) != "fuel": return "Albuquerque is not the fuel stop to Amarillo: %s" % str(Game.pending_run.fuel)
    _to_exit(run, 620.0)
    Game.state.gas = Game.gallons_for(60.0)
    var flashed := false
    var said := false
    var n := 0
    var d: Dictionary = e.next
    while e.next == d and run.over == "" and n < 900:
        run.car_tx = run.LANES[1]
        await t._frames(1)
        n += 1
        if e.tag != "low": return "gas for 60 miles counts as %s with 310 to go" % e.tag
        if e.boards.any(func(b): return is_instance_valid(b[1]) and b[1].visible): flashed = true
        if String(run.hud.msg.text).contains("LOW FUEL"): said = true
    if run.over != "" or not flashed or not said: return "skipping a needed fuel stop is not warned about (sign %s, words %s, over '%s')" % [flashed, said, run.over]
    while run.over == "" and n < 5000:
        for k in run.pickups.timers: run.pickups.timers[k] = 1e9      # no gas cans
        run.car_tx = run.LANES[1]
        Game.state.health = Game.max_health()
        await t._frames(1)
        n += 1
    if run.over != "gas": return "the car did not run dry after the skipped stop but ended '%s'" % run.over
    var where: float = run.prog
    await _arrive(run)
    if Game.state.at == "" or Game.state.cargo.is_empty(): return "running dry past a skipped stop loses the load"
    # enough gas: green; enough for the next depot only: amber
    run = await _set_out("FLG", "OKC", ["OKC"], 3)
    _to_exit(run, 600.0)
    var need: Dictionary = run.exits.needs()
    for c in [[float(need.end) * 1.2, "good"], [float(need.after) * 1.2, "tight"], [float(need.next) * 1.5, "low"]]:
        Game.state.gas = minf(Game.tank_gal(), Game.gallons_for(c[0]))
        if run.exits.gas_tag() != c[1] and Game.full_range() > c[0]: return "gas for %d miles is tagged %s" % [int(c[0]), run.exits.gas_tag()]
    print("TRIP fuel: skipping the stop at Albuquerque flashes LOW FUEL over its signs, and the car runs dry at mile %d of 640" % int(where))
    return ""

# The depot where a load is due cannot be missed, whoever drives and however hard the wheel is pulled the other way. The road goes quiet first.
func _no_miss() -> String:
    for seat in ["drive", "gun"]:
        var run: Node = await _set_out("FLG", "ABQ", ["ABQ"])
        if seat == "gun": run._swap_seat()
        _to_exit(run, 700.0)
        var n := 0
        var fresh := 0
        var chased := false
        while run.over == "" and n < 1200:
            if seat == "drive": run.steer_by(-40.0)
            if not chased and run.exits.metre() > float(run.exits.next.at) - 320.0:
                run.raiders.spawn("technical")
                chased = true
            Game.state.health = Game.max_health()
            var q: bool = run.exits.quiet()
            for z in run.zs:
                if not z.has("noted"):
                    z.noted = true
                    if q and not z.has("veh"): fresh += 1
            await t._frames(1)
            n += 1
        if run.over != "arrive" or run.exits.taken.get("town", "") != "ABQ": return "the drop was missed from the %s seat (%s)" % [seat, run.over]
        if fresh > 1: return "%d zombies turned up right before the exit" % fresh
        if run.raiders.busy() or not run.events.any(func(x): return String(x).begins_with("Held off")): return "a raider is still fighting on the exit ramp"
        await _arrive(run)
        if Game.state.cargo.size() != 0: return "the drop was not made"
    # from the gunner's seat the driver also makes the fuel stops
    var r: Node = await _set_out("FLG", "AMA", ["AMA"])
    r._swap_seat()
    _to_exit(r, 400.0)
    await _arrive(r)
    if Game.state.at != "ABQ" or Game.state.trip != "AMA": return "the AI driver drove past the fuel stop"
    print("TRIP stops: the drop is never missed, from either seat; the road goes quiet before it; the AI driver stops for gas where the plan says so")
    return ""

# Every depot ahead stands at the top of its ramp, in sight from the road, and costs two draw calls.
func _depot() -> String:
    var run: Node = await _set_out("FLG", "ABQ", ["ABQ"])
    var r: Dictionary = run.exits.next
    _to_exit(run, 300.0)
    await t._frames(2)
    if run.depots.standing.size() != 1: return "%d depots stand beside the road" % run.depots.standing.size()
    var n: Node3D = run.depots.standing[0][1]
    var shown := 0
    for c in [n] + n.get_children(): if c is MeshInstance3D and c.mesh: shown += c.mesh.get_surface_count()
    if shown > 2: return "a depot takes %d draw calls" % shown
    var plot := RunDepot.plot()
    if plot.position.x < run.ramps.edges(r, float(r.to) - 1.0).y - 60.0: return "the depot stands on the road"
    if float(r.rise) <= 0.0: return "the depot is not up its ramp"
    print("TRIP depot: it stands %d m off the road, %.1f m up, in %d draw calls" % [int(plot.position.x), float(r.rise), shown])
    return ""

# A run in each danger tier, from setting off to the depot, with everything on.
func _each_tier() -> String:
    var out := []
    for pair in [["FLG", "PHX"], ["LAX", "SAN"], ["CHI", "IND"], ["NYC", "PHL"]]:
        if not Game.towns.has(pair[0]) or not Game.towns.has(pair[1]): return "no depot %s" % str(pair)
        var run: Node = await _set_out(pair[0], pair[1], [pair[1]], 1, true)
        var n := 0
        var most := 0
        while not run.hud.has("done") and n < 4000:
            Game.state.health = maxf(Game.state.health, Game.max_health() * 0.5)
            t._bot(run, 1.0 / 30.0)
            await t._frames(1)
            most = maxi(most, run.zs.filter(func(z): return z.st == "walk").size())
            n += 1
        if Game.state.at != pair[1] or run.over == "wreck": return "the run %s to %s ended %s at %s" % [pair[0], pair[1], run.over, Game.state.at]
        out.append("tier %d %s to %s: %.0f s, %d kills, at most %d zombies" % [Game.regions.tier_of(pair[0]), pair[0], pair[1], n / 30.0, run.kills, most])
    print("TRIP tiers: " + "; ".join(out))
    return ""

func _words(n: Node) -> String:
    var out: String = (n.text + " ").to_lower() if n is Label and n.is_visible_in_tree() else ""
    for c in n.get_children(): out += _words(c)
    return out
