class_name FxPuffs
extends CPUParticles3D
# Smoke or flames that belong to something (audit U8). In a run the world goes by while the car stands still, so puffs left to themselves hung in the
# air beside whatever had moved on. These ride with what they come from, keep their up however it lies, and the air carries them off the way
# it really would: back over something that drives, straight up from something that stands on the road.

static var road := 0.0         # how fast the road goes by under the picture, metres a second (scripts/run.gd keeps it; 0 in the garage)

var spot := Vector3.ZERO       # where it comes out, in the space of the node it hangs on
var lift := 0.6                # how hard it rises, m/s2
var drag := 0.22               # how quickly the air takes it along: m/s2 for every m/s it goes through the air
var was := Vector3.INF
var air := Vector3.ZERO        # the air past it, metres a second

func _ready() -> void:
    local_coords = true
    top_level = true
    _follow()

# A jet instead of a puff (the nitrous): it points where the thing it hangs on points, and no wind bends it.
func rigid() -> void:
    set_process(false)
    top_level = false
    transform = Transform3D(Basis.IDENTITY, spot)

func _follow() -> void:
    var p := get_parent() as Node3D
    if p: global_transform = Transform3D(Basis.IDENTITY, p.global_transform * spot)

func _process(dt: float) -> void:
    _follow()
    if dt <= 0.0: return
    var now := global_position
    if was != Vector3.INF and was.distance_to(now) < 5.0:      # (further in a frame is a jump, not a drive)
        var moves := (now - was) / dt
        air = air.lerp(Vector3(-moves.x, 0.0, road - moves.z), 1.0 - exp(-8.0 * dt))
    elif was == Vector3.INF: air = Vector3(0, 0, road if _drives() else 0.0)
    was = now
    gravity = Vector3(air.x * drag, lift, air.z * drag)

func _drives() -> bool:      # the car itself is there from the first frame; the rest finds out by moving
    var n := get_parent()
    while n:
        if n is CarRig: return true
        n = n.get_parent()
    return false
