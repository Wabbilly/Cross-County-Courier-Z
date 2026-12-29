extends RefCounted
# The trip test's checks of shooting and of what waits on the road: the race, the roadblock, pickups and trailers (milestone 6 of the
# raiders chat). Run by scripts/trip_test.gd;  --only=fight  runs just these, --only=fight_shots and so on a single one.

var t: Node

func _init(test: Node) -> void:
    t = test

func run(one := "") -> String:
    for check in (["_shots", "_views", "_mark", "_race", "_block", "_pickups", "_trailers"] if one == "" else ["_" + one]):
        var before: Dictionary = Game.state.duplicate(true)
        Game.state.at = "FLG"      # a trip long enough for all of it
        var error: String = await call(check)
        Game.state = before
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

# ----- the hit marker (the aiming mark and the cross that lands on it): a quarter smaller than it was, a slider for it in Settings from 50% to 150%, kept in the save, and an older save gets 100%
func _mark() -> String:
    var C: Dictionary = Game.CFG.sight
    if not is_equal_approx(float(C.hit_size), 0.75): return "the hit marker is %.2f of its old size, not 0.75" % float(C.hit_size)
    Game.new_game("FLG")
    if Game.hit_size() != 1.0: return "a new game starts with the hit marker at %.2f" % Game.hit_size()
    t.main.go("garage")
    await t._frames(4)
    var g: Node = t.main.current
    g._pick("settings")
    await t._frames(2)
    var found: Array = g.frame.sheet.find_children("*", "HSlider", true, false)
    if found.size() != 1 or found[0].accessibility_name != "Hit marker size": return "Settings has no slider for the hit marker"
    var s: HSlider = found[0]
    if s.min_value != 50.0 or s.max_value != 150.0 or s.value != 100.0: return "the hit marker slider goes from %d to %d and stands at %d" % [s.min_value, s.max_value, s.value]
    if s.size.y < 44.0 or s.size.x < 140.0: return "the hit marker slider is only %d by %d" % [s.size.x, s.size.y]
    s.value = 135.0
    s.drag_ended.emit(true)
    Game.state.settings.hit_size = 0.6      # (what is in memory is not what was saved)
    if not Game.load_game() or not is_equal_approx(Game.hit_size(), 1.35): return "the hit marker size came back from the save as %.2f instead of 1.35" % Game.hit_size()
    Game.new_game("FLG", true)
    if not is_equal_approx(Game.hit_size(), 1.35): return "starting over forgets the hit marker size"
    Game.state.settings.erase("hit_size")      # a save from before the slider
    Game.save_game()
    if not Game.load_game() or Game.hit_size() != 1.0 or not Game.state.settings.has("hit_size"): return "a save from before the slider does not get the hit marker at 100%"
    for bad in [9.0, -2.0, "big"]:
        Game.state.settings.hit_size = bad
        if Game.hit_size() < 0.5 or Game.hit_size() > 1.5: return "a hit marker size of %s in the save is taken as it is" % str(bad)
    Game.state.settings.hit_size = 1.0
    print("TRIP hit marker: three quarters of its old size, a slider from 50% to 150% in Settings, kept in the save; an older save gets 100%")
    return ""

# ----- shooting: the mark sits where the rounds go, help for a thumb, what each ammo does, the hot barrel, and the seat stays a seat
func _gunner() -> Node:
    var r: Node = await t._stage()
    Game.state.ammo = 600.0
    r._swap_seat()
    r.cool = 0.0
    await t._frames(40)      # the camera gets there
    return r

