class_name EnemyCheck
extends RefCounted
# Part of the trip test: the enemy models in assets/enemies/ against enemies_rig.json. Every node the rig names is in the model once and
# where the rig says, the looks can be switched, only the shared materials are used, and each vehicle stays cheap enough to draw.

# the most surfaces and triangles a vehicle may put on screen, in its OK and in its damaged look
const MOST := {"bike": [20, 7200], "bike_smg": [20, 7200], "technical": [45, 20000], "buggy": [28, 20000], "van": [28, 20000], "boat": [28, 20000], "flatbed": [45, 21000], "rammer": [40, 20000], "boss": [80, 45000], "foot_a": [14, 3500], "foot_b": [14, 3500]}
const SHARED := "res://assets/enemies/enemy"

static func run(parent: Node) -> String:
    var told: Array = []
    for kind in EnemyRig.rig_data():
        var r := EnemyRig.make(kind)
        if r == null:
            return "the %s model did not load" % kind
        parent.add_child(r)
        var bad := _one(kind, r, told)
        r.free()
        if bad == "":
            bad = _apart(kind)
        if bad != "":
            return "%s: %s" % [kind, bad]
    var props: Node = load("res://assets/enemies/raider_props.glb").instantiate()
    for n in ["Prop_Caltrops", "Prop_Caltrop", "Prop_OilSlick", "Prop_OilCan", "Prop_FireBottle", "Prop_Mine"]:
        if props.find_child(n, true, false) == null:
            return "the prop %s is missing" % n
    props.free()
    print("TRIP enemy models: " + ", ".join(told))
    return ""

static func _one(kind: String, r: EnemyRig, told: Array) -> String:
    var seen := {}
    var stack: Array = [r.model]
    while not stack.is_empty():
        var n: Node = stack.pop_back()
        seen[String(n.name)] = int(seen.get(String(n.name), 0)) + 1
        stack.append_array(n.get_children())
    var top := r.part(String(r.def.node))
    if top == null:
        return "no root node %s" % r.def.node
    for d in r.def.nodes:
        if int(seen.get(String(d.n), 0)) != 1:
            return "node %s is in the model %d times" % [d.n, int(seen.get(String(d.n), 0))]
        var at: Vector3 = top.global_transform.affine_inverse() * r.part(d.n).global_position
        if at.distance_to(Vector3(d.w[0], d.w[1], d.w[2])) > 0.002:
            return "node %s is not where the rig says" % d.n
    for c in r.def.crew:
        var bad := _limp(r, c)
        if bad != "":
            return bad
    if r.def.has("aim") or r.def.has("swing"):
        var bad := _arms(r)
        if bad != "":
            return bad
    if r.def.has("run"):
        for i in range(12):
            EnemyParts.run_legs(r, i * TAU / 12.0)
            var bad := _reach(r, "running")
            if bad != "":
                return bad
            for l in r.limbs:      # a foot on the ground goes back, a lifted one comes forward, or he runs backwards
                if l.arm: continue
                var at: Vector3 = l.target.position
                EnemyParts.run_legs(r, i * TAU / 12.0 + 0.05)
                var lifted: bool = at.y > 0.15 and l.target.position.y > 0.15
                if (l.target.position.x - at.x > 0.002) != lifted and absf(l.target.position.x - at.x) > 0.002 and (lifted or at.y < 0.1):
                    return "his feet move the wrong way"
                EnemyParts.run_legs(r, i * TAU / 12.0)
        EnemyParts.pose(r, r.def.aim[0].who, "stand")
    if r.def.has("weak_spots"):
        var bad := _boss(r)
        if bad != "":
            return bad
    for g in r.def.glass:
        for k in ["ok", "cracked"]:
            if String(g[k]) != "" and r.part(g[k]) == null:
                return "the look %s is missing" % g[k]
    var line := ""
    for look in ["ok", "damaged"]:
        r.set_state(look)
        var c := cost(r)
        if c.foreign != "":
            return "%s does not use a shared enemy material" % c.foreign
        if MOST.has(kind) and (c.surfaces > MOST[kind][0] or c.triangles > MOST[kind][1]):
            return "%d surfaces and %d triangles when %s, more than the %s allowed" % [c.surfaces, c.triangles, look, str(MOST[kind])]
        if look == "ok": line = "%s %d surfaces and %d triangles" % [kind, c.surfaces, c.triangles]
    told.append(line)
    return ""

# The boss: every weak spot shows one look at a time, every moving part gets to its open place, the trailer turns on its hitch, and
# things come out where there is room: the spawn points and the ramp's end are behind or beside the trailer, the ramp meets the road.
static func _boss(r: EnemyRig) -> String:
    var top := r.part(String(r.def.node))
    for w in r.def.weak_spots:
        if r.part(w.hit) == null:
            return "no hit point on " + w.node
        for look in ["destroyed", "damaged", "ok"]:
            EnemyParts.weak(r, w.node, look)
            var on := 0
            for k in ["ok", "damaged", "destroyed"]:
                if r.part(w[k]).visible: on += 1
            if on != 1 or not r.part(w[look]).visible:
                return "%s does not show its %s look alone" % [w.node, look]
    for n in r.def.motions:
        EnemyParts.move(r, n, 1.0)
        var to: Array = r.def.motions[n].to.at
        if r.part(n).position.distance_to(Vector3(to[0], to[1], to[2])) > 0.01:
            return "%s does not open" % n
    var ramp: Vector3 = top.global_transform.affine_inverse() * r.part("Ramp").global_position
    if absf(ramp.y) > 0.2:
        return "the ramp ends %.2f m off the road" % ramp.y
    for n in r.def.motions:
        EnemyParts.move(r, n, 0.0)
    for list in [r.def.spawns.zombies, r.def.spawns.gunmen, [r.def.spawns.bike, r.def.spawns.bike_out, r.def.spawns.mine, r.def.spawns.hatch]]:
        for n in list:
            if r.part(n) == null:
                return "spawn point %s is missing" % n
    var tail := r.part("Hit_Trailer_Door_L")
    var before := tail.global_position
    EnemyParts.bend(r, 0.5)
    if tail.global_position.distance_to(before) < 4.0:
        return "the trailer does not turn on its hitch"
    EnemyParts.bend(r, 0.0)
    return ""

