class_name CarRig
extends Node3D
# The car from the Dev Tool garage, exported with every part as a named node and optimized for phones
# (see tools/car_pipeline). Car space: x forward, y up, z toward the passenger side (metres).
# The rig turns the model to face -Z, shows the parts that match a "look" and moves the hinged parts.

const MODEL := preload("res://assets/car/road_runner_z.glb")
const RIG_PATH := "res://assets/car/car_rig.json"
const TIER_SLOTS := {"Front_": "front", "Plate_": "plate", "Roof_": "roof"}
const FUEL := ["Fuel_Stock", "Fuel_BigTank", "Fuel_Cell"]
const SEAT_SHOW := {"item": ["BackSeat_Item"], "helpless": ["BackSeat_Captive", "BackSeat_Captive_Arms"], "armed": ["BackSeat_Armed", "BackSeat_Armed_Arms"]}
const ALWAYS_OFF := ["Flash_", "Crack_", "Holes_"]
const PAINT_MATS := ["paint", "paintD"]
const STRIPE_MATS := ["stripe", "stripeD"]
# Only the big outside shapes cast shadows; small parts would cost a draw call each per shadow pass for nothing you can see.
# ("Body", the sixteen pieces inside the shell, is left out on purpose: the shell throws the same shadow, and it cost 32 draw calls.)
const SHADOW_CASTERS := ["Body_Shell", "Roof", "Bumper_Rear", "TrunkLid_Skin", "Door_", "Fender_", "Quarter_", "Hood_T", "Wheel_", "Front_", "Roof_T"]

# Which camera draws what, as render layers. Everything on the car is on CAR; what can be seen from the bumper camera is also on NOSE, and
# what the driver sees from his seat on CABIN. A camera's cull mask picks one of them, so no view pays for what it cannot see.
const ON_CAR := 2
const ON_NOSE := 4
const ON_CABIN := 8
const ON_EYE := 16         # not the car: raiders that the driver sees but his mirror shows as something simpler, which is on the mirror's own layer (RunCabin._thin_out)
const ON_MIRROR := 32
const ON_SHOULDER := 64    # the gunner's two views (RunGunView)
const ON_SEAT := 128
const SEEN := {"": 1 | ON_CAR, "nose": 1 | ON_NOSE, "cabin": 1 | ON_CABIN | ON_EYE, "shoulder": 1 | ON_SHOULDER, "seat": 1 | ON_SEAT}      # view -> cull mask (1 is the world)
const NOSE_PARTS := ["Front_", "HeadlightGun_", "Flash_HeadlightGun_"]
# From the driver's seat: what is left out because his own head is there, because it is behind him, or because the cockpit has its own version of it
# (the windscreen's glass and its crack, and the shutters, which are louvres he can see through). What is not listed is drawn if it is in the picture.
# From the gunner's seat (scripts/run_gunview.gd): the far side of the car and what is under it never get into the picture, whichever way the gun
# points. Found with  tools/playtest/gunner_views.tscn -- --probe : run it again when the cameras in CFG.gun_cams move. In the seat his own body goes too.
const FAR_SIDE := ["Boost_Button", "Bumper_Rear", "Crew_Driver", "DoorHole_FL", "DoorHole_RL", "Door_FL", "Door_RL", "Driver_Ha", "FX_BeltLoose", "Fender_FL", "Quarter_RL", "Rim", "Shifter", "Steering_Wheel", "TowHitch", "Wheel_", "Wiper_L"]
const GUN_HIDES := {"shoulder": [], "seat": ["Crew_Gunner_Upper", "Front_"]}
const CABIN_HIDES := ["Crew_Driver_Upper", "Glass_", "Crack_ws", "Crack_rw", "Crack_dq", "Roof_", "Bumper_Rear", "TowHitch", "Seat_Gunner_Track", "Crew_Gunner_Arms", "Plate_", "Window_RL", "Quarter_", "TrunkLid",
    "Fuel_", "Cargo_", "BackSeat_", "Win_T3_0", "Win_T3_1", "DoorHole_R", "Livery_Taxi_RoofSign", "Livery_Police_Lightbar", "Wheel_R", "Door_R", "Gun_", "Crack_dr", "Crack_pl", "HeadlightGun_", "Flash_HeadlightGun_"]

