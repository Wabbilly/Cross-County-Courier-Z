class_name Depot
extends RefCounted
# What the depot's screens work out between two runs: what Service comes to, and what the money left after it buys.
# It only reads and plans; Game does the buying.

# ---------- Service
# Everything Service sells here, as it stands: [{id, icon, name, has, full, share, cost}].
static func rows() -> Array:
    var c: Dictionary = Game.fill_cost()
    var s: Dictionary = Game.state
    var out := [
        {"id": "health", "icon": "heart", "name": "Health", "has": ceilf(float(s.health)), "full": Game.max_health(), "share": float(s.health) / Game.max_health(), "cost": float(c.repair), "does": "Fix"},
        {"id": "gas", "icon": "pump", "name": "Gas", "has": Game.range_miles(), "full": Game.full_range(), "share": float(s.gas) / Game.tank_gal(), "cost": float(c.gas), "does": "Fill"},
        {"id": "ammo", "icon": "shell", "name": "Ammo", "has": float(s.ammo), "full": Game.ammo_max(), "share": float(s.ammo) / Game.ammo_max(), "cost": float(c.ammo), "does": "Load"}]
    if Game.rack() > 0:      # (only for who has a launcher)
        var left := Game.rockets_left()
        out.append({"id": "rockets", "icon": "rocket", "name": "Rockets", "has": float(left), "full": float(Game.rack()), "share": float(left) / Game.rack(), "cost": (Game.rack() - left) * Game.shot_price(), "does": "Load"})
    return out

static func bill() -> float:
    var total := 0.0
    for r in rows(): total += float(r.cost)
    return 0.0 if total < 0.5 else total

static func low(share: float) -> bool: return share < float(Game.CFG.service_low)

static func fill(id: String) -> void:
    match id:
        "health": Game.repair()
        "gas": Game.buy_gas(Game.tank_gal())
        "ammo": Game.buy_ammo()
        "rockets": Game.buy_rockets()

# ---------- what you can afford (note N35)
# The dearest upgrade on sale here that the cash still covers once Service is paid, or {}: {gid, slot, i, name, cost}, or {extra, name, cost} for
# the bolt-on part only this region sells, or {car, name, cost} for another car.
static func afford() -> Dictionary:
    var cash := float(Game.state.cash) - bill()
    if Guide.spending(): return {} if Guide.offer(cash).is_empty() else Guide.offer(cash)[0]      # the guided start: the engine or gun part it is about to show (note N51)
    var saved := Savings.afford(cash)      # what is being saved for comes first (note N36)
    if not saved.is_empty(): return saved
    var car := CarShop.afford(cash)      # then another car, the biggest thing there is to buy (note N58)
    if not car.is_empty(): return car
    cash -= float(Game.CFG.early.keep)      # and never the last dollar: the next stop has a bill too
    var best := {}
    for g in Game.groups():
        for slot in g.slots:
            for i in range(Game.CFG.slots[slot].parts.size()):
                var cost := float(Game.CFG.slots[slot].parts[i].cost)
                if Game.part_state(slot, i) != "buy" or cost > cash or cost <= float(best.get("cost", 0.0)): continue
                best = {"gid": g.id, "slot": slot, "i": i, "name": GarageParts.short(slot, i), "cost": cost}
    var id: String = Game.regions.sells(Game.state.at, "part")
    if id != "" and Game.extra_state("part", id) == "buy":
        var cost := float(Game.extra_def("part", id).cost)
        if cost <= cash and cost > float(best.get("cost", 0.0)): best = {"extra": id, "name": String(Game.extra_def("part", id).name), "cost": cost}
    return best

static func picture(it: Dictionary) -> Texture2D:
    if it.has("car"): return CarShop.picture(it.car)
    return UI.art("extra_" + String(it.extra)) if it.has("extra") else GarageParts.picture(it.slot, int(it.get("show", it.i)))

# ---------- what only one region sells (note N29). One name for it everywhere: "Texas and Oklahoma exclusives", "Only sold in the Deep South".
static func exclusives(town: String) -> String: return "%s exclusives" % Game.regions.of_town(town).name

static func only_in(what: String, id: String) -> String:
    var r: Dictionary = Game.regions.seller(what, id)
    return "Not sold anywhere" if r.is_empty() else "Only sold in %s" % Game.regions.called(r.id)

# ---------- loads
# What something would be with these jobs on board as well.
static func with_loads(jobs: Array, what: Callable):
    var before: Array = Game.state.cargo
    Game.state.cargo = before + jobs
    var out = what.call()
    Game.state.cargo = before
    return out

# A spot that is free and a drop this car can make: the same two checks as loading by hand.
static func can_take(j: Dictionary) -> bool: return Spots.room(j) and Game.job_reach(j).ok

# How a job can be finished on this car, in a few words: [text, problem]. A load already on board is only out of range when
# no chain of depots gets there at all; the long way round is still a way.
static func reach_line(j: Dictionary, loaded: bool) -> Array:
    var r: Dictionary = Game.job_reach(j)
    if float(r.miles) <= 0.0 and not r.ok: return ["out of range", true]
    if not r.ok and not loaded: return ["%s miles by way of %s" % [UI.miles(r.miles), Game.towns[r.after].name if r.after != "" else "the fuel stops"], true]
    if r.after != "": return ["trailer off in %s first" % Game.towns[r.after].name, false]
    return ["one tank" if r.stops.is_empty() else UI.count(r.stops.size(), "fuel stop"), false]

