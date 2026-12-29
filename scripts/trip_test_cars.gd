extends RefCounted
# The trip test's checks of the cars themselves (note N58): every car's file against its model, and that a car which is nothing like the first one drives as well.
#   -- --trip-test --only=cars      or one of them:  --only=cars_file

var t: Node

func _init(test: Node) -> void: t = test

const CHECKS := ["file", "numbers", "save", "swap", "road", "sides", "again", "trip"]

func run(one := "") -> String:
    if one != "" and not CHECKS.has(one): return "there is no check called \"cars_%s\"" % one
    for check in CHECKS:
        if one != "" and one != check: continue
        var before: Dictionary = Game.state.duplicate(true)
        if check != "file": lend()
        Game.state.merge(MyCars.stock(Cars.FIRST), true)      # each starts in the first car as --only=cars has it, whatever the whole test has bought by now, or runs in (--drive)
        Game.state.merge({"car": Cars.FIRST, "parked": {}, "cargo": [], "cash": 99999.0}, true)
        for slot in ["boost", "handgun", "engine"]: Game.buy_part(slot, 1)
        var error: String = await call("_" + check)
        if t.main.screen == "run":      # (out of that run first: it is in another car than the one that comes back now)
            t.main.go("garage")
            await t._frames(2)
        Game.state = before
        if String(before.car) == "test": lend(true)      # (the whole test runs in it: --drive=test)
        else: _take_back()
        if error != "": return "cars, %s: %s" % [check, error]
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- a car that is nothing like the first one, for these checks only: it is on no list, and nobody but the trip test can bring it in. The first car's model with another size, other numbers, other places for the
# people and the gun, two cargo spots, words of its own for a slot, and a slot no other car has
const WING := {"name": "Wing", "short": "Wing", "what": "Holds it down in a bend.", "parts": [{"name": "No wing", "cost": 0, "steer": 1.0, "bend": 1.0}, {"name": "T1 · Road sign", "cost": 120, "steer": 1.04, "bend": 0.85}, {"name": "T2 · Steel", "cost": 300, "steer": 1.08, "bend": 0.75}]}
const SHARES := {"health": 0.8, "speed": 0.92, "accel": 1.25, "steer": 1.2, "shoulder": 0.75, "ram": 1.3, "mpg": 1.25, "tank": 1.1, "ammo": 1.5, "rockets": 1.5, "belt": 0.75}
const BACK := 0.12      # the people, the wheel and the gun sit this much further back,
const UP := 0.04        # and the gun and who is behind it this much higher and further out

# calm = for the whole test (--drive=test), which looks into every corner of it: under the first car's low roof there is no room for the gunner's eyes any higher, and its windscreen has to stay where the body has one.
static func other(calm := false) -> Dictionary:
    var up := 0.0 if calm else UP
    var car: Dictionary = Cars.of(Cars.FIRST).duplicate(true)
    car.merge({"id": "test", "name": "Test car", "had": {"how": "cash", "price": 15000.0}, "share": SHARES.duplicate(), "only": ["spoiler"], "called": {"roof": {"name": "Gun ring", "short": "Ring", "parts": ["Bare ring", "Barbed ring", "Tube ring", "Plate ring", "Glass ring"]}}}, true)
    car.merge({"ready": false, "paint": {"name": "Barn red", "color": "#7a2f2a"}, "liveries": ["Stripes"]}, true)
    car.extras.erase("horns")      # (from this far back they would stand in his view of the road)
    car.upgrades.wheels = ["wheels", "tank", "spoiler"]
    car.size.merge({"wide": 0.88, "long": 2.5, "ball": 2.72, "sides": [-0.9, 0.3, 0.3], "tires": [0.8, -1.4, 1.35], "trunk": [0.3, 1.3, 1.5], "fire": Vector3(-0.2, 1.05, -0.85)}, true)
    car.spots = [car.spots[0], car.spots[2].duplicate(true)]
    car.spots[1].name = "Front seat"
    car.zones.erase("dRL")
    car.zones.erase("dRR")
    car.hud.zones.cabin = ["dFL", "dFR", "roof"]
    car.instead = {"dRL": "qL", "dRR": "qR"}
    car.lids.erase("Door_RL")      # (a zone's door that is not there does not open)
    car.spots[1].erase("opens")
    car.garage.pins.erase("trunk")
    for z in car.zones: car.zones[z].hp = float(car.zones[z].hp) * float(SHARES.health)
    # the two in front, and what they hold, further back; the cameras and the places that go with them too. The passenger sits on the gun side
    car.parts.put.merge({"Crew_Driver": Vector3(0.05 - BACK, 0.0, -0.4), "Steering_Wheel": Vector3(0.5 - BACK, 0.99, -0.4), "Seat_Gunner_Track": Vector3(0.05 - BACK, 0.69 + up, 0.4 + up), "Boost_Button": Vector3(0.638 - BACK, 0.935, -0.12), ("Cabin_Mirror" if calm else "Cabin_Detail"): Vector3(0.255 - BACK, 1.28, -0.371) if calm else Vector3(-BACK, 0.0, 0.0),
        "Window_Crank_FL": Vector3(0.36 - BACK, 0.87, -0.706), "Gun_Carriage": Vector3(0.5 - BACK, 0.0, 0.0), "Gun_Yaw": Vector3(0.0, 1.11 + up, 1.04 + up), "BackSeat_Armed": Vector3(-0.95, 0.0, 0.4)}, true)
    var G: Dictionary = car.gun
    G.pivot = [float(G.pivot[0]) + up, float(G.pivot[1]) + up]
    G.from = [float(G.from[0]) + up, float(G.from[1]) + up]
    G.brass = [float(G.brass[0]) + up, float(G.brass[1]) + up, G.brass[2]]
    G.rest = float(G.rest) + BACK
    G.rail = [G.rail[0], float(G.rail[1]) + BACK, float(G.rail[2]) + BACK, BACK]
    G.ends = [float(G.ends[0]) - BACK, float(G.ends[1]) - BACK]
    var K: Dictionary = car.crew
    K.driver.window[0] = float(K.driver.window[0]) - BACK
    K.gunner.seat.track = K.gunner.seat.track.map(func(x): return float(x) - BACK)
    K.gunner.brace = K.gunner.brace.map(func(p): return p - Vector3(BACK, 0, 0))
    K.armed.window[2] = -float(K.armed.window[2])
    car.cams.Driver.at[0] = float(car.cams.Driver.at[0]) - BACK
    car.cabin.back = [-0.06, -0.025]      # (the seat did not move with him, so there is less room behind his head)
    car.cabin.pistol[0] = float(car.cabin.pistol[0]) - BACK
    car.cams.Close = {"y": 3.9}      # (a tall car lifts a chase camera)
    return car

static func lend(calm := false) -> void:
    Game.CFG.slots.spoiler = WING.duplicate(true)
    Cars.lend(other(calm))
static func _take_back() -> void:
    Cars.take_back("test")
    Game.CFG.slots.erase("spoiler")

# ---------- a file says nothing that is not so: every part it names is in the model, every place is on the car, and nothing is left out
const STYLES := ["had", "extras", "instead"]      # what a car may do without, or with less of than the first one
const GUNS := ["side", "ring", "partner"]      # the kinds of gun there is code for (RunGuns._main_gun)

