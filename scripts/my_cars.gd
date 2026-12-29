class_name MyCars
extends RefCounted
# The cars you own (note N58). The one you drive lies in the save where it always did: state.health, gas, ammo, owned, fit and the rest of ITS. Hundreds of places read those, and none of them has to know
# that there are others. The others wait in state.parked under their id, with the same names, and take() is the one place where two of them change places.
# Everything else in the save is yours and not a car's: the cash, the day, the town, what is on board, the boards, the paints, liveries and exclusives you own, the gates, the hints, the settings.
# Selling cars is in scripts/car_shop.gd, the page to change them in garage_cars.gd, and what becomes of a load that does not fit in car_change.gd and waiting.gd.

const ITS := ["health", "gas", "ammo", "rockets", "owned", "fit", "stance", "paint", "livery", "nose", "extras_on", "dmg", "glass", "holed", "pin"]      # what every car has for itself
const CREW := ["handgun", "gloves", "shades"]      # slots of the two who sit in it: bought and worn once, whatever they drive

static func driven() -> String: return String(Game.state.car)
static func has(id: String) -> bool: return id == driven() or Game.state.parked.has(id)
static func ids() -> Array: return Cars.ids().filter(has)      # the ones you own, in the order of the list

# A new one: whole, full, and nothing on it but what it comes with.
static func stock(id: String) -> Dictionary:
    var its := {"health": 0.0, "gas": 0.0, "ammo": 0.0, "rockets": 0, "owned": {}, "fit": {}, "stance": 1, "paint": 0 if Cars.of(id).paint.is_empty() else -1,
        "livery": "" if Cars.of(id).comes.is_empty() or Cars.of(id).comes[0].get("off", false) else String(Cars.of(id).comes[0].id), "nose": 0, "extras_on": [], "dmg": {}, "glass": {}, "holed": false, "pin": {}}
    for slot in Cars.slots(Cars.of(id)):
        its.owned[slot] = [0]
        its.fit[slot] = 0
    as_if(id, its, func():
        its.health = Game.max_health()
        its.gas = Game.tank_gal()
        its.ammo = Game.ammo_max())
    return its

static func add(id: String) -> void:      # from now on it is one of yours, and waits at whatever depot you are
    if has(id) or not Cars.has(id): return
    Game.state.parked[id] = stock(id)
    Game.save_game()

# For the test tools, the trip test and trying a car that is not ready: with --drive=<id> behind the "--" a new game starts in that one, the first one parked beside it.
static func start() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--cash="): Game.state.cash = float(a.trim_prefix("--cash="))      # and with this much money, to try its parts
        if not a.begins_with("--drive="): continue
        var id := a.trim_prefix("--drive=")
        if not Cars.has(id) and id != "test": push_error("there is no car called \"%s\", only %s" % [id, ", ".join(Cars.ids())])      # ("test" is the trip test's own, and it brings it itself)
        add(id)
        take(id)

# What something would be if you drove this one now. its = its own things (state.parked[id]).
static func as_if(id: String, its: Dictionary, what: Callable):
    var was: Dictionary = Game.state
    Game.state = was.duplicate()      # (not a deep copy: nothing but the car changes)
    Game.state.car = id
    Game.state.merge(its, true)
    var out = what.call()
    Game.state = was
    return out

# How far one of yours is upgraded: [upgrades it has, all there are for it]. The crew's own gear counts on every car.
static func upgrades(id: String) -> Array:
    var its: Dictionary = Game.state if id == driven() else Game.state.parked[id]
    var have := 0
    var all := 0
    for slot in Cars.slots(Cars.of(id)):
        var n: int = Game.CFG.slots[slot].parts.size()
        var got: Array = (Game.state if CREW.has(slot) else its).owned.get(slot, [0])
        all += n - 1
        have += range(1, n).filter(func(i): return got.any(func(o): return int(o) == i)).size()
    return [have, all]

static func most() -> int: return ids().map(func(id): return upgrades(id)[0]).max()      # upgrades on the best of them: how far you are, not how far this car is

# ---------- what is on board, and another car
# What a load still pays for every mile it has left.
static func worth(j: Dictionary) -> float: return Early.owed(j) / maxf(1.0, Game.depot_miles(Game.state.at, j.dest))

# Where each load would ride in that car: {job: spot}. What is towed stays on the hitch. The others find a spot in turn, the one that is worth most first, and each takes the spot where the fewest kinds
# of load can go: a crate goes in the trunk and leaves the seat to a passenger. One that car cannot get to its town (a smaller tank) has no place in it either.
static func seats(id: String) -> Dictionary:
    var towed: Array = Game.state.cargo.filter(func(j): return Spots.what(j) == "trailer")
    var others: Array = Game.state.cargo.filter(func(j): return Spots.what(j) != "trailer")
    others.sort_custom(func(a, b): return worth(a) > worth(b))
    if id != driven() and Game.state.parked.has(id):
        towed = as_if(id, Game.state.parked[id], func(): return towed.filter(_gets_there))
        others = as_if(id, Game.state.parked[id], func():
            Game.state.cargo = towed      # (a trailer it leaves behind does not hold it back)
            return others.filter(_gets_there))
    var out := {}
    for j in towed + others:
        var best := ""
        var kinds := 99
        for s in Cars.of(id).spots:
            var n: int = s.takes.size()
            if not s.takes.has(Spots.what(j)) or out.values().has(s.id): continue
            if n < kinds or (n == kinds and s.id == j.slot):
                best = s.id
                kinds = n
        if best != "": out[int(j.id)] = best
    return out

