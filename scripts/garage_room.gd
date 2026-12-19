class_name GarageRoom
extends Node3D
# The depot garage around the car: one room with its light baked into its textures, so it costs six draw calls and no lights.
# Real lights only touch what moves: the car, the trailer and the two leads. Walls between the camera and the car are hidden.
# Size: 10.6 wide, 12.6 long, 6 high. The car stands at the origin, nose to -z.

const ROOM := "res://assets/garage/depot.glb"
const WALLS := ["floor", "north", "south", "west", "east", "roof"]
const PEOPLE := {"greaser": "res://assets/people/greaser.glb", "seventies": "res://assets/people/seventies.glb"}
# Where the leads stand in each view: [who, x, z, turned (degrees)].
const PLACES := {
    "jobs": [["seventies", 2.35, -1.6, 25]],
    "custom": [["seventies", -2.5, 0.6, 160]],
    "service": [["seventies", -2.5, 0.6, 160]],
    "crew": [["greaser", 2.2, -2.0, 140], ["seventies", 1.35, -2.5, 165]],
    "arrive": [["greaser", 2.45, 0.9, 150], ["seventies", -2.2, -1.1, 185]]}
# How they stand: bone -> degrees turned from the rest pose.
const POSES := {      # arms: less than 0 on x swings forward, and an elbow or knee only bends the way a person's does (elbow below 0)
    "greaser": {"LeftUpperArm": [16, 0, 16], "LeftLowerArm": [-62, 0, -34], "RightUpperArm": [16, 0, -16], "RightLowerArm": [-62, 0, 34], "LeftUpperLeg": [0, 0, 5],
        "RightUpperLeg": [14, 0, -4], "RightLowerLeg": [-12, 0, 0], "Head": [0, 16, 0], "Chest": [-3, 4, 0]},
    "seventies": {"LeftUpperArm": [4, 0, 8], "LeftLowerArm": [-14, 0, 0], "RightUpperArm": [12, 0, -38], "RightLowerArm": [-58, 0, 72], "LeftUpperLeg": [10, 0, 5],
        "LeftLowerLeg": [-10, 0, 0], "RightUpperLeg": [0, 0, -5], "Head": [3, -18, 0], "Chest": [0, -6, 0]}}
const GEAR := ["Hands_Bare", "Hands_Gloved", "Sunglasses", "Handgun_Holstered"]

const DIM := Color(0.6, 0.6, 0.62)

var walls := {}
var people := {}
var trailer: Node3D
var trailer_kind := ""
var env: Environment
var signs := []

func _ready() -> void:
    var room: Node3D = load(ROOM).instantiate()
    add_child(room)
    for n in room.find_children("*", "MeshInstance3D", true, false):
        var side := String(n.name).get_slice("_", 1).to_lower()
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.albedo_texture = load("res://assets/garage/depot_%s.webp" % side)
        m.albedo_color = DIM      # the room stays behind the car and the words
        n.material_override = m
        n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        walls[side] = n
    env = Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("12100e")
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    var sky := Sky.new()
    var ps := PanoramaSkyMaterial.new()
    ps.panorama = load("res://assets/garage/depot_light.png")      # the room as the car's paint sees it
    sky.sky_material = ps
    sky.radiance_size = Sky.RADIANCE_SIZE_128
    sky.process_mode = Sky.PROCESS_MODE_QUALITY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 1.5
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    for z in [-1.2, 2.6]:      # the two lamps over the car
        var lamp := SpotLight3D.new()
        lamp.position = Vector3(0, 3.86, z)
        lamp.rotation_degrees = Vector3(-90, 0, 0)
        lamp.light_color = Color(1, 0.80, 0.56)
        lamp.light_energy = 2.2
        lamp.spot_angle = 74
        lamp.spot_range = 9.0
        lamp.spot_attenuation = 0.9
        lamp.shadow_enabled = z < 0.0
        add_child(lamp)
    _sun(Vector3(-28, 50, 0), Color(1, 0.87, 0.70), 0.35)
    _sun(Vector3(-28, -140, 0), Color(1, 0.87, 0.70), 0.30)
    _sun(Vector3(-35, 90, 0), Color(0.6, 0.75, 1.0), 0.25)
    for s in [[4.60, 100, Color("e6dcc0")], [4.24, 52, Color("d6c9a4")]]:
        var l := Label3D.new()
        l.font = load("res://assets/fonts/overpass-latin-800-normal.woff")
        l.font_size = s[1]
        l.pixel_size = 0.004
        l.outline_size = 0
        l.modulate = s[2]
        l.position = Vector3(0, s[0], -5.0)
        add_child(l)
        signs.append(l)
    signs[1].text = "COURIER DEPOT"
    blob(Vector3(0, 0.013, 0), Vector2(3.0, 6.6), 0.55, self)

func _sun(turn: Vector3, color: Color, energy: float) -> void:
    var d := DirectionalLight3D.new()
    d.rotation_degrees = turn
    d.light_color = color
    d.light_energy = energy
    add_child(d)

