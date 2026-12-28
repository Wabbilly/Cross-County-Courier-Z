class_name Boards
extends RefCounted
# The job board goes by the car you drive (note N58): on every one there are at least CFG.shop.jobs it can take. And once you own more than one car, now and then a few that only another one of yours has
# the room or the range for: one line on the Jobs page says so. Those come on top, so nothing is missing for the car you came in.

static func C() -> Dictionary: return Game.CFG.shop

# A job for this car: it has such a spot, and it gets there. Whether something is in that spot right now does not matter.
static func fits(j: Dictionary) -> bool: return Spots.of(j) != "" and bool(Game.job_reach(j).ok)

# Tops the board up for the car you drive: a new one (Game.refresh_board), and the one of this depot when you change cars. dist = Game.distances(state.at).dist
static func fill(dist: Dictionary) -> void:
    var S: Dictionary = Game.state
    var need := int(C().jobs)
    for i in range(40):
        if S.board.filter(fits).size() >= need: return
        var j: Dictionary = Game.make_job(S.at, dist) if i < 12 else _near(dist)      # (towing, most of the usual ones can be too far: then the closest towns)
        if not j.is_empty() and fits(j): S.board.append(j)

static func _near(dist: Dictionary) -> Dictionary:      # a load to one of the closest depots
    var at: String = Game.state.at
    var small: Array = Spots.KINDS.filter(func(s): return s != "trailer" and not Spots.goods(s).is_empty())
    var towns: Array = dist.keys().filter(func(id): return id != at and Game.towns[id].depot)
    if small.is_empty() or towns.is_empty(): return {}
    towns.sort_custom(func(a, b): return float(dist[a]) < float(dist[b]))
    var to: String = towns.slice(0, 3).pick_random()
    var slot: String = small.pick_random()
    return Game.new_job(at, to, float(dist[to]), slot, Spots.goods(slot).pick_random(), Early.luck())

# A few for the others: what one of them could take from here and this one cannot.
static func for_the_others(dist: Dictionary) -> void:
    var S: Dictionary = Game.state
    var others: Array = S.parked.keys().filter(Cars.has)
    if others.is_empty(): return
    var most := randi_range(int(C().others[0]), int(C().others[1]))
    for i in range(12):
        if most <= 0: return
        var id: String = others.pick_random()
        var j: Dictionary = MyCars.as_if(id, S.parked[id], func(): return Game.make_job(S.at, dist))
        if j.is_empty() or fits(j): continue
        S.seq = int(S.seq) + 1      # (as_if works on a copy of the state: the number it gave is not taken yet)
        j.id = int(S.seq)
        S.board.append(j)
        most -= 1

# Which other car of yours could take more of this board: {car, jobs = the ones this car cannot take and that one can}. {} = none.
static func more() -> Dictionary:
    var left: Array = Game.state.board.filter(func(j): return not fits(j))
    var best := {}
    if left.is_empty(): return best
    for id in Game.state.parked:
        var can := _takes(id, left)
        if can.size() > best.get("jobs", []).size(): best = {"car": id, "jobs": can}
    return best

static func _takes(id: String, jobs: Array) -> Array:      # which of these a parked one could take
    if not Cars.has(id): return []
    var aboard: Array = Game.state.cargo
    return MyCars.as_if(id, Game.state.parked[id], func():
        Game.state.cargo = aboard.filter(func(j): return Spots.what(j) == "trailer")      # (what is on the hitch stays there and shortens its way too)
        return jobs.filter(fits))

static func who_takes(j: Dictionary) -> String:      # the first of your parked cars that has a place for this load, or ""
    for id in Game.state.parked: if not _takes(id, [j]).is_empty(): return id
    return ""