func _file() -> String:
    var first: Dictionary = Cars.of(Cars.FIRST)
    var parts := 0
    for id in Cars.ids():
        if id == "test": continue      # (--drive=test: that one is made up)
        var car: Dictionary = Cars.of(id)
        if car.id != id: return "the file of %s says it is %s" % [id, car.id]
        for path in [car.model, car.rig, car.hud.file]: if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)): return "%s: there is no %s" % [id, path]
        var less := _less(first, car, "")
        if less != "": return "%s: its file has no %s, the first car's has" % [id, less]
        var rig := CarRig.new()
        rig.car = car
        rig.close_up = true
        t.main.current.add_child(rig)
        var why := _parts_of(rig)
        if why == "": why = _places_of(rig)
        parts += rig.by_name.size()
        rig.queue_free()
        if why != "": return "%s: %s" % [id, why]
    print("TRIP cars: %d on the list; every part a file names is in the car's model, every place it gives is on the car, and no file leaves out what the first one says (%d parts looked at)" % [Cars.ids().size(), parts])
    return ""

# The first thing one file has and another does not, all the way down ("" = nothing). Lists of parts may differ.
func _less(a: Dictionary, b: Dictionary, at: String) -> String:
    for k in a:
        if STYLES.has(k) and at == "": continue
        if at in ["zones", "panes", "lids", "garage.pins", "garage.views", "parts.put", "parts.tiers"]:      # (a car has its own of these; what each of them needs is looked at below)
            continue
        if not b.has(k): return (at + "." if at != "" else "") + String(k)
        if a[k] is Dictionary and b[k] is Dictionary and not b[k].is_empty():      # (empty: it has none of that, like a gunner in the open who needs no cloth over his head)
            var less := _less(a[k], b[k], (at + "." if at != "" else "") + String(k))
            if less != "": return less
    return ""

func _parts_of(rig: CarRig) -> String:
    var car: Dictionary = rig.car
    var P: Dictionary = car.parts
    var any := func(pre: String) -> bool: return rig.by_name.keys().any(func(n): return String(n).begins_with(pre))
    for list in ["shadows", "grime", "nose", "cabin_hides", "cross", "far_side"]:
        for pre in P[list]: if not any.call(pre): return "parts.%s names \"%s\", which is in no part of the model" % [list, pre]
    for view in P.gun_hides: for pre in P.gun_hides[view]: if not any.call(pre): return "parts.gun_hides.%s names \"%s\", which is in no part of the model" % [view, pre]
    for pre in P.tiers:
        var slot: String = P.tiers[pre]
        for i in range(Game.CFG.slots[slot].parts.size()):
            if not any.call(pre + CarRig.tier_name(i)) and not (i == 0): return "there is no %s for %s %d" % [pre + CarRig.tier_name(i), slot, i]
    for n in P.put.keys() + P.roof_signs.parts + P.under.keys() + P.over.keys() + [car.engine.bay, car.engine.lid] + ([car.engine.dark] if car.engine.dark != "" else []): if rig.part(n) == null: return "there is no part %s" % n
    for z in car.engine.seen + P.under.values().reduce(func(l, q): return l + q, []) + P.over.values().reduce(func(l, q): return l + q, []): if not car.zones.has(z) or not car.zones[z].bolt_on: return "something shows once zone %s is off, and that one never comes off" % z
    for m in P.coats.keys() + ([P.bands.mat] if not P.bands.is_empty() else []): if not rig.mats.has(m): return "no material in the model is called \"%s\"" % m
    for id in rig.by_name: for pre in ["Cabin_Crack_", "Cabin_Shards_", "Cabin_Holes_", "Cabin_Louvres", "Cabin_Glass_"]: if String(id).begins_with(pre) and rig.part(id).visible: return "%s shows through the windshield in the garage, and only the driver may see it" % id
    if P.stand.size() != Game.CFG.stances.size(): return "it does not say how it stands in every stance"
    if not CarRig.PAINT_MATS.any(func(m): return rig.mats.has(m)): return "no material in the model is called \"%s\", so no paint would show on it" % CarRig.PAINT_MATS[0]
    if not car.liveries.is_empty() and not CarRig.STRIPE_MATS.any(func(m): return rig.mats.has(m)): return "no material in the model is called \"%s\", so its stripes would have no colour" % CarRig.STRIPE_MATS[0]
    if P.roof_signs.lift.size() != Game.CFG.slots.roof.parts.size(): return "the roof signs' height is not given for every roof"
    for z in car.zones:
        var def: Dictionary = car.zones[z]
        for k in ["name", "hp", "bolt_on", "pivot", "at", "out"]: if not def.has(k): return "zone %s has no \"%s\"" % [z, k]
        if rig._zone_pivots(z).is_empty(): return "zone %s hangs on %s, which is not there" % [z, def.pivot]
        if def.has("skin"):
            for e in range(1, 5 if String(def.skin).contains("%d") else 2):
                var skin: String = def.skin % e if String(def.skin).contains("%d") else def.skin
                if not rig.part(skin) is MeshInstance3D: return "zone %s has no skin %s" % [z, skin]
        if bool(def.bolt_on) and not def.has("throw"): return "zone %s tears off, but nothing says where it flies" % z
        if def.get("door", false) and rig.part(String(def.skin).replace("Door_", "DoorHole_").trim_suffix("_Skin")) == null: return "door %s has no skin of the body behind it" % z
        for what in def.get("on", []): if not what in ["livery", "nose"] and not Game.CFG.slots.has(what): return "zone %s carries \"%s\", which is no slot" % [z, what]
    for z in ["bumpF", "hood", "fenL", "fenR", "lid", "bumpR", "dFL", "dRL", "dFR", "dRR", "qL", "qR", "roof"]:      # everywhere a hit can be aimed at (CFG.damage.sources)
        var to: String = z if car.zones.has(z) else String(car.get("instead", {}).get(z, ""))
        if to == "" or not car.zones.has(to): return "a hit on %s lands on nothing: the file names no other zone for it" % z
    for k in car.panes:
        for pane in car.panes[k].parts: if rig.part("Glass_" + pane) == null: return "pane %s has no Glass_%s" % [k, pane]
    for id in car.lids:
        var how: Dictionary = car.lids[id]
        if rig.part(id) == null or not car.zones.has(how.zone): return "lid %s of zone %s is not there" % [id, how.zone]
        if how.has("behind") and rig.part(how.behind) == null: return "there is no %s behind %s" % [how.behind, id]
    if not car.lids.has(car.engine.lid): return "what covers the engine (%s) does not open" % car.engine.lid
    for spot in car.spots:
        if not UI.SLOT.has(spot.id): return "spot %s has no colour and no icon of its own (UI.SLOT, UI.icon)" % spot.id
        if car.spots.filter(func(s): return s.id == spot.id).size() > 1: return "two spots are called %s" % spot.id
        if (spot.id == "trailer") != spot.takes.has("trailer") or spot.takes.is_empty(): return "spot %s takes %s: what is towed goes on the \"trailer\" and nothing else does" % [spot.id, spot.takes]
        for n in spot.get("parts", []): if rig.part(n) == null: return "spot %s has no part %s" % [spot.id, n]
        for kind in spot.get("shows", {}): for n in spot.shows[kind]: if not spot.parts.has(n): return "spot %s shows %s, but does not list it" % [spot.id, n]
        if spot.has("opens") and not car.lids.has(spot.opens): return "spot %s opens %s, which does not open" % [spot.id, spot.opens]
        for kind in spot.takes: if not kind in ["trailer", "goods", "person"]: return "spot %s takes \"%s\"" % [spot.id, kind]
    for id in car.extras:
        if not Game.CFG.extras.has(id): return "\"%s\" is sold nowhere" % id
        if car.extras[id].get("lid", false) and rig.part(car.lid.part) == null: return "the %s has no lid to stand on" % id
        if car.extras[id].has("zone") and not car.zones.has(car.extras[id].zone): return "the %s stands on zone %s, which this car does not have" % [id, car.extras[id].zone]
    return ""