# A soft dark patch on the floor, instead of a real shadow.
static func blob(at: Vector3, size: Vector2, dark: float, parent: Node3D) -> void:
    var n := MeshInstance3D.new()
    var q := PlaneMesh.new()
    q.size = size
    n.mesh = q
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    var g := GradientTexture2D.new()
    g.fill = GradientTexture2D.FILL_RADIAL
    g.fill_from = Vector2(0.5, 0.5)
    g.fill_to = Vector2(0.5, 0.0)
    var gr := Gradient.new()
    gr.set_color(0, Color(0, 0, 0, dark))
    gr.set_color(1, Color(0, 0, 0, 0))
    gr.add_point(0.45, Color(0, 0, 0, dark * 0.75))
    g.gradient = gr
    m.albedo_texture = g
    n.material_override = m
    n.position = at
    parent.add_child(n)

func set_town(town: String) -> void:
    signs[0].text = town.to_upper()

const LENS := 43.0           # degrees across a phone's width

# Points a camera at "focus" so that it lands in the middle of "open", the free part of the screen. A phone's width always sees
# the same slice of the room; a wider window sees more of it to the sides.
func aim(cam: Camera3D, open: Rect2, yaw: float, pitch: float, dist: float, focus: Vector3) -> void:
    var screen := cam.get_viewport().get_visible_rect().size
    if screen.x < 1.0 or open.size.y < 1.0:
        return
    var squat := clampf(open.size.y / open.size.x / 0.62, 0.72, 1.0)      # little height to spare: stand back a bit
    cam.position = focus + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist / squat
    cam.look_at(focus)
    var near := 0.1
    var wide := 2.0 * near * tan(deg_to_rad(LENS) / 2.0) * screen.x / open.size.x
    var per := wide / screen.x      # of the near plane, per layout unit
    var mid := open.get_center()
    cam.set_frustum(wide, Vector2((screen.x / 2.0 - mid.x) * per, (mid.y - screen.y / 2.0) * per), near, 60.0)
    show_for(cam)

# Where a point of the room is on the screen (the engine's own unproject ignores the camera's shifted middle).
static func on_screen(cam: Camera3D, open: Rect2, p: Vector3) -> Vector2:
    var v := cam.global_transform.affine_inverse() * p
    return open.get_center() + Vector2(v.x, -v.y) / maxf(0.01, -v.z) * open.size.x / (2.0 * tan(deg_to_rad(LENS) / 2.0))

# Hides what stands between this camera and the car.
func show_for(cam: Camera3D) -> void:
    var p := cam.global_position
    walls.north.visible = p.z > -4.5
    for l in signs: l.visible = walls.north.visible
    walls.south.visible = p.z < 6.3
    walls.west.visible = p.x > -3.6
    walls.east.visible = p.x < 4.6
    walls.roof.visible = p.y < 3.8

# Who stands where for a view of PLACES. "look" is Game.look(): gloves and sunglasses show on both of them.
func place(view: String, look: Dictionary) -> void:
    var here := {}
    if bool(Game.CFG.garage_people):
        for p in PLACES.get(view, []):
            here[p[0]] = p
    for who in PEOPLE:
        if not here.has(who):
            if people.has(who): people[who].visible = false
            continue
        if not people.has(who):
            people[who] = _person(who)
        var n: Node3D = people[who]
        n.visible = true
        n.position = Vector3(here[who][1], 0, here[who][2])
        n.rotation_degrees.y = here[who][3]
        var wears := {"Hands_Bare": not bool(look.get("gloves", false)), "Hands_Gloved": bool(look.get("gloves", false)), "Sunglasses": bool(look.get("shades", false)),
            "Handgun_Holstered": who == "greaser" and bool(look.get("driver_handgun", false))}
        for g in GEAR:
            var x := n.find_child(g, true, false)
            if x: x.visible = wears[g]

func _person(who: String) -> Node3D:
    var n: Node3D = load(PEOPLE[who]).instantiate()
    add_child(n)
    for m in n.find_children("*", "MeshInstance3D", true, false):
        m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
    for b in POSES[who]:
        var i := sk.find_bone(b)
        var e: Array = POSES[who][b]
        if i >= 0:
            sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(deg_to_rad(e[0]), deg_to_rad(e[1]), deg_to_rad(e[2]))))
    blob(Vector3(0, 0.014, 0), Vector2(1.1, 1.0), 0.7, n)
    return n

# ---------- the trailer on the hitch, loaded with what it carries. kind is "" for none.
func set_trailer(kind: String, load_name := "") -> void:
    var key := kind + "/" + load_name if kind != "" else ""
    if key == trailer_kind:
        return
    trailer_kind = key
    if trailer:
        trailer.queue_free()
        trailer = null
    if kind == "":
        return
    trailer = Node3D.new()
    trailer.position = Vector3(0, 0, 3.12)      # the tow ball
    add_child(trailer)
    blob(Vector3(0, 0.014, 2.9), Vector2(3.4, 5.4), 0.75, trailer)
    var n := MeshInstance3D.new()
    n.mesh = RunShapes.build(_frame_parts() + _load_parts(kind, load_name))
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    trailer.add_child(n)

