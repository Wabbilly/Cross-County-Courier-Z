extends RefCounted
# The trip test's checks of the raider truck's four bodies: truck, buggy, van, boat (CFG.raiders.kinds.technical.bodies).
#   -- --trip-test --only=bodies      or one of them:  --only=bodies_light  _pick  _aim  _fight
const MOST := [28, 16250]      # what the truck itself draws: none of them may cost a phone more

var t: Node
var all: Dictionary = Game.CFG.raiders.kinds.technical.bodies

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    for check in ["light", "pick", "aim", "fight"]:
        if one != "" and one != check: continue
        var error: String = await call("_" + check)
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "bodies, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

# ----- each has a model with everything the fight moves, and is as cheap to draw as the truck
func _light() -> String:
    var told := []
    var truck: Dictionary = EnemyRig.rig_data().technical
    for b in all:
        var r := EnemyRig.make(b)
        if r == null: return "there is no model for the %s" % b
        t.main.current.add_child(r)
        var c := EnemyCheck.cost(r)
        if c.surfaces > MOST[0] or c.triangles > MOST[1]: return "the %s draws %d pieces and %d triangles, the truck %s" % [b, c.surfaces, c.triangles, str(MOST)]
        if r.def.moves != truck.moves: return "the %s moves other parts than the truck: %s" % [b, str(r.def.moves)]
        for n in ["Gun_Yaw", "Gun_Pitch", "FX_Muzzle", "Muzzle_Flash", "Crew_Gunner", "Crew_Driver", "Body", "Far", "Far_Wrecked"]: if r.part(n) == null: return "the %s has no %s" % [b, n]
        var it: String = String(all[b].called).to_upper()      # (the hint about raiders only stands beside a message with this sign)
        for says in ["%s · GUN SIDE" % String(all[b].name).to_upper(), "SCRAPING THE " + it, it + " COMING TO RAM YOU"]:
            var had := RunMsg.look(says)
            if had.icon != "truck" or had.tone != "danger": return "'%s' has the sign %s, %s" % [says, had.icon, had.tone]
        if RunMsg.look("%s WRECKED · +$90" % String(all[b].name).to_upper()).tone != "good": return "a wrecked %s is not good news" % b
        for at in ["damaged", "wrecked"]: if not r.def.breakables.any(func(x): return x.at == at): return "nothing comes off the %s when it is %s" % [b, at]
        if b != "technical" and not r.def.has("brake_lamps"): return "the %s does not say where its brake lamps are" % b
        told.append("%s %d and %d" % [b, c.surfaces, c.triangles])
        r.free()
    print("TRIP bodies, light: pieces and triangles: %s" % ", ".join(told))
    return ""

# ----- never the same one twice in a row, all of them come, and the truck stays home while you drive a pickup of your own
func _pick() -> String:
    var run: Node = await t._stage()
    var R: RunRaiders = run.raiders
    var mine: String = Game.state.car
    var told := []
    for car in Cars.ids():
        if not Cars.of(car).ready: continue
        Game.state.car = car
        var came := {}
        var last := ""
        for i in range(400):
            var b: String = R.body_for("technical")
            if b == last: return "the %s came twice in a row" % b
            last = b
            came[b] = int(came.get(b, 0)) + 1
        for b in all:
            var home: bool = all[b].get("not_with", []).has(car)
            if came.has(b) == home: return "in the %s the %s came %d times out of 400" % [car, b, int(came.get(b, 0))]
            if not home and int(came[b]) < 60: return "in the %s the %s came only %d times out of 400" % [car, b, int(came[b])]
        told.append("%s %s" % [car, str(came.size())])
    Game.state.car = mine
    if not all.technical.not_with.has("pickup"): return "the truck comes while you drive the pickup"
    if R.body_for("rammer") != "rammer": return "a rammer comes as a %s" % R.body_for("rammer")
    print("TRIP bodies, pick: how many of the four you meet in each car: %s; never the same twice in a row" % ", ".join(told))
    return ""

