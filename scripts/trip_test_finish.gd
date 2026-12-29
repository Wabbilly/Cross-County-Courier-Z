extends RefCounted
# The trip test's check of how the paint shines (note N54, scripts/car_paint.gd): the switch in the paint shop changes that and nothing else, it is saved, an older save shines too,
# matte is the car as it was before there was a switch, everything painted on every car takes part, dents, holes and dirt look the same under every finish, and in a run the paint
# mirrors the country it goes through.
# Run by scripts/trip_test.gd;  --only=finish  runs just this, --only=finish_matte and so on a single one.

# Roughness, metal and shine of the paint and the chrome on Dec 28, 2026, the day before the switch came in, the same on all three cars. Matte has to stay that.
const BEFORE := {"paint": [0.62, 0.12, 0.5], "paintD": [0.62, 0.12, 0.5], "paint2": [0.62, 0.12, 0.5], "stripe": [0.7, 0.0, 0.5], "stripeD": [0.7, 0.0, 0.5], "band": [0.7, 0.0, 0.5], "chrome": [0.32, 0.9, 0.5], "chromeD": [0.34, 0.9, 0.5]}

var t: Node

func _init(test: Node) -> void:
    t = test

func run(one := "") -> String:
    for check in (["_numbers", "_switch", "_saved", "_matte", "_worn", "_shows", "_ahead", "_road"] if one == "" else ["_" + one]):
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call(check)
        Game.state = before
        Game.save_game()
        if error != "": return "the finish: " + error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _ids() -> Array: return Game.CFG.finishes.map(func(f): return String(f.id))

func _numbers() -> String:
    if _ids() != ["matte", "gloss", "high"] or Game.CFG.finishes[0].has("paint"): return "the list is not matte, gloss and high gloss, or matte has a paint of its own"
    if Game.CFG.finish != "gloss": return "a new game does not start with gloss"
    var code := FileAccess.get_file_as_string("res://scripts/car_paint.gdshaderinc")      # a number with a slip in its name would do nothing, and nobody would see it
    var known := []
    for l in code.split("\n"): if l.begins_with("uniform "): known.append(l.get_slice(" ", 2).trim_suffix(";"))
    for f in Game.CFG.finishes.slice(1):
        for part in ["paint", "garage", "road"]:
            for k in f[part]: if not known.has(k): return "%s has a number called %s, which the paint does not know (%s)" % [f.id, k, str(known)]
        var sky := ShaderMaterial.new()
        sky.shader = load("res://scripts/scenery_sky.gdshader")
        for k in ["top", "middle", "low", "under"]: sky.set_shader_parameter(k, Color.GRAY)
        for k in CarPaint.country(sky, f.country): if not known.has(k): return "the country hands on %s, which the paint does not know" % k
    for id in Cars.ids(): if CarShop.picture(id, "card_shine") == null: return "the %s has no card_shine.webp for the shop: tools/menu_art/car_card.tscn -- --car=%s, then import" % [id, id]
    print("TRIP finish: matte, gloss and high gloss; every number of theirs has its place in the paint")
    return ""

# ---------- the switch
func _open() -> Node:      # the third page of the paint shop
    t.main.go("garage", {"tab": "custom"})
    await t._frames(4)
    t.main.current._pick("paint")
    await t._frames(2)
    if not t._press("Finish"): return null
    await t._frames(2)
    return t.main.current

func _switch() -> String:
    for town in ["ABQ", "CHI", "MIA"]:      # at any depot
        Game.state.at = town
        Game.state.finish = "gloss"
        var g := await _open()
        if g == null: return "there is no page for it in the paint shop at %s" % town
        for way in [["High gloss", "high"], ["Matte", "matte"], ["Gloss", "gloss"]]:
            var tiles: Array = t._all_buttons(g, []).filter(func(b): return b.accessibility_name in ["Matte, free", "Gloss, free", "High gloss, free", "Matte, on the car", "Gloss, on the car", "High gloss, on the car"])
            if tiles.size() != 3 or tiles.filter(func(b): return b.accessibility_name.ends_with("on the car") and b.get_meta("on")).size() != 1: return "the page shows %s" % str(tiles.map(func(b): return b.accessibility_name))
            var was: Dictionary = Game.state.duplicate(true)
            if not t._press(way[0] + ","): return "there is no tile %s" % way[0]
            await t._frames(2)
            if g.rig.finish != way[1]: return "a tap on %s shows %s on the car" % [way[0], g.rig.finish]
            if Game.state.finish != way[1]: return "a tap on %s does not put it on" % way[0]
            for k in was:      # and nothing else in the save, not even the cash
                if k != "finish" and str(was[k]) != str(Game.state[k]): return "a tap on %s also changes %s" % [way[0], k]
        # a color and a livery that are only being tried on are not what this page shows
        g.choice["paint"] = 2
        t._press("Finish")
        await t._frames(2)
        if String(g.rig.look.paint) != String(Game.look().paint): return "the page shows another color than the car has"
        if not t._press("Back to the car"): return "there is no way back"
        await t._frames(2)
    print("TRIP finish: the switch is free at every depot, a tap shows it on the car at once and changes nothing else in the save")
    return ""