func _drum(radius: float, length: float, at: Vector3, color: String, turn: Vector3) -> void:
    var n := MeshInstance3D.new()
    var c := CylinderMesh.new()
    c.top_radius = radius
    c.bottom_radius = radius
    c.height = length
    c.radial_segments = 20
    c.rings = 1
    n.mesh = c
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(color)
    m.roughness = 0.85
    n.material_override = m
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.position = at
    n.rotation_degrees = turn
    trailer.add_child(n)

func _frame_parts() -> Array:
    var o := []
    for s in [-1, 1]:
        o.append(["box", [s * 0.25, 0.42, 0.6], [0.09, 0.09, 1.25], "4a3426", [0, s * 24, 0]])
        o.append(["box", [s * 0.93, 0.52, 2.9], [0.08, 0.16, 3.6], "4a3426"])
        o.append(["box", [s * 0.80, 0.56, 4.71], [0.2, 0.1, 0.03], "a02018"])
        for z in [2.6, 3.4]:
            _drum(0.33, 0.22, Vector3(s * 0.98, 0.33, z), "1b1a19", Vector3(0, 0, 90))
            _drum(0.17, 0.25, Vector3(s * 0.98, 0.33, z), "6f695e", Vector3(0, 0, 90))
    return o

func _load_parts(kind: String, load_name: String) -> Array:
    var o := []
    var planks := func():
        for i in range(9):
            o.append(["box", [-0.84 + i * 0.21, 0.62, 2.9], [0.2, 0.06, 3.6], ["6d4c2e", "75542f", "7c5a36"][i % 3]])
    match kind:
        "Box":
            o.append(["box", [0, 1.45, 2.9], [1.96, 1.7, 3.62], "8a7f68"])
            o.append(["box", [0, 2.32, 2.9], [2.0, 0.06, 3.66], "5f5848"])
            for i in range(6):
                for s in [-1, 1]: o.append(["box", [s * 0.995, 1.45, 1.35 + i * 0.62], [0.03, 1.66, 0.07], "6f664f"])
            for x in [-0.49, 0.49]:
                o.append(["box", [x, 1.45, 4.72], [0.92, 1.6, 0.03], "7c725b"])
                o.append(["box", [x * 0.35, 1.45, 4.75], [0.04, 1.5, 0.04], "33302a"])
            o.append(["box", [0.55, 1.0, 4.74], [0.5, 0.4, 0.02], "7a4a2c"])
        "Tanker":
            o.append(["box", [0, 0.62, 2.9], [1.9, 0.06, 3.6], "3a352e"])
            _drum(0.82, 3.3, Vector3(0, 1.42, 2.9), "8f948f", Vector3(90, 0, 0))
            for z in [1.6, 2.9, 4.2]: _drum(0.85, 0.08, Vector3(0, 1.42, z), "4c4f4c", Vector3(90, 0, 0))
            o.append(["box", [0, 2.28, 2.9], [0.4, 0.14, 0.4], "5a5d5a"])
            o.append(["box", [0, 1.42, 4.56], [0.6, 0.34, 0.02], "b07a1c"])
        "Car hauler":
            planks.call()
            for c in [["6b3a2a", 1.75, 0.0], ["4a5560", 3.85, 4.0]]:
                o.append(["box", [0, 0.98, c[1]], [1.5, 0.42, 1.95], c[0], [0, c[2], 0]])
                o.append(["box", [0, 1.36, c[1] + 0.1], [1.25, 0.4, 1.0], "1f1d1c", [0, c[2], 0]])
                o.append(["box", [0, 1.57, c[1] + 0.1], [1.2, 0.05, 0.95], c[0], [0, c[2], 0]])
        _:
            planks.call()
            if load_name == "Scrap steel":
                var r := RandomNumberGenerator.new()
                r.seed = 7
                for i in range(34):
                    o.append(["box", [r.randf_range(-0.6, 0.6), 0.75 + 0.02 * i, r.randf_range(1.5, 4.3)], [r.randf_range(0.2, 0.9), r.randf_range(0.04, 0.2), r.randf_range(0.3, 1.2)],
                        ["6a4a36", "5c5f5c", "7a4a2c", "43474a", "8a8c86"][i % 5], [r.randf_range(-18, 18), r.randf_range(0, 180), r.randf_range(-18, 18)]])
            else:
                for iy in range(5):
                    for ix in range(6):
                        o.append(["box", [-0.67 + ix * 0.268, 0.71 + iy * 0.122, 2.9 + 0.05 * ((ix * 7 + iy) % 3)], [0.25, 0.10, 3.25 - 0.16 * ((iy + ix * 2) % 3)],
                            ["c49a62", "b78a52", "cfa86e", "a97d48"][(ix * 3 + iy * 5) % 4]])
            for z in [1.9, 3.9]:
                o.append(["box", [0, 1.28, z], [1.70, 0.03, 0.07], "a8401f"])
                for s in [-1, 1]: o.append(["box", [s * 0.85, 0.92, z], [0.03, 0.72, 0.07], "a8401f"])
    return o