# ---- damage: which nodes each zone of Game.CFG.damage.zones owns.
#   pivot = hidden (and thrown) when a bolt-on part tears off; skin = the mesh that dents; ajar = how a dented part sits
const ZONE_NODES := {
    "hood": {"pivot": "Hood", "skin": "Hood_T%d", "ajar": Vector3(0, 0, 0.035), "throw": Vector3(1.7, 3.2, 0)},
    "lid": {"pivot": "TrunkLid", "skin": "TrunkLid_Skin", "ajar": Vector3(0, 0, -0.07), "throw": Vector3(-1.7, 3.0, 0)},
    "bumpF": {"pivot": "Front_", "sag": -0.06, "sag_at": Vector3(2.85, 0.5, -0.9), "throw": Vector3(2.2, 1.8, 0)},
    "bumpR": {"pivot": "Bumper_Rear", "skin": "Bumper_Rear", "sag": 0.06, "sag_at": Vector3(-2.85, 0.5, -0.9), "throw": Vector3(-2.2, 1.8, 0)},
    "fenL": {"pivot": "Fender_FL", "skin": "Fender_FL_Skin", "throw": Vector3(0, 2.6, -2.1)},
    "fenR": {"pivot": "Fender_FR", "skin": "Fender_FR_Skin", "throw": Vector3(0, 2.6, 2.1)},
    "dFL": {"pivot": "Door_FL", "skin": "Door_FL_Skin", "ajar": Vector3(0, -0.07, 0)},      # driver doors hang slightly open when dented
    "dRL": {"pivot": "Door_RL", "skin": "Door_RL_Skin", "ajar": Vector3(0, -0.07, 0)},
    "dFR": {"pivot": "Door_FR", "skin": "Door_FR_Skin"},                                    # gun-side doors are welded shut: they never move
    "dRR": {"pivot": "Door_RR", "skin": "Door_RR_Skin"},
    "qL": {"pivot": "Quarter_RL", "skin": "Quarter_RL_Skin"},
    "qR": {"pivot": "Quarter_RR", "skin": "Quarter_RR_Skin"},
    "roof": {"pivot": "Roof", "skin": "Roof"},
}
const GLASS_NODES := {"ws": ["ws"], "rw": ["rw"], "dw": ["df", "dr", "dq"], "gw": ["pl"]}
const THROUGH_HOOD := 3           # from this engine tier on, it sticks out of the hood
const DENTS := [3, 7]                 # pushes per panel when dented / ripped
const DENT_DEPTH := [1.0, 2.1]

static var rig_data := {}

var model: Node3D
var body: Node3D
var by_name := {}        # name -> Array of nodes (a few names repeat, such as the two roof gas cans)
var mats := {}           # material name -> material
var look := {}
var base_y := {}
var bay_open := false
var rest := {}           # name -> the transform the node was exported with
var shown_dmg := {}      # zone -> state currently drawn
var mesh0 := {}          # node -> its undamaged mesh
var dent_cache := {}     # "node id:level" -> dented mesh
var smoke: CPUParticles3D
var hood_open := 0.0
# headlight guns: set nose_out and they run out or back in by themselves; nose_k is how far they are (1 = out, ready to fire)
const NOSE_RUN := 0.31          # how far the barrels slide, as exported (shut) to out
const NOSE_TIP := [0.0, 0.19, 0.225, 0.265, 0.275]      # each tier's muzzle ahead of the gun's own pivot
const NOSE_TWIN := 0.027        # half the gap between T4's two barrels
var nose_out := false
var nose_k := 0.0
var nose_seen := true           # false while the camera is behind the car: the car hides them, so they are not drawn
var nose_kick := {"L": 0.0, "R": 0.0}
var nose_lit := {"L": 0.0, "R": 0.0}
var nose_glow: MeshInstance3D      # their light on the road: from behind, the car hides the flashes themselves
var nose_shut := {}             # side -> where the slide sits when shut; flash -> its place along the car
var crew: CrewRig           # the people in the car: poses, hands, handguns (scripts/crew_rig.gd)

