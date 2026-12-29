extends RefCounted
# The trip test's check that the depot garage, and the screens after a run, show the car's real damage (note N46): after hits, a wreck, a partial and a full
# repair, with every part on, through a trip to the map or a run and back, and from an older save.
# Run by scripts/trip_test.gd;  --only=garage  runs just this, --only=garage_mend and so on a single one.

var t: Node

func _init(test: Node) -> void:
    t = test

func run(one := "") -> String:
    for check in (["_shown", "_parts", "_mend", "_tap", "_opens", "_run", "_trips"] if one == "" else ["_" + one]):
        var before: Dictionary = Game.state.duplicate(true)
        var shape := t.get_window().content_scale_aspect
        t.get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP      # (a phone's shape, 390 by 844)
        var error: String = await call(check)
        t.get_window().content_scale_aspect = shape
        Game.state = before
        Game.save_game()
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _whole() -> void:
    Game.state.dmg = {}
    Game.state.glass = {}
    Game.state.holed = false
    Game.state.health = Game.max_health()

func _open(tab := "service") -> CarRig:
    t.main.go("garage", {"tab": tab})
    await t._frames(4)
    return t.main.current.rig

func _scraped(n: MeshInstance3D) -> bool:
    for i in range(n.mesh.get_surface_count()):
        if n.mesh.surface_get_material(i) == CarWear.scuff(): return true
    return false

# Is everything on this car the way Game.state says? "" or what is not.
func _agrees(rig: CarRig) -> String:
    var from := float(Game.CFG.damage.close.scuff_at)
    for z in rig.car.zones:
        var off: bool = Game.zone_torn(z)
        for n in rig._zone_pivots(z):
            if n.visible == off: return "%s is %s, but %s is %s" % [z, "torn off" if off else "on the car", n.name, "drawn" if n.visible else "not"]
        var skin := rig._zone_skin(z)
        if skin == null or off: continue
        var hurt := float(Game.state.dmg.get(z, 0.0)) >= from
        if _scraped(skin) != hurt: return "%s at %.2f, scraped: %s" % [z, float(Game.state.dmg.get(z, 0.0)), _scraped(skin)]
        if not hurt and skin.mesh != rig.mesh0.get(skin, skin.mesh): return "%s is whole, but not drawn so" % z
        if rig.car.zones[z].get("door", false):      # and the body's skin behind the door does not cover the dent
            var behind := rig.part(String(rig.car.zones[z].pivot).replace("Door_", "DoorHole_")) as MeshInstance3D
            if (behind.mesh != rig.mesh0.get(behind, behind.mesh)) != (Game.zone_state(z) > 0): return "the skin behind %s does not follow its dents" % z
    for z in rig.car.zones:      # doors that are no lids never open (a hard hit leaves the driver's own a little ajar)
        if not rig.car.zones[z].get("door", false) or rig.car.lids.has(rig.car.zones[z].pivot): continue
        var turn: Vector3 = rig.car.zones[z].get("ajar", Vector3.ZERO) if Game.zone_state(z) > 0 else Vector3.ZERO
        if rig.part(rig.car.zones[z].pivot).rotation.distance_to(turn) > 0.001: return "door %s has moved" % z
    if rig.car.lids.has("Door_RL") and rig.part("Door_RL").visible and rig.part("DoorHole_RL").visible == rig.is_open("Door_RL"): return "the skin behind the back door is %s with the door %s" % ["drawn" if rig.part("DoorHole_RL").visible else "missing", "open" if rig.is_open("Door_RL") else "shut"]
    for z in ["hood", "lid"]:
        var n := rig.part(rig.car.zones[z].pivot)
        var up := rig.is_open(rig.car.zones[z].pivot)
        var ajar: float = rig.car.zones[z].ajar.z if Game.zone_state(z) == 1 else 0.0
        if not up and n.visible and absf(n.rotation.z - ajar) > 0.002: return "the %s stands %.3f open" % [z, n.rotation.z]
    var bay := rig.part(rig.car.engine.bay)
    if bay.visible != (rig.car.engine.seen.any(func(z): return Game.zone_torn(z)) or rig.is_open(rig.car.engine.lid)): return "the engine bay is %s" % ("drawn" if bay.visible else "missing")
    for id in rig.car.parts.under:
        var fitted: bool = int(rig.look.get(rig.car.parts.get("with", {}).get(id, ""), 1)) > 0 and not rig._other_nose(id)      # (what holds the headlight guns is only there with them)
        if rig.part(id).visible != (fitted and rig.car.parts.under[id].any(func(z): return Game.zone_torn(z))): return "%s is %s" % [id, "drawn" if rig.part(id).visible else "missing"]
    for id in rig.car.parts.over: if rig.part(id).visible == rig.car.parts.over[id].any(func(z): return Game.zone_torn(z)): return "%s is %s" % [id, "drawn" if rig.part(id).visible else "missing"]
    for k in rig.car.panes:
        for pane in rig.car.panes[k].parts:
            for n in rig.all("Glass_" + pane):
                if n.visible != (Game.glass_state(k) < 2): return "%s is in state %d, its glass is %s" % [k, Game.glass_state(k), n.visible]
            for n in rig.all("Crack_" + pane):
                if n.visible != (Game.glass_state(k) == 1): return "%s is in state %d, its cracks are %s" % [k, Game.glass_state(k), n.visible]
    for lvl in [1, 2]:
        for n in rig.all("Holes_L%d" % lvl):
            if n.visible != (Game.wear() >= lvl or rig._ripped_owner(n)): return "bullet holes %d are %s at wear %d" % [lvl, n.visible, Game.wear()]
    var smokes: bool = Game.wear() == 2 or (Game.zone_state("hood") > 0 and Game.wear() > 0)
    if (rig.smoke != null and rig.smoke.emitting) != smokes: return "the engine %s at wear %d" % ["does not smoke" if smokes else "smokes", Game.wear()]
    var dirt := rig.dirt
    if absf(dirt - CarWear.dirt() * float(Game.CFG.damage.close.grime)) > 0.02: return "%.2f of dirt on a car with %.0f%% health" % [dirt, 100.0 * float(Game.state.health) / Game.max_health()]
    return ""

