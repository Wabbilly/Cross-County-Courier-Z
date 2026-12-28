class_name Early
extends RefCounted
# What makes the first hours work (note N49): short jobs on every board, which load is picked first, and part of a long load's pay on the way.
# Numbers: CFG.early (scripts/early_cfg.gd).

static func C() -> Dictionary: return Game.CFG.early

# ---------- short jobs
# A load this car can finish in one drive from here, without a trailer and into no tougher country.
static func easy(j: Dictionary) -> bool:
    return j.slot != "trailer" and Game.regions.tier_of(j.dest) <= Game.regions.tier_of(Game.state.at) and Game.depot_miles(Game.state.at, j.dest) <= Game.full_range()

# Tops the new board up to its number of short jobs. dist = Game.distances(state.at).dist.
static func add_short(dist: Dictionary) -> void:
    var at: String = Game.state.at
    var tier: int = Game.regions.tier_of(at)
    var tank := Game.tank_gal() * float(Game.CFG.mpg)
    var near: Array = dist.keys().filter(func(id): return id != at and Game.towns[id].depot and float(dist[id]) >= float(Game.CFG.job_min_miles) and float(dist[id]) <= tank and Game.regions.tier_of(id) <= tier)
    var close: Array = near.filter(func(id): return float(dist[id]) <= float(C().short.miles))
    if not close.is_empty(): near = close
    if near.is_empty(): return
    var have: Array = Game.state.board.filter(func(j): return j.slot != "trailer" and near.has(j.dest))
    var used: Array = have.map(func(j): return "%s %s" % [j.slot, j.dest])
    var small: Array = ["trunk", "seat"].filter(func(s): return not Spots.goods(s).is_empty())
    if small.is_empty(): return
    for i in range(int(C().short.jobs[tier - 1]) - have.size()):
        var slot: String = small[(i + have.size()) % small.size()]
        var fresh: Array = near.filter(func(id): return not used.has("%s %s" % [slot, id]))      # not the same drop twice for one spot, if there is another
        var dest: String = (fresh if not fresh.is_empty() else near).pick_random()
        used.append("%s %s" % [slot, dest])
        var what: Dictionary = Spots.goods(slot).pick_random()
        Game.state.board.append(Game.new_job(at, dest, float(dist[dest]), slot, what, luck()))

static func luck() -> float: return float(C().short.pay) * randf_range(float(C().short.swing[0]), float(C().short.swing[1]))      # what a short job pays against a normal one

# ---------- which load is picked first
static func leads() -> bool:      # still early: so many upgrades are not owned yet
    var n := 0
    for slot in Game.CFG.slots: n += Game.owned_count(slot) - 1
    return n < int(C().lead_until)

# The load that is picked when Jobs opens on an empty car: the best paid short one, or {} (then it goes by pay, as ever).
static func pick() -> Dictionary:
    if not leads() or not Game.state.cargo.is_empty(): return {}
    var best := {}
    for j in Spots.board():
        if easy(j) and Game.job_reach(j).ok and float(j.pay) > float(best.get("pay", 0.0)): best = j
    return best

# ---------- part pay
static func paid(j: Dictionary) -> float: return float(j.get("paid", 0.0))
static func owed(j: Dictionary) -> float: return maxf(0.0, float(j.pay) - paid(j))      # what its drop still pays, whole and on time

# What a load pays on arriving at this depot on its way. It only ever counts ground that was not paid for yet.
static func part(j: Dictionary, at: String) -> float:
    if j.dest == at or float(j.get("miles", 0.0)) <= 0.0: return 0.0
    var closer := clampf(1.0 - Game.depot_miles(at, j.dest) / float(j.miles), 0.0, 1.0)
    return maxf(0.0, roundf(float(j.pay) * float(C().part_pay) * closer / 5.0) * 5.0 - paid(j))

static func pay_parts() -> Array:      # for everything on board, where the car stands now: [{name, amount}]
    var out := []
    for j in Game.state.cargo:
        var amount := part(j, Game.state.at)
        if amount <= 0.0: continue
        j.paid = paid(j) + amount
        Game.state.cash = float(Game.state.cash) + amount
        out.append({"name": j.name, "amount": amount})
    return out
