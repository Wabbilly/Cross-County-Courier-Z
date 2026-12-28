class_name CarShop
extends RefCounted
# Buying another car (note N58): when they go on sale, what they cost, and what is still to be done to a new one. It only knows the rules; the page is scripts/garage_cars.gd, the cars you own are
# scripts/my_cars.gd, the loads you leave behind when you change are scripts/waiting.gd. Numbers: CFG.shop (scripts/shop_cfg.gd); a car's price is in its own file ("had").
# state.shop in the save: open = they are on sale (for good), told = the ones he has been told about, seen = the ones he has looked at since.

static func C() -> Dictionary: return Game.CFG.shop
static func fresh() -> Dictionary: return {"open": false, "told": [], "seen": []}      # a new save, and one from before there was a second car

static func mend(data: Dictionary) -> void:      # a save that has just been read (Game._repaired)
    var s: Dictionary = data.shop
    if not s.get("open") is bool: s.open = false
    for k in ["told", "seen"]: s[k] = s[k].filter(func(id): return id is String) if s.get(k) is Array else []

# ---------- which there are
# The page and its tile are there once a player can have more than one car, and the guided start is over.
static func up() -> bool: return Cars.ready().size() > 1 and Guide.now() == ""

# Every car he can have: all that are ready, in the order of the list, and what he owns already (a tool may have put him in one that is not).
static func all() -> Array: return Cars.ids().filter(func(id): return Cars.of(id).ready or MyCars.has(id))

static func name_of(id: String) -> String: return String(Cars.of(id).name)
static func called(id: String) -> String: return name_of(id).left(1).to_lower() + name_of(id).substr(1)      # in the middle of a sentence: "the muscle car"
static func price(id: String) -> float: return float(Cars.of(id).had.get("price", 0.0))

# ---------- on sale
# How far the first car is on the way to the others: [upgrades of it he owns, how many it takes].
static func goal() -> Array:
    var n := MyCars.upgrades(Cars.FIRST)
    var need := ceili(float(C().share) * float(n[1]) - 0.001)
    return [mini(int(n[0]), need), need]

static func open() -> bool: return bool(Game.state.shop.open)

static func look() -> void:      # asked after every upgrade and when a save is read
    if open(): return
    var g := goal()
    if g[0] >= g[1]: Game.state.shop.open = true

static func for_cash(id: String) -> bool: return Cars.of(id).ready and String(Cars.of(id).had.how) == "cash"      # (not the one everybody starts with, and not one from the App Store)
static func for_sale(id: String) -> bool: return open() and for_cash(id) and not MyCars.has(id)
static func can_buy(id: String) -> bool: return for_sale(id) and float(Game.state.cash) >= price(id)

# The next one, for the tile: the cheapest he has not got. "" = he has them all.
static func next() -> String:
    var best := ""
    for id in Cars.ready():
        if for_cash(id) and not MyCars.has(id) and (best == "" or price(id) < price(best)): best = id
    return best

static func any() -> bool: return up() and Cars.ready().any(can_buy)      # can he pay for one right now? The green mark

# On sale, and he has not opened the page since: the tile stays lit. A car that a later build brings is news again.
static func _new(what: String) -> Array: return Cars.ready().filter(func(id): return for_sale(id) and not Game.state.shop[what].has(id)) if up() else []
static func _noted(what: String) -> void:
    var some := _new(what)
    if some.is_empty(): return
    Game.state.shop[what].append_array(some)
    Game.save_game()
static func news() -> Array: return _new("seen")
static func saw() -> void: _noted("seen")
static func untold() -> Array: return _new("told").filter(func(id): return news().has(id))      # (nobody needs to be told what he has been looking at)
static func tell() -> void: _noted("told")

# Pays for it. It is his from now on and waits beside the others, stock and full. False when it is not for sale or not paid for.
static func buy(id: String) -> bool:
    if not can_buy(id): return false
    Game.state.cash = float(Game.state.cash) - price(id)
    MyCars.add(id)
    Savings.tidy()      # (no more saving up for that one)
    Game.save_game()
    return true