func _car_in(n: Node) -> CarRig:
    for c in n.get_children():
        if c is CarRig: return c
    return null

func _shown() -> String:
    Game.state.cash = 9999.0
    _whole()
    var seen := {}
    var why := _agrees(await _open())
    if why != "": return "garage, a new car: " + why
    for step in [["ram", 3], ["gunfire", 4], ["ram_big", 3], ["rear", 6], ["side_rear", 5], ["roadblock", 6], ["fire", 6], ["side_mid_rear", 14], ["ram", 12], ["side_front", 12], ["rear", 16]]:
        for i in range(step[1]): Game.hit(Game.max_health() * 0.03, step[0], "L" if i % 2 == 0 else "R")
        Game.state.health = maxf(Game.max_health() * 0.05, float(Game.state.health))
        for z in Game.car().zones: seen["%s%d" % [z, Game.zone_state(z)]] = true
        for tab in ["service", "jobs", "custom"]:
            var rig := await _open(tab)
            for i in range(18): await t.get_tree().process_frame      # (lids take a moment)
            why = _agrees(rig)
            if why != "": return "garage, %s, after %s: %s" % [tab, step[0], why]
    # a wreck, on the screen after the run and in the garage
    _whole()
    Game.state.at = "FLG"
    Game.state.cargo = []
    Game.pending_run = Game.plan_drive("ABQ").run
    t.main.go("run")
    await t._frames(4)
    var run: Node = t.main.current
    run.prog = run.miles * 0.4
    run.over = "wreck"
    Game.wreck_damage()
    var kept: Dictionary = CarWear.made.duplicate()
    CarWear.made.clear()
    for i in range(60): run.rig.ready_wear()      # (a run that is over does this once a frame)
    var ready: int = CarWear.made.size()
    run._summary()
    await t._frames(4)
    var after := {}
    for n in run.find_children("*", "", true, false):
        if n is GarageRoom: after = {"rig": _car_in(n)}
    if after.is_empty() or after.rig == null: return "no car on the screen after a wreck"
    if ready == 0: return "the panels of a wrecked car were not worked out before its screen came up"
    if CarWear.made.size() != ready: return "%d panels were still worked out as the screen after a wreck came up" % (CarWear.made.size() - ready)
    CarWear.made.merge(kept)
    if not after.rig.close_up or run.rig.close_up: return "the close-up look is on the wrong car"
    if not Game.zone_torn("hood") or not Game.zone_torn("bumpF") or Game.glass_state("ws") != 2: return "a wreck did not take the hood, the bumper and the windshield"
    why = _agrees(after.rig)
    if why != "": return "after a wreck, the screen: " + why
    why = _agrees(await _open())
    if why != "": return "after a wreck, the garage: " + why
    # half a repair, then the rest
    var half := ceilf(Game.max_health() - float(Game.state.health)) * 0.5
    Game.state.cash = half * Game.repair_price() + 0.01
    Game.repair()
    if Game.zone_torn("hood") or not Game.body_damaged(): return "half a repair did not leave dents"
    why = _agrees(await _open())
    if why != "": return "after half a repair: " + why
    Game.state.cash = 9999.0
    Game.repair()
    why = _agrees(await _open())
    if why != "": return "after a full repair: " + why
    # a run's car is left alone
    var plain := CarRig.new()
    t.main.add_child(plain)
    Game.wreck_damage()
    plain.apply()
    var bad: bool = CarRig.PAINT_MATS.any(func(m): return plain.mats.has(m) and plain.mats[m].detail_enabled) or _scraped(plain._zone_skin("dFL"))
    plain.queue_free()
    if bad: return "a car that is not seen from close by got the close-up look"
    print("TRIP garage damage: %d states of 13 panels, 4 panes, holes, dirt and smoke as Game has them on every tab, after a wreck, half a repair and a full one" % seen.size())
    return ""

