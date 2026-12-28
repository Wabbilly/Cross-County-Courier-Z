class_name GarageFloor
extends Node3D
# What lies under the car in the depot's garage. The floor was painted with the muscle car standing on it, shadow and all (tools/menu_art/room.py). Under any other car, and as long as a new one is on its
# way in (scripts/car_arrival.gd), that shadow is covered with clean concrete, and one as long and as wide as the car lies on top of it ("shade" in the car's file, against the first car's). Under the first
# car nothing of this is there. Both pictures: tools/menu_art/floor_bare.py.

const PIECE := Vector2(3.4, 6.9)      # the clean piece of floor, metres across and along, and where its middle is: the numbers at the top of floor_bare.py
const MIDDLE := -0.15

var bare: MeshInstance3D
var dark: MeshInstance3D
var room: GarageRoom

# For the car that stands there now. rolls = it is on its way in: then this lies under the first car too, and move() says where.
static func under(room_: GarageRoom, car: Dictionary, rolls := false) -> GarageFloor:
    var f: GarageFloor = room_.get_node_or_null("UnderTheCar")
    var own: bool = rolls or car.id != Cars.FIRST
    if f == null:
        if not own: return null
        f = GarageFloor.new()
        f.name = "UnderTheCar"
        f.room = room_
        room_.add_child(f)
    f.visible = own
    f.bare.material_override.albedo_color = room_.walls.floor.material_override.albedo_color
    var size: Vector2 = car.garage.shade
    (room_.shade.mesh as PlaneMesh).size = size
    var first: Vector2 = Cars.of(Cars.FIRST).garage.shade
    f.dark.scale = Vector3(size.x / first.x, 1.0, size.y / first.y)
    if not rolls: f.move(0.0)
    return f

func _init() -> void:
    bare = _sheet("bare", 0.004, -3)
    dark = _sheet("shadow", 0.008, -1)      # (over the light that falls in through the door)
    bare.position.z = MIDDLE

func _sheet(what: String, high: float, turn: int) -> MeshInstance3D:
    var n := MeshInstance3D.new()
    n.mesh = PlaneMesh.new()
    n.mesh.size = PIECE
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.albedo_texture = load("res://assets/garage/floor_%s.webp" % what)
    m.render_priority = turn      # (they lie on top of each other)
    n.material_override = m
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.position.y = high
    add_child(n)
    return n

func move(z: float, round_ := false) -> void:      # the car is there, round_ = with its nose to the room
    dark.position.z = z + MIDDLE * dark.scale.z * (-1.0 if round_ else 1.0)
    dark.rotation.y = PI if round_ else 0.0
    room.shade.position.z = z
