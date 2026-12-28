extends RefCounted
# The trip test's checks of the pickup (note N58): what only this car has, and that the game around it works in it as it does in the first one.
#   -- --trip-test --only=pickup      or one of them:  --only=pickup_drive      The whole test in it: --drive=pickup

const CAR := "pickup"
const CHECKS := ["drive", "ring", "hands", "alone", "tow", "kit", "light", "harm", "views", "ends"]
const PIECES := 210            # what a phone may have to draw of it at once, whatever is on it and however it looks (what the first car costs): surfaces,
const TRIANGLES := 55000       # and triangles, before the engine leaves any out for the distance
const HIDDEN := 6.0      # metres of road past the front bumper the car may hide from the Close camera, at any tier
var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    if one != "" and not CHECKS.has(one): return "there is no check called \"pickup_%s\"" % one
    for check in CHECKS:
        if one != "" and one != check: continue
        var before: Dictionary = Game.state.duplicate(true)
        Game.state.merge(MyCars.stock(Cars.FIRST), true)      # each starts in a new pickup, whatever the whole test has bought by now or runs in
        Game.state.merge({"car": Cars.FIRST, "parked": {}, "cargo": [], "cash": 99999.0, "at": "FLG", "trip": "", "guide": ""}, true)
        MyCars.add(CAR)
        MyCars.take(CAR)
        var error: String = await call("_" + check)
        var car: String = Game.state.car
        t.main.go("garage")      # (nothing of the pickup is on screen any more when the other car comes back)
        await t._frames(3)
        Game.state = before
        if error != "": return "pickup, %s: %s" % [check, error]
        if car != CAR: return "pickup, %s: it ended in another car" % check
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- a job from the garage to its town, like any other: a new pickup, two spots, all of it shown on the car
func _drive() -> String:
    var full := [Game.max_health(), Game.ammo_max(), Game.full_range()]
    if absf(full[0] - 80.0) > 0.01 or absf(full[1] - float(Game.CFG.ammo_max) * 1.5) > 0.01 or absf(full[2] / 560.0 - 1.0) > 0.01: return "a new one has %.0f health, %.0f rounds and goes %.0f miles" % full
    t.main.go("garage")
    await t._frames(4)
    var g = t.main.current
    if g.rig.car.id != CAR: return "the garage shows another car"
    if g.pins.has("trunk") or not g.pins.has("seat") or not g.pins.has("trailer"): return "the garage hangs a placard on a spot it does not have, or none on one it has"
    for job in [["", "FrontSeat_Crate"], ["helpless", "BackSeat_Captive"], ["armed", "BackSeat_Armed"]]:      # what is on the seat beside the driver
        Game.state.cargo = [{"id": 900, "name": "Test load", "slot": "seat", "trailer": "", "person": job[0], "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 330.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]
        g.rig.apply(Game.look())
        for other in ["FrontSeat_Crate", "BackSeat_Captive", "BackSeat_Armed"]:
            if g.rig.part(other).is_visible_in_tree() != (other == job[1]): return "with %s on the front seat %s %s" % ["a crate" if job[0] == "" else "someone (%s)" % job[0], other, "shows" if other != job[1] else "does not show"]
    Game.state.cargo = []
    g.rig.apply(Game.look())
    Game.refresh_board()
    t.main.go("garage")
    await t._frames(4)
    var how: String = await t._trip()
    if t.error != "": return t.error
    if not how in ["delivered", "lost", "wrecked"]: return "the job ended %s" % how
    var was: Dictionary = Game.state.duplicate(true)
    Game.save_game()
    if not Game.load_game() or Game.state.car != CAR: return "the save after the trip does not load, or loads another car"
    var why: String = load("res://scripts/trip_test_cars.gd").new(t)._differs(was, Game.state)
    if why != "": return "the save after the trip came back changed: " + why
    print("TRIP pickup, drive: 80 health, %d rounds, %d miles on a tank; a crate, a prisoner or a guard on the front seat; a job with it, %s, saved and loaded" % [int(full[1]), int(full[2]), how])
    return ""

# ---------- where the gun points: all the way round, no lower than the truck lets it, and as near as the design says (claude/pickup-concept.md, "Size and reach")
func _ring() -> String:
    var run: Node = await t._stage()
    var ring: RunRing = run.guns.ring
    if ring == null: return "it has no gun on a ring"
    var S: Dictionary = Game.car().size
    var chest := func(x: float, z: float) -> Vector3: return Vector3(run.car_x + z, 1.0, -x)
    for q in [["5.5 m past the front bumper", 5.5, 0.0, 1.0], ["1.6 m from the driver's door", 1.6, -1.0, 0.0], ["1.6 m from the passenger's door", 1.6, 1.0, 0.0], ["1.4 m past the tailgate", 1.4, 0.0, -1.0]]:
        var door := (float(S.sides[0]) + float(S.sides[1])) * -0.5
        for far in [0.0, -1.0]:      # there it reaches, a metre nearer it does not
            var at: Vector3 = chest.call(float(q[3]) * (float(S.long) + float(q[1]) + far) if q[3] != 0.0 else door, float(q[2]) * (float(S.wide) + float(q[1]) + far))
            if ring.reaches(at) != (far == 0.0): return "a target at chest height %s%s is %s reach" % [q[0], "" if far == 0.0 else ", a metre nearer", "out of" if far == 0.0 else "within"]
    # the line of the barrel, as low as it goes, from its muzzle on: through nothing of the truck, in every ring and with everything on it
    var tried := 0
    for tier in range(5):
        for slot in ["roof", "win", "plate", "front", "gun", "engine", "tank"]: Game.state.fit[slot] = mini(tier, Game.CFG.slots[slot].parts.size() - 1)
        run.rig.apply()
        await t._frames(2)
        var body: Transform3D = run.rig.body.global_transform
        var solid := []
        for m in run.rig.find_children("*", "MeshInstance3D", true, false):
            var id := String(m.name)
            if m.is_visible_in_tree() and (m.layers & CarRig.ON_CAR) and not "Gun_Yaw" in String(run.rig.get_path_to(m)) and not ["Flash", "FX_", "Crack", "Glass"].any(func(w): return id.begins_with(w)): solid.append([m, m.mesh.generate_triangle_mesh()])
        for i in range(120):
            var h := TAU * i / 120.0
            var up := ring.low_at(h)
            var from := ring.pivot(h) - Vector3(0.0, ring.high - float(Game.car().gun.high), 0.0)
            var along := Vector3(cos(h) * cos(up), sin(up), sin(h) * cos(up))
            tried += 1
            for p in solid:
                var inv: Transform3D = p[0].global_transform.affine_inverse() * body
                if not p[1].intersect_segment(inv * (from + along * 0.3), inv * (from + along * 9.0)).is_empty(): return "pointing %d degrees round and as low as it goes there (%.1f), it shoots through %s (tier %d)" % [int(rad_to_deg(h)), rad_to_deg(up), p[0].name, tier]
    print("TRIP pickup, ring: it reaches 5.5 m past the front bumper, 1.6 m from either door and 1.4 m past the tailgate, no nearer; %d lines all the way round go through nothing of the truck" % tried)
    return ""

# ---------- in your hands: every way round it hits what the mark is on, it turns no faster than it can, it lifts itself over the cab and comes down again behind it
func _hands() -> String:
    var run: Node = await t._stage()
    var ring: RunRing = run.guns.ring
    var G: Dictionary = Game.car().gun
    run._swap_seat()
    await t._frames(40)
    if run.mode != "gun" or not run.shots.sight.visible: return "no aiming mark in the bed"
    for view in range(2):
        for i in range(24):
            var h := TAU * i / 24.0
            var z: Dictionary = t._put(run, false, "F", run.car_x + sin(h) * 10.0, -float(G.ring.x) - cos(h) * 10.0)
            var from := [z.x - run.car_x, z.z]
            z.hp = 1e6
            z.sp = 0.0
            z.k = 0.0      # (he keeps up with the truck)
            run.cool = 0.0
            run.heat = 0.0
            Game.state.ammo = 600.0
            for f in range(9):
                z.x = run.car_x + from[0]
                z.z = from[1]
                z.st = "walk"
                run.aim = run.guns.aim_at(Vector3(z.x, 1.0, z.z))
                run.aim_down = f > 2
                await t._frames(1)
            run.aim_down = false
            var on: Vector2 = run.shots.sight.at
            var seen: Vector2 = run.cam.unproject_position(Vector3(run.car_x + from[0], 1.0, from[1]))
            if float(z.hp) >= 1e6: return "%d degrees round it shoots past what the mark is on" % int(rad_to_deg(h))
            if on.distance_to(seen) > 40.0: return "%d degrees round the mark is %.0f points beside what it hits" % [int(rad_to_deg(h)), on.distance_to(seen)]
            run._kill(z, false)
            run.zs.clear()
        run.next_view()
        await t._frames(20)
    # a finger that never stops: 3 radians a second and no more, and a flick does not go on for long
    run.aim = Vector2(PI / 2.0, 0.0)
    await t._frames(2)
    var turned := 0.0
    for i in range(30):
        var was: float = run.aim.x
        run.aim_by(Vector2(90.0, 0.0))
        await t._frames(1)
        turned += absf(angle_difference(was, run.aim.x))
    if absf(turned - float(G.turns[1])) > 0.12: return "under a finger that never stops it turns %.2f radians in a second, not %.1f" % [turned, G.turns[1]]
    turned = 0.0
    for i in range(30):
        var was: float = run.aim.x
        await t._frames(1)
        turned += absf(angle_difference(was, run.aim.x))
    if turned > 0.4: return "let go, it still turns %.2f radians" % turned
    # down as far as it goes beside the truck, then round over the cab and out on the other side
    run.aim = Vector2(0.0, -0.45)
    await t._frames(5)
    var side: float = ring.tilt
    run.aim.x = PI / 2.0
    await t._frames(1)
    var over: float = ring.tilt
    if side > -0.44 or over < ring.low_at(0.0) - 0.001: return "beside the truck it points %.2f down, over the cab %.2f, and there it cannot go below %.2f" % [side, over, ring.low_at(0.0)]
    run.aim_by(Vector2(0.0, 60.0))      # pulled further down up there it stays where it is,
    run.aim.x = PI
    await t._frames(30)
    if ring.tilt > -0.44: return "past the cab it does not come down again (%.2f)" % ring.tilt
    run.aim = Vector2(PI / 2.0, ring.low_at(0.0))
    await t._frames(30)
    run.aim_by(Vector2(0.0, 60.0))      # and somebody who only ever aimed ahead does not find it at his feet when he turns
    run.aim.x = 0.0
    await t._frames(30)
    if ring.tilt < ring.low_at(0.0) - 0.001: return "pulled down over the cab and then turned, it drops to %.2f" % ring.tilt
    # up again from there it moves at once
    run.aim = Vector2(PI / 2.0, -0.4)
    await t._frames(5)
    over = ring.tilt
    run.aim_by(Vector2(0.0, -10.0))
    if ring.tilt < over + 0.02: return "over the cab it takes a pull upward for nothing"
    # the belts empty: his handgun, all the way round
    for i in range(8):
        var h := TAU * i / 8.0
        var z: Dictionary = t._put(run, false, "F", run.car_x + sin(h) * 7.0, -float(G.ring.x) - cos(h) * 7.0)
        var from := [z.x - run.car_x, z.z]
        z.hp = 1e6
        z.k = 0.0      # (he keeps up with the truck)
        Game.state.ammo = 0.0
        for f in range(40):
            z.x = run.car_x + from[0]
            z.z = from[1]
            z.st = "walk"
            run.aim = run.guns.aim_at(Vector3(z.x, 1.2, z.z))
            run.aim_down = f > 14
            await t._frames(1)
        run.aim_down = false
        if float(z.hp) >= 1e6: return "with the belts empty his handgun hits nothing %d degrees round" % int(rad_to_deg(h))
        if not run.rig.part("Gunner_Handgun").visible: return "with the belts empty he shows no handgun"
        run._kill(z, false)
        run.zs.clear()
    Game.state.ammo = 600.0
    print("TRIP pickup, hands: in both views it hits what the mark is on in 24 directions, turns %.0f radians a second under a finger, rides over the cab and comes down behind it; out of rounds his handgun goes all the way round too" % float(G.turns[1]))
    return ""

# ---------- by himself: he turns to whoever is near on any side, at his own speed; FIRE from the wheel brings him to the front, unless the headlight guns have that
func _alone() -> String:
    var run: Node = await t._stage()
    var ring: RunRing = run.guns.ring
    var G: Dictionary = Game.car().gun
    run.cool = 0.0
    var slow := 0.0
    var top := 0.0
    for i in range(8):
        var h := PI + TAU * i / 8.0
        run.zs.clear()
        for f in range(70):      # nothing to do: he goes back to watching the road
            ring.idle = 0.5
            ring.look = 0.0
            ring._turn_to(0.0, 1.0 / 30.0)
            await t._frames(1)
        var z: Dictionary = t._put(run, false, "F", run.car_x + sin(h) * 10.5, -float(G.ring.x) - cos(h) * 10.5)
        var at := [z.x - run.car_x, z.z]
        z.hp = 1e6
        run.heat = 0.0
        Game.state.ammo = 600.0
        var hit := -1
        for f in range(60):
            z.x = run.car_x + at[0]
            z.z = at[1]
            z.st = "walk"
            var was: float = ring.swing
            await t._frames(1)
            top = maxf(top, absf(angle_difference(was, ring.swing)) * 30.0)
            if float(z.hp) < 1e6:
                hit = f
                break
        if hit < 0: return "somebody %d degrees round is nobody's business" % (int(rad_to_deg(h)) % 360)
        slow = maxf(slow, hit / 30.0)
        run._kill(z, false)
    if top > float(G.turns[0]) + 0.01 or top < float(G.turns[0]) - 1.0: return "by himself he turns %.1f radians a second, not %.1f" % [top, G.turns[0]]
    if slow > 1.4: return "it took him %.1f s to turn round and hit" % slow
    # FIRE from the wheel
    for tier in [0, 2]:
        Game.fit_part("headgun", 0)
        if tier > 0:
            for k in range(1, tier + 1): Game.buy_part("headgun", k)
            Game.fit_part("headgun", tier)
        run = await t._stage()
        ring = run.guns.ring
        run.cool = 0.0
        var side: Dictionary = t._put(run, false, "F", run.car_x + 9.0, 1.4)
        var front: Dictionary = t._put(run, false, "F", run.car_x, -24.0)
        for z in [side, front]: z.hp = 1e6
        for f in range(90):
            side.x = run.car_x + 9.0
            side.z = 1.4
            front.x = run.car_x
            front.z = -24.0
            for z in [side, front]: z.st = "walk"
            run.fire_held = true
            run.heat = 0.0
            await t._frames(1)
        run.fire_held = false
        var ahead: bool = absf(angle_difference(ring.swing, 0.0)) < 0.2
        if float(front.hp) >= 1e6: return "FIRE from the wheel does not hit what is ahead (headlight guns %d)" % tier
        if ahead != (tier == 0) or (float(side.hp) < 1e6) != (tier > 0): return "FIRE from the wheel %s headlight guns: the gunner points %d degrees round, and the one beside him %s hit" % ["without" if tier == 0 else "with", int(rad_to_deg(ring.swing)), "is" if float(side.hp) < 1e6 else "is not"]
    print("TRIP pickup, alone: somebody on any side is hit %.1f s after he shows at the latest, he turns %.1f radians a second; FIRE from the wheel brings him to the front, with headlight guns he keeps to the sides" % [slow, top])
    return ""

# ---------- towing: the gun has to shoot over it, so a trailer hides as much as the design says, and what hangs on to its side is still hit from above where the load is low enough
func _tow() -> String:
    var told := []
    for q in [["Flatbed", "Lumber", 29.0], ["Box", "Canned food", 53.0]]:
        await t._stage()
        Game.state.cargo = [{"id": 901, "name": q[1], "slot": "trailer", "trailer": q[0], "person": "", "special": "", "long": false, "fragile": false, "from": Game.state.at, "dest": "ABQ", "miles": 300.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]
        Game.pending_run = Game.route(Game.state.at, "ABQ" if Game.state.at != "ABQ" else "FLG")
        t.main.go("run")
        await t._frames(3)
        var run: Node = t.main.current
        run.calm = true
        run.zs.clear()
        var ring: RunRing = run.guns.ring
        if run.trailer == null or absf(run.trailer.position.z - float(Game.car().size.ball)) > 0.01: return "the trailer does not hang on its tow ball"
        var hidden := 0
        for i in range(360):
            var h := deg_to_rad(i * 0.5 + 90.0)
            if not ring.reaches(Vector3(run.car_x + sin(h) * 12.0, 1.0, -float(Game.car().gun.ring.x) - cos(h) * 12.0)): hidden += 1
        told.append(hidden * 0.5)
        if absf(hidden * 0.5 - float(q[2])) > 6.0: return "a %s hides %.0f degrees behind the truck at 12 m, and it should be about %.0f" % [q[0], hidden * 0.5, q[2]]
        # the lane changes and the trailer swings, but it stays hitched
        for i in range(60):
            run.car_tx = 5.0 if (i / 15) % 2 == 0 else -1.0
            await t._frames(1)
            if absf(run.trailer.position.x - run.car_x - run.trailer.ball * sin(run.rig.rotation.y)) > 0.02: return "the trailer comes off its ball in a lane change"
    Game.state.cargo = []
    print("TRIP pickup, tow: at 12 m a loaded flatbed hides %.0f degrees behind the truck, a box %.0f; both stay on the ball" % told)
    return ""

# ---------- what can be bought for it: every part of every slot goes on by its own name and shows, the first car's bolt-ons and liveries stay on that one, its own stripes and colour are there from the start,
# and the launcher hangs clear of every front end
func _kit() -> String:
    t.main.go("garage", {"tab": "custom"})
    await t._frames(4)
    var g = t.main.current
    var rig: CarRig = g.rig
    var first: Dictionary = Cars.of(Cars.FIRST)
    if Game.slots() != Cars.slots(first): return "it has other slots than the first car: %s" % str(Game.slots())
    var shown := func(pre: String) -> bool: return rig.by_name.keys().any(func(id): return (String(id) == pre or String(id).begins_with(pre + "_")) and rig.part(id).is_visible_in_tree())
    var looks := {"front": "Front_T%d", "plate": "Plate_T%d", "win": "Win_T%d", "roof": "Ring_T%d"}
    for slot in Game.slots():
        for i in range(1, Game.CFG.slots[slot].parts.size()):
            var cash: float = Game.state.cash
            var asks: float = Game.CFG.slots[slot].parts[i].cost
            if not Game.buy_part(slot, i) or absf(cash - float(Game.state.cash) - asks) > 0.01: return "%s %d cannot be bought for the first car's price" % [slot, i]
            Game.state.cash = 99999.0
            rig.apply(Game.look())
            if looks.has(slot):
                for k in range(1, 5): if shown.call(looks[slot] % k) != (k == i): return "with %s %d on, %s is %s" % [slot, i, looks[slot] % k, "missing" if k == i else "there as well"]
            if slot == "engine" and i >= 2 and not rig.part("EngineTop_T%d" % (i + 1)).is_visible_in_tree(): return "engine %d does not come through the hood" % (i + 1)
            if GarageParts.short(slot, i) == "" or GarageParts.changes(slot, i).size() != GarageParts.changes(slot, i - 1).size(): return "%s %d has no name, or does not say what it changes" % [slot, i]
    if GarageParts.short("roof", 4) != "Composite tub" or GarageParts.short("rack", 3) != "Bed magazine" or GarageParts.short("front", 3) != "Spiked plow": return "its parts are called %s, %s and %s" % [GarageParts.short("roof", 4), GarageParts.short("rack", 3), GarageParts.short("front", 3)]
    if Game.upgrade_share() != 1.0 or absf(Game.max_health() - 306.0 * 0.8) > 1.0 or Game.belt() != 195.0: return "finished it has %.0f health and fires %.0f rounds before it is too hot" % [Game.max_health(), Game.belt()]
    # colours
    if Game.paint().name != "Barn red" or Game.state.livery != "Side stripes" or not rig.mats.has("band"): return "it does not come in barn red with its side stripes on"
    for i in range(Game.CFG.paints.size()):
        Game.state.paints.append(i)
        Game.set_paint(i)
        rig.apply(Game.look())
        if (rig.mats.paint as BaseMaterial3D).albedo_color.get_luminance() > Color(String(Game.CFG.paints[i].color)).get_luminance() + 0.01 or not (rig.mats.paint2 as BaseMaterial3D).albedo_color.is_equal_approx(Color("e4e1d8")): return "with %s on top its lower half is not bone white any more" % Game.CFG.paints[i].name
    for id in ["Stripes", "Taxi"]:
        Game.state.liveries = [id]
        Game.set_livery(id)
        if Game.state.livery != "Side stripes": return "the first car's %s went on" % id
    Game.set_livery("")
    if Game.state.livery != "" or not Game.livery_owned("Side stripes"): return "its stripes do not come off, or are gone then"
    Game.set_livery("Side stripes")
    Game.state.extras = first.extras.keys()
    for id in first.extras:
        Game.fit_extra(id, true)
        if Game.state.extras_on.has(id): return "the first car's %s went on" % id
    # the launcher: under every front end at least a centimetre of air, and well off the road
    var tight := 9.0
    var low := 9.0
    for front in range(5): for launcher in range(1, 5):
        Game.state.fit.front = front
        Game.state.fit.rocket = launcher
        Game.state.stance = 0
        rig.apply(Game.look())
        await t._frames(1)
        var rockets: RocketRig = rig.get_meta("rockets")
        var body: Transform3D = rig.part("Body").global_transform
        var over := []
        for m in rig.find_children("*", "MeshInstance3D", true, false):
            if m.is_visible_in_tree() and not rockets.is_ancestor_of(m) and (String(m.name).begins_with("Front_") or String(m.name) in ["Body", "Body_Shell", "Axle_F"] or String(m.name).begins_with("Under_")): over.append([m, m.mesh.generate_triangle_mesh()])
        low = minf(low, (rockets.mesh.global_transform * rockets.mesh.mesh.get_aabb()).position.y)
        for mouth in RocketRig.mouths(rig.car, rig.look):
            for k in range(14):
                var top: Vector3 = body * Vector3(float(rig.car.rockets.tip) - 0.01 - k * 0.05, mouth.y + float(RocketRig.R[launcher]), mouth.x)
                for c in over:
                    var inv: Transform3D = c[0].global_transform.affine_inverse()
                    var hit: Dictionary = c[1].intersect_segment(inv * top, inv * (top + Vector3.UP))
                    if not hit.is_empty(): tight = minf(tight, (c[0].global_transform * hit.position).y - top.y)
    if tight < 0.01 or low < 0.1: return "a launcher has %.1f cm above it and hangs %.1f cm over the road" % [tight * 100.0, low * 100.0]
    print("TRIP pickup, kit: %d upgrades at the first car's prices, by their own names, each shows; barn red and side stripes from the start, bone white below every paint; every launcher has %.1f cm above it and hangs %.0f cm over the road" % [MyCars.upgrades(CAR)[1], tight * 100.0, low * 100.0])
    return ""

# ---------- light enough for a phone: the heaviest part in every slot, whoever sits beside the driver, and any panel gone
func _light() -> String:
    var run: Node = await t._stage()      # (in a run, with both of them on board)
    var rig: CarRig = run.rig
    var known := {}
    var weigh := func() -> Array:      # [pieces, triangles] of all that is seen of it from outside
        rig.apply(Game.look())
        var out := [0, 0]
        for m in rig.find_children("*", "MeshInstance3D", true, false):
            if m.mesh == null or not m.is_visible_in_tree() or String(m.name).begins_with("Cabin_"): continue
            if not known.has(m.mesh): known[m.mesh] = m.mesh.get_faces().size() / 3
            out[0] += m.mesh.get_surface_count()
            out[1] += known[m.mesh]
        return out
    var bare: Array = weigh.call()
    var heavy := {}
    for slot in Game.slots():
        var most := -1
        for i in range(Game.CFG.slots[slot].parts.size()):
            Game.state.fit[slot] = i
            Game.state.health = Game.max_health()      # (or the bullet holes of a worn car are weighed along with a heavy part)
            var w: int = weigh.call()[1]
            if w > most:
                most = w
                heavy[slot] = i
        Game.state.fit[slot] = 0
    Game.state.fit.merge(heavy, true)
    Game.state.health = Game.max_health() * 0.1      # every bullet hole there is, and cracks in all the glass
    for k in rig.car.panes: Game.state.glass[k] = 0.7
    var worst := [0, 0, ""]
    for load in ["", "item", "helpless", "armed"]:
        Game.state.cargo = [] if load == "" else [{"id": 5, "name": "Load", "slot": "seat", "trailer": "", "person": "" if load == "item" else load, "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 330.0, "pay": 500.0, "due": 9, "cond": 100.0}]
        for gone in [[], ["hood"], ["hood", "lid"], ["fenL"], ["fenL", "fenR"], ["hood", "fenL", "fenR"], rig.car.zones.keys()]:
            Game.state.dmg = {}
            for z in gone: Game.state.dmg[z] = 1.0
            var w: Array = weigh.call()
            worst = [maxi(worst[0], w[0]), maxi(worst[1], w[1]), worst[2] if w[1] <= worst[1] else "%s in the front seat, %s gone" % ["nobody" if load == "" else load, "nothing" if gone.is_empty() else ", ".join(gone)]]
    Game.state.dmg = {}
    Game.state.glass = {}
    Game.state.cargo = []
    if worst[0] > PIECES or worst[1] > TRIANGLES: return "it takes %d pieces and %d triangles at once (%s, %s), the limit is %d and %d" % [worst[0], worst[1], str(heavy), worst[2], PIECES, TRIANGLES]
    print("TRIP pickup, light: %d pieces and %d triangles bare, at most %d and %d with the heaviest of everything (%s)" % [bare[0], bare[1], worst[0], worst[1], worst[2]])
    return ""

# ---------- its damage: every hit lands on a panel it has, what is bolted on tears off and shows what is behind it, what is welded stays on, nothing behind a panel sticks out through its dents, a repair
# puts everything back as it was
func _harm() -> String:
    Game.state.health = Game.max_health()
    for source in Game.CFG.damage.sources:
        for side in ["L", "R"]:
            Game.state.dmg = {}
            Game.state.glass = {}
            Game.state.health = Game.max_health()
            for i in range(6): Game.hit(6.0, source, side)
            for z in Game.state.dmg: if not Game.car().zones.has(z): return "a hit (%s, %s) lands on %s, which it does not have" % [source, side, z]
            if Game.state.dmg.is_empty() and Game.state.glass.is_empty() and source != "fall": return "a hit (%s, %s) does nothing to it" % [source, side]
    var run: Node = await t._stage()
    var rig: CarRig = run.rig
    var zones: Dictionary = rig.car.zones
    var behind := {"bumpF": ["Under_Front", "Nose_Beaten"], "bumpR": ["Under_Rear"], "lid": ["Under_Tail"], "fenL": ["Under_Fender_FL", "Engine_Bay"], "fenR": ["Under_Fender_FR", "Engine_Bay"], "hood": ["Engine_Bay"]}
    for z in zones:
        Game.state.dmg = {z: 1.0}
        var flying: int = run.get_children().filter(func(n): return n is Debris).size()
        rig.show_damage(run, 20.0)
        await t._frames(1)
        var off: bool = Game.zone_torn(z)
        if off != behind.has(z): return "%s at the end of its strength %s" % [zones[z].name, "is off" if off else "is still on"]
        for n in rig._zone_pivots(z): if n.visible == off: return "%s is %s, but %s is %s" % [zones[z].name, "off" if off else "on", n.name, "drawn" if n.visible else "not"]
        if off and run.get_children().filter(func(n): return n is Debris).size() <= flying: return "%s comes off and does not fly" % zones[z].name
        for id in ["Under_Front", "Nose_Beaten", "Under_Rear", "Under_Tail", "Under_Fender_FL", "Under_Fender_FR", "Engine_Bay"]:
            if rig.part(id).visible != (off and behind[z].has(id)): return "with %s off, %s is %s" % [zones[z].name, id, "drawn" if rig.part(id).visible else "missing"]
        Game.state.dmg = {}
        rig.show_damage(null)
    # the ring, the gun, the rockets, the headlight guns and the wheels never come off
    Game.wreck_damage()
    for z in zones: Game.state.dmg[z] = 1.0
    for slot in ["headgun", "rocket", "roof"]: Game.state.fit[slot] = 2
    rig.apply(Game.look())
    for id in ["Ring_T2", "Gun_Pitch", "Seat_Gunner_Track", "HeadlightGun_L", "HeadlightGun_R", "Wheel_FL", "Wheel_RR", "TowHitch"]: if not rig.part(id).is_visible_in_tree(): return "a wreck loses its %s" % id
    if not rig.has_meta("rockets") or not rig.get_meta("rockets").visible: return "a wreck loses its launcher"
    # what is behind a panel does not come through its dents: lines from outside into every one of them, as a run draws it and from close by, bare and with riveted armor
    var met := 0
    var lines := 0
    for close in [false, true]:
        for armor in [0, 3]:
            var car := CarRig.new()
            car.close_up = close
            t.main.current.add_child(car)
            for slot in Game.slots(): Game.state.fit[slot] = 0
            Game.state.fit.plate = armor
            for hurt in [0.6, 1.0]:
                Game.state.dmg = {}
                for z in zones: Game.state.dmg[z] = 0.6 if zones[z].bolt_on else hurt
                car.apply(Game.look())
                await t._frames(1)
                for z in zones:
                    var skin := car._zone_skin(z)
                    if skin == null or (hurt == 1.0 and zones[z].bolt_on): continue
                    var got := _through(car, skin, z)
                    lines += got[0]
                    met += got[1]
                    if got[1] > got[0] * (0.0 if zones[z].get("door", false) else 0.13): return "%s, %s: %d of %d lines into its dents meet %s first" % [zones[z].name, "from close by" if close else "in a run", got[1], got[0], got[2]]
            # and all of it back again
            Game.state.dmg = {}
            Game.state.glass = {}
            Game.state.holed = false
            Game.state.health = Game.max_health()
            car.apply(Game.look())
            for z in zones:
                var skin := car._zone_skin(z)
                if skin and skin.mesh != car.mesh0.get(skin, skin.mesh): return "after a repair %s is not as it was" % zones[z].name
            for id in ["DoorHole_FL", "DoorHole_FR"]: if car.part(id).mesh != car.mesh0.get(car.part(id), car.part(id).mesh): return "after a repair the sheet behind a door is still pushed in"
            car.queue_free()
    print("TRIP pickup, harm: %d kinds of hits land on its 11 panels, 6 of them tear off and show what is behind, ring, guns, launcher and wheels stay; %d of %d lines into its dents meet the frame round a panel before the panel, none anything behind a door" % [Game.CFG.damage.sources.size(), met, lines])
    return ""

# Lines from outside into the dents of a panel: [how many, how many of them meet something that was behind the panel first, what].
func _through(car: CarRig, skin: MeshInstance3D, zone: String) -> Array:
    var st: int = car.state_of(zone)
    var dents: Array = CarWear.spots(car, skin, zone, st) if car.close_up or car.car.zones[zone].get("door", false) else car._dent_list(skin, zone, st)
    var now := skin.mesh.generate_triangle_mesh()
    var whole: TriangleMesh = car.mesh0.get(skin, skin.mesh).generate_triangle_mesh()
    var others := []
    for m in car.find_children("*", "MeshInstance3D", true, false):
        if m == skin or not m.is_visible_in_tree() or ["Holes", "Plate_"].any(func(w): return String(m.name).begins_with(w)): continue
        var x: Transform3D = m.global_transform.affine_inverse() * skin.global_transform
        if (x * skin.mesh.get_aabb().grow(0.12)).intersects(m.get_aabb()): others.append([m, m.mesh.generate_triangle_mesh(), x, car.mesh0.get(m, m.mesh).generate_triangle_mesh()])
    var out := [0, 0, ""]
    for s in dents:
        if s.h <= 0.0: continue
        var side: Vector3 = s.d.cross(Vector3.UP if absf(s.d.y) < 0.7 else Vector3.BACK).normalized()
        for k in range(31):
            var p: Vector3 = s.c + (side * cos(k * 2.4) + s.d.cross(side) * sin(k * 2.4)) * float(s.r) * 0.85 * sqrt(k / 31.0)
            var a: Vector3 = p - s.d * 0.25
            var b: Vector3 = p + s.d * 0.25
            var on := now.intersect_segment(a, b)
            var was := whole.intersect_segment(a, b)
            if on.is_empty() or was.is_empty(): continue
            out[0] += 1
            for o in others:
                var hit: Dictionary = o[1].intersect_segment(o[2] * a, o[2] * b)
                if hit.is_empty() or (o[2] * a).distance_to(hit.position) > a.distance_to(on.position) - 0.002: continue
                var before: Dictionary = o[3].intersect_segment(o[2] * a, o[2] * b)
                if not before.is_empty() and (o[2] * a).distance_to(before.position) < a.distance_to(was.position) - 0.0005: continue      # (it was in front of the panel to begin with)
                out[1] += 1
                out[2] = String(o[0].name)
                break
    return out

# ---------- the cameras: its own cockpit, the road over the gunner's head from close behind, and what else is drawn for one car and not for the other
func _views() -> String:
    var cockpit: String = await t._check_cabin()
    if cockpit != "": return "in the cockpit: " + cockpit
    var worst := 0.0
    var run: Node
    for tier in [0, 2, 3, 4]:
        for slot in Game.slots(): Game.state.fit[slot] = mini(tier, Game.CFG.slots[slot].parts.size() - 1)
        run = await t._stage()
        run.cam_view = Game.cams().map(func(c): return String(c.name)).find("Close")
        await t._frames(25)
        for heading in [0.0, 0.5, -0.5]:
            for i in range(3):
                run.guns.ring.own = heading
                run.guns.ring.idle = 0.0
                await t._frames(1)
            var solid := []
            for m in run.rig.find_children("*", "MeshInstance3D", true, false):
                if m.mesh == null or not m.is_visible_in_tree() or (m.layers & run.cam.cull_mask) == 0: continue
                var tris: TriangleMesh = m.mesh.generate_triangle_mesh()
                if tris: solid.append([m.name, m.global_transform.affine_inverse(), tris])
            for aside in [-0.8, 0.0, 0.8]:
                for k in range(0, 40):
                    var d := k * 0.5
                    for e in solid:
                        if (e[2] as TriangleMesh).intersect_segment(e[1] * run.cam.global_position, e[1] * Vector3(run.car_x + aside, 0.0, -run.size.long - d)).is_empty(): continue
                        if d > HIDDEN: return "from the Close camera %s hides the road %.1f m past the bumper (tier %d, gun turned %.1f)" % [e[0], d, tier, heading]
                        worst = maxf(worst, d)
                        break
    # a raider who jumps on lies over the tailgate, clear of the ring at every tier, and is thrown off that and not a trunk
    var at: Array = run.rig.car.size.trunk
    var hips := Vector2(-float(at[2]), float(at[0]))
    for k in [0.2, 0.4, 0.6]:      # his body, from the hips to the head
        var gap: float = Vector2(hips.x + k - float(run.rig.car.gun.ring.x), hips.y).length()
        if gap < 0.72: return "a raider on the tailgate has %.2f m of him inside the ring" % (0.72 - gap)
    if float(at[2]) - 0.6 > -float(run.rig.car.zones.lid.at.x): return "a raider lies behind the tailgate, not on it"
    # its engine is the deeper one; the little drawings of it can be drawn, and are not the first car's
    var first: Dictionary = Cars.of(Cars.FIRST)
    if float(Game.car().engine.pitch) >= float(first.engine.pitch): return "its engine does not sound deeper than the first car's"
    for c in [first, Game.car()]:
        for shape in [c.hud.chalk.rear, c.hud.chalk.cabin, c.hud.chalk.front, c.hud.tile.body]:
            if Geometry2D.triangulate_polygon(PackedVector2Array(shape.map(func(p): return Vector2(p[0], p[1])))).is_empty(): return "%s: a small drawing of it cannot be filled" % c.name
    if Game.car().hud.chalk == first.hud.chalk or Game.car().hud.tile == first.hud.tile: return "the small drawings show the other car"
    for slot in ["front", "plate", "win", "roof"]:
        for i in range(5):
            if GarageParts.picture(slot, i) == null or not GarageParts.picture(slot, i).resource_path.begins_with(String(Game.car().pictures)): return "the pegboard shows another car's part (%s %d)" % [slot, i]
    print("TRIP pickup, views: its own cockpit with every dial true; from the Close camera at most %.1f m of road past the bumper are hidden; its own pictures on the pegboard, the tiles and the board" % worst)
    return ""

# ---------- the end of a run: wrecked, out of gas, arrived with a load and zombies hanging on, all of it as in the first car
func _ends() -> String:
    for check in ["_check_run_end", "_check_losing"]:
        var error: String = await t.call(check)
        if error != "": return error
    return ""
