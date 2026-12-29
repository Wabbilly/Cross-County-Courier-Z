class_name CarRig
extends Node3D
# A car from the Dev Tool garage, exported with every part as a named node and optimized for phones
# (see tools/car_pipeline). Car space: x forward, y up, z toward the passenger side (metres).
# The rig turns the model to face -Z, shows the parts that match a "look" and moves the hinged parts.
# Which car it is, and every number and list that is about that car, is in its file (scripts/cars). What is here holds for every car: how parts are named, shown and moved.

const FUEL := ["Fuel_Stock", "Fuel_BigTank", "Fuel_Cell"]
const ALWAYS_OFF := ["Flash_", "Crack_", "Holes_"]
const PAINT_MATS := ["paint", "paintD"]
const STRIPE_MATS := ["stripe", "stripeD"]

# Which camera draws what, as render layers. Everything on the car is on CAR; what can be seen from the bumper camera is also on NOSE, and
# what the driver sees from his seat on CABIN. A camera's cull mask picks one of them, so no view pays for what it cannot see.
const ON_CAR := 2
const ON_NOSE := 4
const ON_CABIN := 8
const ON_EYE := 16         # not the car: raiders that the driver sees but his mirror shows as something simpler, which is on the mirror's own layer (RunCabin._thin_out)
const ON_MIRROR := 32
const ON_SHOULDER := 64    # the gunner's two views (RunGunView)
const ON_SEAT := 128
const ON_CROSS := 256      # what the driver never sees from his seat, but the camera does when it goes across the cabin to the gun
const LOOSE := ["Cabin_Glass_", "Cabin_Crack_", "Cabin_Shards_", "Cabin_Holes_", "Cabin_Louvres"]      # what the glass, the shutters and the wear show from the driver's seat: run_cabin.gd says which, nothing else does
const SEEN := {"": 1 | ON_CAR, "nose": 1 | ON_NOSE, "cabin": 1 | ON_CABIN | ON_EYE, "cross": 1 | ON_CABIN | ON_EYE | ON_CROSS, "shoulder": 1 | ON_SHOULDER, "seat": 1 | ON_SEAT}      # view -> cull mask (1 is the world)
const DENTS := [3, 7]                 # pushes per panel when dented / ripped
const DENT_DEPTH := [1.0, 2.1]

static var models := {}  # car -> its model, kept for the session: the garage, the next run and the screen after it all want it

var car: Dictionary      # its file (scripts/cars). Set it before the rig is added to show another car than the one you drive
var model: Node3D
var body: Node3D
var by_name := {}        # name -> Array of nodes (a few names repeat, such as the two roof gas cans)
var mats := {}           # material name -> material
var look := {}
var base_y := {}
var bay_open := false
var rest := {}           # name -> the transform the node was exported with
var getting_ready := false
var to_wear: Array = []  # ready_wear(): zones still to look at, and meshes still to make
var shown_dmg := {}      # zone -> state currently drawn
var mesh0 := {}          # node -> its undamaged mesh
var dent_cache := {}     # "node id:level" -> dented mesh
var close_up := false    # set before it is added: the garage and the screens after a run, where damage is seen from a few steps away (scripts/car_wear.gd)
var whole := []          # zones drawn as if nothing had hit them: the panel that carries a part which is only being tried on
var bolting := []        # torn parts on their way back: [{node, to, off, at}] (bolt_on)
var bolt_time := 0.0
var landing := []        # the zones they belong to: what is behind a panel shows until it is on again
var dirt := -1.0         # how much of it is on the car (CarWear.soil), and the picture that says so to every material
var dirt_mask: ImageTexture
var finish := ""         # how its paint shines now (CarPaint.wear), all that is painted as [its own material, the glossy one], and what it had on: [node, surface, material]
var glossy: Array = []
var matte: Array = []
var mirrors := {}        # the engines whose hood mirrors them
var country: Array = []  # in a run: the sky and the seat its paint was last told of
var smoke: CPUParticles3D
var lids := {}           # what open_part() has moved: id -> {"open": asked to be, "k": how far it is (1 = open), "from": where this move began, "t": seconds into it, "going"}
var dome: SpotLight3D    # the cabin light that comes on with the back door
# headlight guns: set nose_out and they run out or back in by themselves; nose_k is how far they are (1 = out, ready to fire)
var rocket_out := false:
    set(v):
        rocket_out = v
        if has_meta("rockets"): get_meta("rockets").out = v
var nose_out := false
var nose_k := 0.0
var nose_seen := true           # false while the camera is behind the car: the car hides them, so they are not drawn
var nose_kick := {"L": 0.0, "R": 0.0}
var nose_lit := {"L": 0.0, "R": 0.0}
var nose_glow: MeshInstance3D      # their light on the road: from behind, the car hides the flashes themselves
var nose_shut := {}             # side -> where the slide sits when shut; flash -> its place along the car
var crew: CrewRig           # the people in the car: poses, hands, handguns (scripts/crew_rig.gd)

# The model of a car, read once and kept. main.gd asks for the one you drive as the game opens, so the garage and the title find it ready.
static func model_of(car_: Dictionary) -> PackedScene:
    if not models.has(car_.id): models[car_.id] = load(String(car_.model))
    return models[car_.id]

