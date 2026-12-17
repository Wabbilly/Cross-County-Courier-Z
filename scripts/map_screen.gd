extends Control
# The map: the lower 48 as a plate of steel, the interstates cut into it and a nail for every depot. What one tank reaches is
# polished, what needs fuel stops is dull, the rest is rust. It opens on the way to your nearest drop; tap any depot to see the way there.

const SHADE := preload("res://assets/ui/map_land.gdshader")
const AREA := Rect2(-25, -25, 1025, 700)      # the part of the map the range picture covers
const SHARP := 1.5                             # its pixels per map unit
const FADE := 20.0                             # how far from a road the range picture fades out, map units
const ZOOM_MAX := 6.0
const CREAM := Color("efe5cb")

var zoom := 1.0            # layout units per map unit
var pan := Vector2.ZERO
var aim := {}              # {"zoom", "pan"} the view is gliding to
var sel := ""              # the depot the panel is about
var info := ""             # the stop whose card is open on the map ("" for the plain "next stop" card)
var plan := {}             # Game.plan_trip() for it
var chain := []            # depots from here to there, in order, this one first
var ways := []             # for each leg of the chain, the towns it passes
var full_range := 0.0
var range_now := {}        # MapRange.reach()
var drops := {}
var touches := {}
var travel := 0.0
var rings := []
var frame: ScreenFrame
var sheet: VBoxContainer
var sea: ColorRect
var land: Node2D
var ink: Control           # roads, route, nails and names
var card: PanelContainer   # the note pinned to a stop
var legend: PanelContainer
var metal: ShaderMaterial
var sides := {}            # depot -> where its name goes, worked out per zoom step
var shields := []          # roads whose number is shown
var sides_for := -1.0
var strip_at := 0.0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    full_range = Game.full_range()
    range_now = MapRange.reach(Game.state.at, full_range)
    for d in Game.drops():
        drops[d.town] = d
    _build_map()
    frame = ScreenFrame.new()
    frame.tab = "map"
    frame.alert = ScreenFrame.needs_service()
    add_child(frame)
    frame.tab_picked.connect(func(id: String):
        if id != "map": get_parent().go("garage", {"tab": id}))
    sheet = frame.sheet
    legend = _make_legend()
    frame.add_child(legend)
    frame.move_child(legend, 0)
    var start: Dictionary = get_parent().get("opening") if get_parent().get("opening") is Dictionary else {}
    var first := String(start.get("town", ""))
    if first == "" and not drops.is_empty():
        first = Game.drops()[0].town
    _select(first, false)
    Store.at_depot()

# ---------- the plate
func _build_map() -> void:
    sea = ColorRect.new()
    sea.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sea.color = Color("17181a")
    add_child(sea)
    var enamel := TextureRect.new()
    enamel.texture = UI.art("map_sea")
    enamel.stretch_mode = TextureRect.STRETCH_TILE
    enamel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    enamel.modulate = Color(0.62, 0.62, 0.64)
    enamel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(enamel)
    var fills := []
    for ring in Game.map.rings:
        var pts := PackedVector2Array()
        for p in ring:
            pts.append(Vector2(p[0], p[1]))
        for poly in Geometry2D.merge_polygons(pts, PackedVector2Array()):      # cleans up any kinks left by simplifying the coastline
            if not Geometry2D.is_polygon_clockwise(poly) and not Geometry2D.triangulate_polygon(poly).is_empty():
                fills.append(poly)
        pts.append(pts[0])
        rings.append(pts)
    land = Node2D.new()
    add_child(land)
    for q in [[7.0, 0.22], [4.0, 0.3], [2.0, 0.4]]:      # its shadow on the sea
        var under := Node2D.new()
        under.draw.connect(func():
            for poly in fills: under.draw_colored_polygon(poly, Color(0, 0, 0, q[1])))
        under.set_meta("drop", q[0])
        land.add_child(under)
    metal = ShaderMaterial.new()
    metal.shader = SHADE
    for id in ["rust", "dull", "pol"]: metal.set_shader_parameter(id, UI.art("map_" + id))
    metal.set_shader_parameter("zone", _range_picture())
    metal.set_shader_parameter("area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
    metal.set_shader_parameter("fade", FADE)
    var top := Node2D.new()
    top.material = metal
    top.draw.connect(func():
        for poly in fills: top.draw_colored_polygon(poly, Color.WHITE))
    land.add_child(top)
    ink = Control.new()
    ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ink.draw.connect(_draw_ink)
    add_child(ink)
    card = PanelContainer.new()
    card.add_theme_stylebox_override("panel", UI.box(CREAM, 4, 8))
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ink.add_child(card)

# Draws how close every spot is to a road in reach, once, for the shader: one tank above, with fuel stops below.
func _range_picture() -> ViewportTexture:
    var view := SubViewport.new()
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
            for i in range(int(FADE)):      # from the widest and darkest to the narrowest and brightest
                var r := FADE - i
                var c := Color((i + 0.5) / FADE, 0, 0)
                for s in half[0]:
                    n.draw_line(s[0] + off, s[1] + off, c, r * 2.0)
                    n.draw_circle(s[0] + off, r, c)
                    n.draw_circle(s[1] + off, r, c))
    view.add_child(n)
    add_child(view)
    return view.get_texture()