func _shots() -> String:
    var r: Node = await _gunner()
    if r.mode != "gun" or not r.shots.sight.visible: return "no aiming mark in the gunner's seat"
    # straight down the middle of the mark, whichever way the gun points: what it says it will hit is hit, and just beside it is not
    for a in [Vector2(0.0, -0.04), Vector2(0.6, -0.03), Vector2(-0.5, -0.05)]:
        r.zs.clear()
        r.aim = a
        await t._frames(2)
        var dir: Vector3 = r.guns.aim_dir()
        var from: Vector3 = r.guns.gun_at()
        var spot: Vector3 = from + dir * 9.0
        var z: Dictionary = t._put(r, false, "F", spot.x, spot.z)
        z.hp = 1e6
        z.sp = 0.0
        r.guns._look_for_target(0.0, false)
        if r.guns.under_sight != z: return "the aiming mark does not see a zombie right under it"
        if not r.shots.sight.at.distance_to(r.cam.unproject_position(from + dir * r.shots.sight.reach)) < 12.0: return "the aiming mark is not where the rounds go"
        if r.guns.aim_scale() >= 1.0: return "no help with the aim over a target"
        z.x += 4.0 * dir.z
        z.z -= 4.0 * dir.x
        r.guns._look_for_target(0.0, false)
        if r.guns.under_sight != null or r.guns.aim_scale() < 1.0: return "the aiming mark sees a zombie 4 m beside it"
    # every kind of ammo
    var fit0: int = int(Game.state.fit.get("ammo", 0))
    for kind in range(Game.CFG.slots.ammo.parts.size()):
        Game.state.fit.ammo = kind
        var ammo: Dictionary = Game.part("ammo")
        r.zs.clear()
        r.shots.done = {"through": 0, "burn": 0, "splash": 0}
        r.shots.burning.clear()
        var row := []
        for at in [Vector2(6.0, 0.0), Vector2(7.5, 0.0), Vector2(6.0, 1.2)]:      # one in front, one behind him, one beside him
            row.append(t._put(r, false, "F", r.car_x + 1.0 + at.x, at.y))
            row[-1].hp = 1000.0
        r.shots.strike(row[0], 100.0, Vector3(r.car_x + 1.0, 1.0, 0.0))
        var lost: Array = row.map(func(z): return 1000.0 - float(z.hp))
        if absf(lost[0] - 100.0) > 0.1: return "%s: the one who was hit lost %.1f, not 100" % [ammo.name, lost[0]]
        var want := [100.0, 60.0 if ammo.has("through") else 0.0, 100.0 * float(ammo.get("splash", 0.0))]
        if absf(lost[1] - want[1]) > 0.1 or absf(lost[2] - want[2]) > 0.1: return "%s: the ones behind and beside lost %.1f and %.1f, not %.1f and %.1f" % [ammo.name, lost[1], lost[2], want[1], want[2]]
        r.shots.tick(0.1, 0.0)
        var burnt: float = 1000.0 - float(row[0].hp) - 100.0
        if absf(burnt - 10.0 * float(ammo.get("burn", 0.0))) > 0.1: return "%s: burnt %.1f in a tenth of a second" % [ammo.name, burnt]
    Game.state.fit.ammo = fit0
    # hold the trigger: it heats up, glows, stops by itself, and comes back
    r.zs.clear()
    r.shots.puffs.clear()
    r.aim = Vector2(0.0, -0.2)
    r.heat = 0.0
    r.hud_ctl.release_all()
    var glowed := false
    var ammo0: float = Game.state.ammo
    for i in range(1200):
        r.aim_down = true
        await t._frames(1)
        if r.shots.glow and r.shots.glow.visible: glowed = true
        if r.cool > 0.0: break
    r.aim_down = false
    if r.cool <= 0.0: return "the gun never overheats (heat %.0f, %.0f rounds gone)" % [r.heat, ammo0 - float(Game.state.ammo)]
    if not glowed and Game.car().gun.kind != "partner": return "the barrel never glowed"      # (his rifle does not get hot, its magazine gets empty)
    if r.shots.puffs.is_empty(): return "rounds into the road throw up no dust"
    if r.shots.puffs.size() > int(Game.CFG.shots.puffs) or r.shots.shells.size() > int(Game.CFG.shots.brass.count): return "more brass or puffs than the pool holds"
    await t._frames(5)
    if r.cool <= 0.0: return "the gun cooled in no time"
    r._swap_seat()
    await t._frames(60)
    if r.shots.sight.visible: return "the aiming mark is still there in the driver's seat"
    print("TRIP shooting: mark on the rounds, help over a target, %d kinds of ammo, belt of %.0f, glow and dust" % [Game.CFG.slots.ammo.parts.size(), Game.belt()])
    return ""