static func data() -> Dictionary:
    if rig_data.is_empty():
        rig_data = JSON.parse_string(FileAccess.get_file_as_string(RIG_PATH))
    return rig_data

func _ready() -> void:
    model = MODEL.instantiate()
    model.rotation.y = PI / 2.0
    add_child(model)
    _index(model)
    body = part("Body")
    var gh := part("Gunner_Handgun")      # it was exported inside the gunner's arms, which hide in the gunner view; it must not hide with them
    if gh and body:
        gh.reparent(body)
    _crew_colours(model)
    _layers(model, [])
    for id in ["Window_FL_Mesh", "Window_RL_Mesh", "Window_R_Long_Mesh"]:      # the car file puts the side windows a metre too low
        if part(id): part(id).position = Vector3.ZERO
    crew = CrewRig.new()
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
        n.layers = ON_CAR
        if path.any(func(id): return NOSE_PARTS.any(func(p): return id.begins_with(p))): n.layers |= ON_NOSE
        if path.any(func(id): return id.begins_with("Cabin_")): n.layers = ON_CABIN      # the cockpit: nobody else ever draws it
        elif not path.any(func(id): return CABIN_HIDES.any(func(p): return id.begins_with(p))): n.layers |= ON_CABIN
        for id in GUN_HIDES:
            if not path.any(func(q): return (String(q).begins_with("Cabin_") and not (id == "seat" and String(q) == "Cabin_Detail")) or (FAR_SIDE + GUN_HIDES[id]).any(func(p): return String(q).begins_with(p))): n.layers |= ON_SHOULDER if id == "shoulder" else ON_SEAT
    if String(n.name).begins_with("Cabin_"): n.visible = true      # (exported hidden)
    for c in n.get_children():
        _layers(c, path)

