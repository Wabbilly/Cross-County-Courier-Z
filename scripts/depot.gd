class_name Depot
extends RefCounted
# What the depot's screens work out between two runs: what Service comes to, and what the money left after it buys.
# It only reads and plans; Game does the buying.

# ---------- Service
# Everything Service sells here, as it stands: [{id, icon, name, has, full, share, cost}].
static func rows() -> Array:
    var c: Dictionary = Game.fill_cost()
    var s: Dictionary = Game.state
    return [
        {"id": "health", "icon": "heart", "name": "Health", "has": ceilf(float(s.health)), "full": Game.max_health(), "share": float(s.health) / Game.max_health(), "cost": float(c.repair), "does": "Fix"},
        {"id": "gas", "icon": "pump", "name": "Gas", "has": Game.range_miles(), "full": Game.full_range(), "share": float(s.gas) / Game.tank_gal(), "cost": float(c.gas), "does": "Fill"},
        {"id": "ammo", "icon": "shell", "name": "Ammo", "has": float(s.ammo), "full": float(Game.CFG.ammo_max), "share": float(s.ammo) / float(Game.CFG.ammo_max), "cost": float(c.ammo), "does": "Load"}]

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

# ---------- what you can afford (note N35)
# The dearest upgrade on sale here that the cash still covers once Service is paid, or {}: {gid, slot, i, name, cost}, or {extra, name, cost} for
# the bolt-on part only this region sells.
static func afford() -> Dictionary:
    var cash := float(Game.state.cash) - bill()
    var best := {}
    for g in Game.CFG.groups:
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
    return UI.art("extra_" + String(it.extra)) if it.has("extra") else GarageParts.picture(it.slot, int(it.i))

# ---------- what only one region sells (note N29). One name for it everywhere: "Texas and Oklahoma exclusives", "Only sold in the Deep South".
static func exclusives(town: String) -> String: return "%s exclusives" % Game.regions.of_town(town).name

static func only_in(what: String, id: String) -> String:
    var r: Dictionary = Game.regions.seller(what, id)
    return "Not sold anywhere" if r.is_empty() else "Only sold in %s" % Game.regions.called(r.id)
