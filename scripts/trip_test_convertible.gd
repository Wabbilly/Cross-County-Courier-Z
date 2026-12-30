extends RefCounted
# The trip test's checks of the convertible (note N58): what only this car has. His partner and his rifle, the magazines, the wing, the two noses.
#   -- --trip-test --only=convertible      or one of them:  --only=convertible_aim      The whole test in it: --drive=convertible

const CAR := "convertible"
const CHECKS := ["drive", "aim", "reach", "yours", "magazine", "wing", "noses", "light", "garage"]
const Weight := preload("res://scripts/trip_test_weight.gd")
const AROUND := 12.0      # metres: how far away the zombies he has to hit stand
var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    if one != "" and not CHECKS.has(one): return "there is no check called \"convertible_%s\"" % one
    for check in CHECKS:
        if one != "" and one != check: continue
        var before: Dictionary = Game.state.duplicate(true)
        Game.state.merge(MyCars.stock(Cars.FIRST), true)      # each starts in a new convertible, whatever the whole test has bought by now or runs in
        Game.state.merge({"car": Cars.FIRST, "parked": {}, "cargo": [], "cash": 99999.0, "at": "FLG", "trip": "", "guide": ""}, true)
        MyCars.add(CAR)
        MyCars.take(CAR)
        var error: String = await call("_" + check)
        var car: String = Game.state.car
        t.main.go("garage")      # (off the road before the car changes back)
        await t._frames(3)
        Game.state = before
        if error != "": return "convertible, %s: %s" % [check, error]
        if car != CAR: return "convertible, %s: it ended in another car" % check
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- the road, empty and straight, and he may shoot
func _road(kit := {}) -> Node:
    for slot in kit: for i in range(1, int(kit[slot]) + 1): Game.buy_part(slot, i)
    var r: Node = await t._stage()
    r.cool = 0.0
    r.heat = 0.0
    Game.state.ammo = Game.ammo_max()
    return r

func _full() -> Dictionary:
    var out := {}
    for slot in Game.slots(): out[slot] = Game.CFG.slots[slot].parts.size() - 1
    return out

# A zombie that stays where it is put: that many degrees round from straight ahead (90 = his own door), that many metres from where he stands.
func _stand(r: Node, z: Dictionary, deg: float, far: float) -> void:
    var at: Vector2 = Vector2(float(r.rig.car.gun.stand[0]), float(r.rig.car.gun.stand[1])) + Vector2.from_angle(deg_to_rad(deg)) * far
    z.x = r.car_x + at.y
    z.z = -at.x
    z.st = "walk"
    r.speed = 0.0      # (or the road carries him off a metre before the next round)

func _tough(r: Node, deg: float, far: float) -> Dictionary:
    r.zs.clear()
    var z: Dictionary = t._put(r, false, "F", 0.0, -20.0)
    z.hp = 1e6
    _stand(r, z, deg, far)
    return z

