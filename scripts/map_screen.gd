extends Control
# The map: the lower 48, the interstates and the depots. Your drops are lit up. Tap one, press Drive.

var zoom := 1.0            # screen pixels per map unit
var pan := Vector2.ZERO
var sel := ""
var route := {}          # the roads this trip will drive (the first leg when the drop is too far for one tank)
var plan := {}           # Game.plan_trip() for the selected depot
var full_range := 0.0
var drops := {}
var touches := {}
var travel := 0.0
var pulse := 0.0
var land := []             # PackedVector2Array rings that triangulate cleanly, for the fill
var top: Control
var sheet: VBoxContainer
var font: Font

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    font = ThemeDB.fallback_font
    full_range = Game.full_range()
    for d in Game.drops():
        drops[d.town] = d
    for ring in Game.map.rings:
        var pts := PackedVector2Array()
        for p in ring:
            pts.append(Vector2(p[0], p[1]))
        var fills := []
        for poly in Geometry2D.merge_polygons(pts, PackedVector2Array()):      # cleans up any kinks left by simplifying the coastline
            if not Geometry2D.is_polygon_clockwise(poly) and not Geometry2D.triangulate_polygon(poly).is_empty():
                fills.append(poly)
        land.append({"pts": pts, "fills": fills})
    var col := UI.vbox(0)
    col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(col)
    UI.fit_safe_area(col)
    top = UI.status_strip()
    col.add_child(top)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(gap)
    var bottom := UI.panel(UI.PAN, 0, 12)
    col.add_child(bottom)
    sheet = UI.vbox(8)
    bottom.add_child(sheet)
    _fill_sheet()
    await get_tree().process_frame
    _fit()

func _to_screen(p: Vector2) -> Vector2:
    return p * zoom + pan

func _town_pos(id: String) -> Vector2:
    return Vector2(Game.towns[id].x, Game.towns[id].y)

# Frame the current depot plus wherever the cargo is going (or the nearby depots if the car is empty).
func _fit() -> void:
    var ids := [Game.state.at]
    if sel != "":
        ids.append(sel)
    for id in drops:
        ids.append(id)
    if ids.size() == 1:
        var dist: Dictionary = Game.distances(Game.state.at).dist
        for id in dist:
            if Game.towns[id].depot and dist[id] < 650.0:
                ids.append(id)
    var box := Rect2(_town_pos(ids[0]), Vector2.ZERO)
    for id in ids:
        box = box.expand(_town_pos(id))
    box = box.grow_individual(26.0, 26.0, 70.0, 26.0)      # extra room on the right for the name labels
    var area := Rect2(0, 110, size.x, maxf(200.0, size.y - 110.0 - 250.0))
    zoom = clampf(minf(area.size.x / box.size.x, area.size.y / box.size.y), size.x / 975.0, 5.0)
    pan = area.get_center() - box.get_center() * zoom
    queue_redraw()

