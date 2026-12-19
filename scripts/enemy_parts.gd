class_name EnemyParts
extends RefCounted
# Taking an enemy apart piece by piece. Its models draw merged (see "Looks" in assets/enemies/README.md); these switch one vehicle over to
# its loose parts when something comes off outside the three damage states.
#   EnemyParts.knock_off(rig, "Headlight", run, v)   one part flies off, the rest stays as it was. False if it is already gone.
#   EnemyParts.unseat(rig, "Crew_Rider")             swaps a seated person's one-piece lower body for loose pelvis, legs and feet
#   EnemyParts.side(rig, "left")                     the bike's pillion swings and throws to that side ("right" is how the model starts)
#   EnemyParts.swing(rig, "bat_back", "bat_hit", k)  his arm and chest between two poses of the rig's swing list, k = 0 to 1
#   EnemyParts.hold(rig, "Weapon_OilCan")            what is in his swinging hand ("" = nothing)
#   EnemyParts.aim(rig, at)                          points a hand-held gun at a place in the world, either side; returns the muzzle
#   EnemyParts.face(rig, which, "right")             a rifleman on the flatbed crosses to that side of the deck and faces out (he starts on the left)
#   EnemyParts.pose(rig, "Crew_RiflemanA", "kneel")  his stance: stand, kneel, brace or lean_out (the rig's poses list)
#   EnemyParts.flash(rig, which, on)                 the muzzle flash of a gun in the aim list
#   EnemyParts.run_legs(rig, phase)                  a foot raider's legs: add metres / rig.def.run.metres_per_cycle * TAU to phase; pose() puts him back
#   EnemyParts.weak(rig, "Mine_Dropper", "damaged")  a weak spot of the boss: ok, damaged or destroyed (the rig's weak_spots list)
#   EnemyParts.move(rig, "Ramp", k)                  a door, hatch, ramp or arm of the boss from shut (0) to open (1) (the rig's motions list)
#   EnemyParts.bend(rig, angle)                      the trailer on its hitch, in radians, + = its tail swings to the rig's right
#   EnemyParts.refresh(rig)                          call after rig.set_state() on a vehicle that already lost a part this way

static func knock_off(r: EnemyRig, piece: String, debris_parent: Node = null, drift := 0.0) -> bool:
    var n := r.part(piece)
    if n == null or not n.visible:
        return false
    loosen(r, piece)
    for b in r.def.breakables:
        if b.node == piece:
            r._drop(n, b, debris_parent, drift)
            return true
    return false

# Switches whatever the part rides on from one merged mesh to its loose parts. Looks the same, costs a draw call per part.
static func loosen(r: EnemyRig, piece: String) -> void:
    for e in r.def.looks:
        for l in e.get("loose", []):
            if l.piece == piece:
                var on: Dictionary = r.get_meta("loose", {})
                on[e.node] = true
                r.set_meta("loose", on)
    refresh(r)

static func refresh(r: EnemyRig) -> void:
    var on: Dictionary = r.get_meta("loose", {})
    for e in r.def.looks:
        if not on.has(e.node):
            continue
        for k in e.whole:
            r.part(e.whole[k]).visible = false
        r.part(e.core).visible = true
        for l in e.loose:
            r.part(l.ok).visible = r.state == "ok"
            r.part(l.damaged).visible = r.state != "ok"

static func unseat(r: EnemyRig, who: String) -> void:
    for c in r.def.crew:
        if c.node == who and c.has("seated"):
            r.part(c.seated.node).visible = false
            for k in c.seated.get("poses", {}):
                r.part(c.seated.poses[k]).visible = false
            r.set_meta("unseated_" + who, true)
            for n in c.seated.instead_of:
                r.part(n).visible = true

static func _turn(n: Node3D, a: Array) -> void:
    n.basis = Basis.from_euler(Vector3(a[0], a[1], a[2]), EULER_ORDER_XYZ)      # the Dev Tool's angles

# The swing is mirrored: the pivot sits at the other shoulder, the angles about x and y change sign, and the arms swap what they reach for.
static func side(r: EnemyRig, to: String) -> void:
    if not r.def.has("swing") or r.get_meta("side", "right") == to:
        return
    r.set_meta("side", to)
    var w: Dictionary = r.def.swing
    var s: Dictionary = w[to]
    r.part(w.node).position = Vector3(s.at[0], s.at[1], s.at[2])
    swing(r, "rest", "rest", 0.0)
    for c in r.def.crew:
        if c.upper != w.torso:
            continue
        for l in c.limbs:
            if s.targets.has(l.id):
                for limb in r.limbs:
                    if limb.up == r.part(l.nodes[0]):
                        limb.target = r.part(s.targets[l.id])