# ----- what you see from the gunner's seat (RunGunView), in both views: whatever the gun points at is in the picture, clear of the buttons,
# and no part of the car or of himself is in front of it, through the whole swing and with every tier of guards, roofs and machine guns; the choice is kept
# in the save, and an older or a broken save gets the first view
const SWING := 29
func _views() -> String:
    var swing: Array = Game.car().gun.swing
    var low: float = -0.12 if Game.car().gun.kind == "side" else -0.35
    for fit in [{}, {"front": 4, "win": 4, "roof": 4, "plate": 4, "gun": 3}, {"win": 3, "roof": 3, "plate": 3, "gun": 2}, {"win": 1, "roof": 1, "gun": 1}, {"win": 2, "roof": 2, "gun": 3}]:
        for slot in ["front", "win", "roof", "plate", "gun"]: Game.state.fit[slot] = int(fit.get(slot, 0))
        Game.state.settings.gun_cam = 0
        var r: Node = await _gunner()
        for k in range(RunGunView.cams().size()):
            if r.gun_view != k: return "view %d is not the one in your hands" % k
            var who: String = RunGunView.cams()[k].name
            await t._frames(15)
            var mask: int = CarRig.SEEN[RunGunView.cams()[k].id]
            if r.cam.cull_mask != mask: return "%s: the camera draws the wrong parts of the car" % who
            var parts := []      # [node, triangles] of all that is drawn from here, but for glass and the flash
            for m in r.rig.find_children("*", "MeshInstance3D", true, false):
                var id := String(m.name)
                if m.layers & mask & ~1 and m.is_visible_in_tree() and not id.begins_with("Glass_") and not id.begins_with("Crack_") and not "Flash" in id: parts.append([m, _solid(m) if id.begins_with("Ring_") else m.mesh.generate_triangle_mesh()])
            for i in range(SWING * 3):
                var a := Vector2(lerpf(swing[0], swing[1], float(i / 3) / (SWING - 1)), [low, 0.0, 0.2][i % 3])
                for f in range(30):
                    if f >= 8 and (r.guns.partner == null or absf(r.guns.partner.him.h.x - float(r.guns.partner.him._w.h)) < 0.02): break      # (a man on his feet may have to get up first)
                    r.aim = a
                    r.zs.clear()
                    await t._frames(1)
                for hit in RunGunView.arms_in_door(r.rig):
                    if hit[1] > 0.015: return "%s, aim %s: his %s is %.0f mm into the car" % [who, a, hit[0], hit[1] * 1000.0]
                var eye: Vector3 = r.cam.global_position
                var size: Vector2 = r.cam.get_viewport().get_visible_rect().size
                for d in [4.0, 12.0, 25.0]:
                    var at: Vector3 = r.guns.aim_from() + r.guns.aim_dir() * d
                    if at.y < 0.1: continue
                    if r.cam.is_position_behind(at): return "%s, aim %s: what the gun points at is behind the camera" % [who, a]
                    var px: Vector2 = r.cam.unproject_position(at) / size
                    if px.x < 0.15 or px.x > 0.85 or px.y < 0.2 or px.y > 0.7: return "%s, aim %s: what the gun points at %d m out is at %.2f, %.2f of the picture" % [who, a, d, px.x, px.y]
                    var way := (at - eye).normalized()
                    for p in parts:
                        var inv: Transform3D = p[0].global_transform.affine_inverse()
                        if not p[1].intersect_segment(inv * (eye + way * r.cam.near), inv * at).is_empty(): return "%s, aim %s, parts %s: the car's %s is in front of what the gun points at %d m out" % [who, a, fit, p[0].name, d]
            r.next_view()
            if int(Game.state.settings.gun_cam) != r.gun_view: return "the eye button does not keep the view in the save"
        if r.gun_view != 0: return "the eye button does not come back to the first view"
    for slot in ["front", "win", "roof", "plate", "gun"]: Game.state.fit[slot] = 0
    # the save
    Game.state.settings.gun_cam = 1
    Game.save_game()
    Game.state.settings.gun_cam = 0
    if not Game.load_game() or int(Game.state.settings.gun_cam) != 1: return "the save forgets which gunner's view you use"
    if (await _gunner()).gun_view != 1: return "a new run does not start in the gunner's view you used last"
    Game.state.settings.erase("gun_cam")
    Game.save_game()
    if not Game.load_game() or int(Game.state.settings.get("gun_cam", -1)) != 0: return "a save from before the two views does not get the first one"
    for bad in [7, -3, "big"]:
        Game.state.settings.gun_cam = bad
        var got: int = (await _gunner()).gun_view
        if got < 0 or got > 1: return "a gunner's view of %s in the save is taken as it is" % str(bad)
    Game.state.settings.gun_cam = 0
    print("TRIP gunner's views: over the shoulder and in the seat keep the target in the picture and clear of the car through the whole swing, with every tier of guards, roofs and machine guns; the choice is kept in the save")
    return ""