func _ready() -> void:
    if car.is_empty(): car = Game.car()
    model = model_of(car).instantiate()
    model.rotation.y = PI / 2.0
    add_child(model)
    _index(model)
    body = part("Body")
    var gh := part("Gunner_Handgun")      # it was exported inside the gunner's arms, which hide in the gunner view; it must not hide with them
    if gh and body:
        gh.reparent(body)
    _crew_colours(model)
    for id in mats: if String(id).begins_with("flat_lit") or id in ["flat", "flat_2s", "band"]: mats[id].vertex_color_is_srgb = true      # (a car whose plain surfaces are one material keeps its colours the way the crew's are kept)
    _layers(model, [])
    for id in car.parts.put:
        if part(id): part(id).position = car.parts.put[id]
    if close_up: CarWear.dress(self)
    crew = CrewPartner.new() if String(car.gun.kind) == "partner" else CrewRig.new()
    if not crew.setup(self, part):
        push_warning("the car model has no crew rig; the crew will not be animated")
    apply()

# The two leads' vertex colours are stored sRGB-encoded (tools/car_pipeline/optimize_car.py, crew_flat). The Compatibility
# renderer shows them as stored; this flag makes the Mobile and Forward+ renderers read them the same way.
func _crew_colours(n: Node) -> void:
    if n is MeshInstance3D and String(n.name).begins_with("Crew_") and n.mesh != null:
        for s in range(n.mesh.get_surface_count()):
            var m := n.mesh.surface_get_material(s) as BaseMaterial3D
            if m != null and m.resource_name == "crew_flat":
                m.vertex_color_is_srgb = true
    for c in n.get_children():
        _crew_colours(c)

func _layers(n: Node, path: Array) -> void:
    path = path + [String(n.name)]
    if n is VisualInstance3D:
        var P: Dictionary = car.parts
        n.layers = ON_CAR
        if path.any(func(id): return P.nose.any(func(p): return id.begins_with(p))): n.layers |= ON_NOSE
        if path.any(func(id): return id.begins_with("Cabin_")): n.layers = ON_CABIN      # the cockpit: nobody else ever draws it
        elif not path.any(func(id): return P.cabin_hides.any(func(p): return id.begins_with(p))): n.layers |= ON_CABIN
        if path.any(func(id): return P.cross.any(func(p): return id.begins_with(p))): n.layers |= ON_CROSS
        for id in P.gun_hides:
            if not path.any(func(q): return (String(q).begins_with("Cabin_") and not (id == "seat" and String(q) == "Cabin_Detail")) or (P.far_side + P.gun_hides[id]).any(func(p): return String(q).begins_with(p))): n.layers |= ON_SHOULDER if id == "shoulder" else ON_SEAT
    if String(n.name).begins_with("Cabin_"): n.visible = not close_up or not LOOSE.any(func(p): return String(n.name).begins_with(p))      # (exported hidden; in the garage it is seen through the windows, without what only shows from the driver's seat)
    for c in n.get_children():
        _layers(c, path)

func _process(dt: float) -> void:
    crew.has_driver_gun = bool(look.get("driver_handgun", false))
    crew.has_gloves = bool(look.get("gloves", false))
    crew.has_shades = bool(look.get("shades", false))
    crew.update(dt)
    _nose(dt)
    if not lids.is_empty(): _swing(dt)
    if not bolting.is_empty(): _bolt(dt)

func _index(n: Node) -> void:
    var id := String(n.name)
    # Godot adds a number to a repeated sibling name (GasCan_Jerry2): file it under the plain name too
    var plain := id.rstrip("0123456789") if (id.begins_with("GasCan_") or id.begins_with("Holes_L")) else id
    if id.begins_with("Holes_L"):
        plain = id.substr(0, 8)
    for key in ([id] if plain == id else [id, plain]):
        if not by_name.has(key):
            by_name[key] = []
        by_name[key].append(n)
    if n is MeshInstance3D and n.mesh:
        var casts := false
        for pre in car.parts.shadows:
            if id == pre or (pre.ends_with("_") and id.begins_with(pre)) or (pre.ends_with("T") and id.begins_with(pre)):
                casts = true
        n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        for i in range(n.mesh.get_surface_count()):
            var m: Material = n.mesh.surface_get_material(i)
            if m and m.resource_name != "" and not mats.has(m.resource_name):
                mats[m.resource_name] = m
    for c in n.get_children():
        _index(c)

# Where a part stands in the car (car space, from its Body), with all it hangs on counted in: a car may have its whole cockpit further back in the model.
func stands(n: Node) -> Transform3D:
    var at := Transform3D.IDENTITY
    while n is Node3D and n != body and n != model:
        at = (n as Node3D).transform * at
        n = n.get_parent()
    return at

func part(id: String) -> Node3D:
    var l: Array = by_name.get(id, [])
    return l[0] if not l.is_empty() else null

func all(id: String) -> Array:
    return by_name.get(id, [])

# A point given in car space, in world space.
func at(p: Vector3) -> Vector3:
    return model.to_global(p)

static func tier_name(t: int) -> String:
    return "Stock" if t <= 0 else "T%d" % t