func _town_pos(id: String) -> Vector2:
    return Vector2(Game.towns[id].x, Game.towns[id].y)

func _to_screen(p: Vector2) -> Vector2:
    return p * zoom + pan

func _moved() -> void:      # the view changed
    land.position = pan
    land.scale = Vector2(zoom, zoom)
    for c in land.get_children():
        if c.has_meta("drop"): c.position = Vector2(0.35, 1.0) * float(c.get_meta("drop")) / zoom
    metal.set_shader_parameter("zoom", zoom)
    metal.set_shader_parameter("reach", clampf(11.5 / zoom, 5.0, 15.0))
    if sides_for < 0.0 or absf(log(zoom / sides_for)) > 0.07:
        _place_names()
    ink.queue_redraw()
    _place_card()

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
    order.sort_custom(func(a, b): return a[0] > b[0])
    for o in order:
        if o[0] < 0.0: continue
        var id: String = o[1]
        var key: bool = o[0] >= 800.0
        var fs := _name_size(id)
        var face := "bold" if key else "body"
        var w := UI.text_width(String(Game.towns[id].name), fs, face)
        var p := _town_pos(id) * zoom
        var gap := 19.0 if key else 10.0
        var best := Vector2.INF
        for pass_ in (3 if key else 1):      # off the route and inside the view; then inside the view; then anywhere free
            if best != Vector2.INF: break
            for at in [Vector2(gap, fs * 0.34), Vector2(-gap - w, fs * 0.34), Vector2(-w / 2.0, gap + fs * 0.75), Vector2(-w / 2.0, -gap + fs * 0.1), Vector2(gap * 0.6, -gap * 0.7), Vector2(-gap * 0.6 - w, -gap * 0.7), Vector2(gap * 0.6, gap + fs * 0.6), Vector2(-gap * 0.6 - w, gap + fs * 0.6)]:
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
    if zoom < 0.75: return
    for i in range(Game.roads.size()):      # road numbers, where there is room
        var r: Dictionary = Game.roads[i]
        var n: int = Game.route_number(r.hwy)
        if n <= 0: continue
        if zoom < 2.2 and not (range_now.near.has(r.a) or range_now.near.has(r.b)): continue      # numbers for the roads around you
        var a := _town_pos(r.a) * zoom
        var b := _town_pos(r.b) * zoom
        if a.distance_to(b) < 52.0: continue
        var m := (a + b) / 2.0 + (b - a).orthogonal().normalized() * 15.0
        var box := Rect2(m - Vector2(12, 12), Vector2(24, 24))
        if taken.any(func(t): return t.intersects(box)): continue
        if shields.any(func(s): return s[1] == n and s[0].distance_to(m / zoom) * zoom < 170.0): continue
        taken.append(box)
        shields.append([m / zoom, n])