func _write(state: Dictionary) -> void:
    var w := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
    w.store_string(JSON.stringify(state))
    w.close()

func _saved() -> String:
    for id in _ids():
        Game.set_finish(id)
        Game.state.finish = "gone"
        if not Game.load_game() or Game.state.finish != id: return "%s is not in the save, it comes back as %s" % [id, Game.state.finish]
    Game.set_finish("matte")
    var old: Dictionary = Game.state.duplicate(true)
    for odd in [null, "chrome", 7, ""]:      # a save from before there was a switch, and one with something in it that nobody knows
        if odd == null: old.erase("finish")
        else: old["finish"] = odd
        _write(old)
        if not Game.load_game(): return "a save with %s in it does not load" % str(odd)
        if Game.state.finish != "gloss": return "a save with %s in it does not get the gloss but %s" % [str(odd), Game.state.finish]
        for k in ["cash", "day", "paint", "livery", "owned", "fit", "health"]: if str(old[k]) != str(Game.state[k]) and str(JSON.parse_string(JSON.stringify(old[k]))) != str(Game.state[k]): return "loading such a save changes %s" % k
    Game.set_finish("high")
    Game.new_game(Game.start_town)
    if Game.state.finish != "gloss": return "a new game starts with %s" % Game.state.finish
    # one switch for every car
    Game.set_finish("matte")
    for id in Cars.ids():
        MyCars.add(id)
        MyCars.take(id)
        if Game.state.finish != "matte" or String(Game.look().finish) != "matte": return "the %s has a finish of its own" % id
        if MyCars.ITS.has("finish") or MyCars.stock(id).has("finish"): return "every car keeps a finish of its own"
        for other in Cars.ids(): if String(MyCars.as_if(other, Game.state.parked.get(other, {}), func(): return Game.look().finish)) != "matte": return "the %s is not shown with it while it waits" % other
    print("TRIP finish: it is saved, a new game and every older save have the gloss, and there is one switch for all %d cars" % Cars.ids().size())
    return ""

# The garage is drawn once for nobody while the title is up (scripts/draw_garage.gd), and the switch is in there: whatever he taps, no kind of surface may be new to his phone.
func _ahead() -> String:
    var was := DrawGarage.kept
    var why := ""
    for id in Cars.ready():
        MyCars.add(id)
        MyCars.take(id)
        for f in _ids(): if why == "": why = await _garage(id, f)
    DrawGarage.kept = was
    if why == "": print("TRIP finish: the garage is ready for every finish before it opens")
    return why

func _garage(id: String, f: String) -> String:
    Game.state.finish = f
    DrawGarage.kept = {}
    var g := DrawGarage.new()
    t.main.current.add_child(g)
    var drawn := {}
    for i in range(3000):
        if g.done: break
        if not g.step(true): await t._frames(1)      # (it reads its files in threads)
        for n in g.out: drawn.merge(g._kinds(n))
    var done := g.done
    g.queue_free()
    if not done: return "the garage with the %s in %s is not drawn to the end beforehand" % [id, f]
    for other in _ids():
        var rig := CarRig.new()
        rig.close_up = true
        Game.state.finish = other
        t.main.current.add_child(rig)
        for who in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]: if rig.part(who): rig.part(who).visible = false      # (parked, as scripts/garage.gd has it)
        for n in _parts(rig):
            if not n.is_visible_in_tree(): continue
            for i in range(n.mesh.get_surface_count()):
                var own: Material = n.material_override if n.material_override else n.get_surface_override_material(i)
                var kind := RunWarm.kind_of(own if own else n.mesh.surface_get_material(i), n.mesh, i, 0, n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) + (" bent" if n.skin else "")
                if not drawn.has(kind): return "a phone stops in the garage when the %s goes from %s to %s: %s has a kind of surface that was not drawn beforehand" % [id, f, other, n.name]
        rig.free()
    return ""

