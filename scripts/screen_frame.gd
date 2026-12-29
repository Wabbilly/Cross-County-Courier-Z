class_name ScreenFrame
extends Control
# The frame every menu shares: the steel plate on top (town, day, cash, three gauges), the open space in the middle, the
# drawer with the screen's own controls, and the row of tabs along the bottom. It is a phone wide; a wider window shows it in the middle.

signal tab_picked(id: String)

const TABS := [["jobs", "Jobs"], ["custom", "Customize"], ["service", "Service"], ["map", "Map"]]
const PLATE := 88.0          # height of the top plate below the notch
const ART_TOP := 46.0        # bare steel above the lettering in the picture of the plate
const RAIL := 60.0           # height of the tab row above the home bar
const ART := 3.0             # picture pixels per layout unit in both

var tab := ""                # the lit tab
var says := {}               # what a screen reader adds to a tab: id -> words
var alert := false           # the red mark on Service
var point := ""              # the tab the guided start points at (scripts/guide.gd)
var curtains := false        # darken the sides of a wide window, where the garage runs out
var col: VBoxContainer
var plate: Control
var gap: Control
var bottom: PanelContainer   # the drawer
var sheet: VBoxContainer     # what is in it
var rail: Control
var edges := Vector2.ZERO    # notch and home bar

func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    col = UI.vbox(0)
    add_child(col)
    plate = Control.new()
    plate.draw.connect(_draw_plate)
    col.add_child(plate)
    gap = UI.grow(Control.new())
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(gap)
    bottom = PanelContainer.new()
    var face := UI.skin("drawer")
    face.content_margin_left = 16
    face.content_margin_right = 16
    face.content_margin_top = 9
    face.content_margin_bottom = 10
    bottom.add_theme_stylebox_override("panel", face)
    col.add_child(bottom)
    sheet = UI.vbox(8)
    bottom.add_child(sheet)
    rail = Control.new()
    rail.draw.connect(_draw_rail)
    col.add_child(rail)

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    edges = UI.safe_edges(self)
    plate.custom_minimum_size.y = PLATE + maxf(10.0, edges.x)
    rail.custom_minimum_size.y = RAIL + maxf(10.0, edges.y - 2.0)
    resized.connect(_fit)
    _fit()

func _fit() -> void:
    var w := minf(size.x, UI.WIDE)
    col.position = Vector2((size.x - w) / 2.0, 0)
    col.size = Vector2(w, size.y)
    queue_redraw()
    refresh()

func _draw() -> void:
    if not curtains or col.position.x < 4.0: return
    var dark := Color("070605")
    var w := col.position.x
    for side in [0, 1]:      # from clear beside the column to black
        var x0: float = w if side == 0 else size.x - w
        var x1: float = maxf(0.0, w - 210.0) if side == 0 else minf(size.x, size.x - w + 210.0)
        draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([Color(dark, 0.0), dark, dark, Color(dark, 0.0)]))
        if w > 210.0: draw_rect(Rect2(0.0 if side == 0 else x1, 0, w - 210.0, size.y), dark)

# The middle of the screen, between the plate and the drawer.
func open_rect() -> Rect2:
    return gap.get_global_rect()

# How high what is in the drawer can get before it pushes the tabs off the screen. A strip of the picture stays.
func sheet_room() -> float:
    return size.y - plate.custom_minimum_size.y - rail.custom_minimum_size.y - bottom.get_theme_stylebox("panel").get_minimum_size().y - 24.0

func refresh() -> void:
    _fill_plate()
    _fill_rail()

func clear() -> void:
    for c in sheet.get_children():
        UI.drop(c)

# ---------- top plate
func _draw_plate() -> void:
    var t := UI.art("hdr")
    if t == null:
        return
    var w := plate.size.x
    var h := plate.size.y
    for i in range(6):      # its shadow on whatever is below
        plate.draw_rect(Rect2(0, h, w, 2.0 + i * 2.0), Color(0, 0, 0, 0.13))
    var bare := h - PLATE
    var from := maxf(0.0, ART_TOP - bare)
    if bare > ART_TOP:      # a tall notch: more bare steel above
        plate.draw_texture_rect_region(t, Rect2(0, 0, w, bare - ART_TOP + 1.0), Rect2(0, 6, t.get_width(), 60))
    var top := maxf(0.0, bare - ART_TOP)
    plate.draw_texture_rect_region(t, Rect2(0, top, w, h - top), Rect2(0, from * ART, t.get_width(), (ART_TOP + PLATE - from) * ART))
    var s: Dictionary = Game.state
    var y := h - PLATE
    var k := w / 390.0
    for g in _gauges():
        var x: float = g.x * k
        UI.icon(plate, g.icon, Vector2(x, y + 43), 14, UI.DARK)
        var c := UI.gauge_color(g.share)
        plate.draw_rect(Rect2(x + 1.0 * k, y + 63.5, 104.0 * k, 9.0), Color("1a1c1d"))
        var r := Rect2(x + 2.0 * k, y + 64.5, 102.0 * k * clampf(g.share, 0.0, 1.0), 7.0)
        plate.draw_rect(r, c)
        plate.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(1, 0.95, 0.78, 0.75))
        plate.draw_rect(Rect2(r.position + Vector2(0, 5), Vector2(r.size.x, 2)), Color(0, 0, 0, 0.28))