# Every tier of everything that sits on a damaged panel, worn and tried on.
func _parts() -> String:
    var n := 0
    for slot in ["front", "plate", "win", "roof", "engine", "gun", "headgun", "tank", "wheels"]:
        for i in range(Game.CFG.slots[slot].parts.size()):
            for s in Game.state.fit: Game.state.fit[s] = 0
            Game.state.fit[slot] = i
            _whole()
            Game.wreck_damage()
            Game.state.dmg.merge({"lid": 1.0, "fenL": 1.0, "fenR": 0.6, "dFR": 1.0, "roof": 0.7}, true)
            Game.state.health = Game.max_health() * 0.3
            var why := _agrees(await _open())
            if why != "": return "%s %d: %s" % [slot, i, why]
            n += 1
    # hoods: a dent belongs to the hood it is in
    _whole()
    Game.state.dmg = {"hood": 0.6}
    var rig := await _open()
    var hoods := {}
    for e in range(4):
        var l: Dictionary = Game.look()
        l.engine = e + 1
        rig.apply(l)
        hoods[rig.part("Hood_T%d" % (e + 1)).mesh] = true
    if hoods.size() != 4: return "the dented hoods of the four engines are not four shapes"
    # trying a part on a panel that is gone
    for s in Game.state.fit: Game.state.fit[s] = 0
    _whole()
    Game.wreck_damage()
    Game.state.dmg.merge({"lid": 1.0, "fenL": 1.0}, true)
    Game.state.extras_on = []
    rig = await _open("custom")
    var home: Node = t.main.current
    home.sub["armor"] = "front"
    home._pick("armor")
    home.choice["front"] = 2
    home.refresh()
    if not ["Front_T2", "Front_T2_Pop"].any(func(n): return rig.part(n) != null and rig.part(n).visible): return "a front end tried on where the bumper is gone cannot be seen"
    if rig.part("Hood").visible: return "trying a front end put the hood back"
    home.trying = false
    home.refresh()
    if rig.part("Front_T2").visible or rig.part("Front_Stock").visible: return "with the switch on Yours the torn bumper is there"
    home.trying = true
    home.choice["front"] = 0
    home.refresh()
    if rig.part("Front_Stock").visible: return "the bumper that is torn off shows on its own page"
    if not t._press("Put it back on") or home.tab != "service": return "the page of a torn-off bumper does not lead to Service"
    Game.state.extras = ["toolbox", "airhorn"]
    for id in ["toolbox", "airhorn"].filter(func(q): return Game.fits_car("part", q)):
        home.open_tab("custom")
        home._pick("extras")
        home.choice["extra"] = id
        home.refresh()
        if not rig.part("Extra_" + id).is_visible_in_tree(): return "the %s cannot be seen on a car without the panel it stands on" % id
        Game.state.extras_on = [id]
        home.refresh()
        if rig.part("Extra_" + id).is_visible_in_tree(): return "the %s hangs in the air" % id
        Game.state.extras_on = []
    print("TRIP garage parts: %d parts on a wrecked car, each engine's own dented hood, a part tried on has its panel, and nothing hangs in the air" % n)
    return ""

