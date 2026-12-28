class_name RaiderDoll
extends Node3D
# A raider who has come off his vehicle: the 11 rigid bodies and joints of the zombies' ragdoll (scripts/zombie_ragdoll.gd), with the
# same heavy feel (CFG.zombies), built from the "ragdoll" list of the person's entry in enemies_rig.json. His loose pieces are welded
# into one mesh that follows the bodies through a skeleton, so a body on the road is one draw call. Used again and again: RunRaiders
# keeps the pool. The road under him is moving, so he tumbles away behind the car by himself, and the car can run him over.

const CONE := {"Chest": [28, 25], "Head": [42, 55], "LeftUpperArm": [95, 60], "RightUpperArm": [95, 60], "LeftUpperLeg": [70, 25], "RightUpperLeg": [70, 25]}
const HINGE := {"LeftLowerArm": [-2, 140], "RightLowerArm": [-2, 140], "LeftLowerLeg": [-2, 135], "RightLowerLeg": [-2, 135]}

static var _meshes := {}       # who -> the welded mesh

var who := ""                  # vehicle kind and crew node, "bike Crew_Rider"
var on := false
var age := 0.0
var still := 0.0
var sink := 0.0
var run_over := false
var C: Dictionary = Game.CFG.zombies
var defs: Array
var parts: Array[RigidBody3D] = []
var mid: Array[Vector3] = []   # each body's middle in its own node's space
var bones: Skeleton3D

# One mesh out of his loose pieces: every point is tied to the body its piece goes with.
static func welded(rig: EnemyRig, crew: Dictionary) -> ArrayMesh:
    var key := "%s %s" % [rig.kind, crew.node]
    if _meshes.has(key): return _meshes[key]
    var at := PackedVector3Array()
    var up := PackedVector3Array()
    var uv := PackedVector2Array()
    var col := PackedColorArray()
    var bone := PackedInt32Array()
    var weight := PackedFloat32Array()
    var index := PackedInt32Array()
    var mat: Material = null
    for i in range(crew.ragdoll.size()):
        var b: Dictionary = crew.ragdoll[i]
        var home := rig.part(b.node)
        var c := Vector3(b.center[0], b.center[1], b.center[2])
        for id in b.pieces:
            var n := rig.part(id)
            if not n is MeshInstance3D or n.mesh == null or home == null: continue
            var t := Transform3D(Basis.IDENTITY, -c) * EnemyRig.between(home, n)
            for s in range(n.mesh.get_surface_count()):
                var a: Array = n.mesh.surface_get_arrays(s)
                if mat == null: mat = n.mesh.surface_get_material(s)
                var first := at.size()
                var count: int = a[Mesh.ARRAY_VERTEX].size()
                at.append_array(t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
                for v in a[Mesh.ARRAY_NORMAL]: up.append((t.basis * v).normalized())
                if a[Mesh.ARRAY_TEX_UV] != null: uv.append_array(a[Mesh.ARRAY_TEX_UV])
                else: uv.resize(first + count)
                if a[Mesh.ARRAY_COLOR] != null: col.append_array(a[Mesh.ARRAY_COLOR])
                else:
                    for k in range(count): col.append(Color.WHITE)
                for k in range(count):
                    bone.append_array([i, 0, 0, 0])
                    weight.append_array([1.0, 0.0, 0.0, 0.0])
                if a[Mesh.ARRAY_INDEX] != null:
                    for k in a[Mesh.ARRAY_INDEX]: index.append(first + k)
                else:
                    for k in range(count): index.append(first + k)
    var m := ArrayMesh.new()
    if not at.is_empty():
        var out := []
        out.resize(Mesh.ARRAY_MAX)
        out[Mesh.ARRAY_VERTEX] = at
        out[Mesh.ARRAY_NORMAL] = up
        out[Mesh.ARRAY_TEX_UV] = uv
        out[Mesh.ARRAY_COLOR] = col
        out[Mesh.ARRAY_BONES] = bone
        out[Mesh.ARRAY_WEIGHTS] = weight
        out[Mesh.ARRAY_INDEX] = index
        m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
        m.surface_set_material(0, mat)
    _meshes[key] = m
    return m

# Call it once the node is in the tree: the joints are made in a neutral standing pose and remember it.
func build(rig: EnemyRig, crew: Dictionary) -> void:
    who = "%s %s" % [rig.kind, crew.node]
    defs = crew.ragdoll
    var skin := PhysicsMaterial.new()
    skin.friction = float(C.grip)
    skin.bounce = float(C.bounce)
    var by := {}
    var rest := {}
    for b in defs:      # where each piece is when he stands up straight
        var t := Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))
        if b.parent != null:
            t = rest[b.parent] * Transform3D(Basis.from_euler(_v(b.neutral), EULER_ORDER_XYZ), _v(b.joint_in_parent)) * Transform3D(Basis.IDENTITY, -_v(b.joint))
        rest[b.bone] = t
        var body := RigidBody3D.new()
        body.mass = float(b.mass)
        body.collision_layer = 0
        body.collision_mask = 1
        body.linear_damp = 0.0
        body.angular_damp = float(C.stiff)
        body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
        body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
        body.gravity_scale = float(C.fall)
        body.physics_material_override = skin
        body.can_sleep = false
        var s := CollisionShape3D.new()
        var cap := CapsuleShape3D.new()
        cap.radius = float(b.radius)
        cap.height = maxf(float(b.height), cap.radius * 2.0 + 0.01)
        s.shape = cap
        s.basis = Basis(Quaternion(Vector3.UP, _v(b.axis).normalized()))
        body.add_child(s)
        add_child(body)
        body.transform = t * Transform3D(Basis.IDENTITY, _v(b.center))
        by[b.bone] = body
        parts.append(body)
        mid.append(_v(b.center))
    for b in defs:
        if b.parent == null: continue
        var t: Transform3D = rest[b.bone]
        var j: Joint3D
        if CONE.has(b.bone):
            var q := ConeTwistJoint3D.new()
            q.swing_span = deg_to_rad(CONE[b.bone][0])
            q.twist_span = deg_to_rad(CONE[b.bone][1])
            q.basis = Basis(Quaternion(Vector3.RIGHT, (t.basis * Vector3.UP).normalized()))      # it twists about the limb, which runs along its own y
            j = q
        else:
            var q := HingeJoint3D.new()
            q.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
            q.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(HINGE[b.bone][0]))
            q.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(HINGE[b.bone][1]))
            q.basis = Basis(Quaternion(Vector3.BACK, (t.basis * _v(b.bend)).normalized()))
            j = q
        j.position = t * _v(b.joint)
        add_child(j)
        j.node_a = j.get_path_to(by[b.parent])
        j.node_b = j.get_path_to(by[b.bone])
    bones = Skeleton3D.new()
    var binds := Skin.new()
    for i in range(defs.size()):
        bones.add_bone(String(defs[i].bone))
        binds.add_bind(i, Transform3D.IDENTITY)
    add_child(bones)
    var look := MeshInstance3D.new()
    look.mesh = welded(rig, crew)
    look.skin = binds
    look.custom_aabb = AABB(Vector3(-80, -10, -220), Vector3(160, 30, 300))
    look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    bones.add_child(look)
    look.skeleton = look.get_path_to(bones)
    stop()

