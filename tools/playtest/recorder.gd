extends RefCounted
# Writes down how raiders move in the real run, so the Dev Tool's Enemies tab can play exactly that back with its own models
# (data/raider_clips.json there). film.gd uses it when given --record=<file>. 15 times a second: the car, every raider (place, turn, lean,
# arms and guns, who is still on it, what fell off), every body on the road, what was dropped, tracers, hits and the messages.
# Everything is in the Dev Tool's space: metres, x forward, y up, z toward the gun side, with the car driving at x = 0. Numbers are
# whole: millimetres and thousandths of a radian or of a quaternion.

const C := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))      # the game's space to the Dev Tool's
# the joints worth keeping, by kind. Wheels, springs and legs are the page's own business.
const JOINTS := {"bike": ["Fork", "Pillion_Swing", "Crew_Pillion_Upper", "Crew_Pillion_Head"], "bike_smg": ["Fork", "Gun_Yaw", "Gun_Pitch", "Crew_Pillion_Upper", "Crew_Pillion_Head"],
    "technical": ["Steer_FL", "Gun_Yaw", "Gun_Pitch"], "flatbed": ["Steer_FL", "RifleA_Yaw", "RifleA_Pitch", "Crew_RiflemanA_Upper", "Crew_RiflemanA_Head", "RifleB_Yaw", "RifleB_Pitch", "Crew_RiflemanB_Upper", "Crew_RiflemanB_Head"],
    "rammer": ["Steer_FL"]}

var run
var n := 0
var out := {"fps": 15, "car": [], "speed": [], "cast": [], "dolls": [], "things": [], "ev": []}
var known := {}                # rig -> its entry in cast
var bodies := {}               # doll -> entry, while it is on the road
var things := {}
var last_tr := 0

func _mm(v: float) -> int: return int(round(v * 1000.0))

func _place(t: Transform3D) -> Array:
    var b := (C * t.basis.orthonormalized())
    var p := C * t.origin
    var q := b.get_rotation_quaternion()
    return [_mm(p.x), _mm(p.y), _mm(p.z), _mm(q.x), _mm(q.y), _mm(q.z), _mm(q.w)]

func mark(id: String) -> void: out.ev.append([n, "mark", id])

func take() -> void:
    out.car.append_array([_mm(run.car_x), _mm(run.rig.rotation.y), _mm(run.rig.rotation.x), _mm(run.rig.position.y)])
    out.speed.append(_mm(run.speed * float(Game.CFG.world_speed)))
    for r in run.raiders.cars: if r.rig: _vehicle(r.rig, r)
    for w in run.raiders.wrecks: if is_instance_valid(w.rig): _vehicle(w.rig, null)
    for rig in known.keys():
        if is_instance_valid(rig) and rig.is_inside_tree() and known[rig].to < n: _vehicle(rig, null)      # a hulk, or one that has broken off
    for d in run.raiders.dolls:
        if d.on or (d.visible and run.raiders.boarders.any(func(b): return b.doll == d)): _body(d)
        else: bodies.erase(d)
    for i in run.raiders.drops.items: _thing(i.node, i.kind)
    for b in run.raiders.bottles: _thing(b.node, "bottle")
    for e in run.tape: out.ev.append([n] + e)
    run.tape.clear()
    n += 1

