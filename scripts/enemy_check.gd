class_name EnemyCheck
extends RefCounted
# Part of the trip test: the enemy models in assets/enemies/ against enemies_rig.json. Every node the rig names is in the model once and
# where the rig says, the looks can be switched, only the shared materials are used, and each vehicle stays cheap enough to draw.

# the most surfaces and triangles a vehicle may put on screen, in its OK and in its damaged look
const MOST := {"bike": [20, 7200], "technical": [45, 20000], "rammer": [40, 20000]}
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

# Every part can be knocked off one by one, in the OK and in the damaged look, and people can be unseated, without losing anything else.
static func _apart(kind: String) -> String:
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