# Show the parts that match a look (Game.look() by default): armor per slot, engine, tank, rims,
# stance, paint, livery and what is riding in its cargo spots.
func apply(new_look: Dictionary = {}) -> void:
    look = Game.look() if new_look.is_empty() else new_look
    finish_bolts()
    var livery := "Livery_" + String(look.get("livery", ""))
    var aboard := {}      # part of the model that lies in a cargo spot -> is it what is on board
    for spot in car.spots:
        for id in spot.get("parts", []): aboard[id] = false
        for id in spot.get("shows", {}).get(look.get("load", {}).get(spot.id, ""), []): aboard[id] = true
    for id in by_name:
        var show := -1
        for pre in car.parts.tiers:
            if id.begins_with(pre):
                var want: String = pre + tier_name(int(look.get(car.parts.tiers[pre], 0)))
                show = 1 if (id == want or id.begins_with(want + "_")) else 0
        if id.begins_with("Win_T"):
            show = 1 if id.begins_with("Win_T%d_" % int(look.get("win", 0))) else 0
        elif id.begins_with("Engine_T"):
            show = 1 if id == "Engine_T%d" % int(look.get("engine", 1)) else 0
        elif id.begins_with("EngineTop_T"):      # (what stands up through the hood, where the model has it apart from the engine: it stays when the hood is gone)
            show = 1 if id == "EngineTop_T%d" % int(look.get("engine", 1)) else 0
        elif id.begins_with("Hood_T"):
            show = 1 if id == "Hood_T%d" % int(look.get("engine", 1)) else 0
        elif id.begins_with("Fuel_"):
            var f: String = FUEL[clampi(int(look.get("fuel", 0)), 0, 2)]
            show = 1 if (id == f or id.begins_with(f + "_")) else 0
        elif id.begins_with("Rim") and id.length() > 4 and id[4] == "_":
            show = 1 if id.begins_with("Rim%d_" % int(look.get("rim", 1))) else 0
        elif id.begins_with("Gun_T"):
            show = 1 if id == "Gun_T%d" % mg_tier() or id == "Gun_T%d_Cover" % mg_tier() else 0
        elif id in ["HeadlightGun_L", "HeadlightGun_R"]:
            show = 1 if int(look.get("headgun", 0)) > 0 else 0
        elif id.begins_with("HeadlightGun_T"):
            show = 1 if id.begins_with("HeadlightGun_T%d_" % int(look.get("headgun", 0))) else 0
        elif id.begins_with("Livery_"):
            show = 1 if (id == livery or id.begins_with(livery + "_")) else 0
        elif id.begins_with("Stripes_"):
            show = 1 if livery == "Livery_Stripes" else 0
        elif aboard.has(id):
            show = 1 if aboard[id] else 0
        elif id == "Driver_Handgun":
            show = 1 if look.get("driver_handgun", false) else 0
        elif id == "Gunner_Handgun":
            show = 0      # the crew rig brings it out when the machine gun is dry
        else:
            for pre in ALWAYS_OFF:
                if id.begins_with(pre):
                    show = 0
        if show >= 0:
            for n in by_name[id]:
                if n is Node3D:
                    n.visible = show == 1
    var hot := part("FX_BarrelGlow")
    if hot:
        var how: Array = car.gun.hot[mg_tier()]
        hot.position.x = how[0]
        hot.scale = Vector3(mg_reach() / float(car.gun.tip[2]), how[1], how[1])
    if part("Flash_Gun"): part("Flash_Gun").position.x = mg_reach() + float(car.gun.flash)
    var rk := RocketRig.fit(self, look)
    if rk: rk.out = rocket_out
    CarExtras.fit(self, look.get("extras", []))      # what only one region sells (scripts/car_extras.gd)
    _paint(Color(String(look.get("paint", Game.CFG.paints[0].color))))
    _stance(int(look.get("stance", 1)), int(look.get("roof", 0)))
    engine_bay(bay_open)
    shown_dmg = {}
    show_damage(null)

# What only some cars have, by lists in their file ("parts" and "under"): a nose that comes in two kinds, a part that is there as soon as anything is in a slot, and what shows behind a panel that is gone.
func _own_parts() -> void:
    var P: Dictionary = car.parts
    if P.has("noses"):
        for id in by_name:
            if not String(id).ends_with(P.noses) and not by_name.has(String(id) + String(P.noses)): continue
            if _other_nose(id) or not P.tiers.keys().any(func(pre): return String(id).begins_with(pre)):      # (which front end shows is settled before)
                for n in by_name[id]: n.visible = not _other_nose(id)
    for id in P.get("with", {}):
        for n in all(id): n.visible = int(look.get(P["with"][id], 0)) > 0 and (n.visible or not P.under.has(id))

# A part of the nose it does not wear now? X_Pop is the pop-up headlights' version of X ("noses" in the car's file).
func _other_nose(id: String) -> bool:
    var tail: String = car.parts.get("noses", "")
    if tail == "": return false
    var pop: bool = int(look.get("nose", 0)) == 1
    return not pop if id.ends_with(tail) else pop and by_name.has(id + tail)

func mg_tier() -> int: return clampi(int(look.get("gun", 1)), 1, 4)
func mg_reach() -> float: return float(car.gun.tip[mg_tier()])

# Testing: take the roof and the glass off so the crew can be seen (the Dev Tool's Cutaway).
func cutaway() -> void:
    for id in by_name:
        if id == "Roof" or id.begins_with("Glass_") or id.begins_with("Roof_T") or id.begins_with("Win_T") or id == "Headliner":
            for n in by_name[id]:
                if n is Node3D: n.visible = false

