extends RefCounted
# The trip test's checks of travel and progression (notes N12, N14, N17, N18): regions and gates, pay and boards, what only one region
# sells, free travel, driving past depots, arrivals and departures. Run by scripts/trip_test.gd;  --only=travel  runs just these.

var t: Node

func _init(test: Node) -> void:
    t = test

func run() -> String:
    for check in ["_regions", "_gates"]:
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