# A repair puts torn parts back in front of your eyes, exactly where they belong, and a tap skips it.
func _mend() -> String:
    var homes := {}
    _whole()
    var rig := await _open()
    for z in ["hood", "lid", "bumpF", "bumpR", "fenL", "fenR"]:
        for n in rig._zone_pivots(z): homes[String(n.name)] = n.transform
    for skip in [false, true]:
        _whole()
        for z in ["hood", "lid", "bumpF", "bumpR", "fenL", "fenR"]: Game.state.dmg[z] = 1.0
        Game.state.health = Game.max_health() * 0.4
        Game.state.cash = 9999.0
        rig = await _open()
        for i in range(20): await t.get_tree().process_frame
        if not t._press("Fix, fuel and reload"): return "no button to fix the car"
        await t.get_tree().process_frame
        if rig.bolting.is_empty(): return "torn parts did not come back on in sight"
        var moved := 0
        for b in rig.bolting: if b.node.position.distance_to(b.to) > 0.05: moved += 1
        if moved == 0: return "the parts coming back do not move"
        var frames := 0
        if skip:
            _touch(Vector2(195, 200))
            await t._frames(2)
        while not rig.bolting.is_empty() and frames < 200:
            frames += 1
            await t.get_tree().process_frame
        if skip and frames > 0: return "a tap does not skip the parts coming back"
        if not skip and frames > 40: return "bolting six parts back on takes %d frames at 30 a second" % frames
        for i in range(20): await t.get_tree().process_frame
        for z in ["hood", "lid", "bumpF", "bumpR", "fenL", "fenR"]:
            for n in rig._zone_pivots(z):
                if not n.visible: return "%s did not come back" % n.name
                if not n.transform.is_equal_approx(homes[String(n.name)]): return "%s came back %.3f m from its place" % [n.name, n.position.distance_to(homes[String(n.name)].origin)]
        var why := _agrees(rig)
        if why != "": return "after the parts came back: " + why
        rig = await _open()
        if not rig.bolting.is_empty(): return "opening the garage plays the repair again"
    print("TRIP garage repair: six torn parts back in their places to the millimetre, a tap skips it, and it plays once")
    return ""

func _touch(p: Vector2, to := Vector2.INF) -> void:
    var home: Node = t.main.current
    var down := InputEventScreenTouch.new()
    down.pressed = true
    down.position = p
    home._unhandled_input(down)
    if to != Vector2.INF:
        var drag := InputEventScreenDrag.new()
        drag.position = to
        drag.relative = to - p
        home._unhandled_input(drag)
    var up := InputEventScreenTouch.new()
    up.position = to if to != Vector2.INF else p
    home._unhandled_input(up)