# What of a part cannot be seen through: its glass and its wire mesh are left out.
func _solid(m: MeshInstance3D) -> TriangleMesh:
    var faces := PackedVector3Array()
    for si in range(m.mesh.get_surface_count()):
        var mat = m.get_active_material(si)
        if mat is BaseMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
        var arrays: Array = m.mesh.surface_get_arrays(si)
        for v in arrays[Mesh.ARRAY_INDEX]: faces.append(arrays[Mesh.ARRAY_VERTEX][v])
    var out := TriangleMesh.new()
    out.create_from_faces(faces)
    return out

# ----- the race, flat out all the way: holding your lane loses it, the slipstream and a clean pass win it, from bumper to banner (without the wheel
# pushed forward: trip_test_push.gd)
func _drive_race(how: String) -> Array:      # [won, metres ahead at the banner]
    var r: Node = await t._stage()
    Game.repair()
    var race: RunRace = r.race
    race.at_miles = r.prog
    race.stake = 10.0
    for i in range(30):
        await t._frames(1)
        if race.state == "offer": break
    race.accept()
    var last := 0.0
    for i in range(3000):
        await t._frames(1)
        r.push = 0.0 if how == "cruise" else 1.0
        if race.state == "racing":
            last = race.rz
            if OS.get_cmdline_user_args().has("--trace") and i % 20 == 0: print("TRIP %s t %.1f rz %.1f dx %.1f v %.3f rv %.3f draft %.2f cover %s nos %.1f fin %.0f" % [how, race.t, race.rz, r.car_x - race.rx, r.speed, race.rv, race.draft, race.covering, race.nos_t, race.finish_z])
            if how == "late":      # tuck in and wait, and go by in the last stretch
                r.car_tx = race.rx if race.rz < -3.4 and race.finish_z < -250.0 or race.draft < 0.5 and race.rz < -3.4 else (r.car_x if absf(r.car_x - race.rx) > 2.0 else race.rx + (3.7 if race.rx < 0.0 else -3.7))
            if how == "draft":      # tuck in, let it build, swing out past it, and once ahead stay ahead
                var out: float = race.rx + (3.7 if race.rx < 0.0 else -3.7)
                if race.rz > -4.0: r.car_tx = r.car_x if absf(r.car_x - race.rx) > 2.0 or race.rz > 5.0 else out
                elif (race.draft > 0.95 or absf(r.car_x - race.rx) > 2.0) and race.rz > -12.0 and race.draft > 0.15: r.car_tx = out
                else: r.car_tx = race.rx
        if race.state == "leaving": break
    if race.result == "": return [false, -999.0]
    return [race.result == "won", last]

func _race() -> String:
    var fit: Dictionary = Game.state.fit.duplicate()
    var won := {"hold": 0, "draft": 0, "late": 0}
    var by := {"hold": [], "draft": [], "late": []}
    var each := 6
    if OS.get_cmdline_user_args().has("--maxed"):
        for slot in Game.slots(): Game.state.fit[slot] = Game.CFG.slots[slot].parts.size() - 1
    for how in won:
        for i in range(each):
            Game.state.fit.boost = 0
            var got: Array = await _drive_race(how)
            if got[1] < -900.0: return "a race never ended"
            won[how] += 1 if got[0] else 0
            by[how].append(snappedf(got[1], 0.1))
    Game.state.fit = fit
    print("TRIP race: holding the lane won %d of %d (%s m), drafting and passing won %d of %d (%s m), waiting for the last stretch %d of %d (%s m)" % [won.hold, each, str(by.hold), won.draft, each, str(by.draft), won.late, each, str(by.late)])
    if won.hold > 0: return "the street race is won by holding your lane"
    if won.late < each / 2: return "a pass in the last stretch only won %d of %d races" % [won.late, each]      # (passing too early often loses it again: that is the point)
    return ""

# ----- the roadblock: every shut lane is shut by what you see, the gap is clear, the fuel opens a second way, and a wreck that was hit gets out of the way
func _ambush(fuel := 1.0) -> Node:
    var r: Node = await t._stage()
    Game.repair()
    r.roadblock.C = Game.CFG.roadblock.duplicate(true)
    r.roadblock.C.fuel.chance = fuel
    r.roadblock.state = "idle"
    r.roadblock.at_miles = r.prog
    await t._frames(2)
    return r

