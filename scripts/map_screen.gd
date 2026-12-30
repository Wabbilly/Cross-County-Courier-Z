extends Control
# The map: a fold-out road map from before GPS. Pastel states, blue highways and the creases it was folded on are printed; the
# yellow highlighter shows how far the car gets (strong on one tank, faint with fuel stops), and the red marker is the way to your
# drop. It opens on the way to the nearest one; tap any depot to see the way there.

const RANGE := preload("res://assets/ui/map_range.gdshader")
const PAPER := preload("res://assets/ui/map_paper.gdshader")
const PRINT := "res://data/map_print.json"      # state shapes, coast, neighbours, lakes (tools/menu_art/print_map.py)
const SHEET := Rect2(-320, -330, 1620, 1280)      # the printed sheet, map units; it lies on a dark table
const TINTS := [Color("f3e7c6"), Color("dfe8c8"), Color("f5dcc4"), Color("e9dcd8"), Color("f1ebb9")]
const WATER := Color("b7d0d1")
const ABROAD := Color("ded4b6")
const PEN := Color("221c17")             # printed lettering
const HALO := Color(0.975, 0.945, 0.86, 0.92)
const MARKER := Color("c8261b")
const ROAD_EDGE := Color("38598f")
const ROAD_FILL := Color("aec3de")
const AWAY := [["CANADA", 430, -70, 0], ["MEXICO", 330, 660, 0], ["PACIFIC OCEAN", -60, 420, 1], ["GULF OF MEXICO", 660, 655, 1], ["ATLANTIC OCEAN", 960, 470, 1]]      # name, place, 1 for water
const AREA := Rect2(-25, -25, 1025, 700)      # the part of the map the range picture covers
const SHARP := 1.5                             # its pixels per map unit
const FADE := 20.0                             # how far from a road the range picture fades out, map units
const ZOOM_MAX := 6.0

var zoom := 1.0            # layout units per map unit
var pan := Vector2.ZERO
var aim := {}              # {"zoom", "pan"} the view is gliding to
var asked := false            # the card about jobs on the way has been up (scripts/map_along.gd)
var sel := ""              # the depot the panel is about
var info := ""             # the stop whose card is open on the map ("" for the plain "next stop" card)
var plan := {}             # Game.plan_drive() for it
var chain := []            # where something happens on the way there, in order, this depot first: fuel stops, drops, the end
var ways := []             # for each leg of the chain, the towns it passes
var full_range := 0.0
var range_now := {}        # MapRange.reach()
var drops := {}
var touches := {}
var travel := 0.0
var frame: ScreenFrame
var sheet: VBoxContainer
var printed := {}          # the sheet: PRINT
var state_names := []      # [name, place, size] for this zoom
var region_names := []     # [name, place, size, skulls, width]
var wide_font: FontVariation
var land: Node2D
var under: Control         # printed: state lines and names, highways, road numbers
var ink: Control           # yours: the route, the stops and the names that matter
var card: PanelContainer   # the note pinned to a stop
var legend: PanelContainer
var highlighter: ShaderMaterial
var paper: ShaderMaterial
var sides := {}            # depot -> where its name goes, worked out per zoom step
var shields := []          # the plates of the roads: [place, kind, words] (plate_of)
var sides_for := -1.0
var strip_at := 0.0
var jobs: MapJobs          # tickets at the drops on this depot's board
var range_glow: SubViewport
static var _round: ImageTexture
var gates := []            # roads that are shut, where somebody stands between you and the region: [{at, way = along the road, region}]

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    full_range = Game.full_range()
    range_now = MapRange.reach(Game.state.at, full_range)
    for d in Game.drops():
        drops[d.town] = d
    _find_gates()
    jobs = MapJobs.new(self)
    _build_map()
    frame = ScreenFrame.new()
    frame.tab = "map"
    frame.alert = ScreenFrame.needs_service()
    frame.point = Guide.tab() if Guide.spending() else ""
    add_child(frame)
    frame.tab_picked.connect(func(id: String):
        if id != "map": get_parent().go("garage", {"tab": id}))
    sheet = frame.sheet
    legend = _make_legend()
    frame.add_child(legend)
    frame.move_child(legend, 0)
    var start: Dictionary = get_parent().get("opening") if get_parent().get("opening") is Dictionary else {}
    if Guide.up(): GuideCard.skip_button(self, func():
        frame.point = ""
        frame.refresh()
        _fill_sheet())
    var first := String(start.get("town", ""))
    if not Game.state.cargo.is_empty(): AutoPick.saw()      # (what was picked for him is on this map)
    if first == "": first = String(Game.state.trip)      # the rest of a trip that stopped on the way
    if first == "" and not drops.is_empty():
        first = Game.drops()[0].town
    _select(first, false)
    Store.at_depot()

# ---------- the sheet
static func _points(flat: Array) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in flat: out.append(Vector2(p[0], p[1]))
    return out