static func _gets_there(j: Dictionary) -> bool:      # is there any chain of depots, however long a way round?
    var r: Dictionary = Game.job_reach(j)
    return r.ok or float(r.miles) > 0.0

# The loads on board that would stay behind if you changed into that car now: it has no spot for them, a better paid one takes it, or it cannot get them there. why_out() says which.
static func left_out(id: String) -> Array:
    var where := seats(id)
    return Game.state.cargo.filter(func(j): return not where.has(int(j.id)))

static func why_out(id: String, j: Dictionary) -> String:      # "no spot" for such a load | "too far" for that car's tank | "full" of what pays more | "" = it comes along
    if seats(id).has(int(j.id)): return ""
    if Spots.of(j, Cars.of(id).spots) == "": return "no spot"
    return "full" if id == driven() or not Game.state.parked.has(id) or as_if(id, Game.state.parked[id], func(): return _gets_there(j)) else "too far"

# Out of this car and into another one of yours. The two change places, the crew takes its own gear along, and the loads move over. Returns the loads there was no room for: they are off the car and on
# no list any more, so whoever calls this puts them somewhere (left_out() says beforehand which). Nothing happens when it is not one of yours.
static func take(id: String) -> Array:
    var S: Dictionary = Game.state
    if id == driven() or not S.parked.has(id): return []
    var where := seats(id)
    var left := left_out(id)
    var its: Dictionary = S.parked[id]
    for slot in CREW:
        its.owned[slot] = S.owned.get(slot, [0]).duplicate()
        its.fit[slot] = S.fit.get(slot, 0)
    S.parked.erase(id)
    var mine := {}
    for k in ITS:
        mine[k] = S[k]
        S[k] = its[k]
    if mine.pin.has("car"):      # saving up for another car: that is his and not this car's (one pin at a time, scripts/savings.gd)
        S.pin = mine.pin
        mine.pin = {}
    S.parked[driven()] = mine
    S.car = id
    S.cargo = S.cargo.filter(func(j): return where.has(int(j.id)))
    for j in S.cargo: j.slot = where[int(j.id)]
    if left.any(func(j): return j.dest == S.trip) and not S.cargo.any(func(j): return j.dest == S.trip): S.trip = ""      # nothing left to go there for
    settle()
    Game.save_game()
    return left

# What it is worth to have can never be more than it holds.
static func settle() -> void:
    var S: Dictionary = Game.state
    S.health = clampf(float(S.health), 1.0, Game.max_health())
    S.gas = clampf(float(S.gas), 0.0, Game.tank_gal())
    S.ammo = clampf(float(S.ammo), 0.0, Game.ammo_max())
    Savings.tidy()

# ---------- a save that has just been read (Game._repaired). grown = how much bigger a full load of rounds is than when it was saved
static func mend(data: Dictionary, grown: float) -> void:
    if not Cars.has(String(data.car)):      # saved by a build that knows more cars than this one: that one waits until such a build comes back, and you drive the first
        var unknown := {}
        for k in ITS: unknown[k] = data[k]
        var first = data.parked.get(Cars.FIRST)
        data.parked[String(data.car)] = unknown
        data.parked.erase(Cars.FIRST)
        data.car = Cars.FIRST
        data.merge(whole(Cars.FIRST, first), true)
    data.parked.erase(String(data.car))      # (nobody has two of the same)
    for id in data.parked.keys():
        if not data.parked[id] is Dictionary: data.parked.erase(id)
        elif Cars.has(id):
            data.parked[id] = whole(id, data.parked[id])
            data.parked[id].ammo = float(data.parked[id].ammo) * grown
    if data.car != Cars.FIRST and not data.parked.has(Cars.FIRST): data.parked[Cars.FIRST] = stock(Cars.FIRST)      # (the first one is everybody's, and the shop counts on it)

# One car's things with nothing missing: what is not there, or is not what it should be, is as on a new one.
static func whole(id: String, its) -> Dictionary:
    var out := stock(id)
    if not its is Dictionary: return out
    for k in ITS:
        var number: bool = out[k] is int or out[k] is float
        if its.has(k) and (typeof(its[k]) == typeof(out[k]) or number and (its[k] is int or its[k] is float)): out[k] = its[k]
    for slot in Cars.slots(Cars.of(id)):      # (slots added by a newer build start at their first part)
        if not out.owned.get(slot) is Array: out.owned[slot] = [0]
        if not out.fit.has(slot): out.fit[slot] = 0
    return out
