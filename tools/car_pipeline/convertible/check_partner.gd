extends SceneTree
# Holds scripts/partner_rig.gd against the Dev Tool's page: the same few hundred poses, and where everything is in each of them.
#   python3 tools/car_pipeline/convertible/partner_tables.py <page folder> <three folder> assets/cars/convertible/partner.json /tmp/poses.json
#   godot --headless --path . -s tools/car_pipeline/convertible/check_partner.gd -- /tmp/poses.json
# It prints the largest distance and the largest turn between the two for each part. More than a millimetre or a fifth of a degree is a mistake.

var by := {}

func _find(id: String) -> Node3D: return by.get(id)
func _index(n: Node) -> void:
    if not by.has(String(n.name)): by[String(n.name)] = n
    for c in n.get_children(): _index(c)

func _init() -> void:
    var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    var gun: Dictionary = load("res://scripts/cars/convertible.gd").CAR.gun
    var model: Node3D = load("res://assets/cars/convertible/convertible.glb").instantiate()
    root.add_child(model)
    _index(model)
    var P: PartnerRig = PartnerRig.new()
    if not P.setup(gun, "convertible", _find):
        print("CHECK FAILED: the model does not have what he needs")
        quit(1)
        return
    var worst := {}
    var note := func(what: String, off: float, at: int) -> void:
        if off > float(worst.get(what, [0.0, -1])[0]): worst[what] = [off, at]
    var v3 := func(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
    var q4 := func(a: Array) -> Quaternion: return Quaternion(a[0], a[1], a[2], a[3]).normalized()
    var turned := func(a: Quaternion, b: Quaternion) -> float: return rad_to_deg(2.0 * acos(clampf(absf(a.normalized().dot(b)), 0.0, 1.0)))
    var shapes := 0
    for i in range(D.poses.size()):
        var o: Dictionary = D.poses[i]
        P.take(int(o.gun))
        var me: Dictionary = o.me
        P.h.put(me.h)
        P.d.put(me.d)
        P.c.put(me.c)
        P.g.put(me.g)
        P._look.put(me.get("look", 0.0))
        P._nod.put(me.get("nod", 0.0))
        P._pull.put(me.get("pull", 0.0))
        P._lead = me.get("lead", 0.0)
        P.turn.put(o.turn)
        P.pitch = deg_to_rad(o.el)
        P._kick = o.kick
        P._change = o.q
        P.pose(o.t)
        note.call("chest, m", P._upper.position.distance_to(v3.call(o.U[0])), i)
        note.call("chest, degrees", turned.call(P._upper.quaternion, q4.call(o.U[1])), i)
        note.call("head, degrees", turned.call(P._head.quaternion, q4.call(o.H)), i)
        note.call("rifle, m", P._gun.position.distance_to(v3.call(o.R[0])), i)
        note.call("rifle, degrees", turned.call(P._gun.quaternion, q4.call(o.R[1])), i)
        note.call("belt, m", P._belt.position.distance_to(v3.call(o.belt[0])), i)
        note.call("belt, degrees", turned.call(P._belt.quaternion, q4.call(o.belt[1])), i)
        for k in range(2):
            var a = P._arms[k]
            var r: Dictionary = o.arms[k]
            note.call("elbows, m", a.el.distance_to(v3.call(r.el)), i)
            note.call("wrists, m", a.wrist.distance_to(v3.call(r.wrist)), i)
            note.call("hands, m", a.hand.position.distance_to(v3.call(r.hand[0])), i)
            note.call("hands, degrees", turned.call(a.hand.quaternion, q4.call(r.hand[1])), i)
            if a.on != r.on: shapes += 1
        for b in range(7):
            var m: Array = o.bones[b]
            var want := Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10])), Vector3(m[12], m[13], m[14]))
            var got: Transform3D = P._bones.get_bone_pose(P._bone[b])
            for p in [Vector3(0, 0.9, 0.1), Vector3(0, 0.5, 0.1), Vector3(0.1, 0.05, -0.1)]: note.call("legs, m", (got * p).distance_to(want * p), i)
        for s in [["mag", P._mags], ["spare", P._fresh]]:
            var n: Node3D = s[1][P.rifle]
            if n.visible != o[s[0]][2]: shapes += 1
            elif n.visible:
                note.call("magazine, m", n.position.distance_to(v3.call(o[s[0]][0])), i)
                note.call("magazine, degrees", absf(rad_to_deg(angle_difference(n.rotation.z, o[s[0]][1]))), i)
    var far := 0.0
    for r in range(4):
        P.take(r)
        for k in range(2): for e in range(10): far = maxf(far, (P._muz[k][e] as Vector3).distance_to(v3.call(D.muz[r][k][e])))
    worst["muzzle for every tilt, m"] = [far, -1]
    P.wears({"gun": 0})
    for a in D.aims:
        P.take(int(a.gun))
        P.wears({"gun": int(a.gun)})
        var got: Dictionary = P.aim_at(v3.call([a.at[0], a.at[2], a.at[1]]))
        note.call("aim, degrees", maxf(absf(PartnerRig.round_to(got.head, a.head)), rad_to_deg(maxf(absf(got.up - a.up), absf(got.low - a.low)))), -1)
    var bad := shapes > 0
    for k in worst:
        if float(worst[k][0]) > (0.2 if String(k).ends_with("degrees") else 0.001): bad = true
        print("%-28s %.4f  (pose %d)" % [k, worst[k][0], worst[k][1]])
    print("hands open or closed, magazines there or not: %d differ" % shapes)
    print("CHECK %s: %d poses" % ["FAILED" if bad else "ok", D.poses.size()])
    var why := _live(P)
    if why != "": print("CHECK FAILED: ", why)
    quit(1 if bad or why != "" else 0)

