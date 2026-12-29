class_name Cars
extends RefCounted
# Every car the game knows (note N58): one file each in this folder, in the order they are shown. Game.car() is the file of the one you drive.
# How a file works and how to add one: claude/new-car-playbook.md, "How a car's file works". The trip test (--only=cars) reads every file against its model.

const FILES := {"muscle": CarMuscle.CAR, "pickup": CarPickup.CAR, "convertible": CarConvertible.CAR}
const FIRST := "muscle"      # what everybody starts with, and what an old save drives

static var _open := {}      # id -> its file, once it was asked for: a copy, so that a tool can try another number (tools/playtest/balance.tscn -- --set=car.share.health:0.8)

static var _made := {}      # id -> what was worked out from it: its cameras, slots and groups

static func ids() -> Array: return FILES.keys() + _open.keys().filter(func(id): return not FILES.has(id))
static func has(id: String) -> bool: return FILES.has(id) or _open.has(id)
static func ready() -> Array: return ids().filter(func(id): return of(id).ready)      # the ones a player can have

static func of(id: String) -> Dictionary:      # (one this build does not have: the first)
    if not _open.has(id):
        if not FILES.has(id): return of(FIRST)
        _open[id] = FILES[id].duplicate(true)
    return _open[id]

# The cameras it is driven with: the common list (CFG.run.cams), and what its file says about its own on top.
static func cams(car: Dictionary) -> Array:
    return _once(car, "cams", func(): return Game.CFG.run.cams.map(func(c): return (c as Dictionary).merged(car.cams.get(c.name, {}), true)))

# What can be bought for it: the ids of its slots, in the order of CFG.slots, and the pages of Customize with its slots on them.
static func slots(car: Dictionary) -> Array:
    return _once(car, "slots", func(): return Game.CFG.slots.keys().filter(func(s): return car.upgrades.values().any(func(l): return l.has(s))))
static func groups(car: Dictionary) -> Array:
    return _once(car, "groups", func(): return Game.CFG.groups.map(func(g): return {"id": g.id, "name": g.name, "slots": car.upgrades.get(g.id, [])}))

# Which cars something fits that does not fit them all, for a sentence: "muscle car". kind = "part" (a bolt-on) | "livery"
static func only_on(kind: String, id: String) -> String:
    var fits: Array = ids().filter(func(c): return of(c).extras.has(id) if kind == "part" else of(c).liveries.has(id))
    return " and the ".join(fits.map(func(c): return String(of(c).name).to_lower()))

static func _once(car: Dictionary, what: String, make: Callable) -> Array:
    var had: Dictionary = _made.get_or_add(car.id, {})
    if not had.has(what): had[what] = make.call()
    return had[what]

# For the trip test: a car that is on no list, only there until it is taken away again.
static func lend(car: Dictionary) -> void:
    _open[String(car.id)] = car
    _made.erase(car.id)
static func take_back(id: String) -> void:
    if FILES.has(id): return
    _open.erase(id)
    _made.erase(id)