static func swing(r: EnemyRig, from: String, to: String, k: float) -> void:
    var w: Dictionary = r.def.swing
    var s: Dictionary = w[r.get_meta("side", "right")]
    k = clampf(k, 0.0, 1.0)
    var a: Array = []
    for i in range(3):
        a.append(lerpf(s[from][i], s[to][i], k))
    _turn(r.part(w.node), a)
    twist(r, w.torso, lerpf(s.torso_twist[from], s.torso_twist[to], k))

static func hold(r: EnemyRig, what: String) -> void:
    for n in r.def.swing.held:
        r.part(n).visible = n == what

# Turns a person's chest about his spine, on top of his lean.
static func twist(r: EnemyRig, upper: String, by: float) -> void:
    for c in r.def.crew:
        if c.upper == upper:
            _turn(r.part(upper), [0.0, by, -float(r.get_meta("lean_" + String(c.node), c.lean))])

# Guns named in the rig's aim list: the bike's machine pistol, and the riflemen (pass which = 1 for the second).
static func aim(r: EnemyRig, at: Vector3, which := 0) -> Vector3:
    var a = r.def.aim
    if a is Array:
        a = a[which]
    if a.has("spot"):
        return _aim_rifle(r, a, at)
    var yaw := r.part(a.yaw)
    var pitch := r.part(a.pitch)
    var local: Vector3 = (yaw.get_parent() as Node3D).global_transform.affine_inverse() * at - yaw.position
    var y := clampf(atan2(-local.z, local.x), float(a.yaw_limits[0]), float(a.yaw_limits[1]))
    yaw.rotation = Vector3(0.0, y, 0.0)
    pitch.rotation = Vector3(0.0, 0.0, clampf(atan2(local.y, maxf(Vector2(local.x, local.z).length(), 0.5)), float(a.pitch_limits[0]), float(a.pitch_limits[1])))
    if a.has("torso"):
        twist(r, a.torso.node, y * float(a.torso.share))
    if a.has("head"):
        r.part(a.head.node).rotation.y = y * float(a.head.share)
    return r.part(a.muzzle).global_position

static func _gun(r: EnemyRig, which: int) -> Dictionary:
    return r.def.aim[which] if r.def.aim is Array else r.def.aim

static func flash(r: EnemyRig, which: int, on: bool) -> void:
    r.part(_gun(r, which).flash).visible = on

static func face(r: EnemyRig, which: int, to: String) -> void:
    var a := _gun(r, which)
    var s: Dictionary = a.sides[to]
    r.part(a.spot).transform = Transform3D(Basis(Vector3.UP, float(s.turn)), Vector3(s.at[0], s.at[1], s.at[2]))

static func pose(r: EnemyRig, who: String, to: String) -> void:
    var s: Dictionary = r.def.poses[who][to]
    for c in r.def.crew:
        if c.node != who:
            continue
        r.set_meta("lean_" + who, s.lean)
        r.set_meta("face_" + who, s.face)
        r.part(who).transform = Transform3D(Basis(Vector3.UP, float(s.face)), Vector3(s.hip[0], s.hip[1], s.hip[2]))
        twist(r, c.upper, 0.0)
        for l in c.limbs:
            for limb in r.limbs:
                if limb.up != r.part(l.nodes[0]):
                    continue
                var i := 0 if String(l.id).ends_with("L") else 1
                if limb.arm:
                    if i == 0: limb.target = r.part(s.hold)
                else:
                    limb.target.position = Vector3(s.feet[i][0], s.feet[i][1], s.feet[i][2])
                    limb.pole = Vector3(s.knee[i][0], s.knee[i][1], s.knee[i][2])
        if not r.get_meta("unseated_" + who, false):
            for n in c.seated.instead_of:
                r.part(n).visible = false
            for k in c.seated.poses:
                r.part(c.seated.poses[k]).visible = k == to

