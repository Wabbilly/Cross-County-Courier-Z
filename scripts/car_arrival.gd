class_name CarArrival
extends Control
# A new car rolls into the garage (note N58): the door goes up, daylight falls in, it drives in with its lights on and stands. Two or three seconds, and a tap skips it. Then the page asks whether to
# drive it now (GarageCars._ask), and it stays like this until he has said so. Numbers: CFG.shop.arrival.
# The room is one picture baked into six pieces, so the door is cut out of its north side here, once: every slat becomes a piece of its own, and the wall behind it gets a real hole with
# the road outside. When it is over the old wall is put back. A room without such a door (somebody has built another one) simply has none: the car rolls in all the same.

const DOOR := Rect2(-2.0, 0.0, 4.0, 3.5)      # the doorway in the north wall, metres: across, and up from the floor
const WALL := -5.2                             # where that wall is
const SLAT := [0.0325, 0.152]                  # the lowest edge of the first slat, and from one to the next
const TOP := 3.62                              # above this a slat is behind the box over the door
const KEY := "arrival"      # its engine among the loops that are playing (Sfx.loop)
const LIT := 30.0                              # metres, see _by_the_lamps()
const VIEW := [0.55, 0.115, 9.3, Vector3(-0.15, 1.12, -0.75)]      # the camera, as in a car's "views": from inside, looking at the door

static var _cut := {}      # the pieces, kept for the next time: {"wall", "slats": [mesh, ...]}

var g: Node                # the garage
var car := ""
var rig: CarRig
var t := 0.0
var rolling := true
var was := 0.0             # where the car was a frame ago
var clicks := 0
var stage: Node3D          # everything that is only here for this
var slats := []
var old_wall: MeshInstance3D
var floor_was := Color.WHITE
var under: GarageFloor     # its shadow, and clean floor where the other car's is painted
var beam: StandardMaterial3D
var lights: Array = []

static func K() -> Dictionary: return Game.CFG.shop.arrival

static func begin(garage: Node, id: String) -> void:
    var a := CarArrival.new()
    a.g = garage
    a.car = id
    garage.choice.erase("buy")
    garage.choice["car"] = id
    garage.choice["new"] = true
    garage.arrival = a
    garage.layer.add_child(a)
    garage.refresh()

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP      # (a tap is for this and for nothing behind it)
    rig = g.rig
    stage = Node3D.new()
    g.add_child(stage)
    _door()
    lights = heads(rig.car)
    for n in lights: rig.add_child(n)
    rig.rotation.y = PI      # nose to the camera
    under = GarageFloor.under(g.room, rig.car, true)
    _by_the_lamps(true)
    was = -float(K().from) + WALL
    _pose(0.0)
    g.goal = {"yaw": VIEW[0], "pitch": VIEW[1], "dist": VIEW[2], "focus": VIEW[3]}
    g._place_camera(1.0)
    Sfx.loop(KEY, "engine_t1", 0.6, 0.9)

func _gui_input(ev: InputEvent) -> void:
    if ev is InputEventScreenTouch and ev.pressed or ev is InputEventMouseButton and ev.pressed: stand()

func _process(dt: float) -> void:
    if not rolling: return
    t += dt
    _pose(t)
    if t >= float(K().door) * 0.55 + float(K().roll) + float(K().rest): stand()