func _build_map() -> void:
    printed = JSON.parse_string(FileAccess.get_file_as_string(PRINT))
    wide_font = FontVariation.new()
    wide_font.base_font = UI.font("bold")
    wide_font.variation_transform = UI.font("bold").get_transform(0)      # (or Godot makes letters of its own for it, and too large: tools/fonts/letters.gd)
    wide_font.spacing_glyph = 4
    var table := ColorRect.new()
    table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    table.mouse_filter = Control.MOUSE_FILTER_IGNORE
    table.color = Color("19130f")
    add_child(table)
    land = Node2D.new()
    add_child(land)
    var sheet_ := Node2D.new()
    sheet_.draw.connect(func():
        for i in range(5): sheet_.draw_rect(SHEET.grow(2.0 + i * 2.5), Color(0, 0, 0, 0.16))
        sheet_.draw_rect(SHEET, WATER)
        for p in printed.land: _fill(sheet_, p, ABROAD)
        for p in printed.lakes: _fill(sheet_, p, WATER)
        for l in printed.coast: sheet_.draw_polyline(_points(l), WATER.lightened(0.45), 5.0)      # the pale band a printer puts along a coast
        for s in printed.states:
            for p in s.polys: _fill(sheet_, p, TINTS[int(s.tint)]))
    land.add_child(sheet_)
    highlighter = ShaderMaterial.new()
    highlighter.shader = RANGE
    highlighter.set_shader_parameter("zone", _range_picture())
    highlighter.set_shader_parameter("area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
    highlighter.set_shader_parameter("fade", FADE)
    var glow := Node2D.new()
    glow.material = highlighter
    glow.draw.connect(func(): glow.draw_rect(AREA, Color.WHITE))
    land.add_child(glow)
    under = _layer(_draw_print)
    var over := ColorRect.new()
    over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    over.mouse_filter = Control.MOUSE_FILTER_IGNORE
    paper = ShaderMaterial.new()
    paper.shader = PAPER
    paper.set_shader_parameter("grain", UI.art("map_paper"))
    paper.set_shader_parameter("sheet", Vector4(SHEET.position.x, SHEET.position.y, SHEET.end.x, SHEET.end.y))
    over.material = paper
    add_child(over)
    ink = _layer(_draw_ink)
    card = PanelContainer.new()
    var note := UI.box(Color("fffaf0"), 3, 9, Color(PEN, 0.7))
    note.shadow_color = Color(0, 0, 0, 0.35)
    note.shadow_size = 5
    note.shadow_offset = Vector2(1, 3)
    card.add_theme_stylebox_override("panel", note)
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ink.add_child(card)

func _layer(paint: Callable) -> Control:
    var c := Control.new()
    c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # (for _dot)
    c.draw.connect(paint)
    add_child(c)
    return c

static func _fill(on: CanvasItem, flat: Array, color: Color) -> void:
    var pts := _points(flat)
    var cut := Geometry2D.triangulate_polygon(pts)
    if cut.is_empty():      # an outline that touches itself: clean it up first
        for poly in Geometry2D.offset_polygon(pts, 0.05):
            if not Geometry2D.is_polygon_clockwise(poly) and not Geometry2D.triangulate_polygon(poly).is_empty(): on.draw_colored_polygon(poly, color)
    else:
        on.draw_colored_polygon(pts, color)

# Draws how close every spot is to a road in reach, once, for the highlighter: one tank above, with fuel stops below.
func _range_picture() -> ViewportTexture:
    if range_glow: range_glow.queue_free()
    var view := SubViewport.new()
    range_glow = view
    view.size = Vector2i(int(AREA.size.x * SHARP), int(AREA.size.y * 2.0 * SHARP))
    view.disable_3d = true
    view.render_target_update_mode = SubViewport.UPDATE_ONCE
    view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
    var back := ColorRect.new()
    back.color = Color.BLACK
    back.size = Vector2(view.size)
    view.add_child(back)
    var n := Node2D.new()
    n.scale = Vector2(SHARP, SHARP)
    n.draw.connect(func():
        for half in [[range_now.one, 0.0], [range_now.stops, AREA.size.y]]:
            var off := Vector2(0, half[1]) - AREA.position
            var ends := {}
            for s in half[0]: for at in s: ends[at] = true
            for i in range(int(FADE)):      # from the widest and darkest to the narrowest and brightest
                var r := FADE - i
                var c := Color((i + 0.5) / FADE, 0, 0)
                for s in half[0]: n.draw_line(s[0] + off, s[1] + off, c, r * 2.0)
                for at in ends: n.draw_texture_rect(_disc(), Rect2(at + off - Vector2(r, r), Vector2(r, r) * 2.0), false, c))
    view.add_child(n)
    add_child(view)
    return view.get_texture()

# A round end for those lines. Not draw_circle(): each circle goes to the graphics chip as a shape of its own, thousands of them, and the map took a fifth of a second to open on a phone.
static func _disc() -> Texture2D:
    if _round == null:
        const N := 64
        var im := Image.create_empty(N, N, true, Image.FORMAT_RGBA8)
        for y in range(N): for x in range(N): im.set_pixel(x, y, Color(1, 1, 1, clampf(N / 2.0 - Vector2(x + 0.5 - N / 2.0, y + 0.5 - N / 2.0).length() + 0.5, 0.0, 1.0)))
        im.generate_mipmaps()
        _round = ImageTexture.create_from_image(im)
    return _round

# A small filled circle, all of them in one draw call. (The map paints itself anew in every picture while a finger moves it, and drawn as circles they were 450 of its 660.)
static func _dot(on: CanvasItem, at: Vector2, r: float, col: Color) -> void: on.draw_texture_rect(_disc(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

# The bars on the map: on every road into a region whose boss still holds it, at the state line. Roads between two held regions get none yet.
func _find_gates() -> void:
    gates = []
    for road in Game.regions.on_road:
        for g in Game.regions.on_road[road]:
            var r: Dictionary = Game.roads[road]
            var from: String = r.a if g.into == r.b else r.b
            if Game.gate_on(road, g.into) == "" or Game.held(Game.regions.of_town(from).id): continue
            var a := _town_pos(from)
            var b := _town_pos(g.into)
            gates.append({"at": a.lerp(b, clampf(Game.regions.stands_at(road, g.into), 0.16, 0.84)), "way": (b - a).normalized(), "region": String(g.boss)})

func _town_pos(id: String) -> Vector2:
    return Vector2(Game.towns[id].x, Game.towns[id].y)

func _to_screen(p: Vector2) -> Vector2:
    return p * zoom + pan

func _moved() -> void:      # the view changed
    _place_card()
    land.position = pan
    land.scale = Vector2(zoom, zoom)
    highlighter.set_shader_parameter("zoom", zoom)
    highlighter.set_shader_parameter("reach", clampf(12.0 / zoom, 5.0, 15.0))
    paper.set_shader_parameter("zoom", zoom)
    paper.set_shader_parameter("pan", pan)
    paper.set_shader_parameter("screen", size)
    if sides_for < 0.0 or absf(log(zoom / sides_for)) > 0.07:
        _place_names()
    under.queue_redraw()
    ink.queue_redraw()

# ---------- names and shields: the important ones first, each where it covers nothing
func _place_names() -> void:
    sides_for = zoom
    sides = {}
    shields = []
    var taken := []
    var lines := []      # the route, so names keep off it
    for way in ways:
        for i in range(1, way.size()): lines.append([_town_pos(way[i - 1]) * zoom, _town_pos(way[i]) * zoom])
    var open := frame.open_rect().grow_individual(-4, -10, -4, -4) if frame else Rect2(Vector2.ZERO, size)
    open = Rect2(4.0, open.position.y, size.x - 8.0, open.size.y)      # a wide window shows map beside the drawer too
    var off: Vector2 = aim.get("pan", pan)      # where the view is heading: the names that matter keep inside it
    var order := []
    for id in Game.towns:
        if not Game.towns[id].depot: continue
        var w := 0.0
        if id == Game.state.at or id == sel: w = 1000.0
        elif chain.has(id): w = 900.0
        elif drops.has(id): w = 800.0
        else: w = float(Game.towns[id].get("metro", 0.0)) + (30.0 if range_now.near.has(id) else (10.0 if range_now.far.has(id) else 0.0))
        if w < 800.0 and not range_now.far.has(id) and w < 18.0 and zoom < 2.2: w = -1.0      # small towns out of reach keep quiet until you zoom in
        order.append([w, id])
        var p := _town_pos(id) * zoom
        var r := 16.0 if w >= 800.0 else 7.0
        taken.append(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0))
    if frame: jobs.place(taken, lines, open, off)
    order.sort_custom(func(a, b): return a[0] > b[0])
    for o in order:
        if o[0] < 0.0: continue
        var id: String = o[1]
        var key: bool = o[0] >= 800.0
        var fs := _name_size(id)
        var face := "heavy" if key else "bold"
        var w := UI.text_width(String(Game.towns[id].name), fs, face)
        var p := _town_pos(id) * zoom
        var gap := 19.0 if key else 10.0
        var best := Vector2.INF
        for pass_ in (3 if key else 1):      # off the route and inside the view; then inside the view; then anywhere free
            if best != Vector2.INF: break
            for at in [Vector2(gap, fs * 0.34), Vector2(-gap - w, fs * 0.34), Vector2(-w / 2.0, gap + fs * 0.75), Vector2(-w / 2.0, -gap + fs * 0.1), Vector2(gap * 0.6, -gap * 0.7), Vector2(-gap * 0.6 - w, -gap * 0.7), Vector2(gap * 0.6, gap + fs * 0.6), Vector2(-gap * 0.6 - w, gap + fs * 0.6), Vector2(gap * 0.4, gap + fs * 1.0), Vector2(-w * 0.3, gap + fs * 1.15)]:
                if not key and at.y > gap + fs * 0.8: continue      # the two lowest spots are for your own stops
                var r := Rect2(p + at + Vector2(-2, -fs * 0.8), Vector2(w + 4, fs))
                if taken.any(func(t): return t.intersects(r)): continue
                if key and pass_ < 2 and open.has_point(p + off) and not open.encloses(Rect2(r.position + off, r.size)): continue
                if pass_ == 0 and lines.any(func(l): return _cuts(l[0], l[1], r)): continue
                best = at
                taken.append(r)
                break
        if best == Vector2.INF and o[0] >= 900.0:      # boxed in by its neighbours: where you are and where you are going are named anyway
            best = Vector2(gap, fs * 0.34) if not open.has_point(p + off) or p.x + off.x + gap + w < open.end.x else Vector2(-gap - w, fs * 0.34)
            taken.append(Rect2(p + best + Vector2(-2, -fs * 0.8), Vector2(w + 4, fs)))
        if best != Vector2.INF: sides[id] = best
    _place_state_names(taken)
    if zoom < 0.75: return
    for i in range(Game.roads.size()):      # road numbers, where there is room
        var r: Dictionary = Game.roads[i]
        var plate := plate_of(r.hwy)
        if plate.is_empty(): continue
        if zoom < 2.2 and not (range_now.near.has(r.a) or range_now.near.has(r.b)): continue      # numbers for the roads around you
        var a := _town_pos(r.a) * zoom
        var b := _town_pos(r.b) * zoom
        if a.distance_to(b) < 52.0: continue
        var half := Vector2(16, 10) if plate[0] == "toll" else Vector2(12, 12)
        for spot in ([[0.5, 15.0]] if plate[0] == "interstate" else [[0.5, 17.0], [0.5, -17.0], [0.36, -17.0], [0.36, 17.0], [0.64, 17.0], [0.64, -17.0], [0.78, 17.0], [0.78, -17.0], [0.24, 17.0], [0.24, -17.0]]):      # (there is only one of each of these, so they look further for room)
            var m := a.lerp(b, spot[0]) + (b - a).orthogonal().normalized() * float(spot[1])
            var box := Rect2(m - half, half * 2.0)
            if taken.any(func(t): return t.intersects(box)): continue
            if shields.any(func(s): return s[1] == plate[0] and s[2] == plate[1] and s[0].distance_to(m / zoom) * zoom < 170.0): continue
            taken.append(box)
            shields.append([m / zoom, plate[0], plate[1]])
            break

# What the plate of a road says: [kind, words], or [] for none. Interstates and US routes have their number, the toll roads their initials.
const TOLL_ROADS := {"FL Turnpike": "TPK", "NJ Turnpike": "TPK", "Garden State Parkway": "GSP", "AC Expressway": "ACE"}
static func plate_of(hwy: String) -> Array:
    if TOLL_ROADS.has(hwy): return ["toll", TOLL_ROADS[hwy]]
    if hwy.begins_with("US-"): return ["us", hwy.trim_prefix("US-")]
    return ["interstate", str(Game.route_number(hwy))] if Game.route_number(hwy) > 0 else []

# State names are printed large and faint, but only where they fit inside the state and clear of everything else.
func _place_state_names(taken: Array) -> void:
    state_names = []
    region_names = []
    _place_region_names(taken)
    if zoom < 0.7: return
    var roads := []
    for r in Game.roads: roads.append([_town_pos(r.a) * zoom, _town_pos(r.b) * zoom])
    for s in printed.states:
        var fs := clampi(int(float(s.room) * zoom * 0.34), 0, 24)
        if fs < 13: continue
        var text := String(s.name).to_upper()
        var w := wide_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
        if w > float(s.room) * zoom * 2.6: continue
        var c := Vector2(s.at[0], s.at[1]) * zoom
        var near := float(s.room) * zoom
        var spots := [Vector2.ZERO]
        for k in [0.25, 0.45, 0.65, 0.85]:
            for way in [Vector2(0, 1), Vector2(0, -1), Vector2(0.5, 0.8), Vector2(-0.5, 0.8), Vector2(0.5, -0.8), Vector2(-0.5, -0.8)]: spots.append(way * near * k)
        for off in spots:
            var r := Rect2(c + off - Vector2(w / 2.0, fs * 0.6), Vector2(w, fs * 1.1))
            if taken.any(func(t): return t.intersects(r)) or roads.any(func(l): return _cuts(l[0], l[1], r)): continue      # clear of the highways too
            taken.append(r)
            state_names.append([text, (c + off - Vector2(w / 2.0, -fs * 0.35)) / zoom, fs])
            break

# The regions are stamped over the states they cover, with a skull for each danger tier above home. They take the first free spot near the
# middle of their depots, before the state names do.
func _place_region_names(taken: Array) -> void:
    for r in Game.regions.list:
        var mid := Vector2.ZERO
        var n := 0
        for id in Game.towns:
            if Game.towns[id].depot and Game.regions.of_town(id).id == r.id:
                mid += _town_pos(id)
                n += 1
        if n == 0: continue
        mid *= zoom / n
        var fs := clampi(int(14.0 + zoom * 3.5), 15, 21)
        var text := String(r.name).to_upper()
        var skulls: int = clampi(int(r.tier), 1, Regions.TIERS) - 1
        var w := maxf(UI.text_width(text, fs, "heavy"), skulls * (fs + 2.0))
        var h := fs * (2.0 if skulls > 0 else 1.0) + 4.0
        var boss: String = String(r.id) if Game.held(r.id) else ""
        var spots := [Vector2.ZERO]
        for d in [26.0, 48.0, 72.0, 98.0, 126.0]:
            for k in range(10): spots.append(Vector2.UP.rotated(TAU * k / 10.0) * Vector2(1.25, 1.0) * d)
        for off in spots:
            var box := Rect2(mid + off - Vector2(w / 2.0 + 4.0, h / 2.0), Vector2(w + 8.0, h))
            if taken.any(func(t): return t.intersects(box)): continue
            taken.append(box)
            region_names.append([text, box.get_center() / zoom, fs, skulls, w, boss])
            if boss != "" and zoom > 0.55:      # and the line under it that says whose it is
                var hw := UI.text_width("held by " + String(Game.regions.boss(boss).name), 17, "chalkb")
                taken.append(Rect2(box.get_center() + Vector2(-hw / 2.0, fs), Vector2(hw, 21.0)))
            break

func _draw_region_names() -> void:
    for s in region_names:
        var c := _to_screen(s[1])
        var fs: int = s[2]
        var room := Rect2(c - Vector2(s[4] / 2.0, fs), Vector2(s[4], fs * 2.0))
        if (card.visible and Rect2(card.position, card.size).intersects(room)) or (legend.visible and Rect2(legend.position, legend.size).intersects(room)) or room.position.x < 2.0 or room.end.x > size.x - 2.0: continue      # whole or not at all
        var top: float = c.y - (fs if s[3] > 0 else fs * 0.5)
        var at := Vector2(c.x - s[4] / 2.0 - 2.0, top + fs * 0.85)
        under.draw_string_outline(UI.font("heavy"), at, s[0], HORIZONTAL_ALIGNMENT_CENTER, s[4] + 4.0, fs, 7, HALO)
        under.draw_string(UI.font("heavy"), at, s[0], HORIZONTAL_ALIGNMENT_CENTER, s[4] + 4.0, fs, Color("7a2418"))
        if s[5] != "" and zoom > 0.55:      # whose it is, in red marker under the skulls
            var says: String = "held by " + String(Game.regions.boss(s[5]).name)
            var hw := UI.text_width(says, 17, "chalkb")
            var at2 := Vector2(clampf(c.x - hw / 2.0, 6.0, maxf(6.0, size.x - hw - 6.0)), c.y + fs * 1.0 + 17.0)
            if not (card.visible and Rect2(card.position, card.size).intersects(Rect2(at2 - Vector2(0, 16), Vector2(hw, 20)))) and not (legend.visible and Rect2(legend.position, legend.size).intersects(Rect2(at2 - Vector2(0, 16), Vector2(hw, 20)))):
                under.draw_string_outline(UI.font("chalkb"), at2, says, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 7, HALO)
                under.draw_string(UI.font("chalkb"), at2, says, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MARKER)
        for i in range(s[3]):
            var p := Vector2(c.x - s[3] * (fs + 2.0) / 2.0 + i * (fs + 2.0) + 1.0, top + fs * 1.08)
            under.draw_circle(p + Vector2(fs, fs) * 0.47, fs * 0.6, HALO)
            UI.icon(under, "skull", p, fs, Color("7a2418"))

func _name_size(id: String) -> int:
    return 23 if id == sel and sel != Game.state.at else (19 if id == Game.state.at or chain.has(id) or drops.has(id) else 17)

static func _cuts(a: Vector2, b: Vector2, r: Rect2) -> bool:
    if r.has_point(a) or r.has_point(b): return true
    var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
    for i in range(4):
        if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null: return true
    return false

# ---------- what is printed
func _draw_print() -> void:
    var view := Rect2(Vector2.ZERO, size).grow(30.0)
    var coast := PackedVector2Array()
    for l in printed.coast: _pieces(l, view, coast)
    if not coast.is_empty(): under.draw_multiline(coast, Color("5d8797"), 1.3)
    var lines := PackedVector2Array()
    for l in printed.lines: _pieces(l, view, lines)
    if not lines.is_empty():
        under.draw_multiline(lines, Color(0.98, 0.95, 0.86, 0.9), 3.4)
        under.draw_multiline(lines, Color(0.45, 0.34, 0.26, 0.75), 1.1)
    for s in state_names: under.draw_string(wide_font, _to_screen(s[1]), s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s[2], Color(0.45, 0.33, 0.22, 0.5))
    for a in AWAY: under.draw_string(wide_font, _to_screen(Vector2(a[1], a[2])) - Vector2(90, 0), a[0], HORIZONTAL_ALIGNMENT_CENTER, 180, 17, Color("55808f") if a[3] == 1 else Color(0.45, 0.36, 0.25, 0.6))
    var roads := PackedVector2Array()
    for r in Game.roads:
        var a := _to_screen(_town_pos(r.a))
        var b := _to_screen(_town_pos(r.b))
        if view.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(2.0)): roads.append_array([a, b])
    if not roads.is_empty():
        var wide := clampf(2.4 + zoom * 1.5, 2.8, 6.0)
        under.draw_multiline(roads, ROAD_EDGE, wide)
        var ends := {}
        for p in roads: ends[p] = true
        for p in ends: _dot(under, p, wide / 2.0, ROAD_EDGE)
        if wide > 3.6: under.draw_multiline(roads, ROAD_FILL, wide - 2.6)
    for s in shields: _shield(_to_screen(s[0]), s[1])
    for s in shields: _number(_to_screen(s[0]), s[1], s[2])      # (after all of them: their letters are one draw call then)
    _draw_region_names()

func _pieces(flat: Array, view: Rect2, out: PackedVector2Array) -> void:
    var last := _to_screen(Vector2(flat[0][0], flat[0][1]))
    for i in range(1, flat.size()):
        var p := _to_screen(Vector2(flat[i][0], flat[i][1]))
        if view.has_point(p) or view.has_point(last):
            out.append(last)
            out.append(p)
        last = p

# Printed plates, not the real badges: five-sided for an interstate, round-shouldered for a US route, a little ticket for a toll road.
const PLATES := {"interstate": [[-10, -9], [-5, -7.5], [0, -10], [5, -7.5], [10, -9], [12, -3], [10.5, 3.5], [6, 9], [0, 12], [-6, 9], [-10.5, 3.5], [-12, -3]],
    "us": [[-8, -10], [0, -8.5], [8, -10], [12, -6], [10, -1], [11.5, 4], [8, 9], [0, 11], [-8, 9], [-11.5, 4], [-10, -1], [-12, -6]],
    "toll": [[-12, -9.5], [12, -9.5], [12.8, -6.8], [15.5, -6], [15.5, 6], [12.8, 6.8], [12, 9.5], [-12, 9.5], [-12.8, 6.8], [-15.5, 6], [-15.5, -6], [-12.8, -6.8]]}
var plates := {}      # each kind drawn once (scripts/hud_pen.gd)
func _shield(p: Vector2, kind: String) -> void:
    if not plates.has(kind):
        var o := PackedVector2Array()
        for q in PLATES[kind]: o.append(Vector2(q[0], q[1]))
        var pen := HudPen.new()
        pen.fill(o, Color("fffaf0"))
        o.append(o[0])
        pen.lines(o, ROAD_EDGE, 1.6)
        plates[kind] = pen.done()
    under.draw_mesh(plates[kind], null, Transform2D(0.0, p))

func _number(p: Vector2, kind: String, says: String) -> void:
    under.draw_string(UI.font("heavy"), p + Vector2(-16, 5.5 if says.length() < 3 else 4.8), says, HORIZONTAL_ALIGNMENT_CENTER, 32, 14 if says.length() < 3 or kind != "toll" else 13, PEN)

# ---------- what you drew on it
func _draw_ink() -> void:
    var view := Rect2(Vector2.ZERO, size).grow(40.0)
    for id in Game.towns:
        var p := _to_screen(_town_pos(id))
        if not view.has_point(p) or not Game.towns[id].depot: continue
        if id == Game.state.at or id == sel or chain.has(id) or drops.has(id): continue
        var ok: bool = range_now.far.has(id)
        var s := clampf(3.2 + zoom * 1.1, 3.6, 5.6) * (1.0 if ok else 0.8)
        _dot(ink, p, s + 1.4, PEN if ok else Color("8a7d6b"))
        _dot(ink, p, s - 0.6, Color("fffaf0"))
    for leg in range(ways.size() - 1, -1, -1):      # red marker: the next drive solid, the ones after it dashed
        var pts := PackedVector2Array()
        for id in ways[leg]: pts.append(_to_screen(_town_pos(id)))
        if leg == 0:
            var hand := PackedVector2Array([pts[0]])      # not quite straight, like a line drawn over a steering wheel
            for i in range(1, pts.size()):
                var n := maxi(1, int(pts[i - 1].distance_to(pts[i]) / 34.0))
                for k in range(1, n + 1):
                    var side := (pts[i] - pts[i - 1]).orthogonal().normalized()
                    hand.append(pts[i - 1].lerp(pts[i], float(k) / n) + (side * sin(k * 2.4 + i) * 1.1 if k < n else Vector2.ZERO))
            ink.draw_polyline(hand, Color(MARKER, 0.93), 6.5, true)
        else:
            for i in range(1, pts.size()): ink.draw_dashed_line(pts[i - 1], pts[i], Color(MARKER, 0.9), 4.2, 9.0)
    for g in gates: _bar(g)
    for id in drops:
        if not chain.has(id): _stop(id, "cross", false)
    for i in range(chain.size() - 1, 0, -1):
        _stop(chain[i], "cross" if drops.has(chain[i]) or jobs.coming().any(func(j): return j.dest == chain[i]) else ("pump" if i < chain.size() - 1 or chain[i] != sel else "ring"), i == 1)
    if sel != "" and not chain.has(sel): _stop(sel, "cross" if drops.has(sel) else "ring", false)
    _stop(Game.state.at, "star", false)
    jobs.draw(ink)
    for edge in [true, false]:      # every name's pale edge first, then the letters
        for id in sides:
            var key: bool = id == Game.state.at or id == sel or chain.has(id) or drops.has(id)
            if id == _card_town() and card.visible: continue      # its card says the name
            var at: Vector2 = _to_screen(_town_pos(id)) + sides[id]
            var f := UI.font("heavy" if key else "bold")
            var wide := f.get_string_size(Game.towns[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size(id)).x
            if at.x < 3.0 or at.x + wide > size.x - 3.0 or at.y < 0.0 or at.y > size.y: continue      # half a name is worse than none
            var box := Rect2(at - Vector2(0, 14), Vector2(wide, 18))
            if card.visible and Rect2(card.position, card.size).intersects(box): continue
            if legend.visible and Rect2(legend.position, legend.size).intersects(box): continue
            if edge: ink.draw_string_outline(f, at, Game.towns[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size(id), 7, HALO)
            else: ink.draw_string(f, at, Game.towns[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size(id), PEN if key or range_now.far.has(id) else Color("6d6152"))

# A road crossed out by hand: two strokes of red marker across it, and a third that joins them, never quite the same twice. The ones of the region you are looking at are bigger.
func _bar(g: Dictionary) -> void:
    var p := _to_screen(g.at)
    if not Rect2(Vector2.ZERO, size).grow(20.0).has_point(p): return
    var on: bool = plan.get("gate", "") == g.region
    var k := clampf(5.5 + zoom * 2.6, 6.5, 12.0) * (1.35 if on else 1.0)
    var along: Vector2 = g.way * k
    var across: Vector2 = along.orthogonal()
    var salt := float(posmod(hash(str(g.at)), 100)) / 100.0 - 0.5
    for shade in [true, false]:
        var c := HALO if shade else MARKER
        var wide := clampf(2.6 + zoom, 3.0, 5.0) * (1.25 if on else 1.0) + (3.5 if shade else 0.0)
        ink.draw_line(p - along * 0.45 - across * (1.15 + salt * 0.3), p - along * (0.3 + salt * 0.3) + across * 1.2, c, wide, true)
        ink.draw_line(p + along * (0.5 + salt * 0.2) - across * 1.1, p + along * 0.42 + across * (1.2 - salt * 0.3), c, wide, true)
        ink.draw_line(p - along * 0.5 - across * 0.95, p + along * 0.5 + across * 1.0, c, wide * 0.8, true)

func _stop(id: String, sign_: String, next: bool) -> void:      # a place that matters, ringed, with what happens there
    var p := _to_screen(_town_pos(id))
    var here := sign_ == "star"
    ink.draw_circle(p + Vector2(0.5, 1.5), 14.5, Color(0.2, 0.12, 0.04, 0.35))
    ink.draw_circle(p, 13.5, MARKER if next else PEN)
    ink.draw_circle(p, 10.8 if next else 11.3, PEN if here else Color("fffaf0"))
    UI.icon(ink, sign_, p - Vector2(7.5, 7.5), 15, Color("fffaf0") if here else (MARKER if sign_ == "cross" else PEN))

func _make_legend() -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", UI.box(Color("fffaf0"), 3, 7, Color(PEN, 0.6)))
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var v := UI.hbox(14)
    p.add_child(v)
    var tow := " towing" if Game.slot_job("trailer") != null else ""
    for r in [[Color("f4cf3f"), "One tank%s" % tow], [Color("f3e49c"), "With stops"], [Color("e9dfc6"), "Too far"]]:
        var h := UI.hbox(8)
        var chip := UI.space(22, 15)
        chip.draw.connect(func():
            chip.draw_rect(Rect2(0, 0, 22, 15), r[0])
            chip.draw_rect(Rect2(0, 0, 22, 15), Color(0, 0, 0, 0.6), false, 1.5))
        h.add_child(UI.middle(chip))
        var l := UI.label(r[1], 17, PEN, "bold")
        l.autowrap_mode = TextServer.AUTOWRAP_OFF
        h.add_child(l)
        v.add_child(h)
    return p

# The legend stands in whichever corner of the map has nothing of yours under it.
func _place_legend() -> void:
    legend.visible = chain.is_empty()      # what the highlighter means: while you look around, not once a way is drawn
    var open := frame.open_rect()
    var s := legend.get_combined_minimum_size()
    legend.size = s
    var best := INF
    var at := Vector2.ZERO
    for corner in [Vector2(open.position.x + 10, open.end.y - s.y - 10), Vector2(open.end.x - s.x - 10, open.end.y - s.y - 10), Vector2(open.position.x + 10, open.position.y + 14), Vector2(open.end.x - s.x - 10, open.position.y + 14)]:
        var r := Rect2(corner, s).grow(14.0)
        var cost := 0.0
        for way in ways:
            for i in range(1, way.size()):
                if _cuts(_to_screen(_town_pos(way[i - 1])), _to_screen(_town_pos(way[i])), r): cost += 5.0
        for id in drops.keys() + chain + [sel, Game.state.at]:
            if id != "" and r.has_point(_to_screen(_town_pos(id))): cost += 8.0
        if card.visible and r.intersects(Rect2(card.position, card.size)): cost += 6.0
        if cost < best:
            best = cost
            at = corner
    legend.position = at

# ---------- the card on a stop: "next stop", or what there is to know about the one you tapped
func _card_town() -> String:
    return info if info != "" else (String(chain[1]) if chain.size() > 1 else "")

func _fill_card() -> void:
    for c in card.get_children():
        UI.drop(c)
    var id := _card_town()
    card.visible = id != ""
    if id == "": return
    var v := UI.vbox(-3)
    card.add_child(v)
    var add := func(text: String, fs: int, face: String, color := UI.DARK):
        var l := UI.label(text, fs, color, face)
        l.autowrap_mode = TextServer.AUTOWRAP_OFF
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(l)
    if info == "":
        add.call("next stop", 16, "bold")
        add.call(String(Game.towns[id].name), 25, "heavy")
    else:
        var t: Dictionary = Game.towns[id]
        add.call("%s, %s" % [t.name, t.st], 23, "heavy")
        if drops.has(id):
            for j in drops[id].jobs: add.call("%s, %s, by %s" % [j.name, UI.money(Early.owed(j)), UI.day(float(j.due))], 17, "bold", UI.DARK_GOOD)
        v.add_child(UI.middle(UI.signs([["pump", "$%.2f" % float(t.gas), UI.DARK], ["shell", "%s per 100" % UI.money(t.ammo), UI.DARK]])))
        v.get_child(-1).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        if not drops.has(id): _region_lines(v, id)
    card.reset_size()

# What kind of country a depot is in, and what its region sells that no other does: a picture and a price each, a check on what is yours.
func _region_lines(v: VBoxContainer, id: String) -> void:
    var r: Dictionary = Game.regions.of_town(id)
    var row := UI.hbox(4)
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    var l := UI.label(Depot.exclusives(id), 17, UI.DARK, "bold")
    l.autowrap_mode = TextServer.AUTOWRAP_OFF
    row.add_child(l)
    for i in range(Game.regions.tier_of(id) - 1): row.add_child(UI.middle(UI.icon_box("skull", 15, UI.DARK_BAD)))
    v.add_child(row)
    var goods := UI.hbox(6)
    goods.alignment = BoxContainer.ALIGNMENT_CENTER
    for what in ["part", "paint", "livery"]:
        var thing: String = r.sells.get(what, "")
        if thing == "": continue
        var mine: bool = Game.extra_owned(what, thing)
        var price := UI.money(Game.extra_def(what, thing).cost)
        var c := UI.space(70, 58)
        c.draw.connect(func():
            GaragePaint.thing(c, Rect2(3, 2, 64, 36), what, thing)
            if mine: UI.icon(c, "check", Vector2(28, 41), 15, UI.DARK_GOOD)
            else: c.draw_string(UI.font("bold"), Vector2(0, 55), price, HORIZONTAL_ALIGNMENT_CENTER, 70, 17, UI.DARK))
        goods.add_child(c)
    v.add_child(goods)

func _place_card() -> void:
    if not card.visible: return
    var id := _card_town()
    var p := _to_screen(_town_pos(id))
    var open := frame.open_rect() if frame else Rect2(Vector2.ZERO, size)
    var s := card.size
    var up: bool = p.y - s.y - 30.0 > open.position.y + 4.0
    card.position = Vector2(clampf(p.x - s.x / 2.0, open.position.x + 6.0, maxf(open.position.x + 6.0, open.end.x - s.x - 6.0)), p.y - s.y - 26.0 if up else p.y + 26.0)
    card.queue_redraw()
    if not card.has_meta("arrow"):
        card.set_meta("arrow", true)
        card.draw.connect(func():      # the point of the card, down or up to its stop
            var q := _to_screen(_town_pos(_card_town())) - card.position
            var x := clampf(q.x, 16.0, card.size.x - 16.0)
            var below := q.y > card.size.y / 2.0
            var y := card.size.y - 1.0 if below else 1.0
            card.draw_colored_polygon(PackedVector2Array([Vector2(x - 11, y), Vector2(x + 11, y), Vector2(x, y + (11.0 if below else -11.0))]), Color("fffaf0")))

# ---------- the way there
func _select(id: String, glide := true) -> void:
    sel = "" if id == Game.state.at else id
    jobs.look_at("" if Guide.now() == "first" and drops.has(sel) else sel)      # (the guided start: the way there and Drive, not another load for the same town)
    replan(glide)

# The way there with what is being looked at on board as well: the job of the open ticket.
func replan(glide := true) -> void:
    info = ""
    plan = {}
    chain = []
    ways = []
    if sel != "":
        plan = Depot.with_loads(jobs.coming(), func(): return Game.plan_drive(sel))
        if plan.kind == "far" and Game.held_by(sel) != "": plan = Game.plan_challenge(Game.held_by(sel))      # somebody holds the road there
    if not plan.is_empty() and plan.kind != "far":
        chain = [Game.state.at] + plan.marks.map(func(m): return m.town)
        if plan.has("gate"): ways = plan.ways
        else:
            for i in range(1, chain.size()): ways.append(Game.route(chain[i - 1], chain[i]).stops)
    if sel != "" and not drops.has(sel): info = sel      # a depot with no drop: its card says what is there
    strip_at = 0.0
    _fill_sheet()
    _fill_card()
    sides_for = -1.0
    await get_tree().process_frame
    await get_tree().process_frame
    if is_inside_tree(): _fit(glide)

# The loads changed while the map was open: what is on board decides the drops, and a trailer the range.
func reload(town: String) -> void:
    drops = {}
    for d in Game.drops(): drops[d.town] = d
    full_range = Game.full_range()
    range_now = MapRange.reach(Game.state.at, full_range)
    highlighter.set_shader_parameter("zone", _range_picture())
    var fresh := _make_legend()
    frame.add_child(fresh)
    frame.move_child(fresh, 0)
    legend.queue_free()
    legend = fresh
    _select(town if town != "" else (String(Game.drops()[0].town) if not drops.is_empty() else ""))

func _arrival(stop: int) -> float:      # the day the car gets to a stop of the chain, driving there without a break
    return float(plan.marks[stop - 1].day) if stop > 0 else float(Game.state.day)

# Frame where you are and the whole way to the drop (or the depots around when nothing is picked).
func _fit(glide: bool) -> void:
    var pts := [_town_pos(Game.state.at)]
    for way in ways:
        for id in way: pts.append(_town_pos(id))
    if sel != "": pts.append(_town_pos(sel))
    else:
        for id in drops: pts.append(_town_pos(id))
        for j in Spots.board():      # every drop on the board this car can make
            if Game.job_reach(j).ok: pts.append(_town_pos(j.dest))
    if pts.size() == 1:
        for id in range_now.near: pts.append(_town_pos(id))
    var box := Rect2(pts[0], Vector2.ZERO)
    for p in pts: box = box.expand(p)
    var open := frame.open_rect()
    var room := Rect2(open.position + Vector2(46, 92), open.size - Vector2(92, 92 + 46))      # space for the card above and names below
    if card.visible and card.size.y > 80.0:
        room = Rect2(room.position + Vector2(0, card.size.y - 60.0), room.size - Vector2(0, card.size.y - 60.0))
    var z := clampf(minf(room.size.x / maxf(1.0, box.size.x), maxf(60.0, room.size.y) / maxf(1.0, box.size.y)), _zoom_min(), 2.6)
    aim = {"zoom": z, "pan": room.get_center() - box.get_center() * z}
    sides_for = -1.0
    if not glide:
        zoom = aim.zoom
        pan = aim.pan
        aim = {}
        _moved()
        _place_legend()

func _zoom_min() -> float:
    return frame.open_rect().size.x / 990.0

func _process(dt: float) -> void:
    if aim.is_empty(): return
    var k := 1.0 - pow(0.0008, dt)
    zoom = exp(lerpf(log(zoom), log(float(aim.zoom)), k))
    pan = pan.lerp(aim.pan, k)
    if absf(zoom / float(aim.zoom) - 1.0) < 0.002 and pan.distance_to(aim.pan) < 0.6:
        zoom = aim.zoom
        pan = aim.pan
        aim = {}
        _place_names()
        _place_legend()
    _moved()

# ---------- the drawer
var hint := {}      # the first-time hint on this page (Hints.strip)
func _fill_sheet() -> void:
    frame.clear()
    _sheet_for()
    _guide()
    var due := []
    if sel != "":
        if plan.has("gate"): due = ["gate"]
        elif plan.kind == "far": due = ["towing"] if plan.has("after_trailer") else []
    else: due = ["map"]
    if due.is_empty() and int(Game.state.runs) > 0: due = ["map"]
    Hints.strip(hint, "map %s" % sel, due, sheet)

# The guided start (note N51): where the load goes, and Drive.
func _guide() -> void:
    if Guide.now() != "first": return
    var b := sheet.get_child(-1) as Button
    if b == null or b.custom_minimum_size.y != 62.0: return
    if drops.is_empty(): GuideCard.over(b, Hints.text(Hints.def("job")))
    elif drops.has(sel) and plan.get("kind", "far") != "far": GuideCard.over(b, "This is where it goes. Drive!")

func _sheet_for() -> void:
    if sel == "":
        _title(UI.count(Spots.board().size(), "job") + " here" if drops.is_empty() else "Pick a drop", "")
        _go(AutoPick.to_jobs(), "", func(): get_parent().go("garage", {"tab": "jobs"}))
        return
    if drops.size() > 1 or (not drops.is_empty() and not drops.has(sel)):      # every drop, one tap away
        var row := UI.hbox(5)
        if drops.size() == 1: row.add_child(UI.middle(UI.grow(UI.line("Your drop", 19, UI.MUT))))
        for d in Game.drops():
            var b := UI.tab(String(Game.towns[d.town].name), d.town == sel, 18)
            b.pressed.connect(_select.bind(d.town))
            row.add_child(UI.grow(b))
        sheet.add_child(row)
    var town := String(Game.towns[sel].name)
    if plan.has("gate"):
        _gate_sheet(town)
        return
    if plan.kind == "far":
        _far_sheet(town)
        return
    var n := chain.size() - 1
    var there := UI.day(_arrival(n)).replace(", evening", " evening")
    var late := 0.0
    var look: bool = not jobs.coming().is_empty()      # a job to take there: that is the next step
    if drops.has(sel):
        for j in drops[sel].jobs: late = maxf(late, Game.days_late(j, _arrival(n)))
    _title("%s, %s miles" % [town, UI.miles(plan.marks[-1].total)], there, UI.BAD if late > 0.0 else (UI.GOOD if drops.has(sel) else UI.MUT))
    var w := floorf((minf(frame.size.x, UI.WIDE) - 32.0 - 8.0 * (clampi(n, 1, 3) - 1)) / clampi(n, 1, 3))
    var strip := UI.space(maxf(0.0, n * (w + 8.0) - 8.0), 98)
    for i in range(1, n + 1):
        var b := _stop_plate(i, w)
        b.position = Vector2((i - 1) * (w + 8.0), 0)
        strip.add_child(b)
    var scroll := ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    scroll.custom_minimum_size.y = 98
    scroll.add_child(strip)
    scroll.get_h_scroll_bar().value_changed.connect(func(v): strip_at = v)
    var back := strip_at
    (func(): scroll.scroll_horizontal = int(back)).call_deferred()
    sheet.add_child(scroll)
    jobs.waits()
    if not jobs.at_town.is_empty(): jobs.sheet()
    _loads_sheet(late > 0.0)
    if plan.kind == "leg" and plan.risk and jobs.at_town.is_empty():
        var risk := UI.button("Risk it: %d miles on a %d mile tank" % [int(plan.miles), int(full_range)], false, 17)
        risk.accessibility_name = "Risk it to " + town
        risk.pressed.connect(_drive.bind(true))
        sheet.add_child(risk)
        sheet.add_child(UI.line("Run dry: %s tow" % UI.money(Game.tow_fee()), 16, UI.BAD))
    var r: Dictionary = plan.run
    var cost: float = plan.gas
    var fuel: int = r.fuel.size()
    var hwys := []
    for leg in r.legs:
        if not hwys.has(Game.road_called(leg.hwy)): hwys.append(Game.road_called(leg.hwy))
    var line := ("fuel up in %s" % Game.towns[r.fuel[0]].name if fuel == 1 else "%s, first %s" % [UI.count(fuel, "fuel stop"), Game.towns[r.fuel[0]].name]) if fuel > 0 else "on " + " and ".join(hwys.slice(0, 2)) + (" and more" if hwys.size() > 2 else "")
    if cost >= 0.5:
        line += ", gas %s" % UI.money(cost) + (" on the tab" if float(Game.state.cash) < cost else "")
    var says: String = "Drive to %s" % Game.towns[r.to].name if drops.has(r.to) else "Drive here"
    if look:
        jobs.accept_button()
        var plain := UI.button(says, false, 18)      # or go there without it
        plain.pressed.connect(func():
            jobs.focus = {}
            jobs.at_town = []
            replan(false)
            _drive(false))
        sheet.add_child(plain)
    else: _go(says, line, _drive.bind(false))

# What this drive does to the loads: for a drop only when it would be late, for anywhere else every load on board (note N14).
func _loads_sheet(late: bool) -> void:
    var rows: Array = Game.after_detour(plan).filter(func(a): return not drops.has(sel) or (late and a.job.dest == sel))
    if rows.is_empty(): return
    var v := UI.vbox(0)
    for a in rows:
        var h := UI.hbox(6)
        h.add_child(UI.grow(UI.line("%s, due %s" % [a.job.name, UI.day(float(a.job.due)).to_lower().get_slice(",", 0)], 18, UI.INK, "body")))
        var ok: bool = float(a.late) <= 0.0
        var says := UI.day(float(a.day)).to_lower().get_slice(",", 0) + ("" if ok else ", %d%% off" % int(round((1.0 - float(a.share)) * 100.0)))
        if not is_finite(float(a.day)): says = "road closed"      # (no open road leads from there to its drop: a boss lets you out, not in)
        var w := UI.line(says, 18, UI.GOOD if ok else UI.BAD, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
        w.custom_minimum_size.x = UI.text_width(says, 18, "bold") + 4.0
        h.add_child(w)
        v.add_child(h)
    sheet.add_child(v)

func _far_sheet(town: String) -> void:
    if plan.has("after_trailer"):
        var drop: String = plan.after_trailer
        _title("%s: too far while towing" % town, "", UI.BAD)
        _far_line()
        jobs.waits()
        if not jobs.at_town.is_empty(): jobs.sheet()
        if not jobs.coming().is_empty(): jobs.accept_button()      # (a job there can ride along until the trailer is off)
        else: _go("%s first" % Game.towns[drop].name, "drop the trailer", _select.bind(drop))
    elif plan.miles == INF:
        _title("%s: road closed" % town, "", UI.BAD)
        _go(AutoPick.to_jobs(), "", func(): get_parent().go("garage", {"tab": "jobs"}))
    else:
        _title("%s: out of reach" % town, "", UI.BAD)
        _far_line()
        jobs.waits()
        _go("Get more range", "bigger tank or %s cans" % String(Game.slot_def("roof").short).to_lower(), func(): get_parent().go("garage", {"tab": "custom"}))

func _far_line() -> void:      # how far it is, and how far a tank goes
    sheet.add_child(UI.signs([["pump", "%s miles on a %s mile tank" % [UI.miles(plan.miles), UI.miles(full_range)], UI.BAD]], 18))

# A road somebody holds: who he is, what he pays, what lies behind him, how this car would do, and the button that sends you at him.
func _gate_sheet(town: String) -> void:
    var r: Dictionary = Game.regions.by_id[plan.gate]
    var boss: Dictionary = Game.regions.boss(plan.gate)
    _title("%s holds the road" % boss.name, "", UI.BAD)
    var facts := UI.vbox(0)
    var row := func(what: String, says: String, color: Color):
        var h := UI.hbox(8)
        h.add_child(UI.grow(UI.line(what, 18, UI.MUT, "body")))
        var l := UI.line(says, 18, color, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
        l.custom_minimum_size.x = UI.text_width(says, 18, "bold") + 4.0
        h.add_child(l)
        facts.add_child(h)
    var depots: int = Game.towns.keys().filter(func(id): return Game.towns[id].depot and Game.regions.of_town(id).id == plan.gate).size()
    row.call("Behind him", "%s, %d depots" % [r.name, depots], UI.INK)
    row.call("Pays", UI.money(Game.boss_bounty(plan.gate)), UI.GOOD)
    sheet.add_child(facts)
    # how far along the car is, and what would help most in this fight (note N38)
    var chance := Game.boss_chance(plan.gate)
    var color: Color = [UI.BAD, UI.WARN, UI.GOOD][chance]
    var how := UI.hbox(8)
    how.add_child(UI.middle(UI.icon_box("aim", 18, color)))
    how.add_child(UI.middle(UI.bar(BossReady.share(plan.gate), [Color("d8412a"), Color("e9ae1e"), UI.MARK][chance], 13)))
    var word := UI.line(["not ready", "nearly ready", "ready"][chance], 18, color, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
    word.custom_minimum_size.x = UI.text_width(word.text, 18, "bold") + 4.0
    how.add_child(word)
    sheet.add_child(how)
    var buys: Array = BossReady.buys(plan.gate) if chance < 2 else []
    if not buys.is_empty():
        var tiles := UI.hbox(8)
        for it in buys: tiles.add_child(UI.grow(BossReady.tile(it, func(): get_parent().go("garage", {"tab": "custom", "part": it}))))
        sheet.add_child(tiles)
    if plan.kind == "far":
        _go("Get more range", "too far on a %d mile tank" % int(full_range), func(): get_parent().go("garage", {"tab": "custom"}))
        return
    var run: Dictionary = plan.run
    var gas := ", gas %s" % UI.money(plan.gas) if plan.gas >= 0.5 else ""
    if run.has("gate"): _go("Challenge %s" % boss.name, "%s, %s miles%s" % [Game.towns[plan.to].name, UI.miles(plan.marks[-1].total), gas], _drive.bind(false))
    else: _go("Drive to %s" % Game.towns[run.to].name, "your drop comes first%s" % gas, _drive.bind(false))

func _title(text: String, right: String, color := UI.GOOD) -> void:
    var row := UI.hbox(8)
    row.custom_minimum_size.y = 30
    var rw := UI.text_width(right, 19, "bold") + 3.0 if right != "" else 0.0
    var t := UI.shaded(UI.line(text, UI.fit_size(text, minf(frame.size.x, UI.WIDE) - 42.0 - rw, 23, 17, "bold"), UI.INK, "bold"))
    row.add_child(UI.middle(UI.grow(t)))
    if right != "":
        var l := UI.shaded(UI.line(right, 19, color, "bold", HORIZONTAL_ALIGNMENT_RIGHT))
        l.custom_minimum_size.x = rw
        row.add_child(UI.middle(l))
    sheet.add_child(row)

func _go(title: String, sub: String, act: Callable, on := true) -> void:
    var b := UI.go_button(title, sub, on)
    b.pressed.connect(act)
    sheet.add_child(b)

# Is a town one of the stops before this one? And what a load will have been paid by the time the car gets to a stop, with the parts from the stops before.
func _before(town: String, i: int) -> bool: return chain.find(town) >= 0 and chain.find(town) < i
func _paid_by(j: Dictionary, i: int) -> float:
    var got := Early.paid(j)
    for k in range(1, i): got += maxf(0.0, Early.part(j, chain[k]) - (got - Early.paid(j)))
    return got

# One stop of the trip: its number and name, how far, and what happens there. Tap it for the rest.
func _stop_plate(i: int, w: float) -> Button:
    var id: String = chain[i]
    var pay := 0.0
    var part := 0.0      # what longer loads pay here on their way
    for j in Game.state.cargo + jobs.coming():
        if j.dest == id: pay += maxf(0.0, float(j.pay) * Game.late_share(j, _arrival(i)) - _paid_by(j, i))
        elif not _before(j.dest, i): part += maxf(0.0, Early.part(j, id) - (_paid_by(j, i) - Early.paid(j)))
    var mark: Dictionary = plan.marks[i - 1]
    var what := "get %s" % UI.money(pay) if pay > 0.0 else ("fuel up" + (", +%s" % UI.money(part) if part > 0.0 else "") if mark.what == "fuel" else "the depot")
    var b := UI.skin_button("plate", "Stop %d, %s, %d miles, %s" % [i, Game.towns[id].name, int(mark.miles), what])
    b.mouse_filter = Control.MOUSE_FILTER_PASS
    b.size = Vector2(w, 98)
    b.custom_minimum_size = b.size
    for st in ["normal", "hover", "pressed"]:
        var face: SkinBox = b.get_theme_stylebox(st)
        face.edge = Vector4(18, 18, 18, 18)
    var ink_ := UI.DARK if i == 1 else UI.INK
    b.draw.connect(func():
        b.draw_rect(Rect2(0, 0, w, 30), UI.ACC if i == 1 else Color("17191a"))
        b.draw_rect(Rect2(0, 28, w, 2), Color(0, 0, 0, 0.35))
        if info == id: b.draw_rect(Rect2(1, 1, w - 2, 96), UI.INK, false, 3.0))
    var put := func(text: String, y: float, fs: int, face: String, color: Color, stamp: bool):
        var l := UI.line(text, UI.fit_size(text, w - 8.0, fs, 13, face), color, face, HORIZONTAL_ALIGNMENT_CENTER)
        if stamp: UI.stamped(l)
        l.position = Vector2(3, y)
        l.size = Vector2(w - 6.0, fs * 1.15)
        b.add_child(l)
    put.call("%d %s" % [i, Game.towns[id].name], 4, 19, "heavy", ink_, false)
    put.call("%d miles" % int(mark.miles), 35, 23, "heavy", UI.DARK, true)
    put.call(what, 64, 19, "bold", UI.DARK_GOOD if pay > 0.0 else UI.DARK, true)
    b.pressed.connect(func():
        info = "" if info == id else id
        _fill_card()
        _fill_sheet()
        _fit(true))
    return b

func _drive(straight: bool) -> void:
    var gate := String(plan.get("gate", ""))
    var to: String = sel if gate == "" else String(plan.to)
    if not asked:      # a car in rough shape, or something here that drops off along this very road? One card for both.
        var along: Array = [] if straight or Guide.now() == "first" else Game.jobs_along(to, gate)      # (the guided start: one thing at a time)
        var rough := Depot.rough()
        var bare := CarShop.risk(plan.run)      # a car with next to nothing on it, into tougher country
        if not along.is_empty() or not rough.is_empty() or not bare.is_empty():
            asked = true      # (once a visit: closed with the cross, the button simply drives)
            MapAlong.show_on(self, to, gate, along, rough, _leave_with.bind(straight), bare)
            return
    _leave(straight)

func _leave_with(with: Array, fix: bool, straight: bool) -> void:
    if fix:
        for r in Depot.rough(): Depot.fill(r.id)
        Sfx.play("cash")
    if straight:
        _leave(true)
        return
    var gate := String(plan.get("gate", ""))
    var to: String = sel if gate == "" else String(plan.to)
    for j in with: Game.take_job(int(j.id))
    if not with.is_empty():
        Sfx.play("load", 0.04)
        plan = Game.plan_drive(to) if gate == "" else Game.plan_challenge(gate)
    _leave(false)

func _leave(straight: bool) -> void:
    Game.set_off(Game.plan_drive(sel, true).run if straight else plan.run)
    get_parent().go("run")

# ---------- fingers, mouse and trackpad
func _tap(at: Vector2) -> void:
    var best := ""
    var bd := 28.0
    for id in Game.towns:
        if not Game.towns[id].depot:
            continue
        var d := _to_screen(_town_pos(id)).distance_to(at)
        if d < bd:
            bd = d
            best = id
    if jobs.tapped(at) != "": best = jobs.tapped(at)
    if best == "":      # a bar across a road: whoever holds it, at the nearest depot behind it
        for g in gates:
            if _to_screen(g.at).distance_to(at) > 26.0: continue
            var there: Array = Game.towns.keys().filter(func(id): return Game.towns[id].depot and Game.regions.of_town(id).id == g.region)
            there.sort_custom(func(a, b): return _town_pos(a).distance_to(g.at) < _town_pos(b).distance_to(g.at))
            best = there[0]
            break
    if best == "" or best == Game.state.at:
        return
    Sfx.play("click", 0.05, 0.03)
    if chain.has(best) and (jobs.tapped(at) == "" or MapJobs.open_jobs(best).is_empty()):      # a stop on the way: open its card, keep the trip
        info = "" if info == best else best
        _fill_card()
        _fill_sheet()
        _fit(true)
    else:
        _select(best)

func _zoom_at(point: Vector2, factor: float) -> void:
    aim = {}
    var z := clampf(zoom * factor, _zoom_min(), ZOOM_MAX)
    pan = point - (point - pan) * (z / zoom)
    zoom = z
    _keep_in()

func _keep_in() -> void:      # the country never leaves the screen
    var mid := frame.open_rect().get_center()
    var at := (mid - pan) / zoom
    pan = mid - Vector2(clampf(at.x, 0.0, 975.0), clampf(at.y, 0.0, 640.0)) * zoom
    _moved()

func _unhandled_input(ev: InputEvent) -> void:
    if ev is InputEventScreenTouch:
        if ev.pressed:
            if touches.has(ev.index): touches.clear()      # (the phone took the glass away and never said that they were lifted: one finger would zoom from now on)
            touches[ev.index] = ev.position
            if touches.size() == 1: travel = 0.0
        else:
            touches.erase(ev.index)
            if touches.is_empty() and travel < 12.0:
                _tap(ev.position)
    elif ev is InputEventScreenDrag:
        aim = {}
        if touches.size() >= 2 and touches.has(ev.index):
            var other: Vector2 = ev.position
            for k in touches:
                if k != ev.index: other = touches[k]
            var before: float = maxf(1.0, touches[ev.index].distance_to(other))
            _zoom_at((ev.position + other) / 2.0, ev.position.distance_to(other) / before)
        else:
            pan += ev.relative
            _keep_in()
        touches[ev.index] = ev.position
        travel += ev.relative.length()
    elif ev is InputEventMagnifyGesture:
        _zoom_at(ev.position, ev.factor)
    elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        _zoom_at(ev.position, 1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 0.89)

func test_hook() -> void:      # testing:  -- --screen=map --pick=SEA --card=AMA --zoom=0.4 --go (presses Drive)
    for a in OS.get_cmdline_user_args():
        if a == "--go": _drive.bind(false).call_deferred()
        if a.begins_with("--pick="):
            _select(a.trim_prefix("--pick="), false)
        elif a.begins_with("--card="):
            info = a.trim_prefix("--card=")
            _fill_card()
            _fill_sheet()
            _fit(false)
        elif a.begins_with("--zoom="):
            aim = {}
            _zoom_at(frame.open_rect().get_center(), float(a.trim_prefix("--zoom=")) / zoom)
