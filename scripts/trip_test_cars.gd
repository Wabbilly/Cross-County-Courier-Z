extends RefCounted
# The trip test's checks of the cars themselves (note N58): every car's file against its model, and that a car which is nothing like the first one drives as well.
#   -- --trip-test --only=cars      or one of them:  --only=cars_file

var t: Node

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    for check in ["file"]:
        if one != "" and one != check: continue
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call("_" + check)
        Game.state = before
        if error != "": return "cars, %s: %s" % [check, error]
    t.main.go("garage")
    await t._frames(3)
    return ""

# ---------- a file says nothing that is not so: every part it names is in the model, every place is on the car, and nothing is left out
const STYLES := ["had", "extras", "instead"]      # what a car may do without, or with less of than the first one
const GUNS := ["side"]      # the kinds of gun there is code for (RunGuns._main_gun)

func _file() -> String:
    var first: Dictionary = Cars.of(Cars.FIRST)
    var parts := 0
    for id in Cars.ids():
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
        if a[k] is Dictionary and b[k] is Dictionary:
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
    for n in P.put.keys() + P.roof_signs.parts + [car.engine.bay, car.engine.lid]: if rig.part(n) == null: return "there is no part %s" % n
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
        for what in def.get("on", []): if what != "livery" and not Game.CFG.slots.has(what): return "zone %s carries \"%s\", which is no slot" % [z, what]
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
    for id in ["Body_Shell", "Roof", "Front_Stock", "Bumper_Rear"]:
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
    for g in Game.CFG.groups: for slot in g.slots: if not car.garage.views.has(slot) and not car.garage.views.has(g.id): return "the garage has no camera for the %s page" % slot
    for spot in car.spots: if spot.has("opens") and not car.garage.views.has(spot.id): return "the garage does not look into the %s" % spot.id
    if car.gun.tip.size() != Game.CFG.slots.gun.parts.size() + 1 or car.gun.hot.size() != car.gun.tip.size(): return "the machine guns' muzzles are not given for every tier"
    if car.headgun.tip.size() != Game.CFG.slots.headgun.parts.size(): return "the headlight guns' muzzles are not given for every tier"
    # ----- its size
    var S := CarSize.new(car)
    if not GUNS.has(car.gun.kind): return "nobody can play a gun of the kind \"%s\"" % car.gun.kind
    var body := AABB()
    for id in ["Body_Shell", "Front_Stock", "Bumper_Rear"]:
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
    if absf(float(car.size.pipes.x)) > S.long + 0.2 or float(car.size.pipes.x) > 0.0: return "its tailpipes end at %s" % car.size.pipes
    if absf(float(car.size.trunk[2])) > S.long - 0.4 or float(car.size.trunk[1]) < 0.6: return "a raider who jumps on lies at %s, and that is not on the car" % [car.size.trunk]
    var names: Array = Game.CFG.run.cams.map(func(c): return c.name)
    for n in car.cams: if not names.has(n): return "it has something to say about a camera called %s, and there is none" % n
    for c in Cars.cams(car):
        if c.has("on_car") and (not c.has("at") or not box.has_point(Vector3(c.at[0], c.at[1], c.at[2]))): return "the %s camera sits beside the car, or nowhere" % c.name
    var saved: Array = Cars.of(Cars.FIRST).gunner.views.map(func(v): return v.id)      # (the save remembers a view by its number, whichever car it was picked in)
    if car.gunner.views.map(func(v): return v.id) != saved: return "the gunner's views are not the first car's, in its order"
    for who in ["driver", "armed"]:
        var hand: Array = car.crew[who].window
        if absf(float(hand[2])) < box.end.z - 0.45 or absf(float(hand[0])) > 2.0: return "the %s holds his handgun out at %s, and that is not out of a window" % [who, hand]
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