func _places_of(rig: CarRig) -> String:
    var car: Dictionary = rig.car
    var box := AABB()
    for id in ["Body_Shell", "Roof", "Front_Stock", "Bumper_Rear", "RingFloor", "Nose_Skin", "Bumper_Rear_Skin", "Windshield"]:
        var n := rig.part(id) as MeshInstance3D
        if n: box = box.merge(rig.model.global_transform.affine_inverse() * n.global_transform * n.get_aabb())
    box = box.grow(0.25)
    for kind in ["zones", "panes"]: for z in car[kind]: if not box.has_point(car[kind][z].at): return "%s %s is at %s, beside the car" % [kind, z, car[kind][z].at]
    for id in car.garage.pins:
        var known: bool = car.spots.any(func(s): return s.id == id) or t.main.current.PLACES.any(func(p): return p[0] == id) if t.main.screen == "garage" else true
        if not known: return "a placard for \"%s\", which is nothing on this car" % id
        if id != "trailer" and not box.has_point(car.garage.pins[id]): return "the %s's placard points at %s, beside the car" % [id, car.garage.pins[id]]
    for spot in car.spots: if not car.garage.pins.has(spot.id): return "spot %s has no placard" % spot.id
    for v in ["jobs", "custom", "service", "after", "tail", "nose", "flank", "paint", "crew", "gun", "engine", "trailer"]: if not car.garage.views.has(v): return "the garage has no camera for \"%s\"" % v
    for g in Game.groups(): for slot in g.slots: if not car.garage.views.has(slot) and not car.garage.views.has(g.id): return "the garage has no camera for the %s page" % slot
    for spot in car.spots: if spot.has("opens") and not car.garage.views.has(spot.id): return "the garage does not look into the %s" % spot.id
    if car.gun.tip.size() != Game.CFG.slots.gun.parts.size() + 1 or car.gun.hot.size() != car.gun.tip.size(): return "the machine guns' muzzles are not given for every tier"
    if car.headgun.tip.size() != Game.CFG.slots.headgun.parts.size(): return "the headlight guns' muzzles are not given for every tier"
    # ----- its size
    var S := CarSize.new(car)
    if not GUNS.has(car.gun.kind): return "nobody can play a gun of the kind \"%s\"" % car.gun.kind
    var body := AABB()
    for id in ["Body_Shell", "Front_Stock", "Bumper_Rear", "Nose_Skin", "Bumper_Rear_Skin"]:
        var n := rig.part(id) as MeshInstance3D
        if n: body = body.merge(rig.model.global_transform.affine_inverse() * n.global_transform * n.get_aabb())
    if absf(body.size.x * 0.5 - S.long) > 0.12 or absf(body.size.z * 0.5 - S.wide) > 0.12: return "its size is %.2f by %.2f, the model's %.2f by %.2f" % [S.long * 2.0, S.wide * 2.0, body.size.x, body.size.z]
    if S.sides.size() != 3 or S.sides[0] > S.sides[1] or S.sides[1] > S.sides[2] or -S.sides[0] > S.long or S.sides[2] > S.long: return "the stretches of its side are %s" % [S.sides]
    for w in [["Wheel_FL", S.front], ["Wheel_FR", S.front], ["Wheel_RL", S.rear], ["Wheel_RR", S.rear]]:
        var n := rig.part(w[0])
        if n == null: return "it has no %s" % w[0]
        var at: Vector3 = rig.model.global_transform.affine_inverse() * n.global_position
        if absf(-at.x - float(w[1])) > 0.2 or absf(absf(at.z) - S.out) > 0.15: return "%s stands at %.2f along the road and %.2f out, its file says %.2f and %.2f" % [w[0], -at.x, absf(at.z), w[1], S.out]
    if S.ball < S.long - 0.1 or S.ball > S.long + 0.6: return "its tow ball is %.2f behind its middle, and its tail at %.2f" % [S.ball, S.long]
    if not box.has_point(car.size.fire): return "a fire bottle burns at %s, beside the car" % car.size.fire
    if absf(float(car.size.pipes.x)) > S.long + 0.2 or float(car.size.pipes.x) > 0.0: return "its tailpipes end at %s" % car.size.pipes
    var reach: float = S.long + (0.1 if car.size.lid == "tailgate" else -0.4)      # (over a tailgate he hangs on from behind)
    if absf(float(car.size.trunk[2])) > reach or float(car.size.trunk[1]) < 0.6: return "a raider who jumps on lies at %s, and that is not on the car" % [car.size.trunk]
    var names: Array = Game.CFG.run.cams.map(func(c): return c.name)
    for n in car.cams: if not names.has(n): return "it has something to say about a camera called %s, and there is none" % n
    for c in Cars.cams(car):
        if c.has("on_car") and (not c.has("at") or not box.has_point(Vector3(c.at[0], c.at[1], c.at[2]))): return "the %s camera sits beside the car, or nowhere" % c.name
    var saved: Array = Cars.of(Cars.FIRST).gunner.views.map(func(v): return v.id)      # (the save remembers a view by its number, whichever car it was picked in)
    if car.gunner.views.map(func(v): return v.id) != saved: return "the gunner's views are not the first car's, in its order"
    for who in ["driver", "armed"]:
        var hand: Array = car.crew[who].window
        if absf(float(hand[2])) < box.end.z - 0.45 or absf(float(hand[0])) > 2.0: return "the %s holds his handgun out at %s, and that is not out of a window" % [who, hand]
    var own: Dictionary = car.cabin      # his own handgun, through his eyes (--only=car_pistol looks at the picture itself)
    var by: Array = own.get("back", Game.CFG.cabin.head.back)
    if by.size() != 2 or float(by[0]) > -0.05 or float(by[0]) < -0.3 or absf(float(by[1])) > 0.06: return "with his own gun out he moves his head by %s: it is along the car and up, a hand's width or so back and hardly down" % [by]
    if float(own.pistol[2]) > float(car.cams.Driver.at[2]) - 0.1 or float(own.pistol[0]) < float(car.cams.Driver.at[0]): return "through his eyes he holds his handgun at %s, and that is not at his window in front of him" % [own.pistol]
    var K: Dictionary = car.rockets
    if float(K.tip) < box.end.x - 0.7 or float(K.tip) > box.end.x: return "the rockets start at %.2f, the car ends at %.2f" % [float(K.tip), box.end.x - 0.25]
    if float(K.long) < 0.66: return "the rockets' tubes are %.2f m long, and a big rocket is 0.62" % float(K.long)
    if K.top is Array and K.top.size() != Game.CFG.slots.front.parts.size(): return "the rockets' height is not given for every front end"
    var f := FileAccess.open(String(car.hud.file), FileAccess.READ)
    var pic: Dictionary = JSON.parse_string(f.get_as_text())
    for stretch in ["front", "cabin", "rear"]:
        if pic.get(stretch, []).is_empty(): return "the picture on the dash has no %s" % stretch
        for z in car.hud.zones[stretch]: if not car.zones.has(z): return "the picture's %s stands for zone %s, which this car does not have" % [stretch, z]
    for z in car.zones: if not car.hud.zones.values().any(func(l): return l.has(z)): return "no part of the picture on the dash stands for zone %s" % z
    return ""

