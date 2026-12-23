class_name TitleScreen
extends Node
# The first thing you see when the game opens (decided Dec 19): the name, your own car on the road at dusk (scripts/title_drive.gd), one yellow
# button that leads to the garage, and a small gear for the Settings. The name and the button are up at once; the picture comes in behind them when it
# is ready, and the garage is fetched meanwhile. scripts/main.gd shows it once, never between runs, and not with a test switch.

const DUSK := [Color("2b2230"), Color("8a4a34"), Color("d98a4a"), Color("1a1512")]      # behind the name until the picture is there

var layer: CanvasLayer
var back: Control              # the painted dusk, fading out
var face: Control
var foot: VBoxContainer
var go_button: Button
var gear: Button
var drive: Node3D
var box: PanelContainer        # Settings, when open
var sheet: VBoxContainer
var settings := SettingsSheet.new()
var opened := 0                # when it was up, for the tests
var ready_ms := 0              # and when the picture behind it was

static func new_player() -> bool: return int(Game.state.runs) == 0 and Game.state.cargo.is_empty()

func _ready() -> void:
    layer = CanvasLayer.new()
    layer.layer = 101      # (over the cover of RunWarm, which gets the effects of a run ready behind this)
    add_child(layer)
    back = _full(Control.new())
    back.draw.connect(_paint_dusk)
    layer.add_child(back)
    face = _full(Control.new())
    face.draw.connect(_paint_name)
    layer.add_child(face)
    var col := _full(UI.vbox(10))
    col.alignment = BoxContainer.ALIGNMENT_END
    var wide := MarginContainer.new()
    wide.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _full(wide)
    layer.add_child(wide)
    var e := UI.safe_edges(face)
    var side := func(): return int(maxf(22.0, (face.size.x - UI.WIDE) / 2.0 + 22.0))
    for m in ["margin_left", "margin_right"]: wide.add_theme_constant_override(m, side.call())
    face.resized.connect(func():
        for m in ["margin_left", "margin_right"]: wide.add_theme_constant_override(m, side.call()))
    wide.add_theme_constant_override("margin_bottom", int(e.y) + 34)
    foot = col
    wide.add_child(foot)
    go_button = UI.go_button("Start") if new_player() else UI.go_button("Continue", "%s, Day %d" % [Game.towns[Game.state.at].name, int(Game.state.day)])
    go_button.pressed.connect(start)
    foot.add_child(go_button)
    gear = UI.skin_button("spot", "Settings")
    gear.custom_minimum_size = Vector2(48, 48)
    gear.size = Vector2(48, 48)
    gear.draw.connect(func(): UI.icon(gear, "gear", Vector2(12, 12), 24, UI.INK))
    gear.pressed.connect(open_settings)
    layer.add_child(gear)
    var stand := func(): gear.position = Vector2(minf(face.size.x, face.size.x / 2.0 + UI.WIDE / 2.0) - 48.0 - 14.0, e.x + 14.0)
    face.resized.connect(stand)
    stand.call()
    opened = Time.get_ticks_msec()
    _load.call_deferred()

func _full(c: Control) -> Control:
    c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return c

func _load() -> void:
    for i in range(2): await get_tree().process_frame      # the name and the button are on the screen before anything heavy starts
    if not is_inside_tree(): return
    drive = load("res://scripts/title_drive.gd").new()
    add_child(drive)
    for i in range(int(Game.CFG.warm.frames) + 3): await get_tree().process_frame
    if not is_inside_tree(): return
    ready_ms = Time.get_ticks_msec()
    create_tween().tween_property(back, "modulate:a", 0.0, float(Game.CFG.title.fade))
    for path in Game.CFG.title.fetch: ResourceLoader.load_threaded_request(path)      # the garage's own pictures, while you look

func start() -> void: get_parent().go("garage")

func _process(_dt: float) -> void:
    if drive: face.queue_redraw()

func _unhandled_input(ev: InputEvent) -> void:      # a computer: Enter or Space
    if ev is InputEventKey and ev.pressed and not ev.echo:
        if ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and box == null: start()
        elif ev.keycode == KEY_ESCAPE and box != null: close_settings()

# ---------- Settings, in a drawer from the bottom
func open_settings() -> void:
    if box: return
    settings.reset_armed = false
    foot.visible = false
    gear.visible = false
    box = PanelContainer.new()
    var skin := UI.skin("drawer")
    skin.content_margin_left = 16
    skin.content_margin_right = 16
    skin.content_margin_top = 9
    skin.content_margin_bottom = 14 + UI.safe_edges(face).y
    box.add_theme_stylebox_override("panel", skin)
    layer.add_child(box)
    sheet = UI.vbox(8)
    box.add_child(sheet)
    _fill()