# The drops of these loads one after the other, the nearest first each time, the way the map leads: {stops: [{town, miles, what, day, total}], miles, days:
# {town: day}}, or {} when the car cannot get round them. The trailer shortens the range until it is dropped.
static func tour(jobs: Array, known := {}) -> Dictionary:
    var out := {"stops": [], "miles": 0.0, "days": {}}
    var left := {}
    var trailer := ""
    for j in jobs:
        left[String(j.dest)] = true
        if j.slot == "trailer": trailer = String(j.dest)
    var at: String = Game.state.at
    var day := float(Game.state.day)
    var tank := Game.tank_gal() * Game.mpg()
    while not left.is_empty():
        var to := ""
        for id in left:
            if to == "" or Game.depot_miles(at, id) < Game.depot_miles(at, to): to = id
        var reach := tank / float(Game.CFG.trailer_burn) if trailer != "" else tank
        var key := "%s %s %d" % [at, to, int(reach)]
        if not known.has(key): known[key] = [at, to] if Game.depot_miles(at, to) <= reach else Game.hops(at, to, reach)
        var chain: Array = known[key]
        if chain.is_empty(): return {}
        for i in range(1, chain.size()):
            var miles := Game.depot_miles(chain[i - 1], chain[i])
            day += Game.run_days(miles)
            out.miles += miles
            out.stops.append({"town": chain[i], "miles": miles, "what": "drop" if left.has(chain[i]) else "fuel", "day": day, "total": out.miles})
            if left.has(chain[i]):
                out.days[chain[i]] = day
                left.erase(chain[i])
                if chain[i] == trailer: trailer = ""
        at = to
    return out

# The best paid set of loads for the empty spots that all go the same way (note N33): [] when nothing fits. What is on board stays on board, gets
# where it is going no later, and sets the way; with nothing on board the farthest of the new drops does. Every one is in range and on time.
# only = a rule a load has to pass to be looked at (scripts/auto_pick.gd).
static func best_fill(only := Callable()) -> Array:
    var free := {}      # spot -> what could go in it, and nothing
    for j in Spots.board():
        if Spots.room(j) and (not only.is_valid() or only.call(j)): free[Spots.of(j)] = free.get(Spots.of(j), [null]) + [j]
    var ways := [[]]      # every way to fill them, the last spot changing first
    for id in Spots.ids():
        var more := []
        for way in ways: for j in free.get(id, [null]): more.append(way + [j])
        ways = more
    var known := {}      # (legs looked up once)
    var reach := {}
    var on: Array = Game.state.cargo
    var was := tour(on, known) if not on.is_empty() else {}
    if not on.is_empty() and was.is_empty(): return []
    var best := []
    var most := 0.0
    var fewest := INF
    for one in ways:
        var set_: Array = one.filter(func(j): return j != null)
        var tow = null
        for j in set_: if j.slot == "trailer": tow = j
        var pay := 0.0
        for j in set_: pay += float(j.pay)
        if set_.is_empty() or pay < most: continue
        if not set_.all(func(j):      # the range rule, with that trailer on
            var key := "%d %d" % [int(j.id), int(tow.id) if tow != null and j != tow else 0]
            if not reach.has(key): reach[key] = with_loads([tow] if tow != null and j != tow else [], func(): return Game.job_reach(j).ok)
            return reach[key]): continue
        var t := tour(on + set_, known)
        if t.is_empty() or (pay == most and float(t.miles) >= fewest): continue
        if not set_.all(func(j): return Game.days_late(j, t.days[j.dest]) <= 0.0): continue
        if not on.all(func(j): return Game.late_share(j, t.days[j.dest]) >= Game.late_share(j, was.days[j.dest]) - 0.001): continue
        var way := float(was.get("miles", 0.0))
        if on.is_empty():
            for j in set_: way = maxf(way, float(tour([j], known).get("miles", 0.0)))
        if float(t.miles) > way * float(Game.CFG.jobs.same_way): continue
        best = set_
        most = pay
        fewest = t.miles
    return best

static func take(jobs: Array) -> void:      # the trailer first: it is what the others' range is counted with
    for trailers in [true, false]:
        for j in jobs:
            if (j.slot == "trailer") == trailers: Game.take_job(int(j.id))

# What makes a trip a rough one (note N34): health or ammo under half, by share. Gas is bought by the Drive button anyway, and nobody needs rockets to get there.
static func rough() -> Array: return rows().filter(func(r): return not r.id in ["gas", "rockets"] and low(r.share))

# ---------- for watching an ad (scripts/store.gd)
# The boosted take (note N41): what a haul of this many dollars would pay on top, and what the button is called. {} when it is not worth an ad.
static func boost(haul: float) -> Dictionary:
    var c: Dictionary = Game.CFG.store.take
    if haul < float(c.least): return {}
    var plus := roundf(maxf(haul * float(c.share), minf(haul, float(c.floor))))
    for step in c.names:
        if (haul + plus) / haul >= float(step[0]) - 0.005: return {"plus": plus, "name": String(step[1])}
    return {"plus": plus, "name": String(c.names[-1][1])}

# Free fills on Service (note N40): each row once per visit to a depot, kept in the save.
static func free_left(id: String) -> bool: return not Game.state.free_used.has(id)

static func fill_free(id: String) -> void:
    if not free_left(id): return
    match id:
        "health":
            Game.state.health = Game.max_health()
            for z in Game.state.dmg: Game.state.dmg[z] = 0.0
            for k in Game.state.glass: Game.state.glass[k] = 0.0
            Game.state.holed = false
        "gas": Game.state.gas = Game.tank_gal()
        "ammo": Game.state.ammo = Game.ammo_max()
        "rockets": Game.state.rockets = Game.rack()
    Game.state.free_used.append(id)
    Game.save_game()