# ---------- pros and cons: with the same parts on it the other car has its share of everything the first one has, and the road is as hard as it is for the first one
func _numbers() -> String:
    var what := {"health": Game.max_health, "speed": Game.top_speed, "accel": Game.accel, "ram": Game.ram_factor, "mpg": Game.mpg, "ammo": Game.ammo_max, "belt": Game.belt}
    for kit in [0.0, 0.5, 1.0]:
        var have := 0
        var all := 0
        Game.state.car = Cars.FIRST
        Game.state.dmg = {}
        Game.state.extras_on = []
        for slot in Cars.slots(Cars.of("test")):
            var top: int = Game.CFG.slots[slot].parts.size() - 1
            Game.state.owned[slot] = range(int(round(top * kit)) + 1)
            Game.state.fit[slot] = int(round(top * kit))
            have += int(round(top * kit))
            all += top
        var a := {}
        for k in what: a[k] = what[k].call()
        var tank: float = float(Game.part("tank").gallons)
        var cans: float = float(Game.part("roof").cans_gal)
        var more := {"steer": Game.steer(), "shoulder": Game.shoulder(), "rack": Game.rack(), "armor": Game.armor_share(), "hurt": Game.hurt_mult(), "range": Game.full_range()}
        if absf(Game.tank_gal() - tank - cans) > 0.001 or absf(float(more.range) - (tank + cans) * float(Game.CFG.mpg)) > 0.1: return "the first car's tank is not its own any more"
        for k in what: if absf(float(a[k]) - float(what[k].call())) > 0.0: return "%s is not the same twice" % k
        Game.state.car = "test"
        for k in what:
            if absf(float(what[k].call()) - float(a[k]) * float(SHARES[k])) > (0.501 if k == "health" else 0.001): return "its %s is %.3f, the first car's %.3f and its share %.2f" % [k, float(what[k].call()), float(a[k]), SHARES[k]]
        var wing: Dictionary = WING.parts[int(round(2 * kit))]
        if absf(Game.steer() - float(more.steer) * float(SHARES.steer) * float(wing.steer)) > 0.001: return "it changes lanes at %.3f, with a share of %.2f and a wing that adds %.2f" % [Game.steer(), SHARES.steer, wing.steer]
        if absf(Game.own("bend") - float(wing.bend)) > 0.001: return "its wing does nothing in a bend"
        if absf(Game.shoulder() - minf(1.0, float(more.shoulder) * float(SHARES.shoulder))) > 0.001: return "it keeps %.3f on the shoulder" % Game.shoulder()
        if absf(Game.tank_gal() - tank * float(SHARES.tank) - cans) > 0.001: return "its tank holds %.1f" % Game.tank_gal()
        if absf(Game.full_range() - Game.tank_gal() * float(Game.CFG.mpg) * float(SHARES.mpg) / Game.burn()) > 0.1: return "it goes %.0f miles on a tank" % Game.full_range()
        if Game.rack() != roundi(int(more.rack) * float(SHARES.rockets)): return "it carries %d rockets, the first car %d" % [Game.rack(), more.rack]
        if absf(Game.armor_share() - float(more.armor)) > 0.001 or absf(Game.hurt_mult() - float(more.hurt)) > 0.001: return "with the same armor on, things hit it harder or softer than the first car (%.3f, %.3f)" % [Game.armor_share(), more.armor]
        if absf(Game.upgrade_share() - float(have) / all) > 0.001 or MyCars.upgrades("test") != [have, all]: return "with %d of %d upgrades its share of them is %.3f" % [have, all, Game.upgrade_share()]
    # its own slots and its own words
    if not Game.slots().has("spoiler") or not Game.groups().any(func(g): return g.id == "wheels" and g.slots.has("spoiler")): return "the slot only it has is on none of its pages"
    if Game.slot_def("roof").name != "Gun ring" or GarageParts.short("roof", 1) != "Barbed ring" or Game.slot_def("front").name != Game.CFG.slots.front.name: return "it does not call its slots by its own names"
    if GarageParts.changes("spoiler", 1).size() != 2 or float(Game.look().get("spoiler", -1)) != 2.0: return "a slot only it has does not show what it changes, or is not in its look"
    Game.state.car = Cars.FIRST
    if Game.slots().has("spoiler") or Game.groups().any(func(g): return g.slots.has("spoiler")): return "the first car has got a wing"
    # a bolt-on it has no place for is neither sold nor fitted
    for id in Game.CFG.extras: if not Game.car().extras.has(id): return "the %s fits no car" % id
    print("TRIP cars, numbers: every share counts once, stock, half and finished; armor is judged without its share of health; a slot and words of its own")
    return ""

# ---------- the save: one from before there was more than one car, two cars in it, one this build does not know, and broken ones
func _save() -> String:
    var keep_hold: bool = Game.hold_saves
    Game.hold_saves = false
    var why := await _saves()
    Game.hold_saves = keep_hold
    return why

func _write(data: Dictionary) -> void:
    for path in [Game.SAVE_BACKUP, Game.SAVE_TEMP]: if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
    f.store_string(JSON.stringify(data))
    f.close()

func _differs(a, b, skip := []) -> String:      # the first thing two states do not agree on, all the way down, numbers as numbers (a save turns whole ones into others)
    if a is Dictionary and b is Dictionary:
        for k in a.keys() + b.keys():
            if skip.has(k): continue
            if not a.has(k) or not b.has(k): return "%s is only in one of them" % k
            var why := _differs(a[k], b[k])
            if why != "": return "%s: %s" % [k, why]
        return ""
    if a is Array and b is Array:
        if a.size() != b.size(): return "%s, now %s" % [str(a).left(120), str(b).left(120)]
        for i in range(a.size()):
            var why := _differs(a[i], b[i])
            if why != "": return "%d: %s" % [i, why]
        return ""
    if (a is int or a is float) and (b is int or b is float): return "" if absf(float(a) - float(b)) < 1e-6 * maxf(1.0, absf(float(a))) else "%s, now %s" % [a, b]
    return "" if typeof(a) == typeof(b) and a == b else "%s, now %s" % [str(a).left(120), str(b).left(120)]