func _process(dt: float) -> void:
    pulse += dt
    queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("0d1116"))
    draw_set_transform(pan, 0.0, Vector2(zoom, zoom))
    var px := 1.0 / zoom
    for l in land:
        for poly in l.fills:
            draw_colored_polygon(poly, Color("23272c"))
        var closed: PackedVector2Array = l.pts.duplicate()
        closed.append(l.pts[0])
        draw_polyline(closed, Color("59606a"), 1.3 * px)
    for b in Game.map.borders:
        var line := PackedVector2Array()
        for p in b:
            line.append(Vector2(p[0], p[1]))
        draw_polyline(line, Color("3c4249"), px)
    for r in Game.roads:
        draw_line(_town_pos(r.a), _town_pos(r.b), Color("6b727b"), 2.0 * px)
    if not route.is_empty():
        for i in range(1, route.stops.size()):
            draw_line(_town_pos(route.stops[i - 1]), _town_pos(route.stops[i]), UI.ACC, 5.0 * px)
    for id in Game.towns:
        var t: Dictionary = Game.towns[id]
        var p := Vector2(t.x, t.y)
        if not t.depot:
            draw_circle(p, 1.6 * px, Color("6b727b"))
        elif id == Game.state.at:
            draw_circle(p, 9.0 * px, Color.WHITE)
            draw_circle(p, 7.0 * px, UI.ACC)
        elif drops.has(id):
            draw_arc(p, (12.0 + 4.0 * sin(pulse * 4.0)) * px, 0.0, TAU, 32, Color(UI.WARN, 0.7), 2.0 * px)
            draw_circle(p, 8.0 * px, UI.WARN)
        else:      # depots a full tank cannot reach in one go are drawn dimmer
            var near: bool = Game.depot_miles(Game.state.at, id) <= full_range
            draw_circle(p, 5.0 * px, Color("14171a"))
            draw_circle(p, 4.0 * px, UI.INK if id == sel else (Color("b9bec4") if near else Color("5d6269")))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    for id in Game.towns:
        var t: Dictionary = Game.towns[id]
        var key: bool = id == Game.state.at or id == sel or drops.has(id)
        if not t.depot or (zoom < 1.25 and not key):
            continue
        var s := _to_screen(Vector2(t.x, t.y)) + Vector2(11, 5)
        var txt: String = t.name
        var fs := 15 if key else 12
        draw_string_outline(font, s, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color("0d1116"))
        draw_string(font, s, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.WARN if drops.has(id) else (UI.INK if key else Color("aeb4ba")))

func _clear(n: Node) -> void:
    for c in n.get_children():
        n.remove_child(c)
        c.queue_free()

func _fill_sheet() -> void:
    _clear(sheet)
    if sel == "" or sel == Game.state.at:
        if drops.is_empty():
            sheet.add_child(UI.label("Nothing on board", 19))
            sheet.add_child(UI.label("Load a job in the garage and its destination lights up here. You can also tap any depot to drive there empty.", 14, UI.MUT))
        else:
            sheet.add_child(UI.label("Your drops", 19))
            for d in Game.drops():
                var names := []
                for j in d.jobs: names.append(j.name)
                var b := UI.button("%s · %d mi · %s" % [Game.towns[d.town].name, int(d.miles), ", ".join(names)], false, 14)
                b.alignment = HORIZONTAL_ALIGNMENT_LEFT
                b.add_theme_color_override("font_color", UI.WARN)
                b.pressed.connect(_select.bind(d.town))
                sheet.add_child(b)
    else:
        var t: Dictionary = Game.towns[sel]
        sheet.add_child(UI.label("%s, %s" % [t.name, t.st], 21))
        if drops.has(sel):
            var names := []
            for j in drops[sel].jobs: names.append("%s (%s)" % [j.name, UI.money(j.pay)])
            sheet.add_child(UI.label("Delivers " + ", ".join(names), 14, UI.WARN))
        if plan.kind == "far" and plan.has("after_trailer"):
            var drop: String = plan.after_trailer
            sheet.add_child(UI.label("%d mi away, too far while towing (a full tank is %d mi with the trailer). Drop the trailer in %s first, then you can make it." % [int(plan.miles), int(full_range), Game.towns[drop].name], 14, UI.WARN))
            var first := UI.button("Show %s" % Game.towns[drop].name, true, 16)
            first.pressed.connect(_select.bind(drop))
            sheet.add_child(first)
        elif plan.kind == "far":
            sheet.add_child(UI.label("%d mi away. No chain of depots gets you there on this tank (a full tank is %d mi). A bigger tank or roof gas cans would." % [int(plan.miles), int(full_range)], 14, UI.BAD))
        else:
            if plan.kind == "leg":
                var stops := []
                for id in plan.stops: stops.append(Game.towns[id].name)
                sheet.add_child(UI.label("%d mi is too far for one tank (a full tank is %d mi). Stops: %s." % [int(plan.miles), int(full_range), ", ".join(stops)], 13, UI.WARN))
            _leg_button(String(plan.first), plan.kind == "leg", false)
            if plan.kind == "leg" and plan.risk:
                _leg_button(sel, false, true)
    var back := UI.button("Back to the garage", false, 15)
    back.pressed.connect(func(): get_parent().go("garage"))
    sheet.add_child(back)

