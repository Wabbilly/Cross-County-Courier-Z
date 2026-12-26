class_name ZombieRagdoll
extends Node3D
# One limp body: the 11 capsules and joints of the ragdoll rig in the Dev Tool's People tab, as rigid bodies. Built once, then used over
# and over: go() puts it in the pose the zombie died in and lets go. The road under it is moving (see ZombieCrowd), so it tumbles away
# behind the car by itself. Bodies do not touch each other, only the road, the car and the trailer.

const PARENT := {"Chest": "Hips", "Head": "Chest", "LeftUpperArm": "Chest", "RightUpperArm": "Chest", "LeftLowerArm": "LeftUpperArm", "RightLowerArm": "RightUpperArm",
    "LeftUpperLeg": "Hips", "RightUpperLeg": "Hips", "LeftLowerLeg": "LeftUpperLeg", "RightLowerLeg": "RightUpperLeg"}
const JOINT_AT := {"Chest": "spine", "Head": "neck", "LeftUpperArm": "shL", "RightUpperArm": "shR", "LeftLowerArm": "elL", "RightLowerArm": "elR",
    "LeftUpperLeg": "hipL", "RightUpperLeg": "hipR", "LeftLowerLeg": "kneeL", "RightLowerLeg": "kneeR"}
# cone joints: how far it swings, how far it twists (degrees). Elbows and knees are hinges: how far back, how far forward.
const CONE := {"Chest": [28, 25], "Head": [42, 55], "LeftUpperArm": [95, 60], "RightUpperArm": [95, 60], "LeftUpperLeg": [70, 25], "RightUpperLeg": [70, 25]}
const HINGE := {"LeftLowerArm": [-140, 2], "RightLowerArm": [-140, 2], "LeftLowerLeg": [-2, 135], "RightLowerLeg": [-2, 135]}

var body := 0
var on := false
var age := 0.0
var still := 0.0
var sink := 0.0
var look := 0
var C: Dictionary
var parts: Array[RigidBody3D] = []
var rest: Array[Vector3] = []

func build(def: Dictionary, which: int, cfg: Dictionary) -> void:
    body = which
    C = cfg
    var by := {}
    var skin := PhysicsMaterial.new()
    skin.friction = float(C.grip)
    skin.bounce = float(C.bounce)
    for d in def.bodies:
        var b := RigidBody3D.new()
        var c := Vector3(d.center[0], d.center[1], d.center[2])
        b.mass = float(d.mass) * (2.2 if which == 1 else 1.0)
        b.position = c
        b.collision_layer = 0
        b.collision_mask = 1
        b.linear_damp = 0.0
        b.angular_damp = float(C.stiff)
        b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE      # nothing but its own weight slows it: air drag made bodies hang
        b.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
        b.gravity_scale = float(C.fall)
        b.physics_material_override = skin
        b.can_sleep = false
        var s := CollisionShape3D.new()
        var cap := CapsuleShape3D.new()
        cap.radius = float(d.radius)
        cap.height = maxf(float(d.height), cap.radius * 2.0 + 0.01)
        s.shape = cap
        s.basis = Basis(Quaternion(Vector3.UP, Vector3(d.axis[0], d.axis[1], d.axis[2]).normalized()))
        b.add_child(s)
        add_child(b)
        by[d.bone] = b
        parts.append(b)
        rest.append(c)
    for bone in PARENT:
        var at: Array = def.joints[JOINT_AT[bone]]
        var j: Joint3D
        if CONE.has(bone):
            var t := ConeTwistJoint3D.new()
            t.swing_span = deg_to_rad(CONE[bone][0])
            t.twist_span = deg_to_rad(CONE[bone][1])
            t.basis = Basis(Quaternion(Vector3.RIGHT, (rest[parts.find(by[bone])] - Vector3(at[0], at[1], at[2])).normalized()))      # it twists about the limb
            j = t
        else:
            var t := HingeJoint3D.new()
            t.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
            t.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(HINGE[bone][0]))
            t.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(HINGE[bone][1]))
            t.basis = Basis(Quaternion(Vector3.BACK, Vector3.RIGHT))      # it bends about the line from knee to knee
            j = t
        j.position = Vector3(at[0], at[1], at[2])
        add_child(j)
        j.node_a = j.get_path_to(by[PARENT[bone]])
        j.node_b = j.get_path_to(by[bone])
    stop()

func stop() -> void:
    on = false
    for b in parts:
        b.freeze = true
        b.collision_mask = 0

# root = where the zombie stood; row = the pose it was in, in the picture of all poses.
func go(root: Transform3D, poses: Image, row: int, vel: Vector3, spin: Vector3, push: Vector3, which_look: int, rng: RandomNumberGenerator) -> void:
    look = which_look
    age = 0.0
    still = 0.0
    sink = 0.0
    var mid := root * Vector3(0, 1.0, 0)
    for i in range(parts.size()):
        var r := [poses.get_pixel(i * 3, row), poses.get_pixel(i * 3 + 1, row), poses.get_pixel(i * 3 + 2, row)]
        var m := Transform3D(Vector3(r[0].r, r[1].r, r[2].r), Vector3(r[0].g, r[1].g, r[2].g), Vector3(r[0].b, r[1].b, r[2].b), Vector3(r[0].a, r[1].a, r[2].a))
        var t := (root * m * Transform3D(Basis.IDENTITY, rest[i])).orthonormalized()
        var b := parts[i]
        b.global_transform = t
        b.freeze = false
        b.collision_mask = 1
        var wild := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
        b.linear_velocity = vel + spin.cross(t.origin - mid) + wild * 0.8 + (push if i in [1, 2, 3, 5] else push * 0.25)
        b.angular_velocity = spin + wild * 2.0
    on = true

func middle() -> Vector3:
    return parts[1].global_position

# Ages it; false once it is gone. It leaves when it is far behind, or sinks away after lying still for a while.
func tick(dt: float, v: float, car_x: float) -> bool:
    age += dt
    var p := middle()
    if p.z > float(C.gone_behind) or p.y < -4.0 or age > 14.0:
        stop()
        return false
    if p.y > 0.95 and absf(p.x - car_x) < 1.5 and p.z < 10.0:      # on the roof or the trailer: the wind has it off again, backwards
        for b in parts: b.linear_velocity.z = move_toward(b.linear_velocity.z, v * 0.5, float(C.wind) * dt)
    if absf(parts[1].linear_velocity.z - v) < 0.4: still += dt
    if still > float(C.settle):
        sink += dt / 1.5
        if sink >= 1.0:
            stop()
            return false
    return true

# Its pose as one row of the picture the shader reads: for each bone, from the rest pose straight to where it is.
# Returns the place it is drawn at: the numbers in the picture are 16-bit, fine enough only when they are counted from the body itself and not from the car.
func write(out: Image, row: int) -> Vector3:
    var from := parts[0].global_transform.origin
    for i in range(parts.size()):
        var t := parts[i].global_transform
        var o := t.origin - t.basis * rest[i] - from
        o.y -= sink * 0.5
        out.set_pixel(i * 3, row, Color(t.basis.x.x, t.basis.y.x, t.basis.z.x, o.x))
        out.set_pixel(i * 3 + 1, row, Color(t.basis.x.y, t.basis.y.y, t.basis.z.y, o.y))
        out.set_pixel(i * 3 + 2, row, Color(t.basis.x.z, t.basis.y.z, t.basis.z.z, o.z))
    return from