func _saves() -> String:
    # 1. what is out there today: no "car" and no "parked"
    Game.state.car = Cars.FIRST
    Game.state.parked = {}
    Game.state.cash = 4321.0
    for slot in ["front", "engine", "tank", "gun"]: Game.state.owned[slot] = [0, 1, 2]; Game.state.fit[slot] = 2
    Game.state.owned.gloves = [0, 1]
    Game.state.fit.gloves = 1
    Game.state.health = 77.0
    Game.state.gas = 11.5
    Game.state.ammo = 333.0
    Game.state.dmg = {"hood": 0.6, "dRL": 1.0}
    Game.state.glass = {"ws": 0.5}
    Game.state.stance = 2
    Game.state.cargo = [_load(1, "trunk", "", "ABQ", 300.0), _load(2, "seat", "helpless", "PHX", 400.0)]
    Game.state.trip = ""
    var was: Dictionary = Game.state.duplicate(true)
    var look: Dictionary = Game.look()
    var old := was.duplicate(true)
    old.erase("car")
    old.erase("parked")
    _write(old)
    if not Game.load_game(): return "a save from before did not load"
    if Game.state.car != Cars.FIRST or not Game.state.parked.is_empty(): return "a save from before did not become the first car, and only that"
    var why := _differs(was, Game.state, ["car", "parked"])
    if why != "": return "a save from before came back changed: " + why
    if str(Game.look()) != str(look): return "a save from before looks different"
    # 2. two cars: each comes back with its own things
    MyCars.add("test")
    if not MyCars.has("test") or MyCars.ids() != [Cars.FIRST, "test"]: return "a car that was added is not one of yours"
    var fresh: Dictionary = Game.state.parked.test
    if absf(float(fresh.health) - float(Game.CFG.base_health) * float(SHARES.health)) > 0.01 or absf(float(fresh.ammo) - float(Game.CFG.ammo_max) * float(SHARES.ammo)) > 0.01 or not fresh.owned.has("spoiler"): return "a new car is not whole and full: %s" % str(fresh).left(200)
    fresh.owned.spoiler = [0, 1]
    fresh.fit.spoiler = 1
    fresh.health = 33.0
    fresh.dmg = {"qL": 0.7}
    was = Game.state.duplicate(true)
    Game.save_game()
    if not Game.load_game(): return "a save with two cars did not load"
    why = _differs(was, Game.state)
    if why != "": return "a save with two cars came back changed: " + why
    # 3. the other one is the one you drive, and a build that does not know it opens the save: you are in the first car, and the other waits until a build knows it again
    MyCars.take("test")
    if Game.state.car != "test" or float(Game.state.health) != 33.0 or not Game.state.parked.has(Cars.FIRST): return "changing cars did not change them"
    Cars.take_back("test")
    if not Game.load_game(): return "a save with a car this build does not have did not load"
    if Game.state.car != Cars.FIRST or float(Game.state.health) != 77.0 or absf(float(Game.state.ammo) - 333.0) > 0.01 or not Game.state.parked.has("test"): return "without that car you are not in the first one, or the other is gone (%s, %s)" % [Game.state.car, Game.state.health]
    t.main.go("garage")
    await t._frames(4)
    Game.save_game()
    Cars.lend(other())
    if not Game.load_game() or not Game.state.parked.has("test"): return "the car this build did not know was not kept"
    MyCars.take("test")
    if float(Game.state.health) != 33.0 or int(Game.state.fit.spoiler) != 1 or float(Game.state.dmg.get("qL", 0.0)) != 0.7: return "it did not come back as it was"
    # 4. a bigger reserve in a newer build: every car keeps its share of a full load
    Game.state.ammo = Game.ammo_max() * 0.5
    Game.state.parked[Cars.FIRST].ammo = float(Game.CFG.ammo_max) * 0.25
    was = Game.state.duplicate(true)
    was.ammo_full = float(was.ammo_full) * 2.0
    was.ammo = float(was.ammo) * 2.0
    was.parked[Cars.FIRST].ammo = float(was.parked[Cars.FIRST].ammo) * 2.0
    _write(was)
    if not Game.load_game() or absf(float(Game.state.ammo) / Game.ammo_max() - 0.5) > 0.001 or absf(float(Game.state.parked[Cars.FIRST].ammo) / float(Game.CFG.ammo_max) - 0.25) > 0.001: return "after the reserve grew the cars do not keep their share of it"
    # 5. broken ones
    for broken in [{"parked": 3}, {"parked": {"test": 5}}, {"parked": {"test": {}}}, {"parked": {"test": {"owned": 7, "fit": [], "health": "x"}}}, {"car": 9}, {"car": "nothing"}, {"car": "", "parked": {"nothing": {"health": 1.0}}}, {"parked": {Cars.FIRST: {}, "test": {}}}]:
        _write((old as Dictionary).merged(broken, true))
        if not Game.load_game(): return "a save with %s did not load" % str(broken)
        if not Cars.has(Game.state.car): return "with %s you drive a car that is not there" % str(broken)
        for id in Game.state.parked.keys():
            if not Cars.has(id): continue
            MyCars.take(id)
            if Game.max_health() <= 0.0 or float(Game.state.health) <= 0.0 or Game.state.owned.size() < Game.slots().size(): return "with %s a car is not whole" % str(broken)
    Game.new_game("FLG")
    if not Array(OS.get_cmdline_user_args()).any(func(q): return q.begins_with("--drive=")) and (Game.state.car != Cars.FIRST or not Game.state.parked.is_empty()): return "a new game does not start with the first car alone"
    print("TRIP cars, save: one from before comes back to the last digit, two cars keep their own things, one that this build does not have waits, broken ones open")
    return ""

# ---------- changing cars at a depot: what is whose, and what becomes of the loads
func _load(id: int, slot: String, person: String, dest: String, pay: float) -> Dictionary:
    return {"id": id, "name": "Load %d" % id, "slot": slot, "trailer": "Flatbed" if slot == "trailer" else "", "person": person, "special": "", "long": false, "fragile": false, "from": "PHX", "dest": dest, "miles": 300.0, "pay": pay, "due": 99.0, "cond": 100.0}