# Where everything is so many seconds in.
func _pose(at: float) -> void:
    var up := smoothstep(0.0, 1.0, clampf(at / float(K().door), 0.0, 1.0))
    for i in range(slats.size()):
        slats[i].position.y = up * TOP
        slats[i].visible = float(SLAT[0]) + float(SLAT[1]) * (i - 1) + up * TOP < TOP
    if beam: beam.albedo_color.a = 0.5 * up
    var floor_: MeshInstance3D = g.room.walls.get("floor")
    if floor_:
        floor_.material_override.albedo_color = floor_was.lerp(Color(floor_was.r * 1.35, floor_was.g * 1.3, floor_was.b * 1.2), up)
        under.bare.material_override.albedo_color = floor_.material_override.albedo_color
    if up > 0.0 and up < 1.0 and int(up * 12.0) > clicks:      # the slats go over the drum
        clicks = int(up * 12.0)
        Sfx.play("gear", 0.12, 0.0, 0.85, null, -5.0)
    var u := clampf((at - float(K().door) * 0.55) / float(K().roll), 0.0, 1.0)
    var z := (WALL - float(K().from)) * pow(1.0 - u, 2.6)      # fast outside, slower and slower in here
    rig.position = Vector3(0, 0, z)
    under.move(z, true)
    if rig.crew and rig.crew.has_method("roll"): rig.crew.roll(z - was)
    was = z
    var after := at - float(K().door) * 0.55 - float(K().roll) * 0.93      # it stops, and its nose comes up again
    if rig.body: rig.body.rotation.z = -float(K().dip) * exp(-5.0 * after) * cos(13.0 * after) if after > 0.0 else -float(K().dip) * u * u
    if rolling: Sfx.loop(KEY, "engine_t1" if u < 0.8 else "engine_t1_idle", lerpf(0.9, 0.5, u), lerpf(1.15, 0.8, u))

