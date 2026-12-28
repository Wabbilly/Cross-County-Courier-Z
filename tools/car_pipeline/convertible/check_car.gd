extends Node
# Holds scripts/cars/convertible.gd against the model, without the car being on the list yet: the same questions the trip test asks of every car (scripts/trip_test_cars.gd).
#   godot --headless --path . res://tools/car_pipeline/convertible/check_car.tscn
# What the trip test cannot take yet, because no car had it before, is stepped round here: a gun of the kind "partner".

# The slot only this car has. Goes into CFG.slots with the car itself
const WING := {"name": "Wing", "what": "", "parts": [{"name": "No wing", "cost": 0}, {"name": "T1", "cost": 120}, {"name": "T2", "cost": 300}, {"name": "T3", "cost": 850}, {"name": "T4", "cost": 2000}]}

class Main:
    extends Node
    var current: Node
    var screen := ""

var main := Main.new()

func _ready() -> void:
    add_child(main)
    main.current = Node.new()
    main.add_child(main.current)
    var car: Dictionary = CarConvertible.CAR.duplicate(true)
    if not Game.CFG.slots.has("wing"): Game.CFG.slots.wing = WING.duplicate(true)
    Cars.lend(car)
    var T = load("res://scripts/trip_test_cars.gd").new(self)
    var why := ""
    for path in [car.model, car.rig, car.hud.file, car.gun.table]:
        if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)): why = "there is no %s" % path
    if why == "":
        var less: String = T._less(Cars.of(Cars.FIRST), car, "")
        if less != "": why = "its file has no %s, the first car's has" % less
    var rig := CarRig.new()
    rig.car = car
    rig.close_up = true
    main.current.add_child(rig)
    if why == "": why = T._parts_of(rig)
    if why == "":
        var as_side: Dictionary = car.duplicate(true)
        as_side.gun.kind = "side"
        rig.car = as_side
        for e in [["Front_Stock", "Nose_Skin"], ["Bumper_Rear", "Bumper_Rear_Skin"], ["Roof", "Windshield"]]: rig.by_name[e[0]] = [rig.part(e[1])]      # (what the trip test takes for the car's ends and its top)
        why = T._places_of(rig)
        rig.car = car
    # the names only this car's file has
    if why == "": why = _own(rig, car)
    print("CHECK ", "ok: %d parts, every name and every place in the car's file is on the model" % rig.by_name.size() if why == "" else "FAILED: " + why)
    get_tree().quit(0 if why == "" else 1)

func _own(rig: CarRig, car: Dictionary) -> String:
    for id in car.parts.with: if not rig.by_name.keys().any(func(n): return String(n).begins_with(id)): return "there is no %s" % id
    var twins: Array = rig.by_name.keys().filter(func(n): return String(n).ends_with(car.parts.noses))
    if twins.size() < 5: return "only %d parts have a version for the pop-up headlights" % twins.size()
    for i in range(1, 5): for n in ["Gun_T%d", "Mag_T%d", "Hood_T%d", "Engine_T%d", "Front_T%d", "Cage_T%d", "Wing_T%d"]: if rig.part(n % i) == null: return "there is no " + n % i
    return ""