func _block() -> String:
    var seen := {}
    for k in range(40):
        if k >= 14 and seen.size() >= 3: break
        var r: Node = await _ambush()
        var b: RunRoadblock = r.roadblock
        if b.state != "warned": return "no roadblock"
        var gap: float = r.LANES[b.open_lanes[0]]
        for l in range(4):
            var x: float = r.LANES[l]
            var shut: bool = b.blockers.any(func(q): return absf(q.node.position.x - x) < q.half + 0.6)
            if l == b.open_lanes[0]:
                if b.blockers.any(func(q): return absf(q.node.position.x - x) < q.half + 1.0 + 0.5): return "less than half a metre beside the car in the open lane of a roadblock (%s)" % str(b.blockers.map(func(q): return q.model))
            elif not shut: return "lane %d of a roadblock says it is shut and is not" % l
        for q in b.blockers: seen[q.model] = true
        # what is drawn is no wider than what is hit, beside the gap
        for q in b.blockers:
            var box: AABB = q.node.transform * q.node.get_child(0).mesh.get_aabb()
            var edge: float = box.position.x if box.get_center().x > gap else box.end.x
            if absf(edge - gap) < 1.0: return "a %s stands in the open lane" % q.model
        if k > 2: continue
        # the fuel: it can be shot from the gunner's seat list, opens its own lane, and leaves the other one clear
        if b.tg.is_empty() or not r.zs.has(b.tg): return "no fuel drums to shoot at"
        var lane: int = r._nearest_lane(b.drums.position.x)
        for i in range(60): await t._frames(1)
        r._damage(b.tg, 1000.0)
        await t._frames(1)
        if not b.blown or b.blocked_lanes().has(lane) or b.drums: return "shooting the drums opened nothing"
        var hp: float = Game.state.health
        for i in range(500):
            r.car_tx = r.LANES[lane]
            for z in r.zs: if not z.has("veh"): z.st = "dead"
            await t._frames(1)
            if b.state == "done": break
        if float(Game.state.health) < hp or b.state != "done": return "the lane the fuel opened is not clear (%.0f health lost)" % (hp - float(Game.state.health))
        if r.zs.any(func(z): return z.has("drums")): return "the drums are still in the list of targets"
    for m in ["bus", "car_pile", "dead_car"]:
        if not seen.has(m): return "no %s in 40 roadblocks" % m
    # into a wreck: it costs, less with the brakes on, and the wreck gets out of the way
    var cost := []
    for brake in [0.0, 1.0]:
        var r: Node = await _ambush(0.0)
        var b: RunRoadblock = r.roadblock
        var q: Dictionary = b.blockers.filter(func(x): return x.lanes.size() == 1)[0] if b.blockers.any(func(x): return x.lanes.size() == 1) else b.blockers[0]
        var lane: int = q.lanes[0] if not q.lanes.is_empty() else (b.open_lanes[0] + 2) % 4
        var hp: float = Game.state.health
        for i in range(900):
            r.car_tx = r.LANES[lane]
            r.brake = brake if q.node.position.z > -45.0 else 0.0
            for z in r.zs: if z.st == "wait" or z.st == "walk": z.st = "dead"
            await t._frames(1)
            if b.blockers.any(func(x): return x.hit): break
        cost.append(hp - float(Game.state.health))
        await t._frames(45)
        r.brake = 0.0
    if cost[0] <= 0.0 or cost[1] <= 0.0 or cost[1] > cost[0] * 0.85: return "driving into a wreck costs %.1f at speed and %.1f with the brakes on" % cost
    print("TRIP roadblock: %s; the gap is clear, shot fuel opens another lane, a wreck costs %.1f at speed and %.1f braking" % [", ".join(seen.keys()), cost[0], cost[1]])
    return ""

# ----- pickups have a model each, in few draw calls, and the paint can shows its colour
func _pickups() -> String:
    var r: Node = await t._stage()
    for kind in ["gas", "ammo", "paint"]:
        if kind == "paint" and r.pickups.paint_index < 0: r.pickups.paint_index = 1
        r.pickups._spawn(kind)
        var it: Dictionary = r.pickups.items[-1]
        if not it.body.mesh is ArrayMesh: return "%s is still a box" % kind
        var tall: float = it.body.mesh.get_aabb().size.y * RunPickups.SIZE
        if tall < 0.4 or tall > 1.6: return "%s is %.2f m tall" % [kind, tall]
        if it.node.get_child_count() > 3: return "%s takes %d pieces to draw" % [kind, it.node.get_child_count()]
    print("TRIP pickups: gas can, ammo can and paint tin")
    return ""

