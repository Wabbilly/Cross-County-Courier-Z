class_name Cars
extends RefCounted
# Every car the game knows (note N58): one file each in this folder, in the order they are shown. Game.car() is the file of the one you drive.
# How a file works and how to add one: claude/new-car-playbook.md, "How a car's file works". The trip test (--only=cars) reads every file against its model.

const FILES := {"muscle": CarMuscle.CAR}
const FIRST := "muscle"      # what everybody starts with, and what an old save drives

static var _open := {}      # id -> its file, once it was asked for: a copy, so that a tool can try another number (tools/playtest/balance.tscn -- --set=car.share.health:0.8)

static func ids() -> Array: return FILES.keys()
static func has(id: String) -> bool: return FILES.has(id) or _open.has(id)

static func of(id: String) -> Dictionary:      # (one this build does not have: the first)
    if not _open.has(id):
        if not FILES.has(id): return of(FIRST)
        _open[id] = FILES[id].duplicate(true)
    return _open[id]

# For the trip test: a car that is in no list and no build, only there until it is taken away again.
static func lend(car: Dictionary) -> void: _open[String(car.id)] = car
static func take_back(id: String) -> void: if not FILES.has(id): _open.erase(id)