func _process(dt: float) -> void:
    crew.has_driver_gun = bool(look.get("driver_handgun", false))
    crew.has_gloves = bool(look.get("gloves", false))
    crew.has_shades = bool(look.get("shades", false))
    crew.update(dt)
    _nose(dt)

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
        for pre in SHADOW_CASTERS:
            if id == pre or (pre.ends_with("_") and id.begins_with(pre)) or (pre.ends_with("T") and id.begins_with(pre)):
                casts = true
        n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        for i in range(n.mesh.get_surface_count()):
            var m: Material = n.mesh.surface_get_material(i)
            if m and m.resource_name != "" and not mats.has(m.resource_name):
                mats[m.resource_name] = m
    for c in n.get_children():
        _index(c)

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
# stance, paint, livery and what is riding in the trunk and on the back seat.
func apply(new_look: Dictionary = {}) -> void:
    look = Game.look() if new_look.is_empty() else new_look
    var livery := "Livery_" + String(look.get("livery", ""))
    var seat: Array = SEAT_SHOW.get(String(look.get("seat", "")), [])
    for id in by_name:
        var show := -1
        for pre in TIER_SLOTS:
            if id.begins_with(pre):
                var want: String = pre + tier_name(int(look.get(TIER_SLOTS[pre], 0)))
                show = 1 if (id == want or id.begins_with(want + "_")) else 0
        if id.begins_with("Win_T"):
            show = 1 if id.begins_with("Win_T%d_" % int(look.get("win", 0))) else 0
        elif id.begins_with("Engine_T"):
            show = 1 if id == "Engine_T%d" % int(look.get("engine", 1)) else 0
        elif id.begins_with("Hood_T"):
            show = 1 if id == "Hood_T%d" % int(look.get("engine", 1)) else 0
        elif id.begins_with("Fuel_"):
            var f: String = FUEL[clampi(int(look.get("fuel", 0)), 0, 2)]
            show = 1 if (id == f or id.begins_with(f + "_")) else 0
        elif id.begins_with("Rim") and id.length() > 4 and id[4] == "_":
            show = 1 if id.begins_with("Rim%d_" % int(look.get("rim", 1))) else 0
        elif id in ["HeadlightGun_L", "HeadlightGun_R"]:
            show = 1 if int(look.get("headgun", 0)) > 0 else 0
        elif id.begins_with("HeadlightGun_T"):
            show = 1 if id.begins_with("HeadlightGun_T%d_" % int(look.get("headgun", 0))) else 0
        elif id.begins_with("Livery_"):
            show = 1 if (id == livery or id.begins_with(livery + "_")) else 0
        elif id.begins_with("Stripes_"):
            show = 1 if livery == "Livery_Stripes" else 0
        elif id.begins_with("Cargo_Trunk_"):
            show = 1 if id == "Cargo_Trunk_" + String(look.get("trunk", "")) else 0
        elif id in ["BackSeat_Item", "BackSeat_Captive", "BackSeat_Captive_Arms", "BackSeat_Armed", "BackSeat_Armed_Arms"]:
            show = 1 if seat.has(id) else 0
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
    CarExtras.fit(self, look.get("extras", []))      # what only one region sells (scripts/car_extras.gd)
    _paint(Color(String(look.get("paint", Game.CFG.paints[0].color))))
    _stance(int(look.get("stance", 1)), int(look.get("roof", 0)))
    engine_bay(bay_open)
    shown_dmg = {}
    show_damage(null)

# Testing: take the roof and the glass off so the crew can be seen (the Dev Tool's Cutaway).
func cutaway() -> void:
    for id in by_name:
        if id == "Roof" or id.begins_with("Glass_") or id.begins_with("Roof_T") or id.begins_with("Win_T") or id == "Headliner":
            for n in by_name[id]:
                if n is Node3D: n.visible = false

func _paint(c: Color) -> void:
    c = c.lerp(Color(0.05, 0.05, 0.05), float(Game.CFG.damage.soot[Game.wear()]))      # battle wear: soot over the paint
    for id in PAINT_MATS:
        if mats.has(id):
            mats[id].albedo_color = c
    var stripe := Color("e9e8e3") if c.get_luminance() < 0.12 else Color("101112")
    if String(look.get("stripe", "")) != "": stripe = Color(String(look.stripe))      # a livery with its own colour
    for id in STRIPE_MATS:
        if mats.has(id):
            mats[id].albedo_color = stripe

func _stance(s: int, roof_tier: int) -> void:
    var st: Dictionary = Game.CFG.stances[clampi(s, 0, Game.CFG.stances.size() - 1)]
    if body:
        body.position.y = float(st.body)
    for id in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
        var w := part(id)
        if w:
            if not base_y.has(id):
                base_y[id] = w.position.y
            var k: float = float(st.radius) / float(Game.CFG.stances[1].radius)
            w.scale = Vector3(k, k, float(st.width) / float(Game.CFG.stances[1].width))
            w.position.y = float(st.radius)
    for id in ["Livery_Taxi_RoofSign", "Livery_Police_Lightbar"]:      # roof signs sit on top of whatever roof armor is fitted
        var n := part(id)
        if n:
            n.position.y = float(Game.CFG.roof_sign_lift[clampi(roof_tier, 0, 4)])