# ---------- on the car
func _rig(id: String, near: bool, finish: String, change := {}) -> CarRig:
    var rig := CarRig.new()
    rig.car = Cars.of(id)
    rig.close_up = near
    var its: Dictionary = MyCars.stock(id).merged(change, true)
    MyCars.as_if(id, its, func():
        Game.state.finish = finish
        t.main.current.add_child(rig))
    return rig

func _parts(rig: CarRig) -> Array: return rig.model.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.mesh != null)

func _wear(rig: CarRig, finish: String) -> void:
    rig.look.finish = finish
    CarPaint.wear(rig)

func _values(m: BaseMaterial3D) -> Array:
    return [snappedf(m.roughness, 0.001), snappedf(m.metallic, 0.001), snappedf(m.metallic_specular, 0.001), m.albedo_color, m.albedo_texture, m.cull_mode, m.transparency, m.vertex_color_use_as_albedo, m.detail_enabled, m.detail_mask, m.shading_mode, m.emission_enabled, m.normal_enabled]

# Matte is the car's own materials: what every surface has on, and what those are like, before, and after the other two were on.
func _matte() -> String:
    var looked := 0
    for id in Cars.ids():
        for near in [false, true]:
            var rig := _rig(id, near, "matte")
            var where: String = "%s, %s" % [id, "garage" if near else "road"]
            var now := func() -> Dictionary:
                var out := {}
                for n in _parts(rig): for i in range(n.mesh.get_surface_count()):
                    var m: Material = n.get_active_material(i)
                    out["%s %d" % [rig.get_path_to(n), i]] = [n.get_surface_override_material(i), m, _values(m) if m is BaseMaterial3D else []]
                return out
            var first: Dictionary = now.call()
            for k in first:
                var m = first[k][1]
                if not m is BaseMaterial3D: return "%s: matte paints %s with a shader" % [where, k]
                if BEFORE.has(m.resource_name) and str(first[k][2].slice(0, 3)) != str(BEFORE[m.resource_name]): return "%s: the matte %s of %s is %s, it was %s" % [where, m.resource_name, k, str(first[k][2].slice(0, 3)), str(BEFORE[m.resource_name])]
                if not near and first[k][0] != null: return "%s: matte puts a material of its own on %s" % [where, k]
                if near and first[k][0] != null and not first[k][0].detail_enabled: return "%s: matte puts something else than the dirt on %s" % [where, k]
                looked += 1
            for f in ["gloss", "high", "gloss", "matte"]: _wear(rig, f)
            if not rig.glossy.is_empty() or not rig.matte.is_empty(): return "%s: something of the gloss is left on a matte car" % where
            var after: Dictionary = now.call()
            for k in first:
                if first[k][0] != after[k][0]: return "%s: %s does not get its own material back" % [where, k]
                if str(first[k][2]) != str(after[k][2]): return "%s: the gloss has changed the car's own material of %s" % [where, k]
            rig.free()
    print("TRIP finish: matte is what every car looked like before there was a switch, before and after the other two were on (%d surfaces)" % looked)
    return ""