# What the tag after a run names once Service is paid (Depot.afford): the dearest car this much cash buys, or {}.
static func afford(cash: float) -> Dictionary:
    if not up(): return {}
    var best := ""
    for id in Cars.ready():
        if for_sale(id) and price(id) <= cash and (best == "" or price(id) > price(best)): best = id
    return {} if best == "" else {"car": best, "name": name_of(best), "cost": price(best)}

# ---------- a new one is bare
# Its upgrades without what the crew wears: that comes along from car to car.
static func own_parts(id: String) -> int:
    var its: Dictionary = Game.state if id == MyCars.driven() else Game.state.parked[id]
    var n := 0
    for slot in Cars.slots(Cars.of(id)):
        if MyCars.CREW.has(slot): continue
        var got: Array = its.owned.get(slot, [0])
        n += range(1, Game.CFG.slots[slot].parts.size()).filter(func(i): return got.any(func(o): return int(o) == i)).size()
    return n

static func bare() -> bool: return own_parts(MyCars.driven()) < int(C().bare.first)      # the one you drive

# Is the one you drive too bare for this drive? {} or {have, need, tier}: it has fewer upgrades of its own than it takes, and the road leads through that much danger. Said once before setting off
# (scripts/map_along.gd), nothing is locked. Not for the first car: bare, it takes that road without trouble, and nobody is to be stopped in his first hours (measured, see claude/pickup-concept.md).
static func risk(run: Dictionary) -> Dictionary:
    var have := own_parts(MyCars.driven())
    if MyCars.driven() == Cars.FIRST or have >= int(C().bare.first): return {}
    var worst := 0
    for s in Game.regions.spans(run): worst = maxi(worst, int(s.tier))
    return {} if worst < int(C().bare.tier) else {"have": have, "need": int(C().bare.first), "tier": worst}

# The cheapest next steps for the car you drive, one a slot, without the crew's gear: [{gid, slot, i, name, cost}], as many as it takes to get it out of the woods.
static func first_parts(most := 4) -> Array:
    var out := []
    for g in Game.groups():
        for slot in g.slots:
            if MyCars.CREW.has(slot) or Game.needs_launcher(slot): continue
            for i in range(1, Game.CFG.slots[slot].parts.size()):
                if Game.owns(slot, i): continue
                out.append({"gid": g.id, "slot": slot, "i": i, "name": GarageParts.short(slot, i), "cost": float(Game.CFG.slots[slot].parts[i].cost)})
                break
    out.sort_custom(func(a, b): return a.cost < b.cost if a.cost != b.cost else a.slot < b.slot)
    return out.slice(0, mini(most, maxi(0, int(C().bare.first) - own_parts(MyCars.driven()))))

# ---------- against the first car
# The dials on its card, always the same ones in the same order (CFG.shop.dials): [[sign, share of what the first car has, what it is]]. For all of them more is better.
static func dials(id: String) -> Array:
    var mine: Dictionary = Cars.of(id).share
    var one: Dictionary = Cars.of(Cars.FIRST).share
    return C().dials.map(func(d):
        var share := 1.0
        match String(d[1]):
            "range": share = float(mine.mpg) * float(mine.tank) / (float(one.mpg) * float(one.tank))
            "ram": share = float(one.ram) / float(mine.ram)      # (there more is worse)
            _: share = float(mine[d[1]]) / float(one[d[1]])
        return [d[0], share, d[2]])

# ---------- its pictures (tools/menu_art/car_card.gd): "card" from ahead for the tiles, "top" from above, and each with _paint: its painted panels alone, white, to lay any paint over it
static var _pics := {}      # kept: a picture that is only asked for while something is drawn is gone before it is on the screen
static func picture(id: String, what := "card") -> Texture2D:
    var path := "%s/%s.webp" % [String(Cars.of(id).model).get_base_dir(), what]
    if not _pics.has(path): _pics[path] = load(path) if ResourceLoader.exists(path) else null
    return _pics[path]