func _swap() -> String:
    var S: Dictionary = Game.state
    S.at = "FLG"
    S.car = Cars.FIRST
    S.parked = {}
    S.cargo = []
    S.trip = ""
    S.cash = 99999.0
    t._open_gates()
    MyCars.add("test")
    var ids: Array = Game.state.parked.keys()
    # 1. what is whose
    Game.repair()
    for slot in ["engine", "gloves", "front"]: while Game.owned_count(slot) < Game.CFG.slots[slot].parts.size(): Game.buy_part(slot, Game.owned_count(slot))
    Game.set_paint(1)
    Game.state.health = 60.0
    Game.state.gas = 7.0
    Game.state.dmg = {"hood": 0.5}
    Game.state.settings.cam = 2
    var cash: float = Game.state.cash
    var mine := {}
    for k in MyCars.ITS: mine[k] = Game.state[k] if not Game.state[k] is Dictionary and not Game.state[k] is Array else Game.state[k].duplicate(true)
    if not MyCars.take("test").is_empty(): return "an empty car left something behind"
    if Game.state.car != "test" or Game.car().id != "test": return "you are not in the other car"
    if Game.fitted("engine") != 0 or Game.owned_count("engine") != 1 or not Game.state.dmg.is_empty() or float(Game.state.health) != Game.max_health() or float(Game.state.gas) != Game.tank_gal(): return "the other car has the first one's parts, damage or gas"
    if Game.fitted("gloves") == 0 or not Game.owns("gloves", 1): return "the crew left their gloves in the first car"
    if float(Game.state.cash) != cash or int(Game.state.settings.cam) != 2 or not Game.paint_owned(1): return "the cash, the settings or the paints did not come along"
    if Game.upgrade_share() > 0.1 or MyCars.most() != MyCars.upgrades(Cars.FIRST)[0] or MyCars.upgrades(Cars.FIRST)[0] < 8: return "how far each car is does not add up: this one %.2f, the best %d, the first %s" % [Game.upgrade_share(), MyCars.most(), str(MyCars.upgrades(Cars.FIRST))]
    Game.buy_part("spoiler", 1)
    if not Game.owns("spoiler", 1): return "the slot only this car has cannot be bought"
    if MyCars.take("nothing") != [] or MyCars.take("test") != [] or Game.state.car != "test": return "changing into a car that is not there did something"
    MyCars.take(Cars.FIRST)
    for k in MyCars.ITS: if str(Game.state[k]) != str(mine[k]): return "the first car did not come back as it was: %s was %s and is %s" % [k, str(mine[k]).left(100), str(Game.state[k]).left(100)]
    if Game.state.parked.keys() != ids or int(Game.state.parked.test.fit.spoiler) != 1: return "the other car did not keep what was bought for it"
    # 2. the loads. The trailer stays on; the one free spot takes the load that is worth most for every mile it has left
    var tow := _load(1, "trailer", "", "PHX", 900.0)
    var crate := _load(2, "trunk", "", "ABQ", 300.0)
    var man := _load(3, "seat", "helpless", "PHX", 400.0)      # half as far, and it pays more
    for c in [[[tow, crate, man], [2]], [[crate, _load(3, "seat", "", "DFW", 400.0)], [3]], [[tow, crate], []], [[man], []], [[crate, _load(4, "seat", "armed", "ABQ", 200.0)], [4]]]:
        Game.state.cargo = c[0].map(func(j): return j.duplicate(true))
        Game.state.trip = "DFW" if c[1] == [3] else ""
        var out: Array = MyCars.left_out("test").map(func(j): return int(j.id))
        if out != c[1]: return "with %s on board it says %s would stay behind, not %s" % [str(c[0].map(func(j): return j.id)), str(out), str(c[1])]
        if Game.state.cargo.size() != c[0].size(): return "asking what fits took something off the car"
        var left: Array = MyCars.take("test")
        if left.map(func(j): return int(j.id)) != c[1] or Game.state.cargo.size() != c[0].size() - c[1].size(): return "it left %s behind, not %s" % [str(left.map(func(j): return j.id)), str(c[1])]
        if Game.state.trip != "": return "the trip still leads where the load that stayed behind was going"
        for j in Game.state.cargo: if not Spots.ids().has(j.slot) or Game.slot_job(j.slot).id != j.id: return "%s rides in %s, which this car does not have, or two share it" % [j.name, j.slot]
        var rig := CarRig.new()      # and it shows there
        t.main.current.add_child(rig)
        for j in Game.state.cargo:
            if j.slot == "trailer": continue
            for n in Game.car().spots[1].shows["item" if j.person == "" else j.person]: if not rig.part(n).is_visible_in_tree(): return "%s is on board, but nothing shows it (%s)" % [j.name, n]
        rig.queue_free()
        MyCars.take(Cars.FIRST)
        for j in Game.state.cargo: if j.slot != ("trailer" if int(j.id) == 1 else ("trunk" if j.person == "" else "seat")): return "back in the first car %s rides in the %s" % [j.name, j.slot]
    # 3. a board shows only what the car has room for, in its own words
    Game.state.cargo = []
    Game.state.board = [_load(11, "trunk", "", "PHX", 100.0), _load(12, "seat", "helpless", "PHX", 100.0), _load(13, "trailer", "", "PHX", 100.0)]
    MyCars.take("test")
    if Spots.board().size() != 3 or Game.board_for("seat").size() != 2: return "the front seat takes a crate or a passenger, and its board shows %d" % Game.board_for("seat").size()
    Game.car().spots[1].takes = ["goods"]
    if Spots.board().size() != 2 or Spots.of(Game.state.board[1]) != "" or Game.take_job(12): return "a passenger has a spot in a car with no seat for him"
    for i in range(12):
        Game.refresh_board()
        if Game.state.board.any(func(j): return Spots.of(j) == "" and Boards.who_takes(j) == ""): return "the board of a car without a seat has a passenger on it that no other car of his could take"
    Game.car().spots[1].takes = ["goods", "person"]
    Game.state.board = [_load(11, "trunk", "", "PHX", 100.0)]
    if not Game.take_job(11) or Game.state.cargo[0].slot != "seat" or Spots.title("seat") != "Front seat": return "a crate did not go on the front seat"
    # 4. a smaller tank: a load it could not bring where it is going
    MyCars.take(Cars.FIRST)
    for slot in ["tank"]: Game.state.owned[slot] = [0, 1, 2]; Game.state.fit[slot] = 2
    Cars.of("test").share.tank = 0.2
    Game.state.cargo = [_load(21, "trunk", "", "DFW", 100.0)]
    if not Game.job_reach(Game.state.cargo[0]).ok: return "the first car cannot bring a crate from Flagstaff to Dallas on its biggest tank"
    if MyCars.left_out("test").size() != 1 or MyCars.why_out("test", Game.state.cargo[0]) != "too far": return "it does not say that the other car cannot get there"
    Cars.of("test").share.tank = SHARES.tank
    # 5. why something stays behind, and the colour a car comes in
    Game.state.cargo = [crate, man]
    if MyCars.why_out("test", crate) != "full" or MyCars.why_out("test", man) != "": return "it does not say that a better paid load takes the only spot"
    Game.car()      # (the first one)
    Cars.of("test").spots[1].takes = ["goods"]
    if MyCars.why_out("test", man) != "no spot" or MyCars.why_out("test", crate) != "": return "it does not say that there is no spot for a passenger"
    Game.state.cargo = []
    if MyCars.stock("test").paint != -1 or Game.paint_owned(-1): return "the other car does not come in its own colour, or the first one has it"
    MyCars.take("test")
    Game.state.paint = -1
    if Game.paint().color != "#7a2f2a" or not Game.paint_owned(-1) or String(Game.look().paint) != "#7a2f2a": return "a car's own colour does not show on it"
    Game.state.liveries = ["Taxi", "Stripes"]
    Game.set_livery("Taxi")
    if Game.state.livery != "": return "a livery that does not fit the car went on"
    Game.set_livery("Stripes")
    if Game.state.livery != "Stripes" or GaragePaint.groups("color")[0][1].filter(func(it): return int(it.key) == -1).size() != 1: return "a livery that fits did not go on, or its own colour is not on the paint page"
    if Cars.ready().has("test") or not Cars.ready().has(Cars.FIRST): return "the list for players is %s, with one on it that is not ready, or without the first" % str(Cars.ready())
    print("TRIP cars, swap: each car keeps its own parts, health, gas and paint, the crew takes its gear; the trailer stays on, one free spot takes the load worth most a mile, and it says beforehand what stays behind and why; its own colour and only the liveries that fit")
    return ""

# ---------- on the road with the other car: everything that comes near it goes by its size, and everything on it is where its file says. Each thing is done with both cars, so that a check that
# would pass for any car does not count
func _road() -> String:
    MyCars.add("test")
    var got := {}
    for id in [Cars.FIRST, "test"]:
        MyCars.take(id)
        Game.state.extras_on = []
        var row := {}
        var why: String = await _drive(row)
        if why != "": return "%s: %s" % [id, why]
        got[id] = row
    var a: Dictionary = got[Cars.FIRST]
    var b: Dictionary = got.test
    var A := CarSize.new(Cars.of(Cars.FIRST))
    var B := CarSize.new(Cars.of("test"))
    # who comes close: [what, by how much the two cars differ, by how much they should]
    for q in [["one at its side gets hold of it", a.side - b.side, A.wide - B.wide, 0.06], ["one hangs", a.hang - b.hang, A.wide - B.wide, 0.001], ["one ahead goes under", a.front - b.front, A.long - B.long, 0.06],
            ["a pickup is reached", a.pickup - b.pickup, A.wide - B.wide, 0.021], ["a bike keeps off", a.bike - b.bike, A.wide - B.wide, 0.001], ["the trailer hangs", a.ball - b.ball, A.ball - B.ball, 0.001],
            ["the eye of the driver sits behind", a.eye - b.eye, BACK, 0.002], ["his head is behind", a.head - b.head, BACK, 0.02], ["the wheel is behind", a.rim - b.rim, BACK, 0.002],
            ["the gun is higher", b.gun_y - a.gun_y, UP, 0.01], ["the gun is further out", b.gun_z - a.gun_z, UP, 0.01], ["rounds leave higher", b.muzzle.y - a.muzzle.y, UP, 0.001], ["rounds leave further out", b.muzzle.x - a.muzzle.x, UP, 0.001],
            ["the gunner's eyes are behind", a.gunner - b.gunner, BACK, 0.03], ["a fire bottle burns lower", a.fire.y - b.fire.y, 0.2, 0.001], ["and further in", b.fire.x - a.fire.x, 0.1, 0.001]]:
        if absf(float(q[1]) - float(q[2])) > float(q[3]): return "%s: the two cars differ by %.3f m, their files by %.3f" % [q[0], q[1], q[2]]
    if (a.mirror as Vector3).distance_to(b.mirror) > 0.02: return "its cockpit stands as much further back as its driver does, and yet he has the mirror at %s from his eye, the first one at %s" % [b.mirror, a.mirror]
    if not a.scraped or b.scraped: return "a wreck that reaches 6 cm into the first car's way %s it and %s the narrower one" % ["hits" if a.scraped else "misses", "hits" if b.scraped else "misses"]
    if a.passenger > 0.0 or b.passenger < 0.0: return "the passenger with the gun is on the wrong side (%.2f, %.2f)" % [a.passenger, b.passenger]
    if absf(a.belt * float(SHARES.belt) - b.belt) > 1.01: return "it fires %d rounds before a pause, the first car %d" % [b.belt, a.belt]
    if absf(a.close + 0.0 - 3.3) > 0.01 or absf(b.close - 3.9) > 0.01: return "the close camera stands at %.2f and %.2f" % [a.close, b.close]
    print("TRIP cars, road: %.0f cm shorter and %.0f cm narrower, it is met that much later: zombies, a bike, a pickup, a wreck beside it; its hitch, its people, its gun and its cameras are where its file says" % [(A.long - B.long) * 200.0, (A.wide - B.wide) * 200.0])
    return ""