func _paint(c: Color) -> void:
    var soot := func(q: Color) -> Color: return q.lerp(Color(0.05, 0.05, 0.05), float(Game.CFG.damage.soot[Game.wear()]))      # battle wear: soot over the paint
    c = soot.call(c)
    for id in car.parts.coats: if mats.has(id): mats[id].albedo_color = soot.call(Color(String(car.parts.coats[id])))
    var bands: Dictionary = car.parts.bands
    if not bands.is_empty() and mats.has(bands.mat):      # stripes that are part of the panels: without them those rows are painted like the rest
        var on: bool = String(look.get("livery", "")) == String(bands.livery)
        mats[bands.mat].vertex_color_use_as_albedo = on
        mats[bands.mat].albedo_color = soot.call(Color.WHITE) if on else c
    for id in PAINT_MATS:
        if mats.has(id):
            mats[id].albedo_color = c
    if close_up: CarWear.soil(self)
    var stripe := Color("e9e8e3") if c.get_luminance() < 0.12 else Color("101112")
    if String(look.get("stripe", "")) != "": stripe = Color(String(look.stripe))      # a livery with its own colour
    for id in STRIPE_MATS:
        if mats.has(id):
            mats[id].albedo_color = stripe
    CarPaint.wear(self)

func _stance(s: int, roof_tier: int) -> void:
    var st := stand(s)      # radius, width, how much higher the body sits
    if body:
        body.position.y = st.z
    for id in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
        var w := part(id)
        if w:
            if not base_y.has(id):
                base_y[id] = w.position.y
            var rear: bool = id.begins_with("Wheel_R")
            st = stand(s, rear)
            var stock := stand(1, rear)
            var k: float = st.x / stock.x
            w.scale = Vector3(k, k, st.y / stock.y)
            w.position.y = st.x
    for id in ["Axle_F", "Axle_R"]: if part(id): part(id).position.y = st.x      # (on a car that shows them)
    for id in car.parts.roof_signs.parts:      # roof signs sit on top of whatever roof armor is fitted
        var n := part(id)
        if n:
            n.position.y = float(car.parts.roof_signs.lift[clampi(roof_tier, 0, 4)])

# How the car stands in this stance (CFG.stances): its wheels' radius and width, and how much higher or lower the body sits.
func stand(s: int, rear := false) -> Vector3:
    var row: Array = car.parts.stand[clampi(s, 0, car.parts.stand.size() - 1)]
    var i := 3 if rear and row.size() > 4 else 0      # (a car whose rear wheels are of another size says so in two more numbers)
    return Vector3(row[i], row[i + 1], row[2])

# The engine and its bay are hidden while the hood is shut: nothing can see them, so the phone skips drawing them.
# The two big engines stand up through a hole in their hood (the shaker and the blower), so those stay.
func engine_bay(on: bool) -> void:
    bay_open = on
    var tier := int(look.get("engine", 1))
    var bay: String = car.engine.bay
    for id in by_name:
        if id == bay or id == "Engine_T%d" % tier:
            for n in by_name[id]:
                n.visible = on or (tier >= int(car.parts.through_hood) and id != bay)
    var dark := part(String(car.engine.dark)) if car.engine.dark != "" else null
    if dark: dark.visible = not on

# Is anything off that lets one see into the engine bay?
func _bay_open_by_damage() -> bool: return _off(car.engine.seen)
func _off(zones: Array) -> bool: return zones.any(func(z): return gone(z) or landing.has(z))

# What shows where a panel is missing, and what is hidden then.
func _behind_panels() -> void:
    for id in car.parts.under: for n in all(id): n.visible = _off(car.parts.under[id])
    for id in car.parts.over: for n in all(id): n.visible = not _off(car.parts.over[id])
    _own_parts()

# What opens in the garage: hinge, angle and speed are the Dev Tool's (the car's "lids").
func open_part(id: String, open: bool) -> void:
    if not part(id) or is_open(id) == open: return
    if not lids.has(id): lids[id] = {"k": 0.0}
    lids[id].merge({"open": open, "from": lids[id].k, "t": 0.0, "going": true}, true)
    if id == car.engine.lid and open: engine_bay(true)
    _hang(id)

func is_open(id: String) -> bool: return lids.has(id) and lids[id].open      # asked to be

func _swing(dt: float) -> void:
    for id in lids:
        var l: Dictionary = lids[id]
        if not l.going: continue
        l.t += dt
        var how: Dictionary = car.lids[id]
        var t: float = l.t / float(how.secs if l.open else how.shut)
        if not how.has("over"):      # a lid on its springs: eases in and out
            l.k = lerpf(l.from, 1.0 if l.open else 0.0, smoothstep(0.0, 1.0, t))
            l.going = t < 1.0
        elif l.open:                 # a door swings out to its check strap, a little past it and back
            var u := minf(t, 1.0) - 1.0
            var c := 1.70158 * float(how.over)
            l.k = l.from + (1.0 - l.from) * (1.0 + (c + 1.0) * u * u * u + c * u * u)
            l.going = t < 1.0
        else:                        # and is pushed shut: it slams and jumps once or twice
            var after := maxf(0.0, float(l.t) - float(how.shut))
            l.k = l.from * (1.0 - pow(t, 2.2)) if t < 1.0 else float(how.bounce) * float(l.from) * exp(-9.0 * after) * absf(sin(18.0 * after))
            l.going = after < 0.5
        if not l.going: l.k = 1.0 if l.open else 0.0
        _hang(id)
        if id == car.engine.lid and not l.going and not l.open: engine_bay(_bay_open_by_damage())      # (a torn-off hood shows the engine for good)