# The engine and its bay are hidden while the hood is shut: nothing can see them, so the phone skips drawing them.
# The two big engines stand up through a hole in their hood (the shaker and the blower), so those stay.
func engine_bay(on: bool) -> void:
    bay_open = on
    var tier := int(look.get("engine", 1))
    for id in by_name:
        if id == "EngineBay" or id == "Engine_T%d" % tier:
            for n in by_name[id]:
                n.visible = on or (tier >= THROUGH_HOOD and id != "EngineBay")

func open_part(id: String, angle: float) -> void:
    var n := part(id)
    if not n:
        return
    if (id == "Hood" and Game.zone_state("hood") > 0) or (id == "TrunkLid" and Game.zone_state("lid") > 0):
        angle += ZONE_NODES["hood" if id == "Hood" else "lid"].ajar.z      # a dented lid never quite shuts
    if id == "Hood":
        hood_open = angle
    if id == "Hood" and angle != 0.0:
        engine_bay(true)
    var tw := create_tween()
    tw.tween_property(n, "rotation:z", angle, 0.45).set_trans(Tween.TRANS_SINE)
    if id == "Hood" and angle == 0.0:
        tw.tween_callback(engine_bay.bind(false))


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
        slide.position = nose_shut[side] + Vector3(NOSE_RUN * m - float(nose_kick[side]), 0.0, 0.0)
        slide.visible = m > 0.001
        var f := part("Flash_HeadlightGun_" + side)
        if f:
            f.visible = float(nose_lit[side]) > 0.0
            if f.visible:
                if not nose_shut.has(f): nose_shut[f] = f.position.x      # (exported at tier 1's muzzle)
                f.position.x = nose_shut[f] + NOSE_TIP[int(look.headgun)] - NOSE_TIP[1]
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
    nose_glow.position = Vector3(4.3, 0.05, -0.5 if side == "L" else 0.5)
    (nose_glow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.62, 0.22, 0.2 + 0.09 * int(look.get("headgun", 0)))
    nose_kick[side] = 0.008 + 0.006 * int(look.get("headgun", 0))
    nose_lit[side] = 0.07

# Where the rounds leave, in the world: one point, or two for the twin barrels.
func nose_muzzles(side: String) -> Array:
    var gun := part("HeadlightGun_" + side)
    var tier := int(look.get("headgun", 0))
    if gun == null:
        return [at(Vector3(2.95, 0.74, -0.4 if side == "L" else 0.4))]
    var out := []
    for z in ([-NOSE_TWIN, NOSE_TWIN] if tier == 4 else [0.0]):
        out.append(gun.global_transform * Vector3(NOSE_TIP[tier], 0.0, z))
    return out

# ---------- damage
func _zone_pivots(zone: String) -> Array:
    var def: Dictionary = ZONE_NODES[zone]
    if zone != "bumpF":
        return all(def.pivot)
    var out := []
    var want: String = "Front_" + tier_name(int(look.get("front", 0)))
    for id in by_name:
        if id == want or id.begins_with(want + "_"):
            out.append_array(by_name[id])
    return out

func _zone_skin(zone: String) -> MeshInstance3D:
    var def: Dictionary = ZONE_NODES[zone]
    if not def.has("skin"):
        return null
    var id: String = def.skin
    if id.contains("%d"):
        id = id % int(look.get("engine", 1))
    return part(id) as MeshInstance3D

