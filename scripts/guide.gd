class_name Guide
extends RefCounted
# The guided start (note N51): a new player's first run and first upgrade, one thing at a time, each step pointing at the real button. A new save only.
# state.guide in the save says where he is; "" is over for good, and that is also what a save from before the guide gets (Game._blank_state), so no older
# save ever meets it. Only Game.new_game(.., player = true) starts it: the first launch and Start over. Tests and tools have to ask for it.
#   "first"  the load on Jobs, the way on the map, and the run with its own steps (scripts/run_guide.gd). Closing the app in the run lands here again.
#   "after"  back from a run, however it ended: Service
#   "buy"    Customize: the next engine or the next gun, paid for with what the run earned
#   "later"  nothing to buy was in reach: it says so, stays out of the way, and the next run leads to "after" again
# It gives nothing away: no part, no cash, no better pay. Skip ends it and changes nothing else. Words and numbers: CFG.guide (scripts/guide_cfg.gd).

const STEPS := ["", "first", "after", "buy", "later"]
const GROUPS := ["engine", "gun"]

static var just_done := false      # the first upgrade was bought a moment ago: the garage says the last line

static func now() -> String: return String(Game.state.guide)
static func up() -> bool: return now() in ["first", "after", "buy"]      # it has something to point at
static func spending() -> bool: return now() in ["after", "buy"]

static func put(step: String) -> void:
    if now() == step: return
    Game.state.guide = step
    Game.save_game()

static func skip() -> void: put("")

# ---------- the first trip
static func begin() -> void:      # a brand new game: its board always has the load the guide is about, at the normal pay of a short job
    just_done = false
    Game.state.guide = "first"
    var to := target()
    if to == "" or Game.state.board.any(func(j): return j.dest == to and Early.easy(j)): return
    var what: Dictionary = Game.CARGO.trunk.filter(func(c): return not c.get("fragile", false)).pick_random()
    Game.state.board.append(Game.new_job(Game.state.at, to, Game.depot_miles(Game.state.at, to), "trunk", what, Early.luck()))

# The nearest easy drop with no depot on the way there: Phoenix from Flagstaff. "" when this depot has none.
static func target() -> String:
    var at: String = Game.state.at
    var best := ""
    for id in Game.towns:
        if id == at or not Game.towns[id].depot or Game.regions.tier_of(id) > Game.regions.tier_of(at): continue
        var miles: float = Game.depot_miles(at, id)
        if miles < float(Game.CFG.job_min_miles) or miles > Game.full_range() or (best != "" and miles >= Game.depot_miles(at, best)): continue
        if Game.route(at, id).stops.slice(1, -1).any(func(t): return Game.towns[t].depot): continue
        best = id
    return best

static func picking() -> bool: return now() == "first" and int(Game.state.runs) == 0
static func loads() -> Array:      # what is loaded for him: everything on the board for that town that is done in one drive
    var to := target()
    return Depot.best_fill(func(j): return j.dest == to and Early.easy(j)) if to != "" else []

# ---------- after a run
static func run_over() -> void: if now() != "": Game.state.guide = "after"      # (Game.finish_run saves)

# What he can pay for with this much: the next engine and the next gun, or, when the cash is not there, the dearest engine or gun part it does cover.
# [{gid, slot, i, name, cost}], the first one is what the board after the run names (Depot.afford).
static func offer(cash: float) -> Array:
    var out := []
    for slot in GROUPS: out += _parts(slot, [slot], cash)
    if not out.is_empty(): return out
    for g in Game.CFG.groups: if g.id in GROUPS: out += _parts(g.id, g.slots, cash)
    out.sort_custom(func(a, b): return float(a.cost) > float(b.cost))
    return out.slice(0, 1)

static func _parts(gid: String, slots: Array, cash: float) -> Array:
    var out := []
    for slot in slots:
        for i in range(Game.CFG.slots[slot].parts.size()):
            var cost := float(Game.CFG.slots[slot].parts[i].cost)
            if Game.part_state(slot, i) in ["buy", "short"] and cost <= cash: out.append({"gid": gid, "slot": slot, "i": i, "name": GarageParts.short(slot, i), "cost": cost})
    return out

static func does(slot: String) -> String: return String(Game.CFG.guide.does.get(slot, ""))

static func _slots() -> Array:
    var out := []
    for g in Game.CFG.groups: if g.id in GROUPS: out += g.slots
    return out
static func has_one() -> bool: return _slots().any(func(s): return Game.owned_count(s) > 1)      # he bought an engine or gun part before he was asked to

static func bought(slot: String) -> void:      # Game.buy_part: the first upgrade is what the guide is for
    if spending() and slot in _slots(): done()

static func done() -> void:
    just_done = true
    Game.state.guide = ""
    Game.save_game()

# ---------- where he should be
static func tab() -> String: return {"first": "jobs", "after": "service", "buy": "custom"}.get(now(), "")

static func road_line(id: String) -> Dictionary:
    for l in Game.CFG.guide.road: if l.id == id: return l
    return Hints.def(id)