# ----- every kind of trailer load has its own model, and it fits what the rules say a trailer is
func _trailers() -> String:
    var looks := {}
    var jobs: Array = Game.CFG.jobs.trailer.duplicate() if Game.CFG.has("jobs") and Game.CFG.jobs.has("trailer") else []
    for type in Game.CFG.trailers:
        if type == "worn": continue
        for load_name in (Game.CFG.trailers[type].loads.keys() if not Game.CFG.trailers[type].loads.is_empty() else ["Salvaged cars"]):
            jobs.append({"name": load_name, "trailer": type})
    for j in jobs:
        Game.state.cargo = []
        t._rule_job(990021, "trailer", "", false)
        Game.state.cargo[-1].name = j.name
        Game.state.cargo[-1].trailer = j.trailer
        Game.pending_run = Game.route(Game.state.at, "ABQ" if Game.state.at != "ABQ" else "FLG")
        t.main.go("run")
        await t._frames(3)
        var r: Node = t.main.current
        r.calm = true
        var tr: RunTrailer = r.trailer
        if tr == null or tr.body.mesh == null: return "%s has no trailer" % j.name
        looks["%s %d" % [tr.look.model, tr.variant]] = j.name
        var box: AABB = tr.body.mesh.get_aabb()
        if box.end.z > RunTrailer.TO + 0.7 or absf(box.position.x) > 1.45 or box.end.y > 2.75: return "%s: the trailer is %.1f m long, %.1f wide to one side, %.1f high" % [j.name, box.end.z, -box.position.x, box.end.y]
        var behind := seen_from_behind(tr.body.mesh)
        if behind > 2: return "%s: you can look through the trailer (%d of 900 looks at it meet a face from behind, which is not drawn)" % [j.name, behind]
        var turned: float = tr.roll
        Game.state.cargo[-1].cond = 20.0
        r.brake = 1.0
        await t._frames(3)
        if tr.roll == turned: return "the trailer's wheels do not turn"
        if tr.worn < 0.5: return "a battered load does not show on the trailer"
        if tr.lamps.albedo_color.r < 0.9: return "the trailer's lamps do not come on with the brakes"
        r.brake = 0.0
    if looks.size() < 9: return "only %d different trailers: %s" % [looks.size(), str(looks)]
    for part in ["trailer_wheel", "trailer_lamps"]: if seen_from_behind(RoadProp.mesh(part)) > 2: return "you can look through the %s" % part
    print("TRIP trailers: %d loads, %d different looks, solid from every side" % [jobs.size(), looks.size()])
    return ""

# Looks at a model from all round, low and high, 900 times: how often is the first thing it meets the back of a face? Those are not drawn, so there one sees the road through it. Two
# faces back to back (the thin skin of a car's wing) are one that has both sides.
static func seen_from_behind(mesh: Mesh) -> int:
    var solid := mesh.generate_triangle_mesh()
    var faces := solid.get_faces()
    var both := {}
    for i in range(0, faces.size(), 3):
        var key := (faces[i] + faces[i + 1] + faces[i + 2]).snappedf(0.002)
        both[key] = int(both.get(key, 0)) + 1
    var box := mesh.get_aabb()
    var dice := RandomNumberGenerator.new()
    dice.seed = 5
    var behind := 0
    for k in range(900):
        var turn := dice.randf() * TAU
        var eye := box.get_center() + Vector3(sin(turn), 0, cos(turn)) * box.size.length() * dice.randf_range(0.8, 1.6)
        eye.y = box.position.y + box.size.length() * dice.randf_range(0.02, 1.1)
        var to := box.position + box.size * Vector3(dice.randf(), dice.randf(), dice.randf())
        var way := (to - eye).normalized()
        var hit := solid.intersect_ray(eye, way)
        if hit.is_empty(): continue
        var i: int = int(hit.face_index) * 3
        if Plane(faces[i], faces[i + 1], faces[i + 2]).normal.dot(way) > 0.0 and int(both[(faces[i] + faces[i + 1] + faces[i + 2]).snappedf(0.002)]) < 2: behind += 1
    return behind