# Puts a hinged part where it belongs: how far it stands open, from where a dent leaves it hanging.
func _hang(id: String) -> void:
    var n := part(id)
    var how: Dictionary = car.lids[id]
    var def: Dictionary = car.zones[how.zone]
    var k: float = lids[id].k if lids.has(id) else 0.0
    n.rotation = def.get("ajar", Vector3.ZERO) if state_of(how.zone) > 0 else Vector3.ZERO
    if k > 0.0: n.rotation += how.turn * k
    if not lids.has(id): return
    if how.has("behind"): part(how.behind).visible = k <= 0.0 and not lids[id].open      # the body's skin behind it would close the doorway
    if not how.has("light"): return
    if not dome: dome = _dome_light(how.light)
    dome.visible = k > 0.0
    dome.light_energy = float(how.light.energy) * clampf(k, 0.0, 1.0)

# The light in the roof that comes on with the back door, so what is on the seat can be seen.
func _dome_light(how: Dictionary) -> SpotLight3D:
    var l := SpotLight3D.new()
    l.position = how.at
    l.rotation_degrees = how.turn
    l.light_color = Color(how.color)
    l.spot_angle = float(how.angle)
    l.spot_range = float(how.range)
    part("Body").add_child(l)
    return l

# ---------- headlight guns: the door in the grille folds down, then the barrel slides out. They sit in the headlights, so a torn-off bumper does not touch them.
func _nose(dt: float) -> void:
    if int(look.get("headgun", 0)) <= 0:
        nose_k = 0.0
        return
    nose_k = move_toward(nose_k, 1.0 if nose_out else 0.0, dt / float(Game.CFG.headgun.deploy))
    if nose_glow: nose_glow.visible = float(nose_lit.L) > 0.0 or float(nose_lit.R) > 0.0
    for side in ["L", "R"]:
        var slide := part("HeadlightGun_%s_Slide" % side)
        var door := part("HeadlightGun_%s_Cover" % side)
        if slide == null or door == null: continue
        part("HeadlightGun_" + side).visible = nose_seen
        if not nose_shut.has(side): nose_shut[side] = slide.position
        nose_kick[side] = float(nose_kick[side]) * exp(-22.0 * dt)
        nose_lit[side] = float(nose_lit[side]) - dt
        var m := smoothstep(0.3, 1.0, nose_k)
        door.rotation.z = -PI * 0.97 * smoothstep(0.0, 0.5, nose_k)
        slide.position = nose_shut[side] + Vector3(float(car.headgun.run) * m - float(nose_kick[side]), 0.0, 0.0)
        slide.visible = m > 0.001
        var f := part("Flash_HeadlightGun_" + side)
        if f:
            f.visible = float(nose_lit[side]) > 0.0
            if f.visible:
                if not nose_shut.has(f): nose_shut[f] = f.position.x      # (exported at tier 1's muzzle)
                f.position.x = nose_shut[f] + float(car.headgun.tip[int(look.headgun)]) - float(car.headgun.tip[1])
                f.scale = Vector3.ONE * (0.5 + 0.28 * int(look.headgun)) * randf_range(0.8, 1.3)

func nose_shot(side: String) -> void:
    if nose_glow == null:
        nose_glow = MeshInstance3D.new()
        var q := PlaneMesh.new()
        q.size = Vector2(5.0, 3.4)
        nose_glow.mesh = q
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.albedo_texture = Fx.puff_material().albedo_texture
        nose_glow.material_override = m
        nose_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        model.add_child(nose_glow)
    nose_glow.position = _on_side(car.headgun.glow, side)
    (nose_glow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.62, 0.22, 0.2 + 0.09 * int(look.get("headgun", 0)))
    nose_kick[side] = 0.008 + 0.006 * int(look.get("headgun", 0))
    nose_lit[side] = 0.07

func _on_side(p: Vector3, side: String) -> Vector3: return Vector3(p.x, p.y, -p.z) if side == "L" else p      # what a file gives for the gun side

# Where the rounds leave, in the world: one point, or two for the twin barrels.
func nose_muzzles(side: String) -> Array:
    var gun := part("HeadlightGun_" + side)
    var tier := int(look.get("headgun", 0))
    if gun == null:
        return [at(_on_side(car.headgun.muzzle, side))]
    var out := []
    var twin := float(car.headgun.twin)
    for z in ([-twin, twin] if tier == 4 else [0.0]):
        out.append(gun.global_transform * Vector3(float(car.headgun.tip[tier]), 0.0, z))
    return out

# ---------- damage
func _zone_pivots(zone: String) -> Array:
    var out := []
    for pivot in [car.zones[zone].pivot] + car.zones[zone].get("with", []):      # (with = more that goes with it)
        if not car.parts.tiers.has(pivot):
            out.append_array(all(pivot))
            continue
        var want: String = pivot + tier_name(int(look.get(car.parts.tiers[pivot], 0)))      # the front end: the one that is fitted
        for id in by_name:
            if (id == want or id.begins_with(want + "_")) and not _other_nose(id):
                out.append_array(by_name[id])
    return out

func _zone_skin(zone: String) -> MeshInstance3D:
    var def: Dictionary = car.zones[zone]
    if not def.has("skin"):
        return null
    var id: String = def.skin
    if id.contains("%d"):
        id = id % int(look.get("engine", 1))
    if _other_nose(id): id += String(car.parts.noses)
    return part(id) as MeshInstance3D