func _drive(row: Dictionary) -> String:
    var run: Node = await t._stage()
    var rig: CarRig = run.rig
    var car: Dictionary = Game.car()
    if rig.car.id != car.id or run.size.wide != float(car.size.wide): return "the run has another car"
    run.car_x = 1.85
    run.car_tx = 1.85
    await t._frames(20)
    var body: Transform3D = rig.body.global_transform.affine_inverse()
    # ----- everybody in his place, with his hands on what he holds
    row.rim = (body * rig.part("Steering_Wheel").global_position).x
    row.head = (body * (rig.crew.DR.H as Node3D).global_position).x
    row.eye = float(Game.cams()[t._cam_named("cabin")].at[0])
    row.close = float(Game.cams()[1].y)
    for arm in rig.crew.DR.arms:
        var off: float = arm.wrist.distance_to(body * rig.part("Steering_Wheel").global_position)
        if off < 0.08 or off > 0.26 or float(arm.short) > 0.01: return "the driver's hand is %.2f m from the middle of the wheel" % off
    run._swap_seat()
    for i in range(40):
        run.aim = Vector2(0.0, 0.0)
        await t._frames(1)
    body = rig.body.global_transform.affine_inverse()
    var pitch: Vector3 = body * rig.part("Gun_Pitch").global_position
    row.gun_y = pitch.y
    row.gun_z = pitch.z
    row.gunner = (body * run.cam.global_position).x
    row.muzzle = run.guns.muzzle_at(0.0) - Vector3(run.car_x, 0, 0)
    for arm in rig.crew.GN.arms:
        var grip: Vector3 = body * (rig.part("Gun_Pitch").global_transform * Vector3(float(car.gun.grips[0]), float(car.gun.grips[1]), float(arm.s) * float(car.gun.grips[2])))
        if arm.wrist.distance_to(grip) > 0.03: return "the gunner's hand is %.2f m off its grip" % arm.wrist.distance_to(grip)
    # ----- his gun reaches out to the side, and pauses when its belt says so
    var far: Dictionary = t._put(run, false, "R", run.car_x + 6.0, 0.0)
    far.sp = 0.0
    var hp := float(far.hp)
    run.cool = 0.0
    run.heat = 0.0
    var rounds := 0
    var was := float(Game.state.ammo)
    for i in range(400):
        far.x = run.car_x + 6.0
        far.z = 0.0
        far.hp = 1e6
        far.st = "walk"
        run.aim = Vector2(0.0, 0.0)
        run.fire_held = true
        await t._frames(1)
        if run.cool > 0.0: break
    run.fire_held = false
    row.belt = was - float(Game.state.ammo)
    if float(far.hp) >= 1e6: return "the gunner shoots past what stands right beside the car (it had %.0f)" % hp
    run._kill(far, false)
    run._swap_seat()
    run.cool = 1e9
    await t._frames(20)
    # ----- one comes in from the side, one stands in the way
    var z: Dictionary = t._put(run, false, "L", run.car_x - 3.0, 0.0)
    z.sp = 1.5
    z.hp = 1e9
    z.r = 0.35
    row.side = INF
    for i in range(200):
        z.z = 0.0
        if z.st != "walk": break
        row.side = absf(z.x - run.car_x)
        await t._frames(1)
    if z.st != "grab": return "one that walks into its side does not get hold of it (%s)" % z.st
    await t._frames(2)
    row.hang = absf(z.x - run.car_x)
    run._kill(z, false)
    z = t._put(run, false, "F", run.car_x, -30.0)
    for i in range(200):
        if z.st != "walk": break
        await t._frames(1)
    if z.st != "dead": return "one right ahead was not run over (%s)" % z.st
    z = t._put(run, false, "F", run.car_x, -4.5)      # at a crawl, to see how near he gets to the centimetre
    z.r = 0.35
    z.hp = 1e9
    z.sp = 0.0
    row.front = INF
    for i in range(400):
        run.speed = 0.02
        if z.st != "walk": break
        row.front = -float(z.z)
        await t._frames(1)
    if z.st == "walk": return "one right ahead of a car that crawls is never reached (%.2f)" % row.front
    run._kill(z, false)
    # ----- what lies on the road
    row.pickup = 0.0
    for k in range(60):      # how far beside it one is still reached
        var off := 1.0 + k * 0.02
        run.pickups._spawn("gas")
        var it: Dictionary = run.pickups.items[-1]
        it.node.position = Vector3(run.car_x + off, 0.0, -0.5)
        Game.state.gas = 1.0
        await t._frames(1)
        var taken: bool = it.kind == ""
        if not taken:
            it.node.position.z = 99.0
            break
        row.pickup = off
    Game.state.gas = Game.tank_gal()
    row.bike = float(run.raiders.fitted("bike").contact)
    var h: RunHazards = run.hazards
    h.met_with.scrape = 0
    h.met_with.crash = 0
    run.car_x = -1.85
    run.car_tx = -1.85
    run.car_vx = 0.0
    run.bend.flat = true
    var g := h.put({"d": 0.0, "big": true, "kind": "car", "seed": 4001, "look": run.scenery.look_now()}, -60.0, {"row": [2], "barrel": false, "crowd": false})
    var p: Dictionary = g.parts.filter(func(q): return q.big)[0]
    p.x = run.car_x + 0.94 - p.wide.x      # its edge is 0.94 m from the middle of the car
    p.node.position.x = p.x
    for i in range(150):
        run.car_x = -1.85
        run.car_tx = -1.85
        await t._frames(1)
        if p.z + p.near > 8.0: break
    row.scraped = h.met_with.scrape + h.met_with.crash > 0
    h.clear()
    # ----- a fire bottle hits it
    var on_it: Array = rig.get_children()
    run.raiders.throw_bottle(Vector3(run.car_x - 3.0, 1.2, 0.0), Vector3(run.car_x, 1.1, 0.0), {"bottle_fly": 0.1, "bottle": 0.1})
    var burns: Array = []
    for i in range(12):
        await t._frames(1)
        burns = rig.get_children().filter(func(n): return n is FxPuffs and not on_it.has(n))
        if not burns.is_empty(): break
    if burns.is_empty(): return "a fire bottle that hits it does not burn on it"
    row.fire = burns[0].spot
    # ----- through the driver's own eyes
    run.cam_view = t._cam_named("cabin")
    await t._frames(40)
    row.mirror = run.cam.global_transform.affine_inverse() * rig.part("Cabin_Mirror_Glass").global_position
    run.cam_view = 0
    await t._frames(3)
    # ----- with a load on the hitch, and a passenger who shoots
    Game.repair()
    Game.state.cargo = [t._test_job("trailer", "ABQ"), t._test_job("seat", "ABQ").merged({"person": "armed"}, true)]
    Game.pending_run = Game.route(Game.state.at, "ABQ" if Game.state.at != "ABQ" else "FLG")
    t.main.go("run")
    await t._frames(5)
    run = t.main.current
    rig = run.rig
    run.calm = true
    run.raiders.plan.clear()
    run.hazards.clear()
    row.ball = run.trailer.position.z
    if absf(run.trailer.z0 - row.ball - RunTrailer.FROM) > 0.001: return "the sides of the trailer do not begin behind its hitch"
    if not run.armed_seat: return "the passenger with a gun is not on board"
    var side: float = rig.crew.armed_side()
    var prey: Dictionary = t._put(run, false, "R" if side > 0.0 else "L", run.car_x + side * 4.0, -1.0)
    var shot := false
    Game.state.fit.handgun = 0      # (the driver keeps out of it)
    Game.state.ammo = 0.0
    for i in range(240):
        prey.x = run.car_x + side * 4.0
        prey.z = -1.0
        prey.sp = 0.0
        prey.hp = 1e6
        prey.st = "walk"
        await t._frames(1)
        if float(prey.hp) < 1e6: shot = true
        if shot and rig.crew.am >= 1.0: break
    if not shot or rig.crew.am < 1.0: return "the passenger does not shoot out of his own side"
    row.passenger = (rig.body.global_transform.affine_inverse() * rig.part("BackSeat_Armed_Handgun").global_position).z
    # ----- a hit on a place this car does not have lands on the one that stands for it
    Game.state.dmg = {}
    Game.hit(20.0, "side_mid_rear", "L")
    if car.zones.has("dRL") != Game.state.dmg.has("dRL") or not car.zones.has("dRL") and float(Game.state.dmg.get("qL", 0.0)) <= 0.0: return "a hit on the rear door landed on %s" % str(Game.state.dmg)
    # ----- losing it
    run._hurt(1e6, "ram", 0.0)
    await t._frames(5)
    if run.over != "wreck": return "it cannot be wrecked"
    for i in range(200):
        if run.hud.has("done"): break
        await t._frames(1)
    if not run.hud.has("done"): return "after a wreck there is no summary"
    for zone in Game.state.dmg: if not car.zones.has(zone): return "a wreck damaged its %s, which it does not have" % zone
    await t._frames(5)
    Game.state.cash = 99999.0
    var price: float = ceilf(Game.max_health() - float(Game.state.health)) * Game.repair_price()
    Depot.fill("health")
    if float(Game.state.health) != Game.max_health() or absf(99999.0 - float(Game.state.cash) - price) > 1.0: return "putting it right cost %.0f, not %.0f" % [99999.0 - float(Game.state.cash), price]
    if Game.state.dmg.values().any(func(v): return float(v) > 0.0): return "a full repair left it damaged"
    return ""