func _fill() -> void:
    for c in sheet.get_children():
        sheet.remove_child(c)
        c.queue_free()
    var head := UI.shaded(UI.line("Settings", 23, UI.INK, "bold"))
    head.custom_minimum_size.y = 32
    sheet.add_child(head)
    settings.fill(sheet, _fill, func(): get_parent().go("title"))
    var done := UI.go_button("Done")
    done.pressed.connect(close_settings)
    sheet.add_child(done)
    var w := minf(face.size.x, UI.WIDE)
    box.custom_minimum_size = Vector2(w, 0)
    box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    box.grow_horizontal = Control.GROW_DIRECTION_BOTH
    box.grow_vertical = Control.GROW_DIRECTION_BEGIN
    box.offset_left = -w / 2.0
    box.offset_right = w / 2.0
    box.offset_top = 0.0
    box.offset_bottom = 0.0

func close_settings() -> void:
    if box == null: return
    box.queue_free()
    box = null
    foot.visible = true
    gear.visible = true

# ---------- the picture and the name
func _paint_dusk() -> void:
    var s := back.size
    var h := s.y * 0.56
    back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, h * 0.6), Vector2(0, h * 0.6)]), PackedColorArray([DUSK[0], DUSK[0], DUSK[1], DUSK[1]]))
    back.draw_polygon(PackedVector2Array([Vector2(0, h * 0.6), Vector2(s.x, h * 0.6), Vector2(s.x, h), Vector2(0, h)]), PackedColorArray([DUSK[1], DUSK[1], DUSK[2], DUSK[2]]))
    back.draw_rect(Rect2(0, h, s.x, s.y - h), DUSK[3])
    var ridge := PackedVector2Array([Vector2(0, h + 2)])
    for i in range(13): ridge.append(Vector2(s.x * i / 12.0, h - [14, 30, 22, 44, 38, 60, 52, 40, 46, 26, 34, 18, 24][i]))
    ridge.append(Vector2(s.x, h + 2))
    back.draw_colored_polygon(ridge, DUSK[0].darkened(0.25))
    back.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5 - 3, h), Vector2(s.x * 0.5 + 3, h), Vector2(s.x * 0.95, s.y), Vector2(s.x * 0.05, s.y)]), DUSK[3].lightened(0.07))

func _paint_name() -> void:
    var s := face.size
    var top := UI.safe_edges(face).x
    for i in range(30): face.draw_rect(Rect2(0, i * 10.0, s.x, 10.0), Color(0.05, 0.035, 0.05, 0.5 * (1.0 - i / 30.0)))      # dark behind the name and behind the button
    for i in range(24): face.draw_rect(Rect2(0, s.y - 240.0 + i * 10.0, s.x, 10.0), Color(0.04, 0.03, 0.03, 0.62 * i / 23.0))
    var k := minf(s.x, UI.WIDE) / 390.0
    var o := Vector2(s.x / 2.0 - 195.0 * k, top + 74.0 * k)
    var f := UI.font("stencil")
    var put := func(text: String, at: Vector2, px: float, color: Color):
        var p := o + at * k
        var fs := int(px * k)
        face.draw_string(f, p + Vector2(0, 5) * k, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.55))
        face.draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(7 * k), Color("17110f"))
        face.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
    # the Z first: the name stands over its foot
    face.draw_set_transform(o + Vector2(287, 150) * k, deg_to_rad(-7.0), Vector2.ONE)
    var zs := int(150 * k)
    face.draw_string(f, Vector2(0, 8) * k, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, zs, Color(0, 0, 0, 0.55))
    face.draw_string_outline(f, Vector2.ZERO, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, zs, int(9 * k), Color("17110f"))
    face.draw_string(f, Vector2.ZERO, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, zs, Color("c8321f"))
    for d in [[14.0, 24.0, 3.4], [31.0, 13.0, 2.6], [58.0, 34.0, 3.8], [72.0, 17.0, 2.8]]:      # paint that ran
        face.draw_line(Vector2(d[0], -4.0) * k, Vector2(d[0], d[1]) * k, Color("c8321f"), d[2] * k)
        face.draw_circle(Vector2(d[0], d[1]) * k, d[2] * 0.62 * k, Color("c8321f"), true, -1.0, true)
    face.draw_set_transform(Vector2.ZERO)
    var room := 256.0
    put.call("CROSS COUNTRY", Vector2(24, 42), _size("CROSS COUNTRY", room), UI.INK)
    put.call("COURIER:", Vector2(24, 104), _size("COURIER:", room), UI.INK)

static func _size(text: String, room: float) -> float:      # as big as fits that many units
    return 100.0 * room / UI.text_width(text, 100, "stencil")