# A rifleman: the chest takes most of the turn, the head follows, and the rifle, which hangs on the chest, makes up the rest.
static func _aim_rifle(r: EnemyRig, a: Dictionary, at: Vector3) -> Vector3:
    var spot := r.part(a.spot)
    var upper := r.part(a.torso.node)
    var yaw := r.part(a.yaw)
    var pitch := r.part(a.pitch)
    var local: Vector3 = spot.global_transform.affine_inverse() * at
    var turn := clampf(atan2(-local.z, local.x), float(a.yaw_limits[0]), float(a.yaw_limits[1]))
    twist(r, a.torso.node, turn * float(a.torso.share))
    var from: Vector3 = spot.global_transform.affine_inverse() * pitch.global_position
    turn = clampf(atan2(-(local.z - from.z), local.x - from.x), float(a.yaw_limits[0]), float(a.yaw_limits[1]))
    var up := clampf(atan2(local.y - from.y, maxf(Vector2(local.x - from.x, local.z - from.z).length(), 0.5)), float(a.pitch_limits[0]), float(a.pitch_limits[1]))
    var dir: Vector3 = upper.global_transform.basis.orthonormalized().inverse() * (spot.global_transform.basis.orthonormalized() * Vector3(cos(turn) * cos(up), sin(up), -sin(turn) * cos(up)))
    yaw.rotation = Vector3(0.0, atan2(-dir.z, dir.x), 0.0)
    pitch.rotation = Vector3(0.0, 0.0, atan2(dir.y, Vector2(dir.x, dir.z).length()))
    var who := String(a.who)
    var lean := 0.0
    var turned := -0.5
    for c in r.def.crew:
        if c.node == who: lean = float(r.get_meta("lean_" + who, c.lean))
    turned = float(r.get_meta("face_" + who, r.part(who).rotation.y))
    _turn(r.part(a.head.node), [0.0, turn * 0.3 - turned * 0.8, lean * 0.8])
    return r.part(a.muzzle).global_position

static func run_legs(r: EnemyRig, phase: float, which := 0) -> void:
    var d: Dictionary = r.def.run
    var who := String(_gun(r, which).who)
    r.set_meta("lean_" + who, d.lean)
    r.set_meta("face_" + who, float(d.face) + 0.18 * sin(phase))
    r.part(who).transform = Transform3D(Basis(Vector3.UP, float(d.face) + 0.18 * sin(phase)), Vector3(d.hip[0], float(d.hip[1]) + float(d.bob) * cos(phase * 2.0), d.hip[2]))
    for c in r.def.crew:
        if c.node != who:
            continue
        for k in c.seated.poses:
            r.part(c.seated.poses[k]).visible = false
        for n in c.seated.instead_of:
            r.part(n).visible = true
        for l in c.limbs:
            if String(l.id).begins_with("Arm"):
                continue
            var right := String(l.id).ends_with("R")
            var a := phase + (PI if right else 0.0)
            for limb in r.limbs:
                if limb.up == r.part(l.nodes[0]):
                    limb.target.position = Vector3(-float(d.stride) * cos(a), 0.09 + float(d.lift) * maxf(0.0, sin(a)) * (1.0 + 0.35 * cos(a)), float(d.width) * (1.0 if right else -1.0))
                    limb.pole = Vector3(1.0, 0.2, 0.15 if right else -0.15)

static func weak(r: EnemyRig, spot: String, look: String) -> void:
    for w in r.def.weak_spots:
        if w.node == spot:
            for k in ["ok", "damaged", "destroyed"]:
                r.part(w[k]).visible = k == look
    if spot == "Mine_Dropper":
        r.part("Mine_Arm").visible = look != "destroyed"

static func move(r: EnemyRig, node: String, k: float) -> void:
    var m: Dictionary = r.def.motions[node]
    k = clampf(k, 0.0, 1.0)
    var slide := k
    var tip := k
    if node == "Ramp":      # it runs straight out first, then its far end drops to the road
        var s := float(r.def.ramp_slides_first)
        slide = minf(1.0, k / s)
        tip = maxf(0.0, (k - s) / (1.0 - s))
    var n := r.part(node)
    n.position = Vector3(lerpf(m.from.at[0], m.to.at[0], slide), lerpf(m.from.at[1], m.to.at[1], tip), lerpf(m.from.at[2], m.to.at[2], slide))
    _turn(n, [lerpf(m.from.turn[0], m.to.turn[0], tip), lerpf(m.from.turn[1], m.to.turn[1], tip), lerpf(m.from.turn[2], m.to.turn[2], tip)])

static func bend(r: EnemyRig, angle: float) -> void:
    r.part(r.def.hitch.node).rotation.y = clampf(angle, float(r.def.hitch.limits[0]), float(r.def.hitch.limits[1]))