# He does as he likes for a while: things to shoot at come and go all round him, magazines run dry, the car swerves, somebody takes the gun. Nothing may jump, and he has to do what the rule says.
func _live(P: PartnerRig) -> String:
    var dice := RandomNumberGenerator.new()
    dice.seed = 5
    const DT := 1.0 / 60.0
    var fastest := {}
    var was := {}
    var seen := {"up": 0, "low": 0, "duck": 0, "hold": 0, "look": 0, "changes": 0, "driver": 9.0}
    var next := 0.0
    var ring := 12.0
    var goal := 12.0
    var t := 0.0
    P._change = -1.0
    for k in [P.h, P.d, P.c, P.g, P.turn, P._look, P._nod, P._pull]: k.put(k.x)
    P.turn.put(12.0)
    var L := {"gun": 0}
    while t < 420.0:
        t += DT
        next -= DT
        if next <= 0.0:
            next = dice.randf_range(0.6, 3.5)
            if t < 140.0: pass
            elif dice.randf() < 0.1: L = {"gun": dice.randi() % 4, "cage": dice.randi() % 5, "win": dice.randi() % 5, "wing": dice.randi() % 5, "engine": 1 + dice.randi() % 4, "tow": dice.randi() % 3}
            if not P.changing():
                P.wears(L)
                was = {}      # (another rifle in his hands: that happens in the garage)
            var what := dice.randf()
            P.hard = 0.0
            if what < 0.55:
                P.mode = "aim"
                var a := dice.randf_range(0.0, TAU)
                var far := dice.randf_range(2.6, 16.0)
                P.target = Vector3(-0.57 + cos(a) * far, 1.05, 0.395 + sin(a) * far)
                goal = P.aim_at(P.target).head
            elif what < 0.7:
                P.mode = "hand"
                goal = dice.randf_range(0.0, 360.0)
                P.elev = dice.randf_range(-0.6, 0.6)
            else:
                P.mode = "rest"
                if what > 0.86: P.hard = dice.randf_range(0.5, 1.0) * (1.0 if dice.randf() < 0.5 else -1.0)
            if dice.randf() < 0.18 and not P.changing():
                P.change(2.6, P.mode == "hand")
                seen.changes += 1
        var by := (4.0 if P.mode == "hand" else 9.0) * DT
        ring += rad_to_deg(clampf(deg_to_rad(PartnerRig.round_to(ring, goal)), -by, by))
        P.heading = ring
        P.goal = goal
        P.update(DT)
        # speeds, seen from the plate he turns with
        var I := P._feet.affine_inverse()
        var now := {"head": P._upper.transform * Vector3(0.0, 0.62, 0.0), "chest": P._upper.transform * Vector3(0.1, 0.35, 0.0), "muzzle": P._gun.transform * Vector3(0.6, 0, 0), "left elbow": I * P._arms[0].el, "right elbow": I * P._arms[1].el, "left wrist": I * P._arms[0].wrist, "right wrist": I * P._arms[1].wrist}
        for k in now:
            if was.has(k):
                var v: float = now[k].distance_to(was[k]) / DT
                if v > float(fastest.get(k, [0.0])[0]): fastest[k] = [v, t]
                if v > 6.5 and OS.get_cmdline_user_args().has("--where"): print("  %.2f s %s %.1f m/s, %s, he: up %.2f down %.2f rest %.2f holds %.2f, faces %.0f (%.0f/s), barrel %.0f, magazine %.2f, chest turned %.2f" % [t, k, v, P.mode, P.h.x, P.d.x, P.c.x, P.g.x, fposmod(P.turn.x, 360.0), P.turn.v, rad_to_deg(P.pitch), P._change, P._upper.rotation.y])
        was = now
        if P.changing() and P.d.x > 0.7: seen.duck += 1
        elif P._looks and P.h.x > 0.8 and P.c.x > 0.9: seen.look += 1
        elif P.g.x > 0.9: seen.hold += 1
        elif P.c.x < 0.2: seen["up" if P.h.x > 0.5 else "low"] += 1
        # the barrel's line and the driver's head
        var m := P._feet * P._gun.transform
        var way := m.basis.x.normalized()
        var head := Vector3(-0.595, 1.2, -0.385) - m.origin
        if head.dot(way) > 0.0: seen.driver = minf(seen.driver, (head - way * head.dot(way)).length())
        if P.c.x < 0.02 and P.pitch < P.lowest(P.turn.x) - 0.001: return "at %.1f s he points lower than he may" % t
    print("seven minutes of him doing as he likes. The fastest anything moves, seen from the plate he stands on, m/s: ", ", ".join(fastest.keys().map(func(k): return "%s %.1f" % [k, fastest[k][0]])))
    print("shares of the time: up and aiming %d%%, low and aiming %d%%, ducked %d%%, holding on %d%%, up for a look %d%%. %d magazines. The barrel's line comes no closer to the driver's head than %.0f cm" % [seen.up / 252.0, seen.low / 252.0, seen.duck / 252.0, seen.hold / 252.0, seen.look / 252.0, seen.changes, seen.driver * 100.0])
    for k in fastest: if float(fastest[k][0]) > 10.5: return "his %s jumps: %.1f m/s at %.2f s" % [k, fastest[k][0], fastest[k][1]]
    for k in ["up", "low", "duck", "hold", "look"]: if int(seen[k]) < 100: return "he never does this: %s" % k
    return ""