func _gauges() -> Array:
    var s: Dictionary = Game.state
    return [
        {"x": 24.0, "icon": "heart", "text": "%d of %d" % [int(ceil(float(s.health))), int(Game.max_health())], "share": float(s.health) / Game.max_health()},
        {"x": 143.0, "icon": "pump", "text": "%d miles" % int(Game.range_miles()), "share": float(s.gas) / Game.tank_gal()},
        {"x": 262.0, "icon": "shell", "text": "%d rounds" % int(s.ammo), "share": float(s.ammo) / Game.ammo_max()}]

func _fill_plate() -> void:
    for c in plate.get_children():
        UI.drop(c)
    var w := minf(size.x, UI.WIDE)
    var k := w / 390.0
    var y := plate.custom_minimum_size.y - PLATE
    var left := 24.0 * k
    var right := w - 24.0 * k
    var cash: float = Game.state.cash
    var money := UI.money(cash)
    var mw := UI.text_width(money, 29, "heavy")
    var room := right - left - mw - 10.0
    var town := String(Game.towns[Game.state.at].name)
    var when := "Day %d" % int(Game.state.day)
    var ts := UI.fit_size(town, room - 9.0 - UI.text_width(when, 18), 29, 20, "heavy")
    _on_plate(town, Vector2(left, y + 3), UI.text_width(town, ts, "heavy") + 2.0, 34, ts, UI.DARK, "heavy")
    _on_plate(when, Vector2(left + UI.text_width(town, ts, "heavy") + 9.0, y + 11), UI.text_width(when, 18) + 4.0, 24, 18, UI.DARK, "body")
    _on_plate(money, Vector2(right - mw - 4.0, y + 3), mw + 4.0, 34, 29, UI.DARK if cash >= 0.0 else UI.DARK_BAD, "heavy", HORIZONTAL_ALIGNMENT_RIGHT)
    for g in _gauges():
        _on_plate(g.text, Vector2(g.x * k + 19.0, y + 39), 88.0 * k, 22, 17, UI.DARK, "bold")
    plate.queue_redraw()

func _on_plate(text: String, at: Vector2, w: float, h: float, fs: int, color: Color, face: String, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
    var l := UI.stamped(UI.line(text, fs, color, face, align))
    l.position = at
    l.size = Vector2(w, h)
    l.clip_text = false
    l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
    plate.add_child(l)

# ---------- tabs
func _draw_rail() -> void:
    var t := UI.art("rail")
    if t:
        for i in range(5):
            rail.draw_rect(Rect2(0, -2.0 - i * 2.0, rail.size.x, 2.0 + i * 2.0), Color(0, 0, 0, 0.12))
        rail.draw_texture_rect_region(t, Rect2(Vector2.ZERO, rail.size), Rect2(0, 0, t.get_width(), minf(t.get_height(), rail.size.y * ART)))

func _fill_rail() -> void:
    for c in rail.get_children():
        UI.drop(c)
    var w := minf(size.x, UI.WIDE)
    var step := (w - 12.0) / TABS.size()
    for i in range(TABS.size()):
        var id: String = TABS[i][0]
        var b := UI.tab(TABS[i][1], id == tab)
        b.position = Vector2(8.0 + i * step, 11)
        b.size = Vector2(step - 4.0, 48)
        b.accessibility_name = String(TABS[i][1]) + (". " + String(says[id]) if says.has(id) else "")
        b.pressed.connect(func(): tab_picked.emit(id))
        rail.add_child(b)
        if id == point and id != tab: GuideCard.ring(b)
        if id == "custom" and (Game.can_upgrade() or CarShop.any()):
            UI.up_mark(b)
            b.accessibility_name += ". An upgrade you can pay for" if Game.can_upgrade() else ". A car you can pay for"
        if id == "service" and alert:
            var mark := UI.space(20, 20)
            mark.position = Vector2(b.size.x - 18.0, -6)
            mark.draw.connect(func():
                mark.draw_circle(Vector2(10, 11), 11, Color(0, 0, 0, 0.5))
                mark.draw_circle(Vector2(10, 10), 10, UI.RED)
                mark.draw_string(UI.font("heavy"), Vector2(0, 16), "!", HORIZONTAL_ALIGNMENT_CENTER, 20, 17, Color.WHITE))
            b.add_child(mark)

# Running low on something Service sells, or body work to do.
static func needs_service() -> bool:
    var low: float = Game.CFG.service_low
    return Game.state.health < Game.max_health() * low or Game.range_miles() < Game.full_range() * low or Game.state.ammo < Game.ammo_max() * low