# The ragdoll data: 11 bodies a person, on nodes that exist, whose joints meet in the pose the model is in.
static func _limp(r: EnemyRig, c: Dictionary) -> String:
    var at := {}
    for b in c.ragdoll:
        if r.part(b.node) == null:
            return "ragdoll body %s of %s has no node" % [b.bone, c.node]
        for n in b.pieces:
            if r.part(n) == null:
                return "ragdoll piece %s is missing" % n
        at[b.bone] = r.part(b.node).global_transform
        if b.parent != null:
            var gap: float = (at[b.bone] * Vector3(b.joint[0], b.joint[1], b.joint[2])).distance_to(at[b.parent] * Vector3(b.joint_in_parent[0], b.joint_in_parent[1], b.joint_in_parent[2]))
            if gap > 0.03:
                return "%s of %s hangs %.2f m from its joint" % [b.bone, c.node, gap]
    if at.size() != 11:
        return "%s has %d ragdoll bodies, not 11" % [c.node, at.size()]
    return ""

# Hands stay on what they hold: a hand-held gun aimed all round, and the bat arm's poses on both sides.
static func _arms(r: EnemyRig) -> String:
    if r.def.has("aim"):
        var guns: int = r.def.aim.size() if r.def.aim is Array else 1
        for g in range(guns):
            var gun: Dictionary = r.def.aim[g] if r.def.aim is Array else r.def.aim
            var stances: Array = r.def.poses[gun.who].keys() if gun.has("spot") else [""]
            for stance in stances:
                if stance != "": EnemyParts.pose(r, gun.who, stance)
                for z in [-4.0, 4.0]:
                    if gun.has("spot"): EnemyParts.face(r, g, "left" if z < 0.0 else "right")
                    for x in ([-3.5, -1.0, 1.5] if gun.has("spot") else [-2.0, 0.5, 3.0]):
                        var doing := "gun %d %s aimed at %s" % [g, stance, str(Vector2(x, z))]
                        var want: Vector3 = r.model.global_transform * Vector3(x, 1.0, z)
                        var muzzle := EnemyParts.aim(r, want, g)
                        var off: float = (want - muzzle).normalized().dot(r.part(gun.pitch).global_transform.basis.x.normalized())
                        if off < 0.97:
                            return "%s points %.0f degrees wide" % [doing, rad_to_deg(acos(off))]
                        var bad := _reach(r, doing)
                        if bad != "":
                            return bad
    if r.def.has("swing"):
        for s in ["left", "right"]:
            EnemyParts.side(r, s)
            for p in ["rest", "bat_back", "bat_hit", "throw_back", "throw_forward"]:
                EnemyParts.swing(r, "rest", p, 1.0)
                var bad := _reach(r, "%s on the %s" % [p, s])
                if bad != "":
                    return bad
        EnemyParts.swing(r, "rest", "rest", 0.0)
    r.pose_crew()
    return ""

static func _reach(r: EnemyRig, doing: String) -> String:
    r.pose_crew()
    for l in r.limbs:
        var lower: Node3D = l.lo
        var hand: Vector3 = lower.global_transform * Vector3(0, float(l.l2) * 0.5, 0)
        if l.arm and hand.distance_to(l.target.global_position) > 0.09:
            return "%s ends %.2f m short of what it holds (%s)" % [lower.name, hand.distance_to(l.target.global_position), doing]
    return ""

# Every part can be knocked off one by one, in the OK and in the damaged look, and people can be unseated, without losing anything else.
static func _apart(kind: String) -> String:
    if EnemyRig.rig_data()[kind].breakables.is_empty():
        return ""      # a man on foot
    for look in ["ok", "damaged"]:
        var r := EnemyRig.make(kind)
        Engine.get_main_loop().root.add_child(r)
        r.set_state(look)
        for c in r.def.crew:
            EnemyParts.unseat(r, c.node)
        var left := -1
        for b in r.def.breakables:
            if not r.part(b.node).visible:
                continue      # this look already dropped it
            EnemyParts.loosen(r, b.node)
            var before: int = cost(r).triangles
            var hidden_by_parent := not r.part(b.node).is_visible_in_tree()
            if not EnemyParts.knock_off(r, b.node):
                r.free()
                return "%s did not come off" % b.node
            left = cost(r).triangles
            if left >= before and not hidden_by_parent:
                r.free()
                return "%s came off in the %s look, but nothing disappeared" % [b.node, look]
        r.free()
        if left <= 0:
            return "nothing was left after the parts came off"
    return ""

# What a rig draws up close right now (the far version and things switched off are left out).
static func cost(r: EnemyRig) -> Dictionary:
    var out := {"surfaces": 0, "triangles": 0, "foreign": ""}
    for n in r.by_name.values():
        if not (n is MeshInstance3D) or n.mesh == null or n.visibility_range_begin > 0.0 or not n.is_visible_in_tree():
            continue
        for i in range(n.mesh.get_surface_count()):
            out.surfaces += 1
            out.triangles += n.mesh.surface_get_array_index_len(i) / 3
            if not n.mesh.surface_get_material(i).resource_path.begins_with(SHARED): out.foreign = String(n.name)
    return out