# One Drive button: where it goes, what the roads are, and the gas it buys first if the tank is short.
func _leg_button(to: String, first_leg: bool, risky: bool) -> void:
    var r: Dictionary = Game.route(Game.state.at, to)
    var hwys := []
    for leg in r.legs:
        if not hwys.has(leg.hwy): hwys.append(leg.hwy)
    var secs: float = Game.run_seconds(r.miles) / Game.top_speed()
    var buy: float = Game.gas_to_buy(r.miles)
    var cost: float = buy * Game.gas_price()
    var line := "%d mi on %s · about %d:%02d at the wheel · arrives %s" % [int(r.miles), ", ".join(hwys), floori(secs / 60.0), int(secs) % 60, UI.day(Game.state.day + Game.run_days(r.miles))]
    if risky:
        line = "Straight there: %d mi on a %d mi tank. You need gas cans off the road, or you get towed back for %s." % [int(r.miles), int(full_range), UI.money(Game.CFG.tow_fee)]
    sheet.add_child(UI.label(line, 13, UI.BAD if risky else UI.MUT))
    var town: String = Game.towns[to].name
    var text := ("Risk it to %s" if risky else ("Drive to %s (first leg)" if first_leg else "Drive to %s")) % town
    if cost >= 0.5:
        text += " · gas %s" % UI.money(cost)
    var go := UI.button(text, not risky, 18 if not risky else 15)
    go.custom_minimum_size = Vector2(0, 54 if not risky else 46)
    go.pressed.connect(_drive.bind(to))
    sheet.add_child(go)

func _select(id: String) -> void:
    sel = id
    plan = {} if id == Game.state.at or id == "" else Game.plan_trip(id)
    route = {} if plan.is_empty() or plan.kind == "far" else Game.route(Game.state.at, String(plan.first))
    _fill_sheet()
    await get_tree().process_frame
    _fit()

func _drive(to: String) -> void:
    var r: Dictionary = Game.route(Game.state.at, to)
    var before: float = Game.state.cash
    Game.buy_gas(Game.gas_to_buy(r.miles), true)      # gas for the leg goes on the tab even if cash is short, so you are never stranded
    r.gas_paid = before - float(Game.state.cash)
    Game.pending_run = r
    get_parent().go("run")

func _tap(at: Vector2) -> void:
    var best := ""
    var bd := 26.0
    for id in Game.towns:
        if not Game.towns[id].depot:
            continue
        var d := _to_screen(_town_pos(id)).distance_to(at)
        if d < bd:
            bd = d
            best = id
    if best != "":
        _select(best)

func _zoom_at(point: Vector2, factor: float) -> void:
    var z := clampf(zoom * factor, size.x / 975.0, 6.0)
    pan = point - (point - pan) * (z / zoom)
    zoom = z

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
        if touches.size() >= 2 and touches.has(ev.index):
            var other: Vector2 = ev.position
            for k in touches:
                if k != ev.index: other = touches[k]
            var before: float = maxf(1.0, touches[ev.index].distance_to(other))
            _zoom_at((ev.position + other) / 2.0, ev.position.distance_to(other) / before)
        else:
            pan += ev.relative
        touches[ev.index] = ev.position
        travel += ev.relative.length()
    elif ev is InputEventMagnifyGesture:
        _zoom_at(ev.position, ev.factor)
    elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        _zoom_at(ev.position, 1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 0.89)

func test_hook() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--pick="):
            _select(a.trim_prefix("--pick="))