# ---------- a gun that turns all the way round (a kind that is still to come) leaves no safe side: whoever comes for the gunner then takes either one
func _sides() -> String:
    var run: Node = await t._stage()
    for i in range(20): if run.guns.best_side() < 0.0 or run.guns.covers(run.car_x - 3.0): return "with a gun on one side they come to the other"
    var came := {}
    for k in range(30):      # the raiders' gun truck, until it has been on both
        run = await t._stage()
        run.calm = true
        run.guns.one_side = false
        run._swap_seat()
        var r: Raider = run.raiders.spawn("technical")
        if came.has(r.side): continue
        Game.state.dmg = {}
        for i in range(900):
            Game.state.ammo = 0.0
            for p in r.people: p.hp = 1e6
            await t._frames(1)
            if not Game.state.dmg.is_empty(): break
        if signf(r.x - run.car_x) != r.side or not run.guns.covers(r.x): return "the truck for side %d drives at %.1f" % [int(r.side), r.x - run.car_x]
        var mine := "R" if r.side > 0.0 else "L"
        var hit: Array = Game.state.dmg.keys().filter(func(z): return z.right(1) in ["L", "R"])
        if hit.is_empty() or hit.any(func(z): return z.right(1) != mine): return "a truck on side %s hits %s" % [mine, str(Game.state.dmg.keys())]
        came[r.side] = true
        if came.size() == 2: break
    if came.size() != 2: return "for a gun that turns all the way round the truck only ever came to %s" % str(came.keys())
    print("TRIP cars, sides: for a gun on one side they come to that one, for one that turns all the way round to either")
    return ""

# ---------- the checks the first car has to pass, once more with this one
const AGAIN := ["feel", "parts", "crew", "tabs", "damage", "cargo_care", "rules", "headguns", "cams", "cabin", "hud", "people", "flatbed", "crashes", "run_end", "losing"]      # (parts buys everything there is, and the rest is made for a car that has it)

func _again() -> String:
    MyCars.add("test")
    MyCars.take("test")
    for name in AGAIN:
        t.main.go("garage")
        await t._frames(4)
        var why: String = await t.call("_check_" + name)
        if why != "": return "in the other car, %s: %s" % [name, why]
        if Game.state.car != "test": return "%s changed the car" % name
    print("TRIP cars, again: %s pass in the other car too" % ", ".join(AGAIN))
    return ""

# ---------- a whole job in the other car, bought for and driven like any other, then back into the first one at the depot
func _trip() -> String:
    MyCars.add("test")
    MyCars.take("test")
    Game.state.cash = 5000.0
    Game.state.cargo = []
    Game.refresh_board()
    t.main.go("garage")
    await t._frames(4)
    var g = t.main.current
    if g.rig.car.id != "test": return "the garage shows another car"
    if g.pins.has("trunk") or not g.pins.has("seat") or not g.pins.has("trailer"): return "the garage hangs a placard on a spot this car does not have, or none on one it has"
    g.open_tab("custom")
    await t._frames(3)
    g._open_part("wheels", "spoiler", 1)      # the slot only it has: its page, trying it on, buying it
    await t._frames(4)
    if t._buttons_named("Wing") == 0: return "there is no page for the slot only this car has"
    if not t._press("Buy and fit it"): return "the wing cannot be bought"
    await t._frames(3)
    if Game.fitted("spoiler") != 1: return "the wing was bought, but it is not on the car"
    g._pick("parts")
    await t._frames(3)
    if t._buttons_named("Gun ring") == 0: return "the list of parts does not call the roof by this car's name for it"
    g._pick("")
    g.open_tab("jobs")
    await t._frames(3)
    var how: String = await t._trip()
    if t.error != "": return t.error
    if not how in ["delivered", "lost", "wrecked"]: return "the job ended %s" % how
    Game.save_game()
    var was: Dictionary = Game.state.duplicate(true)
    if not Game.load_game(): return "the save after the trip does not load"
    var why := _differs(was, Game.state)
    if why != "": return "the save after the trip came back changed: " + why
    # and into the first car again, at this depot
    Game.state.cargo = [_load(31, "trunk", "", "PHX" if Game.state.at != "PHX" else "FLG", 200.0)]
    Game.state.cargo[0].slot = "seat"
    var stay: Array = MyCars.take(Cars.FIRST)
    if not stay.is_empty() or Game.state.cargo[0].slot != "trunk": return "the crate did not go into the first car's trunk"
    t.main.go("garage")
    await t._frames(4)
    if t.main.current.rig.car.id != Cars.FIRST or not t.main.current.pins.has("trunk"): return "the garage still shows the other car"
    Game.state.cargo = []
    var run: Node = await t._stage()
    if run.rig.car.id != Cars.FIRST or run.size.wide != 1.0 or run.size.long != 2.9 or Game.slots().has("spoiler"): return "something of the other car stayed"
    print("TRIP cars, trip: a job in a car with two spots, bought for, %s, saved and loaded; then a change at the depot and on in the first car" % how)
    return ""