func _tap() -> String:
    _whole()
    Game.state.board = []      # (no job to look at, so Jobs opens on the whole car from behind, on the gun side)
    var rig := await _open("jobs")
    var home: Node = t.main.current
    home._place_camera(1.0)
    if not rig.hurt_places(home.cam.global_position).is_empty(): return "a whole car has damaged places"
    var at: Vector2 = home._on_screen(rig.at(rig.car.zones.qR.at))
    _touch(at)
    if home.tab != "jobs": return "a tap on a whole car opens Service"
    Game.state.dmg = {"qR": 0.5, "fenL": 1.0}
    rig = await _open("jobs")
    home = t.main.current
    home._place_camera(1.0)
    var places := rig.hurt_places(home.cam.global_position)
    if places.keys() != ["qR"]: return "from behind on the gun side the damage in sight is %s" % str(places.keys())
    _touch(at, at + Vector2(60, 0))
    if home.tab != "jobs": return "turning the car opens Service"
    _touch(at + Vector2(0, 160))
    if home.tab != "jobs": return "a tap on the floor opens Service"
    _touch(at)
    if home.tab != "service": return "a tap on a dented panel does not open Service"
    print("TRIP garage tap: a damaged spot opens Service, a whole one, the far side, the floor and a drag do not")
    return ""

# Looking never changes anything: to the map and back, out on the road and back, and a save from before.
# Picking a storage spot opens what it is behind, and only that (note N47): the lid for the trunk, the driver-side back door for the back seat, on another car what its file says.
func _stands(rig: CarRig, open: String) -> String:
    for id in rig.car.lids:
        var want: float = rig.car.lids[id].turn.length() if id == open else 0.0
        var got: float = (rig.part(id).rotation - (rig.car.zones[rig.car.lids[id].zone].ajar if Game.zone_state(rig.car.lids[id].zone) > 0 else Vector3.ZERO)).length()
        if rig.is_open(id) != (id == open) or (rig.part(id).visible and absf(got - want) > 0.002): return "%s stands %.2f open, not %.2f" % [id, got, want]
    return _agrees(rig)

func _opens() -> String:
    var tries := 0
    var a: String = t._spots()[0]
    var b: String = t._spots()[1]
    var opens := {}
    for s in Spots.all(): opens[s.id] = s.get("opens", "")
    for dmg in [{}, {"dRL": 0.6, "lid": 0.6}, {"dRL": 1.0, "lid": 1.0, "hood": 1.0}]:
        for loaded in [false, true]:
            _whole()
            Game.state.cargo = []
            Game.state.at = "ABQ"
            for i in range(200):
                Game.refresh_board()
                if not Game.board_for(a).is_empty() and not Game.board_for(b).is_empty(): break
            Game.state.dmg = dmg.duplicate()
            for z in dmg: if not Game.car().zones.has(z): Game.state.dmg.erase(z)
            var rig := await _open("jobs")
            var home: Node = t.main.current
            var was := ""
            for step in [[a, opens[a]], [b, opens[b]], [a, opens[a]], ["trailer", ""], [b, opens[b]], ["custom", ""], ["jobs", null], [a, opens[a]], ["service", ""]]:
                if step[0] == was: continue      # (a second tap on the same spot lets go of it)
                was = step[0]
                if step[0] in ["custom", "jobs", "service"]: home.open_tab(step[0])
                else: home._pick(step[0])
                if loaded and step[0] in [a, b] and Game.slot_job(step[0]) == null:
                    for j in Game.board_for(step[0]):
                        if Game.take_job(int(j.id)): break
                home.refresh()
                await t.get_tree().create_timer(1.5).timeout
                home.refresh()      # (the car is put together again on every refresh: what is open stays open)
                if step[1] == null: continue
                var why := _stands(rig, step[1])
                if why != "": return "%s picked, damage %s, %s: %s" % [step[0], dmg, "loaded" if loaded else "empty", why]
                if step[1] == "TrunkLid" and rig.part("TrunkLid").visible == Game.zone_torn("lid"): return "a torn-off lid is drawn over the open trunk"
                tries += 1
    print("TRIP garage doors: %d picks opened the trunk or the back door and nothing else, and shut it again after" % tries)
    return ""