func _name_size(id: String) -> int:
    return 23 if id == sel and sel != Game.state.at else (19 if id == Game.state.at or chain.has(id) or drops.has(id) else 17)

static func _cuts(a: Vector2, b: Vector2, r: Rect2) -> bool:
    if r.has_point(a) or r.has_point(b): return true
    var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
    for i in range(4):
        if Geometry2D.segment_intersects_segment(a, b, c[i], c[(i + 1) % 4]) != null: return true
    return false

# ---------- drawing over the plate
func _draw_ink() -> void:
    var view := Rect2(Vector2.ZERO, size).grow(40.0)
    var coast := PackedVector2Array()      # as loose pieces, so the whole line goes to the renderer in one go
    var rim := PackedVector2Array()
    for ring in rings:
        for i in range(1, ring.size()):
            var a := _to_screen(ring[i - 1])
            var b := _to_screen(ring[i])
            if not view.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(2.0)): continue
            coast.append_array([a, b])
            rim.append_array([a - Vector2(0.8, 1.0), b - Vector2(0.8, 1.0)])
    if not coast.is_empty():
        ink.draw_multiline(coast, Color("0b0806"), 3.0)
        ink.draw_multiline(rim, Color(1, 0.9, 0.75, 0.22), 1.0)
    var states := PackedVector2Array()
    for b in Game.map.borders:
        for i in range(1, b.size()): states.append_array([_to_screen(Vector2(b[i - 1][0], b[i - 1][1])), _to_screen(Vector2(b[i][0], b[i][1]))])
    ink.draw_multiline(states, Color(0.02, 0.015, 0.01, 0.28), 1.0)
    var cuts := PackedVector2Array()
    for r in Game.roads:
        var a := _to_screen(_town_pos(r.a))
        var b := _to_screen(_town_pos(r.b))
        if view.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(2.0)):
            cuts.append(a)
            cuts.append(b)
    if not cuts.is_empty():      # engraved: a dark cut with a lit lower lip
        var wide := clampf(2.2 + zoom * 0.9, 2.4, 4.6)
        var lip := PackedVector2Array()
        for p in cuts: lip.append(p + Vector2(0.6, 1.3))
        ink.draw_multiline(lip, Color(1, 0.95, 0.85, 0.26), wide)
        ink.draw_multiline(cuts, Color("100c09"), wide)
    for leg in range(ways.size() - 1, -1, -1):
        var pts := PackedVector2Array()
        for id in ways[leg]: pts.append(_to_screen(_town_pos(id)))
        ink.draw_set_transform(Vector2(2, 4))
        ink.draw_polyline(pts, Color(0, 0, 0, 0.5), 8.0 if leg == 0 else 5.0)
        ink.draw_set_transform(Vector2.ZERO)
        if leg == 0:
            ink.draw_polyline(pts, Color("6d4500"), 10.0)
            ink.draw_polyline(pts, UI.ACC, 6.5, true)
        else:
            ink.draw_polyline(pts, Color("5c130b"), 6.0)
            for i in range(1, pts.size()): ink.draw_dashed_line(pts[i - 1], pts[i], Color("e2604a"), 4.0, 5.0)
    var nail := UI.art("nail")
    var rusty := UI.art("naild")
    for id in Game.towns:
        var p := _to_screen(_town_pos(id))
        if not view.has_point(p): continue
        if not Game.towns[id].depot:
            if zoom > 1.6: ink.draw_circle(p, 2.2, Color(0, 0, 0, 0.6))
            continue
        if id == Game.state.at or id == sel or chain.has(id) or drops.has(id): continue
        var ok: bool = range_now.far.has(id)
        var s := clampf((7.5 if ok else 6.0) + zoom * 3.2, 8.0, 17.0) * (1.0 if ok else 0.8)
        ink.draw_circle(p + Vector2(1, 2), s * 0.52, Color(0, 0, 0, 0.5))
        ink.draw_texture_rect(nail if ok else rusty, Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), false)
    for id in drops:
        if not chain.has(id): _stop(id, "cross", false)
    for i in range(chain.size() - 1, 0, -1):
        _stop(chain[i], "cross" if drops.has(chain[i]) else ("pump" if i < chain.size() - 1 or chain[i] != sel else "ring"), i == 1)
    if sel != "" and not chain.has(sel): _stop(sel, "cross" if drops.has(sel) else "ring", false)
    _stop(Game.state.at, "star", false)
    for s in shields: _shield(_to_screen(s[0]), s[1])
    for edge in [true, false]:      # every name's dark edge first, then the letters
        for id in sides:
            var key: bool = id == Game.state.at or id == sel or chain.has(id) or drops.has(id)
            if id == _card_town() and card.visible: continue      # its card says the name
            var at: Vector2 = _to_screen(_town_pos(id)) + sides[id]
            var f := UI.font("bold" if key else "body")
            var wide := f.get_string_size(Game.towns[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size(id)).x
            if at.x < 3.0 or at.x + wide > size.x - 3.0 or at.y < 0.0 or at.y > size.y: continue      # half a name is worse than none
            if card.visible and Rect2(card.position, card.size).intersects(Rect2(at - Vector2(0, 14), Vector2(wide, 18))): continue
            if edge: ink.draw_string_outline(f, at, Game.towns[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size(id), 7, Color("0d0906"))
            else: ink.draw_string(f, at, Game.towns[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size(id), Color("f8f2e2") if key or range_now.far.has(id) else Color("cdbfa8"))

func _stop(id: String, sign_: String, next: bool) -> void:      # a riveted disc with what happens there
    var p := _to_screen(_town_pos(id))
    ink.draw_circle(p + Vector2(1, 3), 15.0, Color(0, 0, 0, 0.5))
    ink.draw_texture_rect(UI.art("stopn" if next else "stop"), Rect2(p - Vector2(17, 17), Vector2(34, 34)), false)
    UI.icon(ink, sign_, p - Vector2(8, 8), 16, UI.DARK if next else (UI.BAD if sign_ == "cross" else UI.INK))

func _shield(p: Vector2, n: int) -> void:      # a plain five-sided plate, not the Interstate badge
    var o := PackedVector2Array()
    for q in [[-10, -9], [-5, -7.5], [0, -10], [5, -7.5], [10, -9], [12, -3], [10.5, 3.5], [6, 9], [0, 12], [-6, 9], [-10.5, 3.5], [-12, -3]]: o.append(p + Vector2(q[0], q[1]))
    ink.draw_colored_polygon(Transform2D(0, Vector2(1, 2)) * o, Color(0, 0, 0, 0.45))
    ink.draw_colored_polygon(o, Color("e9e6da"))
    o.append(o[0])
    ink.draw_polyline(o, UI.DARK, 1.6, true)
    ink.draw_string(UI.font("heavy"), p + Vector2(-12, 5.5), str(n), HORIZONTAL_ALIGNMENT_CENTER, 24, 14, UI.DARK)

func _make_legend() -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", UI.box(Color(0.04, 0.03, 0.025, 0.93), 4, 7))
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var v := UI.hbox(14)
    p.add_child(v)
    var tow := " towing" if Game.slot_job("trailer") != null else ""
    for r in [["pol", "One tank%s" % tow], ["dull", "With stops"], ["rust", "Too far"]]:
        var h := UI.hbox(8)
        var chip := UI.space(22, 15)
        chip.draw.connect(func():
            chip.draw_texture_rect_region(UI.art("map_" + r[0]), Rect2(0, 0, 22, 15), Rect2(200, 200, 88, 60), {"pol": Color(1.3, 1.3, 1.3), "dull": Color(0.8, 0.8, 0.8), "rust": Color(1.25, 1.2, 1.2)}[r[0]])
            chip.draw_rect(Rect2(0, 0, 22, 15), Color(0, 0, 0, 0.6), false, 1.5))
        h.add_child(UI.middle(chip))
        var l := UI.label(r[1], 17)
        l.autowrap_mode = TextServer.AUTOWRAP_OFF
        h.add_child(l)
        v.add_child(h)
    return p

# The legend stands in whichever corner of the map has nothing of yours under it.
func _place_legend() -> void:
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
        card.remove_child(c)
        c.queue_free()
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
            for j in drops[id].jobs: add.call("%s, %s, due %s" % [j.name, UI.money(j.pay), UI.day(float(j.due))], 17, "bold", UI.DARK_GOOD)
            add.call("late: %d%% less a day" % int(round(float(Game.CFG.late_fee_per_day) * 100.0)), 16, "body")
        if id != Game.state.at: add.call("there %s" % UI.day(_arrival(chain.find(id))), 17, "bold")
        add.call("gas $%.2f, 100 rounds %s" % [float(t.gas), UI.money(t.ammo)], 17, "body")
    card.reset_size()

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
            card.draw_colored_polygon(PackedVector2Array([Vector2(x - 11, y), Vector2(x + 11, y), Vector2(x, y + (11.0 if below else -11.0))]), CREAM))

# ---------- the way there
func _select(id: String, glide := true) -> void:
    sel = "" if id == Game.state.at else id
    info = ""
    plan = {} if sel == "" else Game.plan_trip(sel)
    chain = []
    ways = []
    if not plan.is_empty() and plan.kind != "far":
        chain = [Game.state.at] + (plan.stops if plan.kind == "leg" else [sel])
        for i in range(1, chain.size()): ways.append(Game.route(chain[i - 1], chain[i]).stops)
    strip_at = 0.0
    _fill_sheet()
    _fill_card()
    sides_for = -1.0
    await get_tree().process_frame
    await get_tree().process_frame
    if is_inside_tree(): _fit(glide)

func _arrival(stop: int) -> float:      # the day the car gets to a stop of the chain, driving there without a break
    var d: float = Game.state.day
    for i in range(1, stop + 1): d += Game.run_days(Game.depot_miles(chain[i - 1], chain[i]))
    return d

# Frame where you are and the whole way to the drop (or the depots around when nothing is picked).
func _fit(glide: bool) -> void:
    var pts := [_town_pos(Game.state.at)]
    for way in ways:
        for id in way: pts.append(_town_pos(id))
    if sel != "": pts.append(_town_pos(sel))
    else:
        for id in drops: pts.append(_town_pos(id))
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
func _days(n: float) -> String:
    var whole := int(floorf(n))
    var half := n - whole >= 0.25
    return ("%d½" % whole if half and whole > 0 else ("½" if half else str(whole))) + (" day" if n <= 1.0 else " days")

func _fill_sheet() -> void:
    frame.clear()
    if sel == "":
        _title("Nothing on board" if drops.is_empty() else "Pick a drop", "")
        sheet.add_child(UI.label("Load a job and the way to its drop shows here. Or tap any depot to drive there empty." if drops.is_empty() else "Tap one of your drops on the map.", 18, UI.MUT))
        _go("Pick a load", "back in the garage", func(): get_parent().go("garage", {"tab": "jobs"}))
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
    if plan.kind == "far":
        _far_sheet(town)
        return
    var n := chain.size() - 1
    var spare := ""
    var late := 0.0
    if drops.has(sel):
        var due := INF
        for j in drops[sel].jobs: due = minf(due, float(j.due))
        var left := due - _arrival(n)
        if left >= 0.0: spare = "just in time" if left < 0.25 else _days(left) + " to spare"
        else:
            late = maxf(1.0, ceilf(-left))
            spare = "%s late, %d%% off" % [_days(late), int(round((1.0 - maxf(float(Game.CFG.late_floor), 1.0 - late * float(Game.CFG.late_fee_per_day))) * 100.0))]
    else:
        spare = "nothing to drop there"
    _title("%s is %s away" % [town, "one drive" if n == 1 else "%d drives" % n], spare, UI.BAD if late > 0.0 else (UI.GOOD if drops.has(sel) else UI.MUT))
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
    if plan.kind == "leg" and plan.risk:
        var risk := UI.button("Risk it: straight there, %d miles on a %d mile tank" % [int(plan.miles), int(full_range)], false, 17)
        risk.accessibility_name = "Risk it to " + town
        risk.pressed.connect(_drive.bind(sel))
        sheet.add_child(risk)
        sheet.add_child(UI.label("You need gas cans off the road, or you get towed back for %s." % UI.money(Game.CFG.tow_fee), 16, UI.BAD))
    var first: String = plan.first
    var r: Dictionary = Game.route(Game.state.at, first)
    var hwys := []
    for leg in r.legs:
        if not hwys.has(leg.hwy): hwys.append(leg.hwy)
    var cost: float = Game.gas_to_buy(r.miles) * Game.gas_price()
    var line := "%d miles on %s" % [int(r.miles), ", ".join(hwys.slice(0, 3)) + (" and more" if hwys.size() > 3 else "")]
    if cost >= 0.5:
        line += ", gas %s" % UI.money(cost) + (" on the tab" if float(Game.state.cash) < cost else "")
    _go("Drive to %s" % Game.towns[first].name, line, _drive.bind(first))

func _far_sheet(town: String) -> void:
    if plan.has("after_trailer"):
        var drop: String = plan.after_trailer
        _title("%s: too far while towing" % town, "")
        sheet.add_child(UI.label("It is %d miles, and a tank goes %d with the trailer on. Drop the trailer in %s first, then you can make it." % [int(plan.miles), int(full_range), Game.towns[drop].name], 18, UI.INK))
        _go("%s first" % Game.towns[drop].name, "drop the trailer there", _select.bind(drop))
    else:
        _title("%s is out of reach" % town, "", UI.BAD)
        sheet.add_child(UI.label("It is %d miles, and no chain of depots gets you there on a %d mile tank." % [int(plan.miles), int(full_range)], 18, UI.INK))
        _go("Get more range", "a bigger tank or roof gas cans", func(): get_parent().go("garage", {"tab": "custom"}))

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

func _go(title: String, sub: String, act: Callable) -> void:
    var b := UI.go_button(title, sub)
    b.pressed.connect(act)
    sheet.add_child(b)

# One stop of the trip: its number and name, how far, and what happens there. Tap it for the rest.
func _stop_plate(i: int, w: float) -> Button:
    var id: String = chain[i]
    var pay := 0.0
    if drops.has(id):
        for j in drops[id].jobs: pay += float(j.pay)
    var what := "get %s" % UI.money(pay) if pay > 0.0 else ("fuel up" if i < chain.size() - 1 else "the depot")
    var b := UI.skin_button("plate", "Stop %d, %s, %d miles, %s" % [i, Game.towns[id].name, int(Game.depot_miles(chain[i - 1], id)), what])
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
    put.call("%d miles" % int(Game.depot_miles(chain[i - 1], id)), 35, 23, "heavy", UI.DARK, true)
    put.call(what, 64, 19, "bold", UI.DARK_GOOD if pay > 0.0 else UI.DARK, true)
    b.pressed.connect(func():
        info = "" if info == id else id
        _fill_card()
        _fill_sheet()
        _fit(true))
    return b

func _drive(to: String) -> void:
    var r: Dictionary = Game.route(Game.state.at, to)
    var before: float = Game.state.cash
    Game.buy_gas(Game.gas_to_buy(r.miles), true)      # gas for the leg goes on the tab even if cash is short, so you are never stranded
    r.gas_paid = before - float(Game.state.cash)
    Game.pending_run = r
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
    if best == "" or best == Game.state.at:
        return
    Sfx.play("click", 0.05, 0.03)
    if chain.has(best):      # a stop on the way: open its card, keep the trip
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

func test_hook() -> void:      # testing:  -- --screen=map --pick=SEA --card=AMA --zoom=0.4
    for a in OS.get_cmdline_user_args():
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
