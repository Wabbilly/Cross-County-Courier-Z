class_name RaiderPerson
extends RefCounted
# Someone on a raider vehicle: the driver, or a shooter (bed gunner, pillion). Each has a little health of their own (CFG.raiders.kinds
# .. people) and an entry of their own in run.zs, so every gun on the car can aim at them. cover = the share of a hit that gets
# through to them (cab glass, the rammer's cage); open = when they can be hit at all: "all", or "side" for someone behind a side window.

var car: Raider
var def: Dictionary
var hp := 1.0
var hp_max := 1.0
var alive := true
var tg := {}
var chest: Node3D

func setup(owner: Raider, d: Dictionary, tough: float) -> void:
    car = owner
    def = d
    hp_max = float(d.hp) * tough
    hp = hp_max
    chest = owner.rig.part(String(d.node) + "_Upper") if owner.rig else null
    # (no "kind": people make no engine noise. "idle": the crew's own guns leave this one alone for now)
    tg = {"veh": true, "who": self, "car": owner, "big": bool(d.get("big", owner.c.get("big", true))), "hp": hp, "st": "crew", "x": 300.0, "y": 1.2, "z": 300.0, "r": 0.4, "from": "V", "idle": true}
    owner.run.zs.append(tg)
    follow()

func is_driver() -> bool: return String(def.role) == "driver"

# Where the chest is, on the straight road of the rules.
func spot() -> Vector3:
    return chest.global_position + Vector3(0, 0.25, 0) if chest else Vector3(car.x, 1.2, car.z)

func open_now() -> bool:
    return alive and (String(def.open) == "all" or absf(car.z) < 5.0)

func follow() -> void:
    var p := spot()
    tg.x = p.x
    tg.y = p.y
    tg.z = p.z
    tg.hp = hp
    # the crew goes for whoever is shooting first; the driver is next once nobody is
    tg.idle = not open_now() or car.out_of_it or (is_driver() and car.shooters_left() > 0) or float(def.cover) < 0.2

func hurt(amount: float) -> void:
    if not alive: return
    hp -= amount * float(def.cover)
    car.run.crowd.splat(spot(), 5, Vector3(signf(car.x - car.run.car_x) * 1.5, 1.2, 0))
    if hp <= 0.0: car.person_down(self, "shot")

func gone() -> void:      # dead, thrown, or the vehicle is finished
    alive = false
    hp = 0.0
    tg.st = "dead"