# All that is painted shines, and what is not painted is left alone but for chrome, glass and the like.
func _worn() -> String:
    var looked := 0
    var in_hood := []
    for id in Cars.ids():
        var car: Dictionary = Cars.of(id)
        for near in [false, true]:
            var top: int = Game.CFG.slots.engine.parts.size() - 1
            var rig := _rig(id, near, "matte", {"fit": MyCars.stock(id).fit.merged({"engine": top}, true)})
            var own := {}
            for n in _parts(rig): for i in range(n.mesh.get_surface_count()): own[[n, i]] = n.get_active_material(i)
            for f in ["gloss", "high"]:
                _wear(rig, f)
                var how := CarPaint.of(f)
                var where: String = "%s, %s, %s" % [id, "garage" if near else "road", f]
                var painted := CarWear.painted(rig) + CarRig.STRIPE_MATS
                for k in own:
                    var src: BaseMaterial3D = own[k]
                    var m: Material = k[0].get_active_material(k[1])
                    var livery: bool = String(k[0].name).begins_with("Livery_") and not src.emission_enabled and src.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not src.vertex_color_use_as_albedo
                    if painted.has(src.resource_name) or livery:
                        if not m is ShaderMaterial: return "%s: %s is painted and does not shine" % [where, k[0].name]
                        if m.shader != CarPaint.shader(near, src.cull_mode == BaseMaterial3D.CULL_DISABLED): return "%s: %s wears the paint for somewhere else" % [where, k[0].name]
                        if m.get_shader_parameter("color") != src.albedo_color: return "%s: %s changes its color with the finish" % [where, k[0].name]
                        if m.get_shader_parameter("map") != src.albedo_texture: return "%s: %s loses its chips and streaks" % [where, k[0].name]
                        if (float(m.get_shader_parameter("striped")) == 1.0) != src.vertex_color_use_as_albedo: return "%s: %s loses its stripes" % [where, k[0].name]
                        if src.albedo_texture and m.get_shader_parameter("dust_map") == null: return "%s: %s has no dust low on it" % [where, k[0].name]
                    elif how.mats.has(src.resource_name):
                        if absf(m.roughness - float(how.mats[src.resource_name][0])) > 0.001 or m.roughness >= src.roughness: return "%s: %s is not smoother" % [where, k[0].name]
                        var a := _values(m)
                        var b := _values(src)
                        a[0] = b[0]
                        if str(a) != str(b): return "%s: more than how smooth it is changes on %s" % [where, k[0].name]
                    elif m != src: return "%s: %s is not painted and changes with the finish" % [where, k[0].name]
                    looked += 1
                var mirrors := rig.glossy.any(func(p): return p[1].get_shader_parameter("block") != null)
                if f == "high" and mirrors: in_hood.append(id)
                if f == "gloss" and mirrors: return "%s: the engine shows in the hood of the mild gloss" % where
            # another color, another livery and another engine while it is on
            for l in [""] + car.liveries + car.comes.map(func(q): return String(q.id)):
                for p in [0, 2, 7]:
                    rig.apply(rig.look.merged({"livery": Game.livery_look(l)[0], "stripe": Game.livery_look(l)[1], "paint": Game.CFG.paints[p].color, "engine": 1 + (p + 1) % 4}, true))
                    for q in rig.glossy: if q[1].get_shader_parameter("color") != q[0].albedo_color or (float(q[1].get_shader_parameter("striped")) == 1.0) != q[0].vertex_color_use_as_albedo: return "%s: a new color or livery (%s) does not show on the gloss" % [id, l]
            rig.free()
    for id in ["muscle", "pickup"]: if not in_hood.has(id): return "the engine of the %s does not show in its hood in high gloss" % id
    print("TRIP finish: on all %d cars everything painted shines, stripes and liveries too, and nothing else changes but chrome, glass and the like (%d surfaces)" % [Cars.ids().size(), looked])
    return ""

# Dents, holes, scrapes, missing parts, soot and dirt: the same under every finish, and dirt takes the shine away.
func _shows() -> String:
    var hurt := {"health": 0.0, "dmg": {}, "glass": {}, "holed": true}
    for id in Cars.ids():
        var car: Dictionary = Cars.of(id)
        var k := 0
        for z in car.zones:
            hurt.dmg[z] = [0.2, 0.7, 1.0][k % 3]
            k += 1
        for g in car.panes: hurt.glass[g] = [0.6, 1.0][k % 2]
        for near in [false, true]:
            var seen := {}
            for f in _ids():
                var rig := _rig(id, near, f)
                var clean := rig.glossy.map(func(p): return float(p[1].get_shader_parameter("filth")))
                if clean.any(func(v): return v != 0.0): return "a whole %s has lost its shine in %s" % [id, f]
                var its := hurt.duplicate(true)
                its.health = MyCars.stock(id).health * 0.3
                var got := []
                MyCars.as_if(id, MyCars.stock(id).merged(its, true), func():
                    rig.show_damage(null)
                    for n in _parts(rig): got.append([n.name, n.is_visible_in_tree(), n.mesh.get_surface_count(), n.mesh.get_aabb(), n.transform])
                    got.append(rig.dirt)
                    if f == "matte": return
                    for p in rig.glossy:
                        if absf(float(p[1].get_shader_parameter("filth")) - CarWear.dirt()) > 0.001 or CarWear.dirt() < 0.9: got.append("the paint shines as if it were clean")
                        if p[1].get_shader_parameter("color") != p[0].albedo_color: got.append("the soot does not show")
                        if near and p[1].get_shader_parameter("grime_mask") != rig.dirt_mask: got.append("the dirt does not lie on it"))
                if near and rig.dirt <= 0.5: return "a badly beaten %s is not dirty" % id
                seen[f] = str(got)
                var why := got.filter(func(q): return q is String)
                if not why.is_empty(): return "%s, %s: %s" % [id, f, why[0]]
                MyCars.as_if(id, MyCars.stock(id), func(): rig.show_damage(null))      # repaired
                if rig.glossy.any(func(p): return float(p[1].get_shader_parameter("filth")) != 0.0): return "after a repair the %s does not shine again" % id
                rig.free()
            for f in _ids(): if seen[f] != seen.matte: return "the damage of a %s %s looks different in %s" % [id, "in the garage" if near else "on the road", f]
    print("TRIP finish: dents, scrapes, holes, torn parts, soot and dirt are the same under every finish, and dirt takes the shine away")
    return ""

