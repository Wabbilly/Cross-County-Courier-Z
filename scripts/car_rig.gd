class_name CarRig
extends Node3D
# The car from the 3D garage prototype, exported with every part as a named node.
# Car space: x forward, y up, z toward the passenger side (metres). The rig turns it to face -Z.

const MODEL := preload("res://assets/car/road_runner_z.glb")

var model: Node3D
var parts := {}

func _ready() -> void:
    model = MODEL.instantiate()
    model.rotation.y = PI / 2.0
    add_child(model)
    _index(model)
    apply()

func _index(n: Node) -> void:
    if not parts.has(String(n.name)):
        parts[String(n.name)] = n
    for c in n.get_children():
        _index(c)

func part(id: String) -> Node3D:
    return parts.get(id)

# A point given in car space, in world space.
func at(p: Vector3) -> Vector3:
    return model.to_global(p)

# Show the parts that match the save: armor step, engine, cargo on board.
func apply() -> void:
    var a := int(Game.armor().tier)
    var e := int(Game.engine().tier) + 1
    var armor_name := "Stock" if a == 0 else "T%d" % a
    var trunk = Game.slot_job("trunk")
    var seat = Game.slot_job("seat")
    for id in parts:
        var n = parts[id]
        if not (n is Node3D):
            continue
        var show := -1
        for p in ["Front_", "Plate_", "Roof_"]:
            if id.begins_with(p):
                show = 1 if (id == p + armor_name or id.begins_with(p + armor_name + "_")) else 0
        if id.begins_with("Win_T"):
            show = 1 if a > 0 and id.begins_with("Win_T%d_" % a) else 0
        elif id.begins_with("Engine_T"):
            show = 1 if id == "Engine_T%d" % e else 0
        elif id.begins_with("Hood_T"):
            show = 1 if id == "Hood_T%d" % e else 0
        elif id.begins_with("Livery_") or id.begins_with("Off_"):
            show = 0
        elif id.begins_with("Fuel_"):
            show = 1 if id == "Fuel_Stock" else 0
        elif id.begins_with("Cargo_Trunk_"):
            show = 1 if trunk != null and id == "Cargo_Trunk_Crate" else 0
        elif id.begins_with("BackSeat_"):
            show = 0
            if seat != null:
                var want := "BackSeat_Item"
                if seat.person == "helpless": want = "BackSeat_Captive"
                elif seat.person == "armed": want = "BackSeat_Armed"
                show = 1 if id.begins_with(want) else 0
        if show >= 0:
            n.visible = show == 1

func open_part(id: String, angle: float) -> void:
    var n := part(id)
    if n:
        create_tween().tween_property(n, "rotation:z", angle, 0.45).set_trans(Tween.TRANS_SINE)