func state_of(zone: String) -> int: return 0 if whole.has(zone) else Game.zone_state(zone)      # what is drawn of a zone
func gone(zone: String) -> bool: return not whole.has(zone) and Game.zone_torn(zone)

# Draw the damage in Game.state on the car. Pass the node that should own flying debris (the run) to throw
# parts that have just torn off; pass null to simply show the car as it stands (garage, start of a run).
# apply() ends with that, so whoever puts a look on the car gets the damage with it.
func show_damage(debris_parent: Node, drift := 0.0) -> void:
    for zone in car.zones:
        var st: int = state_of(zone)
        var torn: bool = gone(zone)
        var riders := _riders(zone)
        if shown_dmg.get(zone, -1) == st and not close_up:
            continue
        var was: int = shown_dmg.get(zone, 0)
        shown_dmg[zone] = st
        var def: Dictionary = car.zones[zone]
        var pivots := _zone_pivots(zone)
        if torn and debris_parent != null and was != 2:
            _throw(zone, pivots + riders, debris_parent, drift)
        for n in pivots + riders:
            n.visible = not torn
        if torn:
            continue
        # dents: the skin and its bullet-hole layers are pushed in together
        var skin := _zone_skin(zone)
        if skin:
            var dents := _dent_list(skin, zone, st)
            if close_up: _set_worn(skin, zone, st)
            elif def.get("door", false): dents = _dent_door(skin, zone, st)
            else: _set_dented(skin, dents, "%s:%d:%s" % [zone, st, skin.name])      # (each engine tier has a hood of its own)
            for h in skin.get_parent().get_children():
                if h is MeshInstance3D and String(h.name).begins_with("Holes_L"):
                    _set_dented(h, dents, "%s:%d:%s" % [zone, st, h.name])
        if def.has("ajar"):
            if car.lids.has(def.pivot): _hang(def.pivot)
            else: part(def.pivot).rotation = def.ajar if st > 0 else Vector3.ZERO
        if def.has("sag"):
            for n in pivots:
                if not rest.has(n):
                    rest[n] = n.transform
                var at: Vector3 = def.sag_at
                n.transform = rest[n] * (Transform3D(Basis(), at) * Transform3D(Basis(Vector3.RIGHT, float(def.sag)), Vector3.ZERO) * Transform3D(Basis(), -at)) if st > 0 else rest[n]
    if close_up: _set_worn_front()
    var hood: String = car.engine.lid
    _behind_panels()
    if _bay_open_by_damage():
        engine_bay(true)
    elif not is_open(hood) and not (lids.has(hood) and lids[hood].going):
        engine_bay(false)
    for k in car.panes:
        var gs: int = Game.glass_state(k)
        for pane in car.panes[k].parts:
            for n in all("Glass_" + pane):
                n.visible = gs < 2
            for n in all("Crack_" + pane):
                n.visible = gs == 1
    # battle wear: bullet holes by level (a ripped panel shows all of its own), soot, engine smoke
    var wear: int = Game.wear()
    for lvl in [1, 2]:
        for n in all("Holes_L%d" % lvl):
            n.visible = wear >= lvl or _ripped_owner(n)
    _paint(Color(String(look.get("paint", Game.CFG.paints[0].color))))
    _smoke(wear == 2 or (state_of(car.lids[hood].zone) > 0 and wear > 0))

# What is bolted onto a panel that can be torn off, when it is on this car at all.
func _riders(zone: String) -> Array:
    var out := []
    for id in car.extras:
        if car.extras[id].get("zone", "") == zone and id in look.get("extras", []): out.append_array(all("Extra_" + id))
    return out

# Every door's dents, worked out while the first run of a session loads (scripts/run_warm.gd) and kept, so that a hit costs nothing extra.
func ready_doors() -> void:
    var doors: Array = car.zones.keys().filter(func(z): return car.zones[z].get("door", false))
    for d in doors:
        for st in [1, 2]: _dent_door(_zone_skin(d), d, st)
    for d in doors: _dent_door(_zone_skin(d), d, state_of(d))

# A door in a run goes in where the garage shows it, with the body's skin behind it (note N48). Returns its dents.
func _dent_door(skin: MeshInstance3D, zone: String, st: int) -> Array:
    var dents := CarWear.spots(self, skin, zone, st).filter(func(s): return s.h > 0.0)
    _wear_mesh(skin, dents, "run %s:%d" % [zone, st], "")
    for w in _behind(skin, dents, "run %s:%d" % [zone, st]): _wear_mesh(w[0], w[1], w[2], w[3])
    return dents

func _ripped_owner(holes: Node) -> bool:
    for zone in car.zones:
        if state_of(zone) == 2 and not gone(zone):
            var skin := _zone_skin(zone)
            if skin and skin.get_parent() == holes.get_parent():
                return true
    return false