# ---------- in a run
func _start(from: String, to: String) -> Node:
    Game.state.at = from
    Game.state.cargo = []
    Game.state.gas = Game.tank_gal()
    Game.pending_run = Game.route(from, to)
    t.main.go("run")
    var r: Node = t.main.current
    r.calm = true
    r.raiders.plan.clear()
    for x in [r.race, r.roadblock, r.packs]: x.at_miles = -1.0
    await t._frames(6)
    return r

func _of(r: Node, k: String) -> Variant: return r.rig.glossy[0][1].get_shader_parameter(k)

func _road() -> String:
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()
    Game.state.health = Game.max_health()
    Game.state.dmg = {}
    var skies := {}
    for f in ["gloss", "high"]:
        Game.state.finish = f
        var K: Dictionary = CarPaint.of(f)
        for way in [["PHX", "TUS"], ["GJT", "DEN"], ["HOU", "MSY"]]:
            var r := await _start(way[0], way[1])
            if r.rig.finish != f: return "a run is driven in %s, not in %s" % [r.rig.finish, f]
            for part in [0.3, 0.8]:
                r.prog = r.miles * part
                for p in [r.scenery, r.signs, r.ramps, r.depots, r.exits]: p.jump()
                await t._frames(4)
                var want := CarPaint.country(r.scenery.sky, K.country)
                for p in r.rig.glossy: for k in want: if p[1].get_shader_parameter(k) != want[k]: return "%s to %s: the paint does not mirror the country it is in (%s)" % [way[0], way[1], k]
                skies[str(want.sky_low) + str(want.land)] = true
            # every camera, both seats, and the exit's camera
            for i in range(Game.cams().size()):
                r.cam_view = i
                await t._frames(3)
                var full := float(CarPaint.value(K.road.bands).w)
                var inside: bool = Game.cams()[i].get("on_car", "") == "cabin"
                if absf(float(_of(r, "bands").w) - full * (float(K.country.inside) if inside else 1.0)) > 0.001: return "seen from the %s camera the paint mirrors %.2f" % [Game.cams()[i].name, float(_of(r, "bands").w)]
                if inside:
                    r.takeover = func(_c: Camera3D, _k: float): pass
                    await t._frames(2)
                    if absf(float(_of(r, "bands").w) - full) > 0.001: return "the exit's camera sees the paint as the driver does"
                    r.takeover = Callable()
                    r._swap_seat()
                    await t._frames(60)
                    if r.view > 0.99 and absf(float(_of(r, "bands").w) - full) > 0.01: return "from the gunner's seat the paint mirrors what the driver sees"
                    r._swap_seat()
                    await t._frames(60)
            r.cam_view = 0
            # a hit
            Game.state.health = Game.max_health() * 0.5
            r.rig.show_damage(r)
            if absf(float(_of(r, "filth")) - CarWear.dirt()) > 0.001 or CarWear.dirt() <= 0.0: return "a hit in a run does not take the shine away"
            Game.state.health = Game.max_health()
            var late := RunWarm.missing(r)
            if not late.is_empty(): return "the paint is not ready when the run starts: %s" % str(late.slice(0, 3))
            for m in CarPaint.close_by(r.rig): if not RunWarm.kinds.has(str(m.shader.get_rid().get_id())): return "the paint of the screen after a run is not ready when the run starts"
    if skies.size() < 5: return "the paint mirrors the same in all countries (%d)" % skies.size()
    # the title wears it too, and mirrors its evening
    t.main.go("title")
    await t._frames(6)
    var road: Node = null
    for n in t.main.current.find_children("*", "", true, false): if n.get("rig") is CarRig and n.get("scenery") != null: road = n
    if road == null: return "there is no car behind the title"
    if road.rig.finish != Game.state.finish or _of(road, "sky_low") != CarPaint.country(road.scenery.sky, CarPaint.of(Game.state.finish).country).sky_low: return "the car behind the title does not wear the finish, or mirrors another hour"
    print("TRIP finish: in a run the paint mirrors the country (%d skies seen), less of it from the driver's seat, is ready when the run starts, and the car behind the title wears it too" % skies.size())
    return ""
