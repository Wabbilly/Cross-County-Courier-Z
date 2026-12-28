class_name Cars
extends RefCounted
# Every car the game knows (note N58): one file each in this folder, in the order they are shown. Game.car() is the file of the one you drive.
# How a file works and how to add one: claude/new-car-playbook.md, "How a car's file works". The trip test (--only=cars) reads every file against its model.

const FILES := {"muscle": CarMuscle.CAR}
const FIRST := "muscle"      # what everybody starts with, and what an old save drives

static var _open := {}      # id -> its file, once it was asked for: a copy, so that a tool can try another number (tools/playtest/balance.tscn -- --set=car.share.health:0.8)

static var _cams := {}      # id -> its cameras

static func ids() -> Array: return FILES.keys()
static func has(id: String) -> bool: return FILES.has(id) or _open.has(id)

static func of(id: String) -> Dictionary:      # (one this build does not have: the first)
    if not _open.has(id):
        if not FILES.has(id): return of(FIRST)
        _open[id] = FILES[id].duplicate(true)
    return _open[id]

# The cameras it is driven with: the common list (CFG.run.cams), and what its file says about its own on top.
static func cams(car: Dictionary) -> Array:
    if not _cams.has(car.id): _cams[car.id] = Game.CFG.run.cams.map(func(c): return (c as Dictionary).merged(car.cams.get(c.name, {}), true))
    return _cams[car.id]

# For the trip test: a car that is in no list and no build, only there until it is taken away again.
static func lend(car: Dictionary) -> void:
    _open[String(car.id)] = car
    _cams.erase(car.id)
static func take_back(id: String) -> void:
    if FILES.has(id): return
    _open.erase(id)
    _cams.erase(id)