func _vehicle(rig, r) -> void:
    if not known.has(rig):
        known[rig] = {"kind": rig.kind, "from": n, "to": n, "at": [], "body": [], "j": {}, "off": [], "gone": [], "state": [], "pose": [], "held": [], "side": [], "_": {}}
        out.cast.append(known[rig])
        rig.set_meta("cast", out.cast.size() - 1)
    var e: Dictionary = known[rig]
    e.to = n
    e.at.append_array(_place(rig.model.global_transform))
    var b: Vector3 = rig.body.transform.basis.get_euler(EULER_ORDER_XYZ)
    e.body.append_array([_mm(b.x), _mm(b.z), _mm(rig.body.position.y)])
    for id in JOINTS.get(rig.kind if JOINTS.has(rig.kind) else "technical", []):
        var j: Node3D = rig.part(id)
        if j == null: continue
        var v: Vector3 = j.transform.basis.orthonormalized().get_euler(EULER_ORDER_XYZ)
        _change(e, "j_" + id, [_mm(v.x), _mm(v.y), _mm(v.z)], func(x): e.j[id] = e.j.get(id, []) + [n - e.from] + x, 6)
    for br in rig.def.breakables:
        if not rig.part(br.node).visible: _change(e, "off_" + br.node, [1], func(_x): e.off.append([n - e.from, br.node]))
    for c in rig.def.crew:
        if not rig.part(c.node).visible: _change(e, "gone_" + c.node, [1], func(_x): e.gone.append([n - e.from, c.node]))
    _change(e, "state", [["ok", "damaged", "wrecked"].find(rig.state)], func(x): e.state.append([n - e.from] + x))
    if rig.def.has("swing"):
        for h in rig.def.swing.held:
            if rig.part(h).visible: _change(e, "held", [h.hash()], func(_x): e.held.append([n - e.from, h]))
        _change(e, "side", [1 if rig.get_meta("side", "right") == "right" else -1], func(x): e.side.append([n - e.from] + x))
    if rig.def.has("poses"):
        for who in rig.def.poses:
            for k in rig.def.poses[who]:
                var hip: Array = rig.def.poses[who][k].hip
                if rig.part(who).position.distance_to(Vector3(hip[0], hip[1], hip[2])) < 0.005 and absf(float(rig.get_meta("lean_" + who, -9.0)) - float(rig.def.poses[who][k].lean)) < 0.001:
                    _change(e, "pose_" + who, [k.hash()], func(_x): e.pose.append([n - e.from, who, k]))
        for a in rig.def.aim:
            _change(e, "face_" + a.who, [1 if rig.part(a.spot).position.z > 0.0 else -1], func(x): e.side.append([n - e.from, a.who] + x))

func _change(e: Dictionary, key: String, v: Array, put: Callable, least := 0) -> void:      # only when it is different from last time
    var was = e._.get(key)
    if was != null:
        var most := 0
        for i in range(v.size()): most = maxi(most, absi(v[i] - was[i]))
        if most <= least: return
    e._[key] = v
    put.call(v)

func _body(d) -> void:
    if not bodies.has(d):
        bodies[d] = {"who": d.who, "cast": int(d.get_meta("of", -1)), "from": n, "to": n, "m": []}
        out.dolls.append(bodies[d])
    var e: Dictionary = bodies[d]
    e.to = n
    for i in range(d.parts.size()): e.m.append_array(_place(d.parts[i].global_transform * Transform3D(Basis.IDENTITY, -d.mid[i])))

func _thing(node: Node3D, kind: String) -> void:
    if not things.has(node):
        things[node] = {"kind": kind, "from": n, "to": n, "p": []}
        out.things.append(things[node])
    things[node].to = n
    var p: Vector3 = C * node.global_position
    things[node].p.append_array([_mm(p.x), _mm(p.y), _mm(p.z)])

func save(path: String) -> void:
    for e in out.cast: e.erase("_")
    out.kinds = {}      # who sits on what and how much they take, for the page's hit buttons
    for k in Game.CFG.raiders.kinds:
        var c: Dictionary = Game.CFG.raiders.kinds[k]
        out.kinds[k] = {"name": c.name, "hp": c.hp, "bounty": c.bounty, "people": c.people.map(func(p): return {"node": p.node, "name": p.name, "hp": p.hp, "cover": p.cover, "open": p.open, "bounty": p.get("bounty", 0.0)})}
    var f := FileAccess.open(path, FileAccess.WRITE)
    f.store_string(JSON.stringify(out))
