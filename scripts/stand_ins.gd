class_name StandIns
extends RefCounted
# Stand-ins for the cars that are still being built (note N58): the first car's model under another name and in another colour, with that car's price, pros and cons and cargo spots
# (claude/pickup-concept.md, convertible-concept.md). For trying the shop before the real ones are in the game (scripts/try_shop.gd), for its checks and its pictures. They are on no list: no player ever
# meets one, and as soon as the real car's file says it is ready, that one is used here too. When both are, this file can go.

const CARS := {
    "pickup": {"name": "Pickup", "had": {"how": "cash", "price": 15000.0}, "paint": {"name": "Barn red", "color": "#7a2f2a"}, "carries": [["seat", "Front seat", ["goods", "person"]]],
        "share": {"health": 0.8, "speed": 0.92, "accel": 1.0, "steer": 1.0, "shoulder": 1.2, "ram": 1.3, "mpg": 28.0 / 22.0, "tank": 1.0, "ammo": 1.5, "rockets": 1.5, "belt": 1.5},
        "called": {"roof": {"name": "Gun ring", "short": "Ring", "parts": ["Bare ring", "Barbed ring", "Tube ring", "Plate ring", "Glass ring"]}}},
    "convertible": {"name": "Convertible", "had": {"how": "cash", "price": 25000.0}, "paint": {"name": "Taxi yellow", "color": "#e0a21c"}, "carries": [["trunk", "Trunk", ["goods"]]],
        "share": {"health": 0.75, "speed": 1.15, "accel": 1.25, "steer": 1.2, "shoulder": 0.75, "ram": 1.25, "mpg": 1.0, "tank": 1.0, "ammo": 1.0, "rockets": 1.0, "belt": 0.75},
        "called": {"roof": {"name": "Roll cage", "short": "Cage", "parts": ["Bare hoop", "Barbed hoop", "Tube cage", "Plate cage", "Ballistic cage"]}}}}

static func make(id: String) -> Dictionary:
    var it: Dictionary = CARS[id]
    var car: Dictionary = Cars.of(Cars.FIRST).duplicate(true)
    car.merge({"id": id, "name": it.name, "ready": true, "had": it.had.duplicate(), "paint": it.paint.duplicate(), "liveries": [], "extras": {}, "share": it.share.duplicate(), "called": it.called.duplicate(true)}, true)
    car.gun["stands_for"] = "round"
    var spots := [car.spots[0]]
    for c in it.carries:
        var from: Dictionary = car.spots.filter(func(s): return s.id == c[0])[0]
        spots.append(from.duplicate(true).merged({"name": c[1], "takes": c[2]}, true))
    car.spots = spots
    for z in car.zones: car.zones[z].hp = float(car.zones[z].hp) * float(it.share.health)
    return car

static func lend(only := []) -> void:
    for id in CARS:
        if (only.is_empty() or only.has(id)) and not (Cars.FILES.has(id) and Cars.of(id).ready): put(id)

static func put(id: String) -> void:      # in the place of a real one of that name too, if there is one
    _forget(id)
    Cars.lend(make(id))

static func take_back() -> void:
    for id in CARS: _forget(id)

static func _forget(id: String) -> void:      # everything that is kept under that name: the real car has a model of its own
    for list in [Cars._open, Cars._made, CarRig.models]: list.erase(id)
    for list in [CarWear.made, CarWear.hits, CarExtras._made, RocketRig._made]: for k in list.keys(): if String(k).begins_with(id + " "): list.erase(k)
