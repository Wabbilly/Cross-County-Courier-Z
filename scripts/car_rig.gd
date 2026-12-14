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
const SHADOW_CASTERS := ["Body", "Body_Shell", "Roof", "Bumper_Rear", "TrunkLid_Skin", "Door_", "Fender_", "Quarter_", "Hood_T", "Wheel_", "Front_", "Roof_T"]

static var rig_data := {}

var model: Node3D
var body: Node3D
var by_name := {}        # name -> Array of nodes (a few names repeat, such as the two roof gas cans)
var mats := {}           # material name -> material
var look := {}
var base_y := {}
var bay_open := false
var rest := {}           # name -> the transform the node was exported with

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
    for id in ["Driver_Handgun", "Gunner_Handgun", "BackSeat_Armed_Handgun", "Window_FL", "Window_RL", "Window_R_Long"]:
        var n := part(id)
        if n:
            rest[id] = n.transform
    apply()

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
            show = 1 if look.get("gunner_handgun", false) else 0
        else:
            for pre in ALWAYS_OFF:
                if id.begins_with(pre):
                    show = 0
        if show >= 0:
            for n in by_name[id]:
                if n is Node3D:
                    n.visible = show == 1
    _hold("Driver_Handgun", "Window_FL", look.get("driver_handgun", false), Game.CFG.rig.driver_gun)
    _hold("BackSeat_Armed_Handgun", "Window_RL", String(look.get("seat", "")) == "armed", Game.CFG.rig.back_seat_gun)
    _paint(Color(String(look.get("paint", Game.CFG.paints[0].color))))
    _stance(int(look.get("stance", 1)), int(look.get("roof", 0)))
    engine_bay(bay_open)

# A handgun held out of a window: put the gun at its firing spot (car space) and drop that window.
# Until the crew's arms are animated the gun simply sits where the hand will be.
func _hold(gun_id: String, window_id: String, on: bool, spot: Dictionary) -> void:
    var g := part(gun_id)
    if g and on:
        var parent := g.get_parent() as Node3D
        var want := Transform3D(Basis(Vector3.UP, float(spot.yaw)), Vector3(spot.pos[0], spot.pos[1], spot.pos[2]))
        g.global_transform = body.global_transform * want if parent else want
    var w := part(window_id)
    if w and rest.has(window_id):
        w.position.y = rest[window_id].origin.y - (float(Game.CFG.rig.window_drop) if on else 0.0)

# The gunner's fallback handgun, shown out the passenger window while the machine gun is out of ammo.
func gunner_handgun(on: bool) -> void:
    var g := part("Gunner_Handgun")
    if g == null or g.visible == on:
        return
    g.visible = on
    if on:
        var spot: Dictionary = Game.CFG.rig.gunner_gun
        g.global_transform = body.global_transform * Transform3D(Basis(Vector3.UP, float(spot.yaw)), Vector3(spot.pos[0], spot.pos[1], spot.pos[2]))

func _paint(c: Color) -> void:
    for id in PAINT_MATS:
        if mats.has(id):
            mats[id].albedo_color = c
    var stripe := Color("e9e8e3") if c.get_luminance() < 0.12 else Color("101112")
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
func engine_bay(on: bool) -> void:
    bay_open = on
    for id in by_name:
        if id == "EngineBay" or id == "Engine_T%d" % int(look.get("engine", 1)):
            for n in by_name[id]:
                n.visible = on

func open_part(id: String, angle: float) -> void:
    var n := part(id)
    if not n:
        return
    if id == "Hood" and angle != 0.0:
        engine_bay(true)
    var tw := create_tween()
    tw.tween_property(n, "rotation:z", angle, 0.45).set_trans(Tween.TRANS_SINE)
    if id == "Hood" and angle == 0.0:
        tw.tween_callback(engine_bay.bind(false))
