class_name LimbIK
extends RefCounted
# Two-bone IK for the crew's arms and legs, the same solve the Dev Tool uses (enemies.html, solve()).
# A limb is three loose meshes (upper, lower, hand or foot) that live in the vehicle's Body space. Each frame the upper
# and lower are laid between the shoulder or hip joint and an empty IK_ target node, bending toward a pole direction.
# A limb's lengths never change, so the meshes are only moved and turned, never scaled.

const HAND_LEN := 0.085
const FOOT_OFFSET := Vector3(0.07, -0.045, 0.0)

# Builds a limb from one entry of a rig's crew[].limbs[] list. `find` returns the node with a given name.
static func make(def: Dictionary, crew_node: Node3D, body: Node3D, find: Callable) -> Dictionary:
    var j: Array = def.joint
    var p: Array = def.pole
    var limb := {
        "body": body, "crew": crew_node, "from": find.call(def.from), "target": find.call(def.target),
        "joint": Vector3(j[0], j[1], j[2]), "pole": Vector3(p[0], p[1], p[2]),
        "l1": float(def.upper_len), "l2": float(def.lower_len), "arm": String(def.id).begins_with("Arm"),
        "up": find.call(def.nodes[0]), "lo": find.call(def.nodes[1]), "end": find.call(def.nodes[2])}
    for k in ["from", "target", "up", "lo", "end"]:
        if limb[k] == null:
            return {}
    return limb

static func solve(limb: Dictionary) -> void:
    if limb.is_empty():
        return
    var body: Node3D = limb.body
    var to_body: Transform3D = body.global_transform.affine_inverse()
    var a: Vector3 = to_body * (limb.from.global_transform * limb.joint)
    var t: Vector3 = to_body * limb.target.global_position
    var q: Basis = (to_body.basis * limb.crew.global_transform.basis).orthonormalized()
    var pole: Vector3 = q * limb.pole
    var l1: float = limb.l1
    var l2: float = limb.l2
    var d: Vector3 = t - a
    var reach: float = clampf(d.length(), 0.06, l1 + l2 - 0.004)
    var dir: Vector3 = d.normalized() if d.length() > 0.0001 else Vector3.DOWN
    var x: float = (l1 * l1 - l2 * l2 + reach * reach) / (2.0 * reach)
    var h: float = sqrt(maxf(0.0, l1 * l1 - x * x))
    var bend: Vector3 = pole - dir * pole.dot(dir)
    bend = bend.normalized() if bend.length() > 0.0001 else Vector3.UP
    var elbow: Vector3 = a + dir * x + bend * h
    var end: Vector3 = a + dir * reach
    _lay(limb.up, a, elbow)
    _lay(limb.lo, elbow, end)
    if limb.arm:
        _lay(limb.end, end, end + (end - elbow).normalized() * HAND_LEN)
    else:
        limb.end.transform = Transform3D(q, end + q * FOOT_OFFSET)

# Puts a limb mesh (built along its own Y axis, centred) between two points.
static func _lay(n: Node3D, from: Vector3, to: Vector3) -> void:
    var along: Vector3 = (to - from).normalized()
    var turn := Quaternion.IDENTITY
    if along.dot(Vector3.UP) < -0.9999:
        turn = Quaternion(Vector3.RIGHT, PI)
    elif along.dot(Vector3.UP) < 0.9999:
        turn = Quaternion(Vector3.UP, along)
    n.transform = Transform3D(Basis(turn), (from + to) * 0.5)