# In a run (note N48): a door's dents can be seen, that is the body's skin behind it is deeper in everywhere; the four doors' dents are ready before the first hit;
# and whatever tears off, no bolt-on is left standing on nothing, and it is back when the panel is.
func _run() -> String:
    _whole()
    Game.state.at = "FLG"
    Game.state.cargo = []
    var bolted: Array = Game.CFG.extras.keys().filter(func(q): return Game.fits_car("part", q))
    Game.state.extras = bolted.duplicate()
    Game.state.extras_on = bolted.duplicate()
    Game.pending_run = Game.plan_drive("ABQ").run
    t.main.go("run")
    await t._frames(4)
    var run: Node = t.main.current
    var rig: CarRig = run.rig
    var made: int = CarWear.made.size()
    var least := 1.0
    for hurt in [0.6, 1.0]:
        for z in ["dFL", "dRL", "dFR", "dRR"].filter(func(q): return Game.car().zones.has(q)):
            Game.state.dmg[z] = hurt
            rig.show_damage(run, 20.0)
            var skin := rig._zone_skin(z)
            var behind := rig.part(String(rig.car.zones[z].pivot).replace("Door_", "DoorHole_")) as MeshInstance3D
            if skin.mesh == rig.mesh0[skin] or behind.mesh == rig.mesh0[behind]: return "%s at %.1f has no dents in a run" % [z, hurt]
            var door := rig.part(rig.car.zones[z].pivot)
            var turn := door.rotation
            door.rotation = Vector3.ZERO      # (where a dent leaves it hanging would only add room)
            for s in CarWear.spots(rig, skin, z, Game.zone_state(z)):
                var room := _room(rig, skin, behind, rig.model.global_transform.affine_inverse() * skin.global_transform * s.c, -s.d)
                if room < 0.001: return "the body's skin is %.1f mm in front of the dent in %s at %s" % [-room * 1000.0, z, s.c]
                least = minf(least, room)
            door.rotation = turn
    if CarWear.made.size() != made: return "%d dents were only worked out when the door was hit" % (CarWear.made.size() - made)
    var held := {}
    for zone in ["", "hood", "bumpF", "bumpR", "fenL", "fenR", "lid"]:
        Game.state.dmg = {} if zone == "" else {zone: 1.0}
        rig.show_damage(run, 20.0)
        for id in bolted:
            var n := rig.part("Extra_" + id) as MeshInstance3D
            var gone: bool = zone != "" and CarExtras.zone_of(rig.car, id) == zone
            if n.is_visible_in_tree() == gone: return "with the %s torn off the %s is %s" % [zone, id, "still there" if gone else "gone"]
            if gone: continue
            var hold := _held_by(rig, n)
            if zone == "":
                held[id] = hold
                if hold == 0: return "the %s touches nothing on a whole car" % id
            elif hold < held[id] * 0.4: return "with the %s torn off the %s hangs in the air" % [zone, id]
    Game.state.dmg = {}
    rig.show_damage(run, 20.0)
    if bolted.has("airhorn") and not rig.part("Extra_airhorn").is_visible_in_tree(): return "the fender is back on, its horn is not"
    print("TRIP garage run: a dent in any door is at least %.1f mm in front of the skin behind it, worked out while the run loads; %d bolt-ons, none hangs in the air with any of 6 panels torn off" % [least * 1000.0, held.size()])
    return ""

# How far the first mesh is in front of the second at a point of the car, looking the way it was pushed in.
func _room(rig: CarRig, front: MeshInstance3D, back: MeshInstance3D, at: Vector3, out: Vector3) -> float:
    var deep := []
    for n in [front, back]:
        var to: Transform3D = rig.model.global_transform.affine_inverse() * n.global_transform
        var best := -INF
        for si in range(n.mesh.get_surface_count()):
            var arr: Array = n.mesh.surface_get_arrays(si)
            var v: PackedVector3Array = to * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
            var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
            for k in range(0, idx.size(), 3):
                var hit = Geometry3D.ray_intersects_triangle(at + out * 0.3, -out, v[idx[k]], v[idx[k + 1]], v[idx[k + 2]])
                if hit != null: best = maxf(best, hit.dot(out))
        deep.append(best)
    return deep[0] - deep[1] if deep[1] > -INF else 1.0