static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

func stop() -> void:
    on = false
    visible = false
    for b in parts:
        b.freeze = true
        b.collision_mask = 0

# Lets go of him in the pose he is in on the vehicle. vel and spin: the whole body; push: an extra shove on the chest and head.
func go(rig: EnemyRig, vel: Vector3, spin: Vector3, push: Vector3, rng: RandomNumberGenerator) -> void:
    _start(vel, spin, push, rng, func(i: int) -> Transform3D: return (rig.part(defs[i].node).global_transform * Transform3D(Basis.IDENTITY, mid[i])).orthonormalized())

func _start(vel: Vector3, spin: Vector3, push: Vector3, rng: RandomNumberGenerator, where: Callable) -> void:
    age = 0.0
    still = 0.0
    sink = 0.0
    run_over = false
    var hips: Vector3 = where.call(0).origin
    for i in range(parts.size()):
        var t: Transform3D = where.call(i)
        var wild := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
        var b := parts[i]
        b.global_transform = t
        b.freeze = false
        b.collision_mask = 1
        b.linear_velocity = vel + spin.cross(t.origin - hips) + wild * 0.8 + (push if i in [1, 2, 3, 7] else push * 0.25)
        b.angular_velocity = spin + wild * 2.0
    on = true
    visible = true

# Posed by hand (someone holding on to the car): root = his hips, bends = how far each joint is bent forward, radians.
func hold(root: Transform3D, bends: Dictionary) -> void:
    visible = true
    var at := {}
    for i in range(defs.size()):
        var b: Dictionary = defs[i]
        var t := root
        if b.parent != null:
            t = at[b.parent] * Transform3D(Basis(Vector3.BACK, float(bends.get(b.bone, 0.0))) * Basis.from_euler(_v(b.neutral), EULER_ORDER_XYZ), _v(b.joint_in_parent)) * Transform3D(Basis.IDENTITY, -_v(b.joint))
        at[b.bone] = t
        var body := t * Transform3D(Basis.IDENTITY, mid[i])
        parts[i].global_transform = body.orthonormalized()
        bones.set_bone_pose(i, body)

func let_go(vel: Vector3, spin: Vector3, rng: RandomNumberGenerator) -> void:
    _start(vel, spin, Vector3.ZERO, rng, func(i: int) -> Transform3D: return parts[i].global_transform)

func middle() -> Vector3: return parts[1].global_position

# Ages him; he is put away once he is far behind, or sinks away after lying still for a while. Call after the run has moved everything.
func tick(dt: float, v: float, run: Node) -> void:
    age += dt
    var p := middle()
    if p.z > float(C.gone_behind) or p.y < -4.0 or age > 14.0:
        stop()
        return
    if p.y > 0.95 and absf(p.x - run.car_x) < run.size.wide + 0.5 and absf(p.z) < 10.0:      # on the roof: the wind has him off again, backwards
        for b in parts: b.linear_velocity.z = move_toward(b.linear_velocity.z, v * 0.5, float(C.wind) * dt)
    if absf(parts[1].linear_velocity.z - v) < 0.4: still += dt
    if still > float(C.settle):
        sink += dt / 1.5
        if sink >= 1.0:
            stop()
            return
    if not run_over and p.y < 0.7 and absf(p.x - run.car_x) < run.size.wide + 0.15 and p.z > -run.size.long and p.z < 1.0:
        run_over = true
        run.raiders.ran_over(self)
    for i in range(parts.size()):      # drawn where the bent road puts him
        var t := parts[i].global_transform
        t.origin = run.bend.point(t.origin) - Vector3(0, sink * 0.5, 0)
        bones.set_bone_pose(i, t)