# It stands: the question comes up in the drawer.
func stand() -> void:
    if not rolling: return
    rolling = false
    _pose(99.0)
    if rig.body: rig.body.rotation.z = 0.0
    for l in lights: l.visible = false
    Sfx.stop(KEY)
    Sfx.play("arrive", 0.0, 0.0, 1.0, null, -4.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    g.refresh()

# He has said what he wants, or gone to another page: the room is as it was.
func done() -> void:
    if g.arrival != self: return
    g.arrival = null
    rolling = false
    Sfx.stop(KEY)
    rig.position = Vector3.ZERO
    rig.rotation.y = 0.0
    if rig.body: rig.body.rotation.z = 0.0
    _by_the_lamps(false)
    for l in lights: l.queue_free()
    if old_wall: g.room.walls.north = old_wall
    var floor_: MeshInstance3D = g.room.walls.get("floor")
    if floor_: floor_.material_override.albedo_color = floor_was
    GarageFloor.under(g.room, rig.car)
    stage.queue_free()
    _blink()
    queue_free()

func _blink() -> void:      # the car stands the other way round now, and the camera with it: a moment of dark hides that
    var dark := ColorRect.new()
    dark.color = Color.BLACK
    dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    g.layer.add_child(dark)
    g.layer.move_child(dark, 0)      # behind the drawer and the plate: only the room goes dark
    var tw := dark.create_tween()
    tw.tween_interval(0.05)
    tw.tween_property(dark, "modulate:a", 0.0, 0.3)
    tw.tween_callback(dark.queue_free)
    g._look_at_tab()
    g._place_camera(1.0)

# Outside the door no lamp of the garage reaches the car, and on its way in first one does and then the other. For a phone each of the three is another shader for every kind of surface the car has: until
# Dec 29 a bought pickup stopped the picture 38 times while it rolled in. So all of it counts as near the lamps from the start, its shadow and what is outside as well. Nothing looks different: how bright
# a point is goes by its own distance. The surfaces that only this has are drawn once beforehand, while he looks at the car (scripts/draw_garage.gd).
func _by_the_lamps(on: bool) -> void:
    for n in rig.find_children("*", "GeometryInstance3D", true, false) + [under.dark, g.room.shade]: n.extra_cull_margin = LIT if on else 0.0

# ---------- its lights
static func heads(of: Dictionary) -> Array:
    var out := []
    var on: Dictionary = of.title      # (where they are on this car: scripts/title_drive.gd shows them the same way)
    for x in on.heads:
        for k in [[0.42, Color(1.0, 0.93, 0.75, 0.75)], [1.7, Color(1.0, 0.76, 0.42, 0.16)]]:      # the lamp, and its glare
            var n := MeshInstance3D.new()
            n.mesh = QuadMesh.new()
            n.mesh.size = Vector2.ONE * k[0]
            var m := Fx.puff_material(true)
            m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
            m.vertex_color_use_as_albedo = false
            m.albedo_color = k[1]
            n.material_override = m
            n.position = Vector3(float(x), float(on.high), float(on.ahead))
            out.append(n)
    return out

# ---------- the door
func _door() -> void:
    var room: GarageRoom = g.room
    old_wall = room.walls.get("north")
    if room.walls.get("floor"): floor_was = room.walls.floor.material_override.albedo_color
    if old_wall == null: return
    if _cut.is_empty(): _cut = cut(old_wall.mesh)
    if _cut.slats.is_empty():
        old_wall = null
        return
    old_wall.visible = false
    var wall := MeshInstance3D.new()
    wall.mesh = _cut.wall
    wall.material_override = old_wall.material_override
    wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    stage.add_child(wall)
    room.walls.north = wall      # (the room hides whatever stands between the camera and the car: now it is this one)
    for m in _cut.slats:
        var s := MeshInstance3D.new()
        s.mesh = m
        s.material_override = old_wall.material_override
        s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        wall.add_child(s)
        slats.append(s)
    var all := yard()
    for n in all: wall.add_child(n)
    beam = all[-1].material_override
    beam.albedo_color.a = 0.0

# What is outside: a hazy sky, bright at the bottom, a few flat hills, and the ground in the sun. And, the last one, what of that light falls on the floor in here.
static func yard() -> Array:
    var out := [_plane(Vector3(0, 6.0, -34.0), Vector2(90, 30), false, [Color("a9c0c4"), Color("e6d8b4"), Color("fdf1d3"), Color("fdf1d3")], [0.0, 0.5, 0.7, 1.0])]
    out.append(_hills(-32.5))      # (the garage's camera sees no farther than 60 metres)
    out.append(_plane(Vector3(0, -0.02, WALL - 15.0), Vector2(90, 30), true, [Color("f3dcb0"), Color("e6bd86"), Color("d9a970")], [0.0, 0.55, 1.0]))
    var pool := _plane(Vector3(0, 0.012, WALL + 3.1), Vector2(4.6, 6.2), true, [Color(1.0, 0.86, 0.6, 1.0), Color(1.0, 0.8, 0.5, 0.35), Color(1.0, 0.75, 0.45, 0.0)], [0.0, 0.45, 1.0])
    var m: StandardMaterial3D = pool.material_override
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    m.render_priority = -2      # (over the clean floor, under the car's shadow: scripts/garage_floor.gd)
    out.append(pool)
    for n in out: n.extra_cull_margin = LIT
    return out

static func _plane(at: Vector3, size_: Vector2, flat: bool, colors: Array, stops: Array) -> MeshInstance3D:      # a coloured sheet, lying or standing. Its colours run from the door outward, or from the top down
    var n := MeshInstance3D.new()
    var q := PlaneMesh.new()
    q.size = size_
    if not flat: q.orientation = PlaneMesh.FACE_Z
    n.mesh = q
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    var tex := GradientTexture2D.new()
    tex.fill_from = Vector2(0, 0)
    tex.fill_to = Vector2(0, 1)
    tex.width = 4
    tex.height = 64
    var gr := Gradient.new()
    gr.offsets = PackedFloat32Array(stops)
    gr.colors = PackedColorArray(colors)
    tex.gradient = gr
    m.albedo_texture = tex
    n.material_override = m
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.position = at
    return n

static func _hills(z: float) -> MeshInstance3D:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for h in [[-24.0, 12.0, 2.6], [-11.0, 7.0, 1.6], [2.0, 9.0, 2.0], [14.0, 6.0, 1.3], [24.0, 11.0, 2.7]]:      # where, how wide, how high: steep sides and a flat top
        var a := [Vector3(h[0] - h[1] * 0.62, 0, z), Vector3(h[0] - h[1] * 0.4, h[2], z), Vector3(h[0] + h[1] * 0.36, h[2] * 0.94, z), Vector3(h[0] + h[1] * 0.62, 0, z)]
        for i in [0, 1, 2, 0, 2, 3]: st.add_vertex(a[i])
    var n := MeshInstance3D.new()
    n.mesh = st.commit()
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.albedo_color = Color("dcb68b")
    n.material_override = m
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return n

# Takes the north side apart: {"wall": without the door and with a hole where it was, "slats": [one mesh a slat, from the bottom up]}. No slats: this wall has no such door.
static func cut(src: Mesh) -> Dictionary:
    var arr := src.surface_get_arrays(0)
    var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
    var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
    var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
    var keep := PackedInt32Array()
    var many := int(ceilf((DOOR.size.y - float(SLAT[0])) / float(SLAT[1]))) + 1      # (the first one is the bar at the bottom)
    var parts := []
    for i in range(many): parts.append(PackedInt32Array())
    var face := []      # the wall's front, a triangle of it: what its picture is measured by
    for k in range(0, idx.size(), 3):
        var a := v[idx[k]]
        var b := v[idx[k + 1]]
        var c := v[idx[k + 2]]
        var low := a.min(b).min(c)
        var high := a.max(b).max(c)
        if high.x - low.x > 10.0 and high.y - low.y > 6.0 and high.z - low.z < 0.01:      # the wall itself, front or back
            if absf(high.z - WALL) < 0.01 and face.is_empty(): face = [idx[k], idx[k + 1], idx[k + 2]]
            continue
        if low.x >= DOOR.position.x - 0.01 and high.x <= DOOR.end.x + 0.01 and high.y < TOP and high.z < WALL + 0.3 and low.z >= WALL - 0.01:
            if high.z < WALL + 0.045: continue      # the dark behind the slats
            var i := clampi(int(floorf(((low.y + high.y) / 2.0 - float(SLAT[0])) / float(SLAT[1]))) + 1, 0, many - 1)
            parts[i].append_array([idx[k], idx[k + 1], idx[k + 2]])
            continue
        keep.append_array([idx[k], idx[k + 1], idx[k + 2]])
    var out := {"wall": src, "slats": []}
    if face.is_empty() or parts.filter(func(p): return p.size() > 0).size() < 12: return out
    for p in parts: if p.size() > 0: out.slats.append(_mesh(arr, p))
    # the wall again, as three pieces round the doorway
    var o := v[face[0]]
    var e1 := v[face[1]] - o
    var e2 := v[face[2]] - o
    var where := func(x: float, y: float) -> Vector2:      # the point of its picture that lies there
        var d := e1.x * e2.y - e1.y * e2.x
        var px := x - o.x
        var py := y - o.y
        var s := (px * e2.y - py * e2.x) / d
        var q := (e1.x * py - e1.y * px) / d
        return uv[face[0]] + (uv[face[1]] - uv[face[0]]) * s + (uv[face[2]] - uv[face[0]]) * q
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var box := src.get_aabb()
    for r in [Rect2(box.position.x, 0, DOOR.position.x - box.position.x, box.end.y), Rect2(DOOR.end.x, 0, box.end.x - DOOR.end.x, box.end.y), Rect2(DOOR.position.x, DOOR.end.y, DOOR.size.x, box.end.y - DOOR.end.y)]:
        for q in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:      # (clockwise from inside)
            var at: Vector2 = r.position + r.size * q
            st.set_normal(Vector3.BACK)
            st.set_uv(where.call(at.x, at.y))
            st.add_vertex(Vector3(at.x, at.y, WALL))
    out.wall = st.commit(_mesh(arr, keep))
    return out

static func _mesh(arr: Array, idx: PackedInt32Array) -> ArrayMesh:      # some of the triangles, with the corners they use
    var map := {}
    var v := PackedVector3Array()
    var n := PackedVector3Array()
    var uv := PackedVector2Array()
    var out := PackedInt32Array()
    for i in idx:
        if not map.has(i):
            map[i] = v.size()
            v.append(arr[Mesh.ARRAY_VERTEX][i])
            n.append(arr[Mesh.ARRAY_NORMAL][i])
            uv.append(arr[Mesh.ARRAY_TEX_UV][i])
        out.append(map[i])
    var a := []
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX] = v
    a[Mesh.ARRAY_NORMAL] = n
    a[Mesh.ARRAY_TEX_UV] = uv
    a[Mesh.ARRAY_INDEX] = out
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
    return m