# ---------- a job from the garage to its town, like any other: a new one, two spots, all of it shown on the car
func _drive() -> String:
    var full := [Game.max_health(), Game.ammo_max(), Game.full_range()]
    if absf(full[0] - 75.0) > 0.01 or absf(full[1] - float(Game.CFG.ammo_max)) > 0.01 or absf(full[2] / 440.0 - 1.0) > 0.02: return "a new one has %.0f health, %.0f rounds and goes %.0f miles" % full
    t.main.go("garage")
    await t._frames(4)
    var g = t.main.current
    if g.rig.car.id != CAR: return "the garage shows another car"
    if g.pins.has("seat") or not g.pins.has("trunk") or not g.pins.has("trailer"): return "the garage hangs a placard on a spot it does not have, or none on one it has"
    var crate := {"id": 900, "name": "Test load", "slot": "trunk", "trailer": "", "person": "", "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 330.0, "pay": 100.0, "due": 99.0, "cond": 100.0}
    for full_trunk in [true, false]:
        Game.state.cargo = [crate.duplicate()] if full_trunk else []
        g.rig.apply(Game.look())
        if g.rig.part("Cargo_Trunk_Crate").is_visible_in_tree() != full_trunk: return "the crate in the trunk %s" % ("does not show" if full_trunk else "shows, and there is none")
    if not Spots.of({"slot": "seat", "person": "helpless", "trailer": ""}, Game.car().spots) == "": return "it has a place for a passenger, and there is no seat"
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
    print("TRIP convertible, drive: 75 health, %d rounds, %d miles on a tank, a crate in the trunk, no seat for a passenger; a job with it, %s, saved and loaded" % [int(full[1]), int(full[2]), how])
    return ""

# ---------- by himself: he turns to whoever comes, from any side, hits him, and never points the rifle at the car or the driver
func _aim() -> String:
    var said := []
    for kit in [{}, _full()]:
        var r: Node = await _road(kit)
        var him: PartnerRig = r.rig.crew.him
        var longest := 0
        var low := 9.0
        for deg in range(0, 360, 30):
            var z := _tough(r, deg, AROUND)
            var first := -1
            for i in range(75):
                var hp: float = z.hp
                await t._frames(1)
                Game.state.health = Game.max_health()
                r.heat = 0.0
                low = minf(low, him.pitch - him.lowest(him.turn.x))
                if low < -0.02: return "%d degrees round he points the rifle %.0f degrees lower than the car lets him" % [deg, rad_to_deg(-low)]
                if z.hp < hp:
                    var off := absf(PartnerRig.round_to(him.turn.x, him.aim_at(r.guns.partner._place(z)).head))
                    if off > 9.0: return "he hits a zombie %d degrees round while the rifle points %.0f degrees past it" % [deg, off]
                    if him.c.x > 0.15: return "he hits something with the rifle still at rest"
                    first = i
                    break
                _stand(r, z, deg, AROUND)
            if first < 0: return "%s: a zombie %d degrees round, %.0f m away, is never hit" % ["stock" if kit.is_empty() else "with everything on", deg, AROUND]
            longest = maxi(longest, first)
        said.append("%.1f s" % (longest / 30.0))
    print("TRIP convertible, aim: twelve zombies all the way round, each hit after %s at the longest stock, %s with everything on the car, and the rifle never points at car or driver" % said)
    return ""

# ---------- what stands so close behind the driver's door that the rifle cannot point at it is not shot through the car. What hangs on the car gets it in the head
func _reach() -> String:
    var r: Node = await _road(_full())
    Game.state.fit.handgun = 0      # (the driver would, out of his side)
    var him: PartnerRig = r.rig.crew.him
    var spots := [[270.0, 2.6], [180.0, 3.6]]      # (a metre from the door, and not two behind the bumper: too far off to get hold of the car)
    for s in spots:
        var z := _tough(r, s[0], s[1])
        for i in range(60):
            var hp: float = z.hp
            await t._frames(1)
            Game.state.health = Game.max_health()
            if z.hp < hp: return "a zombie %.0f cm from where he stands, %d degrees round, is shot through the car" % [float(s[1]) * 100.0, int(s[0])]
            _stand(r, z, s[0], s[1])
    # the same places with nothing on the car: he can point down there
    r = await _road()
    for slot in Game.slots(): Game.state.fit[slot] = 0
    r = await _road()
    him = r.rig.crew.him
    var bare := him.nearest(180.0, 0)
    var z := _tough(r, 180.0, 4.2)
    for i in range(60):
        var hp: float = z.hp
        await t._frames(1)
        Game.state.health = Game.max_health()
        if z.hp < hp:
            print("TRIP convertible, reach: nothing is shot through the car; without wing and cage he hits right behind it (%.1f m)" % bare)
            return ""
        _stand(r, z, 180.0, 4.2)
    return "with nothing on the car a zombie right behind it is never hit"

# ---------- you have the rifle: round and round, as fast as he can turn, your view behind it, and a round goes where you look
func _yours() -> String:
    var r: Node = await _road()
    r._swap_seat()
    await t._frames(45)
    if r.mode != "gun": return "the seat does not change"
    var p: RunPartner = r.guns.partner
    var secs := 0.0
    for view in range(r.gunview.cams().size()):
        var gone := 0.0
        var was: float = p.heading
        for i in range(260):
            r.aim_by(Vector2(60.0, 0.0))      # a finger that keeps on dragging
            await t._frames(1)
            var step := angle_difference(was, p.heading)
            was = p.heading
            gone += step
            if absf(step) > float(r.rig.car.gun.turns[1]) / 30.0 + 0.01: return "he turns %.1f radians a second under your finger" % (absf(step) * 30.0)
            var look: Vector3 = -r.cam.global_basis.z
            var dir: Vector3 = r.guns.aim_dir()
            if i > 20 and Vector2(look.x, look.z).normalized().dot(Vector2(dir.x, dir.z).normalized()) < 0.94: return "in the view \"%s\" you look %.0f degrees past the rifle" % [r.gunview.now().name, rad_to_deg(Vector2(look.x, look.z).angle_to(Vector2(dir.x, dir.z)))]
            if absf(gone) > TAU:
                secs = i / 30.0
                break
        if absf(gone) < TAU: return "he does not come all the way round: %.0f degrees" % rad_to_deg(absf(gone))
        r.next_view()
        await t._frames(20)
    for deg in [20.0, 100.0, 185.0, 265.0]:
        var z := _tough(r, deg, AROUND)
        await t._frames(1)
        var hit := false
        for i in range(120):
            var hp: float = z.hp
            var to: Vector3 = r.bend.point(r.guns._mid(z)) - p.aim_from()      # (you see where he is from where you look)
            var off := angle_difference(p.heading, atan2(to.x, -to.z))
            r.aim_by(Vector2(clampf(off, -0.12, 0.12) / float(r.R.aim_drag[0]) / maxf(0.05, r.guns.aim_scale()), 0.0))
            r.aim.y = atan2(to.y, Vector2(to.x, to.z).length())
            r.fire_held = absf(off) < 0.05 and i > 4
            r.aim_down = r.fire_held
            r.heat = 0.0
            await t._frames(1)
            if z.hp < hp:
                hit = true
                break
            _stand(r, z, deg, AROUND)
        r.fire_held = false
        r.aim_down = false
        if not hit: return "you aim at a zombie %d degrees round and never hit it" % int(deg)
    r._swap_seat()
    await t._frames(45)
    if r.mode != "drive": return "the seat does not change back"
    print("TRIP convertible, yours: all the way round in %.1f s in both views, your eyes on the rifle, a round goes where you look, ahead, over the driver, behind and to his side" % secs)
    return ""

# ---------- the magazine: so many rounds, then a fresh one. A half empty one goes when nobody is near. No rounds left at all: the handgun
func _magazine() -> String:
    var said := []
    for tier in range(4):
        var r: Node = await _road({"belt": tier})
        if Game.belt() != float(r.rig.car.gun.rounds[tier]): return "a magazine holds %.0f, his file says %d" % [Game.belt(), int(r.rig.car.gun.rounds[tier])]
        var z := _tough(r, 60.0, AROUND)
        var ammo: float = Game.state.ammo
        for i in range(700):
            _stand(r, z, 60.0, AROUND)
            await t._frames(1)
            if r.cool > 0.0: break
        if r.cool <= 0.0: return "the magazine is never empty"
        var out: float = ammo - float(Game.state.ammo)
        if absf(out - Game.belt()) > 1.01: return "%.0f rounds out of a magazine of %.0f" % [out, Game.belt()]
        ammo = Game.state.ammo
        var n := 0
        while r.cool > 0.0 and n < 200:
            _stand(r, z, 60.0, AROUND)
            await t._frames(1)
            n += 1
            if r.cool > 0.0 and float(Game.state.ammo) < ammo: return "he shoots while he changes the magazine"
        if absf(n / 30.0 - float(Game.CFG.gun_cooldown)) > 0.15 or r.heat > 1.0: return "a fresh magazine takes %.1f s and has %.0f rounds gone" % [n / 30.0, r.heat]
        said.append(int(Game.belt()))
    # half empty, and nobody there
    var r: Node = await _road()
    r.zs.clear()
    r.heat = Game.belt() * 0.6
    var ammo: float = Game.state.ammo
    await t._frames(30 * 3)
    if r.cool <= 0.0: return "with a half empty magazine and nobody near he waits for the next one to come"
    await t._frames(30 * 3)
    if r.heat != 0.0 or float(Game.state.ammo) != ammo: return "a magazine changed in quiet costs rounds, or is not full after it"
    # dry
    Game.state.ammo = 0.0
    var z := _tough(r, 70.0, 7.0)
    z.hp = 30.0
    for i in range(400):
        await t._frames(1)
        Game.state.health = Game.max_health()
        if z.st == "dead" or not r.zs.has(z): break
        _stand(r, z, 70.0, 7.0)
    if z.st != "dead" and r.zs.has(z): return "without rounds for the rifle he does not shoot his handgun"
    if not r.rig.crew.him.pistol_out(): return "he shot, but no handgun is in his hands"
    print("TRIP convertible, magazine: %s rounds by tier, %.1f s for a fresh one, changed in quiet when it is half empty, his handgun when nothing is left" % [said, float(Game.CFG.gun_cooldown)])
    return ""

# ---------- the wing: quicker from lane to lane, pushed less in a bend, and a blind spot behind the car that goes when the trunk lid goes
func _wing() -> String:
    var lane := []
    var push := []
    var blind := []
    for tier in [0, 4]:
        var r: Node = await _road({"wing": tier})
        Game.state.fit.wing = tier
        r.zs.clear()
        r.car_x = 0.0
        r.car_tx = 3.4
        var n := 0
        while r.car_x < 3.0 and n < 90:
            await t._frames(1)
            n += 1
        lane.append(n)
        r.car_tx = 0.0
        await t._frames(60)
        # the tightest bend of the way, and nobody at the wheel. Not where it steers itself into an exit: from Santa Fe, San Antonio or Minneapolis that is where the tightest one lies
        r.bend.flat = false
        var free := func(q): return float(q.from) > 250.0 and r.exits.depots.all(func(d): return absf(float(q.from) + 60.0 - float(d.at)) > float(Game.CFG.exits.pull_from) + 150.0)
        var bends: Array = r.bend.bends.filter(free)
        if bends.is_empty(): return "no bend between two exits on the way from %s" % Game.state.at
        var tight: Dictionary = bends[0]
        for q in bends: if absf(float(q.r)) < absf(float(tight.r)): tight = q
        r.prog = (float(tight.from) + 60.0) / r.scenery.metres_per_mile
        await t._frames(2)
        r.car_x = 0.0
        r.car_tx = 0.0
        for i in range(15):
            r.speed = Game.top_speed()
            await t._frames(1)
        push.append(absf(r.car_tx))
        blind.append(r.rig.crew.him.nearest(180.0, 0))
        if tier == 4:
            if not r.rig.all("Wing_T4").any(func(q): return q.is_visible_in_tree()): return "the wing is bought and not on the car"
            Game.state.dmg["lid"] = 9.0
            r.rig.show_damage(null)
            await t._frames(3)
            if r.rig.all("Wing_T4").any(func(q): return q.is_visible_in_tree()): return "the trunk lid is gone and the wing stands in the air"
            blind.append(r.rig.crew.him.nearest(180.0, 0))
    var parts: Array = Game.CFG.slots.wing.parts      # and each one in between does more than the one before
    for i in range(1, parts.size()): if float(parts[i].steer) <= float(parts[i - 1].steer) or float(parts[i].bend) >= float(parts[i - 1].bend): return "wing %d, %s, does no more than the one before" % [i, parts[i].name]
    if lane[1] >= lane[0]: return "with the biggest wing a lane change takes %d frames, without one %d" % [lane[1], lane[0]]
    if push[0] <= 0.0 or absf(push[1] / push[0] - 0.55) > 0.06: return "a bend pushes it %.3f m wide without a wing and %.3f with the biggest one" % push
    if blind[1] < blind[0] + 1.5 or absf(blind[2] - blind[0]) > 0.05: return "the nearest he can hit behind him is %.1f m without a wing, %.1f with one, %.1f once the lid is gone" % blind
    print("TRIP convertible, wing: a lane change in %d frames instead of %d, pushed %d%% as hard in a bend; behind him he hits from %.1f m on instead of %.1f, until the lid is torn off" % [lane[1], lane[0], roundi(push[1] / push[0] * 100.0), blind[1], blind[0]])
    return ""

# ---------- two noses: a free choice on the paint page, one of the two on the car at a time, whatever is bolted on or torn off
func _noses() -> String:
    t.main.go("garage")
    await t._frames(4)
    var g = t.main.current
    g._pick("paint")
    await t._frames(2)
    if not t._press("Headlights") or not t._press("Pop-up") or not t._press("Put them on"): return "the paint page has no headlights to choose"
    await t._frames(3)
    if int(Game.state.nose) != 1: return "the pop-up headlights are chosen and not on the car"
    var tail: String = Game.car().parts.noses
    var seen := 0
    for nose in [1, 0]:
        Game.set_nose(nose)
        for front in range(Game.CFG.slots.front.parts.size()):
            var look: Dictionary = Game.look()
            look.front = front
            for torn in [false, true, false]:
                Game.state.dmg = {"bumpF": 9.0, "fenL": 9.0} if torn else {}
                g.rig.apply(look)
                for id in g.rig.by_name:
                    if not String(id).ends_with(tail): continue
                    var twin: Node3D = g.rig.part(String(id).trim_suffix(tail))
                    var on: bool = g.rig.part(id).is_visible_in_tree()
                    if on and nose == 0: return "%s shows on the car with fixed headlights" % id
                    if twin and twin.is_visible_in_tree() and nose == 1: return "%s shows on the car with pop-up headlights" % twin.name
                    seen += 1
                for id in ["Nose_Skin", "Fender_FL_Skin", "Fender_FR_Skin"]:
                    var there: bool = g.rig.part(id + (tail if nose == 1 else "")).is_visible_in_tree()
                    if there != (not torn or id == "Fender_FR_Skin"): return "%s %s with the nose and one fender %s, front end %d" % [id, "shows" if there else "is missing", "torn off" if torn else "on", front]
    # each car keeps its own, and one that comes with one nose has no such page
    Game.set_nose(1)
    MyCars.take(Cars.FIRST)
    g.paint_page = "nose"
    t.main.go("garage")
    await t._frames(4)
    g = t.main.current
    g._pick("paint")
    await t._frames(2)
    if t._press("Headlights"): return "the first car has headlights to choose from"
    if Game.look().has("nose"): return "the first car's look has a nose in it"
    MyCars.take(CAR)
    Game.save_game()
    if int(Game.state.nose) != 1 or not Game.load_game() or int(Game.state.nose) != 1: return "the choice of headlights is lost on the way through another car or the save"
    Game.set_nose(0)
    print("TRIP convertible, noses: chosen on the paint page, one of the two at a time with every front end, torn off and whole (%d looks), kept through another car and the save" % seen)
    return ""

# ---------- no more for a phone to draw than the first car, whatever is on it
func _light() -> String: return Weight.check((await t._stage()).rig, CAR)

# ---------- the depot: his rifle leans in the car while he is out of it, and on the pages of his rifle he stands in it and shows it
func _garage() -> String:
    t.main.go("garage")
    await t._frames(4)
    var g = t.main.current
    for page in [["", false], ["gun", true], ["armor", false]]:
        g._pick(page[0])
        g.refresh()
        await t._frames(12)
        if g.rig.part("Crew_Gunner").is_visible_in_tree() != page[1]: return "on the page \"%s\" he %s in the car" % [page[0], "stands" if not page[1] else "is not"]
        if not g.rig.part("Rifle").is_visible_in_tree(): return "on the page \"%s\" his rifle is gone" % page[0]
        var at: Vector3 = g.rig.body.global_transform.affine_inverse() * g.rig.part("Rifle").global_position
        if at.y < 0.3 or at.y > 1.9 or absf(at.x + 0.5) > 0.8 or absf(at.z - 0.4) > 0.6: return "on the page \"%s\" his rifle is at %s" % [page[0], at]
        var him: PartnerRig = g.rig.crew.him
        var butt: Vector3 = g.rig.body.global_transform.affine_inverse() * (g.rig.part("Rifle").global_transform * Vector3(him.R.butt[0], him.R.butt[1], 0.0))
        if (butt.distance_to(him.C.park[0]) < 0.02) == page[1]: return "on the page \"%s\" his rifle %s" % [page[0], "leans in the car, and he stands beside it" if page[1] else "hangs in the air, %.0f cm from where it leans" % (butt.distance_to(him.C.park[0]) * 100.0)]
    for i in range(4):      # every rifle, tried on
        g.rig.apply(Game.look().merged({"gun": i + 1}, true))
        for k in range(1, 5):
            if g.rig.part("Gun_T%d" % k).is_visible_in_tree() != (k == i + 1): return "rifle %d is tried on, and rifle %d %s" % [i + 1, k, "shows" if k != i + 1 else "does not show"]
        if g.rig.crew.him.rifle != i:
            await t._frames(2)
            if g.rig.crew.him.rifle != i: return "he holds rifle %d as if it were rifle %d" % [i + 1, g.rig.crew.him.rifle + 1]
    g._pick("")
    await t._frames(2)
    print("TRIP convertible, garage: his rifle leans in the car, he stands in it on the rifle's pages, four rifles fit his hands")
    return ""