# How many corners of a bolt-on are within 3 cm of what is left of the car: its feet, plates and brackets.
func _held_by(rig: CarRig, n: MeshInstance3D) -> int:
    var home := rig.model.global_transform.affine_inverse()
    var box := home * n.global_transform * n.mesh.get_aabb()
    var tris := []
    for o in rig.model.find_children("*", "MeshInstance3D", true, false):
        if o.mesh == null or not o.is_visible_in_tree() or (o.layers & CarRig.ON_CAR) == 0 or String(o.name).begins_with("Extra_") or String(o.name).begins_with("Flash_"): continue
        var to: Transform3D = home * o.global_transform
        if not (to * o.mesh.get_aabb()).grow(0.03).intersects(box): continue
        for si in range(o.mesh.get_surface_count()):
            var arr: Array = o.mesh.surface_get_arrays(si)
            if arr[Mesh.ARRAY_INDEX] == null: continue
            var v: PackedVector3Array = to * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
            var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
            for k in range(0, idx.size(), 3):
                var b := AABB(v[idx[k]], Vector3.ZERO).expand(v[idx[k + 1]]).expand(v[idx[k + 2]]).grow(0.03)
                if b.intersects(box): tris.append([b, v[idx[k]], v[idx[k + 1]], v[idx[k + 2]]])
    var seen := {}
    var out := 0
    for si in range(n.mesh.get_surface_count()):
        for p0 in n.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
            var p: Vector3 = (home * n.global_transform * p0).snapped(Vector3.ONE * 0.02)
            if seen.has(p): continue
            seen[p] = true
            for q in tris:
                if not q[0].has_point(p): continue
                var w := Geometry3D.get_triangle_barycentric_coords(Plane(q[1], q[2], q[3]).project(p), q[1], q[2], q[3])
                if absf(Plane(q[1], q[2], q[3]).distance_to(p)) < 0.03 and w.x >= 0.0 and w.y >= 0.0 and w.z >= 0.0:
                    out += 1
                    break
    return out

func _trips() -> String:
    _whole()
    Game.wreck_damage()
    Game.state.health = Game.max_health() * 0.37
    Game.state.at = "FLG"
    Game.state.gas = Game.tank_gal()
    var was := JSON.stringify([Game.state.dmg, Game.state.glass, Game.state.holed, Game.state.health])
    for way in ["map", "run"]:
        await _open("jobs")
        if way == "run": Game.pending_run = Game.plan_drive("ABQ").run
        t.main.go(way)
        await t._frames(5)
        var rig := await _open("jobs")
        for i in range(18): await t.get_tree().process_frame
        if JSON.stringify([Game.state.dmg, Game.state.glass, Game.state.holed, Game.state.health]) != was: return "going to the %s and back changed the damage" % way
        var why := _agrees(rig)
        if why != "": return "back from the %s: %s" % [way, why]
    for tab in ["custom", "service", "jobs"]:
        t.main.current.open_tab(tab)
        await t._frames(2)
    if JSON.stringify([Game.state.dmg, Game.state.glass, Game.state.holed, Game.state.health]) != was: return "going through the tabs changed the damage"
    for gone in [[], ["holed", "free_used", "hints", "pin", "ammo_full"]]:      # as it is, and as an older build wrote it
        for k in gone: Game.state.erase(k)
        Game.save_game()
        Game.state = {}
        if not Game.load_game(): return "a save with damage does not load"
        if not Game.zone_torn("hood") or Game.glass_state("ws") != 2: return "a loaded save lost its damage"
        var why := _agrees(await _open())
        if why != "": return "from a save: " + why
    print("TRIP garage trips: the map, a run, the tabs and an older save leave the damage as it was and show it")
    return ""