# ----- from its place beside the car, on either side, the barrel goes through nothing of its own body. (Not asked of the truck: it was built to shoot to its left, and on your other side the
# top plate of its bed is in the way of the barrel. That is so since the pickup's ring lets it come from there.)
func _aim() -> String:
    var run: Node = await t._stage()
    var tried := 0
    for b in all.keys().filter(func(k): return k != "technical"):
        var r := EnemyRig.make(b)
        run.add_child(r)
        r.set_state("ok")
        var solid := []
        for n in r.find_children("*", "MeshInstance3D", true, false):
            if n.is_visible_in_tree() and not String(n.name).begins_with("Far") and not r.part("Gun_Yaw").is_ancestor_of(n) and not String(n.name).begins_with("Crew_Gunner") and n.mesh: solid.append([n, n.mesh.generate_triangle_mesh()])
        for side in [-1.0, 1.0]:
            for z in [-1.0, 0.0, 1.0, 2.2, 3.0]:
                r.position = Vector3(side * 3.9, 0.0, z)
                r.face(true)
                r.drive(0.03, 0.8)
                var muzzle := r.aim_gun(Vector3(0.4 * side, 1.05, 0.2))
                var pitch: Transform3D = r.part("Gun_Pitch").global_transform
                var from: Vector3 = pitch * Vector3(0.45, 0.0, 0.0)
                for s in solid:
                    var back: Transform3D = s[0].global_transform.affine_inverse()
                    if not (s[1] as TriangleMesh).intersect_segment(back * from, back * muzzle).is_empty(): return "the %s's barrel goes through its own %s (side %d, %.1f m back)" % [b, s[0].name, side, z]
                    if not (s[1] as TriangleMesh).intersect_segment(back * muzzle, back * (muzzle + (muzzle - from).normalized() * 1.5)).is_empty(): return "the %s shoots into its own %s (side %d, %.1f m back)" % [b, s[0].name, side, z]
                tried += 1
        r.free()
    print("TRIP bodies, aim: %d shots from both sides, no barrel and no round through its own body" % tried)
    return ""

# ----- each fights the same fight under its own name: paces, shoots, both men can be hit from the gun, the side takes a round, and a wreck pays the same
func _fight() -> String:
    var told := []
    var paid := {}
    for b in all:
        var run: Node = await t._stage()
        Game.repair()
        Game.state.ammo = Game.ammo_max()
        run.raiders.test_body = b
        run.raiders.force("technical")
        var r: Raider = null
        for i in range(400):
            await t._frames(1)
            r = run.raiders.first()
            if r and r.st == "pace": break
        if r == null or r.st != "pace": return "the %s never came up beside the car" % b
        if r.look != b or r.rig.kind != b: return "a %s was asked for, a %s came" % [b, r.look]
        if not is_equal_approx(r.hp_max, float(r.c.hp) * run.raiders._tier(run.raiders.C.tier.tough, run.prog) * lerpf(1.0, float(r.c.with_car), Game.upgrade_share())): return "the %s has health of its own (%.0f)" % [b, r.hp_max]
        run._swap_seat()
        for i in range(45):
            for p in r.people: p.hp = p.hp_max      # (your crew shoots at them until you have the gun)
            r.tg.hp = r.hp_max
            await t._frames(1)
        if not r.people.all(func(p): return p.alive): return "the %s's crew did not last until you were on the gun" % b
        var man: RaiderPerson = r.people[0]
        t._point(run, run.bend.point(man.spot()))
        var had := man.hp
        run._damage(r.tg, 10.0)
        if man.hp >= had: return "a round aimed at the %s's gunner missed him" % b
        t._point(run, t._beside_them(run, r))
        var body: float = r.tg.hp
        run._damage(r.tg, 10.0)
        if float(r.tg.hp) != body - 10.0: return "a round into the %s's side did not hurt it (%.0f of %.0f)" % [b, r.tg.hp, body]
        run._swap_seat()
        r.hurt_self(r.hp_max * 0.6)
        await t._frames(3)
        if r.rig.state != "damaged": return "with half its health gone the %s looks %s" % [b, r.rig.state]
        var rig: EnemyRig = r.rig
        paid[b] = r.bounty
        r.hurt_self(1e5)
        await t._frames(3)
        if is_instance_valid(rig) and rig.state != "wrecked": return "the wrecked %s looks %s" % [b, rig.state]
        if not run.events.any(func(e): return String(e).to_lower().contains(String(all[b].name).to_lower())): return "nothing says that the %s was wrecked: %s" % [b, str(run.events)]
        told.append(String(all[b].name).to_lower())
    if paid.values().any(func(m): return m != paid.technical): return "they do not all pay the same: %s" % str(paid)
    print("TRIP bodies, fight: %s each come up, take a round in the gunner and in the side, look hurt, wreck, and pay the same" % ", ".join(told))
    return ""
