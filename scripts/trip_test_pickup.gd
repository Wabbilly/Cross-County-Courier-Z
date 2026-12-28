extends RefCounted
# The trip test's checks of the pickup (note N58): what only this car has, and that the game around it works in it as it does in the first one.
#   -- --trip-test --only=pickup      or one of them:  --only=pickup_drive      The whole test in it: --drive=pickup

const CAR := "pickup"
const CHECKS := ["drive"]
var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    if one != "" and not CHECKS.has(one): return "there is no check called \"pickup_%s\"" % one
    for check in CHECKS:
        if one != "" and one != check: continue
        var before: Dictionary = Game.state.duplicate(true)
        Game.state.merge(MyCars.stock(Cars.FIRST), true)      # each starts in a new pickup, whatever the whole test has bought by now or runs in
        Game.state.merge({"car": Cars.FIRST, "parked": {}, "cargo": [], "cash": 99999.0, "at": "FLG", "trip": "", "guide": ""}, true)
        MyCars.add(CAR)
        MyCars.take(CAR)
        var error: String = await call("_" + check)
        var car: String = Game.state.car
        Game.state = before
        if error != "": return "pickup, %s: %s" % [check, error]
        if car != CAR: return "pickup, %s: it ended in another car" % check
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- a job from the garage to its town, like any other: a new pickup, two spots, all of it shown on the car
func _drive() -> String:
    var full := [Game.max_health(), Game.ammo_max(), Game.full_range()]
    if absf(full[0] - 80.0) > 0.01 or absf(full[1] - float(Game.CFG.ammo_max) * 1.5) > 0.01 or absf(full[2] / 560.0 - 1.0) > 0.01: return "a new one has %.0f health, %.0f rounds and goes %.0f miles" % full
    t.main.go("garage")
    await t._frames(4)
    var g = t.main.current
    if g.rig.car.id != CAR: return "the garage shows another car"
    if g.pins.has("trunk") or not g.pins.has("seat") or not g.pins.has("trailer"): return "the garage hangs a placard on a spot it does not have, or none on one it has"
    for job in [["", "FrontSeat_Crate"], ["helpless", "BackSeat_Captive"], ["armed", "BackSeat_Armed"]]:      # what is on the seat beside the driver
        Game.state.cargo = [{"id": 900, "name": "Test load", "slot": "seat", "trailer": "", "person": job[0], "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 330.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]
        g.rig.apply(Game.look())
        for other in ["FrontSeat_Crate", "BackSeat_Captive", "BackSeat_Armed"]:
            if g.rig.part(other).is_visible_in_tree() != (other == job[1]): return "with %s on the front seat %s %s" % ["a crate" if job[0] == "" else "someone (%s)" % job[0], other, "shows" if other != job[1] else "does not show"]
    Game.state.cargo = []
    g.rig.apply(Game.look())
    Game.refresh_board()
    t.main.go("garage")
    await t._frames(4)
    var how: String = await t._trip()
    if t.error != "": return t.error
    if not how in ["delivered", "lost", "wrecked"]: return "the job ended %s" % how
    var was: Dictionary = Game.state.duplicate(true)
    Game.save_game()
    if not Game.load_game() or Game.state.car != CAR: return "the save after the trip does not load, or loads another car"
    var why: String = load("res://scripts/trip_test_cars.gd").new(t)._differs(was, Game.state)
    if why != "": return "the save after the trip came back changed: " + why
    print("TRIP pickup, drive: 80 health, %d rounds, %d miles on a tank; a crate, a prisoner or a guard on the front seat; a job with it, %s, saved and loaded" % [int(full[1]), int(full[2]), how])
    return ""
