class_name GarageRoom
extends Node3D
# The depot garage around the car: one room with its light baked into its textures, so it costs six draw calls and no lights.
# Real lights only touch what moves: the car, the trailer and the two leads. Walls between the camera and the car are hidden.
# Size: 10.6 wide, 12.6 long, 6 high. The car stands at the origin, nose to -z.

const ROOM := "res://assets/garage/depot.glb"
const WALLS := ["floor", "north", "south", "west", "east", "roof"]
const PEOPLE := {"greaser": "res://assets/people/greaser.glb", "seventies": "res://assets/people/seventies.glb"}      # where they stand beside a car is in its file ("garage", "people")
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
var shade: MeshInstance3D      # the soft dark patch under the car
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
    shade = blob(Vector3(0, 0.013, 0), Game.car().garage.shade, 0.55, self)
    GarageFloor.under(self, Game.car())      # (the first car's shadow is part of the floor's picture)

func _sun(turn: Vector3, color: Color, energy: float) -> void:
    var d := DirectionalLight3D.new()
    d.rotation_degrees = turn
    d.light_color = color
    d.light_energy = energy
    add_child(d)

# A soft dark patch on the floor, instead of a real shadow.
static func blob(at: Vector3, size: Vector2, dark: float, parent: Node3D) -> MeshInstance3D:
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
    return n

func set_town(town: String) -> void:
    signs[0].text = town.to_upper()
    RunWarm.spell(signs[0], "ABCDEFGHIJKLMNOPQRSTUVWXYZ.")      # (every town's, so that no garage has to make some when it opens)
    RunWarm.spell(signs[1])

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

# Who stands where in a view. "look" is Game.look(): gloves and sunglasses show on both of them.
func place(view: String, look: Dictionary) -> void:
    var here := {}
    if bool(Game.CFG.garage_people):
        for p in Game.car().garage.people.get(view, []):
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

# ---------- the trailer on the hitch: the one you will tow, with its load and as worn as it is (RunTrailer). kind is "" for none.
func set_trailer(kind: String, _load_name := "") -> void:
    var job = Game.slot_job("trailer") if kind != "" else null
    var key := "%s/%s/%s/%.2f" % [job.trailer, job.name, str(job.id), RunTrailer.wear_of(job)] if job != null else ""
    if key == trailer_kind: return
    trailer_kind = key
    if trailer:
        trailer.queue_free()
        trailer = null
    if job == null: return
    trailer = RunTrailer.parked(job)
    trailer.position = Vector3(0, 0, float(Game.car().size.ball))
    add_child(trailer)
    blob(Vector3(0, 0.014, (RunTrailer.FROM + RunTrailer.TO) / 2.0), Vector2(3.4, RunTrailer.TO - RunTrailer.FROM + 1.2), 0.75, trailer)