# Where a panel gets pushed in: a few spots picked from its own vertices, the same every time for the same panel.
func _dent_list(skin: MeshInstance3D, zone: String, st: int) -> Array:
    if st == 0:
        return []
    if not mesh0.has(skin):
        mesh0[skin] = skin.mesh
    var arr: Array = mesh0[skin].surface_get_arrays(0)
    var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
    for si in range(1, mesh0[skin].get_surface_count()):      # (a panel in more than one paint: anywhere on it)
        if not String(mesh0[skin].surface_get_material(si).resource_name) in car.parts.coats.keys() + [car.parts.bands.get("mat", "")]: continue
        arr = mesh0[skin].surface_get_arrays(si)
        verts.append_array(arr[Mesh.ARRAY_VERTEX])
        norms.append_array(arr[Mesh.ARRAY_NORMAL])
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(zone)
    var out := []
    for i in range(DENTS[st - 1]):
        var v := rng.randi() % verts.size()
        out.append({"c": verts[v], "d": -norms[v], "r": rng.randf_range(0.12, 0.24), "h": rng.randf_range(0.02, 0.045) * DENT_DEPTH[st - 1]})
    return out

func _set_dented(n: MeshInstance3D, dents: Array, key: String) -> void:
    if not mesh0.has(n):
        mesh0[n] = n.mesh
    if dents.is_empty():
        n.mesh = mesh0[n]
        return
    if not dent_cache.has(key):
        dent_cache[key] = _dented(mesh0[n], dents)
    n.mesh = dent_cache[key]

# The same from close by (scripts/car_wear.gd): "" leaves the mesh as it was exported.
func _set_worn(n: MeshInstance3D, zone: String, st: int) -> void:
    for w in _worn(n, zone, st): _wear_mesh(w[0], w[1], w[2], w[3])

# What that comes to: [the mesh, its dents and scrapes, its name in the store, whose scrapes].
func _worn(n: MeshInstance3D, zone: String, st: int) -> Array:
    var at := [] if whole.has(zone) else CarWear.spots(self, n, zone, st)
    var key := "%s:%d:%s:%d" % [zone, st, n.name, at.size()]
    var out := [[n, at, key, zone]]
    var plate := "Plate_T%d_" % int(look.get("plate", 0))
    for p in n.get_parent().get_children():      # the plating over it takes the scrapes, but nothing dents that
        if p is MeshInstance3D and p.mesh and String(p.name).begins_with(plate):
            var hits := [] if whole.has(zone) else CarWear.spots(self, p, zone, st)
            hits = hits.slice(0, ceili(hits.size() * 0.5)).map(func(s): return {"c": s.c, "d": s.d, "r": s.r, "h": 0.0})
            out.append([p, hits, key + " " + p.name, zone])
    if car.zones[zone].get("door", false): out.append_array(_behind(n, at.filter(func(s): return s.h > 0.0), key))
    return out

# The body's own skin is 5 mm behind a door's: it goes in as well, or it would hide the dent.
func _behind(skin: MeshInstance3D, dents: Array, key: String) -> Array:
    var behind := part(String(skin.name).replace("Door_", "DoorHole_").trim_suffix("_Skin")) as MeshInstance3D
    if behind == null: return []
    var off := -behind.position      # (from the door's own space to that of the body, as if it were shut)
    var up: Node = skin
    while up is Node3D and up != behind.get_parent():
        off += up.position
        up = up.get_parent()
    return [[behind, dents.map(func(s): return {"c": s.c + off, "d": s.d, "r": s.r * 1.2, "h": s.h * 1.25 + 0.014}), key + " behind", ""]]

func _wear_mesh(n: MeshInstance3D, at: Array, key: String, zone: String) -> void:
    if not mesh0.has(n): mesh0[n] = n.mesh
    if at.is_empty():
        n.mesh = mesh0[n]
        return
    key = _kept(key)
    if not CarWear.made.has(key): CarWear.made[key] = CarWear.panel(mesh0[n], at, zone, 0.0 if close_up else float(Game.CFG.damage.close.grid_run))
    n.mesh = CarWear.made[key]

func _kept(key: String) -> String: return "%s %s" % [car.id, key]      # (what CarWear keeps is kept for every car)

# A run is over: every panel as the next screen will show it from close by, worked out one a frame while the car drives off, rolls over or stands still, so that
# screen opens without a stop. Called every frame until then; what a tap skips is worked out on that screen, as it was.
func ready_wear() -> void:
    if not getting_ready:
        getting_ready = true
        for zone in car.zones:
            if not gone(zone): to_wear.append(zone)
    while not to_wear.is_empty():
        if to_wear[-1] is String:      # a panel: what has to be made for it
            var zone: String = to_wear.pop_back()
            var skin := _zone_skin(zone) if zone != "bumpF" else _front_piece()
            if skin: to_wear.append_array(_worn(skin, zone, state_of(zone)).filter(func(w): return not w[1].is_empty() and not CarWear.made.has(_kept(w[2]))))
            if to_wear.is_empty() or not to_wear[-1] is String: return      # (finding where the dents go takes a moment too)
            continue
        var w: Array = to_wear.pop_back()
        CarWear.made[_kept(w[2])] = CarWear.panel(mesh0.get(w[0], w[0].mesh), w[1], w[3])
        return

func _set_worn_front() -> void:      # the front end has no panel that dents, it sags; its biggest piece gets the scrapes
    if gone("bumpF"): return
    var big := _front_piece()
    if big: _set_worn(big, "bumpF", state_of("bumpF"))

func _front_piece() -> MeshInstance3D:
    var big: MeshInstance3D = null
    for n in _zone_pivots("bumpF"):
        if n is MeshInstance3D and n.mesh and (big == null or n.mesh.get_aabb().get_volume() > big.mesh.get_aabb().get_volume()): big = n
    return big