# Draw the damage in Game.state on the car. Pass the node that should own flying debris (the run) to throw
# parts that have just torn off; pass null to simply show the car as it stands (garage, start of a run).
func show_damage(debris_parent: Node, drift := 0.0) -> void:
    for zone in ZONE_NODES:
        var st: int = Game.zone_state(zone)
        var torn: bool = Game.zone_torn(zone)
        if shown_dmg.get(zone, -1) == st:
            continue
        var was: int = shown_dmg.get(zone, 0)
        shown_dmg[zone] = st
        var def: Dictionary = ZONE_NODES[zone]
        var pivots := _zone_pivots(zone)
        if torn and debris_parent != null and was != 2:
            _throw(zone, pivots, debris_parent, drift)
        for n in pivots:
            n.visible = not torn
        if torn:
            continue
        # dents: the skin and its bullet-hole layers are pushed in together
        var skin := _zone_skin(zone)
        if skin:
            var dents := _dent_list(skin, zone, st)
            _set_dented(skin, dents, "%s:%d" % [zone, st])
            for h in skin.get_parent().get_children():
                if h is MeshInstance3D and String(h.name).begins_with("Holes_L"):
                    _set_dented(h, dents, "%s:%d:%s" % [zone, st, h.name])
        if def.has("ajar"):
            var p := part(def.pivot)
            if p and not (zone == "hood" and hood_open != 0.0):
                p.rotation = def.ajar if st > 0 else Vector3.ZERO
        if def.has("sag"):
            for n in pivots:
                if not rest.has(n):
                    rest[n] = n.transform
                var at: Vector3 = def.sag_at
                n.transform = rest[n] * (Transform3D(Basis(), at) * Transform3D(Basis(Vector3.RIGHT, float(def.sag)), Vector3.ZERO) * Transform3D(Basis(), -at)) if st > 0 else rest[n]
    if Game.zone_torn("hood"):
        engine_bay(true)
    elif hood_open == 0.0:
        engine_bay(false)
    for k in GLASS_NODES:
        var gs: int = Game.glass_state(k)
        for pane in GLASS_NODES[k]:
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
    _smoke(wear == 2 or (Game.zone_state("hood") > 0 and wear > 0))

func _ripped_owner(holes: Node) -> bool:
    for zone in ZONE_NODES:
        if Game.zone_state(zone) == 2 and not Game.zone_torn(zone):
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
    var def: Dictionary = ZONE_NODES[zone]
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
        smoke = CPUParticles3D.new()
        smoke.amount = 26
        smoke.lifetime = 1.7
        smoke.local_coords = false
        smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        smoke.emission_box_extents = Vector3(0.22, 0.02, 0.25)
        smoke.direction = Vector3.UP
        smoke.spread = 18.0
        smoke.initial_velocity_min = 0.5
        smoke.initial_velocity_max = 0.9
        smoke.gravity = Vector3(0, 0.6, 0)
        smoke.scale_amount_min = 0.25
        smoke.scale_amount_max = 0.5
        var grow := Curve.new()
        grow.add_point(Vector2(0, 0.35))
        grow.add_point(Vector2(1, 2.2))
        smoke.scale_amount_curve = grow
        var fade := Gradient.new()
        fade.set_color(0, Color(0.16, 0.15, 0.14, 0.0))
        fade.add_point(0.15, Color(0.16, 0.15, 0.14, 0.55))
        fade.set_color(fade.get_point_count() - 1, Color(0.2, 0.19, 0.18, 0.0))
        smoke.color_ramp = fade
        var q := QuadMesh.new()
        q.size = Vector2(0.6, 0.6)
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
        m.vertex_color_use_as_albedo = true
        m.albedo_color = Color.WHITE
        var puff := GradientTexture2D.new()      # a soft round puff, so the smoke is not made of squares
        puff.fill = GradientTexture2D.FILL_RADIAL
        puff.fill_from = Vector2(0.5, 0.5)
        puff.fill_to = Vector2(0.5, 0.0)
        puff.width = 64
        puff.height = 64
        var soft := Gradient.new()
        soft.set_color(0, Color(1, 1, 1, 1))
        soft.set_color(1, Color(1, 1, 1, 0))
        puff.gradient = soft
        m.albedo_texture = puff
        q.material = m
        smoke.mesh = q
        smoke.position = Vector3(1.75, 1.02, 0.0)      # over the engine, car space
        body.add_child(smoke)
    smoke.emitting = on

# In a run the air carries the smoke back over the roof.
func smoke_wind(speed: float) -> void:
    if smoke:
        smoke.gravity = Vector3(0, 0.6, 9.0 * speed)