# The damaged places this camera can see, in the world: {zone or pane: point}.
func hurt_places(eye: Vector3) -> Dictionary:      # (a tap on a damaged one opens Service in the garage)
    var out := {}
    for kind in [car.zones, car.panes]:
        for id in kind:
            var hurt: bool = Game.glass_state(id) > 0 if is_same(kind, car.panes) else float(Game.state.dmg.get(id, 0.0)) >= float(Game.CFG.damage.close.scuff_at)
            var p := at(kind[id].at)
            if hurt and (model.global_transform.basis * (kind[id].get("seen", kind[id].out) as Vector3)).dot(eye - p) > 0.0: out[id] = p
    return out

# Torn parts come back on, one after the other: each slides in from where it was thrown to and lands in its place. finish_bolts() puts them there at once.
func bolt_on(zones: Array) -> void:
    finish_bolts()
    bolt_time = 0.0
    var M: Dictionary = Game.CFG.damage.mend
    var k := 0
    for zone in zones:
        var pivots := (_zone_pivots(zone) + _riders(zone)).filter(func(n): return n.visible)
        var throw: Vector3 = car.zones[zone].throw
        for n in pivots:
            if pivots.has(n.get_parent()): continue      # (it rides on the one before)
            bolting.append({"node": n, "to": n.position, "off": throw.normalized() * float(M.from), "at": k * float(M.gap)})
        k += 1
    landing = zones.duplicate()
    _behind_panels()
    if _bay_open_by_damage(): engine_bay(true)      # seen until the hood is over it
    _bolt(0.0)

func _bolt(dt: float) -> void:
    bolt_time += dt
    var M: Dictionary = Game.CFG.damage.mend
    var landed := false
    for b in bolting:
        var t := clampf((bolt_time - float(b.at)) / float(M.secs), 0.0, 1.0)
        b.node.visible = t > 0.0
        b.node.position = b.to + b.off * (1.0 - t * t)
        if t >= 1.0:
            b.done = true
            landed = true
    if landed:
        bolting = bolting.filter(func(b): return not b.has("done"))
        if bolting.is_empty(): _landed()
        Sfx.play("fit", 0.08, 0.05)

func finish_bolts() -> void:
    for b in bolting:
        b.node.position = b.to
        b.node.visible = true
    if not bolting.is_empty(): _landed()
    bolting = []

func _landed() -> void:
    landing = []
    _behind_panels()
    engine_bay(is_open(car.engine.lid) or _bay_open_by_damage())

func _dented(src: Mesh, dents: Array) -> ArrayMesh:
    var out := ArrayMesh.new()
    for si in range(src.get_surface_count()):
        var arr: Array = src.surface_get_arrays(si)
        var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
        var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
        var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
        var moved := PackedByteArray()
        moved.resize(verts.size())
        for i in range(verts.size()):
            var p := verts[i]
            var off := Vector3.ZERO
            for d in dents:
                var q: float = 1.0 - p.distance_to(d.c) / float(d.r)
                if q > 0.0:
                    off += d.d * (q * q * (3.0 - 2.0 * q) * float(d.h))
                    moved[i] = 1
            verts[i] = p + off
        if idx.size() > 0:      # fresh normals where the surface moved, so the dents catch the light
            var acc := PackedVector3Array()
            acc.resize(verts.size())
            for t in range(0, idx.size(), 3):
                var fn := (verts[idx[t + 2]] - verts[idx[t]]).cross(verts[idx[t + 1]] - verts[idx[t]])
                for k in range(3):
                    acc[idx[t + k]] += fn
            for i in range(verts.size()):
                if moved[i] == 1 and acc[i].length() > 1e-9:
                    norms[i] = acc[i].normalized()
        arr[Mesh.ARRAY_VERTEX] = verts
        arr[Mesh.ARRAY_NORMAL] = norms
        arr[Mesh.ARRAY_TANGENT] = null
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
        out.surface_set_material(si, src.surface_get_material(si))
    return out

# A torn-off part flies free: copies of its nodes are handed to the run, the originals are hidden.
func _throw(zone: String, pivots: Array, parent: Node, drift: float) -> void:
    var def: Dictionary = car.zones[zone]
    var d := Debris.new()
    parent.add_child(d)
    var centre := Vector3.ZERO
    var count := 0
    for n in pivots:
        if n.visible:
            centre += n.global_position
            count += 1
    if count == 0:
        d.queue_free()
        return
    d.global_position = centre / float(count) + Vector3(0, 0.3, 0)
    for n in pivots:
        if not n.visible:
            continue
        var copy: Node3D = n.duplicate()
        d.add_child(copy)
        copy.global_transform = n.global_transform
        for m in copy.find_children("*", "VisualInstance3D", true, false) + ([copy] if copy is VisualInstance3D else []): m.layers = 1      # off the car it is part of the world
    var throw: Vector3 = def.get("throw", Vector3(0, 2.5, 0))
    d.vel = model.global_transform.basis * (throw + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.6), randf_range(-0.6, 0.6)))
    d.spin = Vector3(randf_range(-7, 7), randf_range(-5, 5), randf_range(-7, 7))
    d.drift = drift

func _smoke(on: bool) -> void:
    if smoke == null:
        if not on:
            return
        smoke = Fx.smoke(body, car.engine.smoke)      # over the engine, car space; in a run the air carries it back over the roof
        if close_up: CarWear.pale(smoke)
    smoke.emitting = on
