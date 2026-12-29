class_name TitleScreen
extends Node
# The first thing you see when the game opens (decided Dec 19): the name, your car at its best coming at you (scripts/title_drive.gd), one yellow
# button that leads to the garage, and a small gear for the Settings. The name and the button are up at once; the picture comes in behind them when it
# is ready, and the garage is fetched meanwhile. scripts/main.gd shows it once, never between runs, and not with a test switch.

const BURST := [Color("d8371f"), Color("f0672a"), Color("2a1622")]      # behind the name until the picture is there
const LOGO := preload("res://assets/ui/title_logo.png")      # made by tools/ios/make_icons.py

var layer: CanvasLayer
var back: Control              # the painted sunburst, fading out
var face: Control
var foot: VBoxContainer
var go_button: Button
var gear: Button
var drive: Node3D
var box: PanelContainer        # Settings, when open
var sheet: VBoxContainer
var settings := SettingsSheet.new()
var intro: StudioIntro         # the studio's intro over all this when the app has just opened (scripts/main.gd), or null
var opened := 0                # when it was up, for the tests
var ready_ms := 0              # and when the picture behind it was

static func new_player() -> bool: return int(Game.state.runs) == 0 and Game.state.cargo.is_empty()

func _ready() -> void:
    layer = CanvasLayer.new()
    layer.layer = 101      # (over the cover of RunWarm, which gets the effects of a run ready behind this)
    add_child(layer)
    back = _full(Control.new())
    back.draw.connect(_paint_burst)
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
    go_button = UI.go_button("Start") if new_player() else UI.go_button("Jump back in", "%s, Day %d" % [Game.towns[Game.state.at].name, int(Game.state.day)])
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
    if intro:
        if not intro.is_still or not intro.rested: await intro.still      # the studio's logo stands still on the screen: now a long frame does no harm
    else:
        for i in range(2): await get_tree().process_frame      # the name and the button are on the screen before anything heavy starts
    if not is_inside_tree(): return
    for id in UI.FONTS: UI.font(id)      # the letters of every page, so that none has to read them
    drive = load("res://scripts/title_drive.gd").new()
    add_child(drive)
    if is_instance_valid(intro): Store.in_run = true      # (building the road let go of it; the intro is still up, see scripts/main.gd)
    for i in range(int(Game.CFG.warm.frames) + 3): await get_tree().process_frame
    while DrawAhead.hurries() and is_inside_tree(): await get_tree().process_frame      # the logo stands still a little longer (CFG.warm.draw.logo): what a run shows first is drawn meanwhile
    if not is_inside_tree(): return
    ready_ms = Time.get_ticks_msec()
    if intro:      # the studio's logo fades straight into the car on the road, without the painted sunburst (Billy, Dec 26)
        back.visible = false
        intro.leave()
    else:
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
        UI.drop(c)
    var head := UI.shaded(UI.line("Settings", 23, UI.INK, "bold"))
    head.custom_minimum_size.y = 32
    sheet.add_child(head)
    settings.fill(sheet, _fill, func(): get_parent().go("title"), func(): return face.size.y - UI.safe_edges(face).x - 2.0 - box.get_theme_stylebox("panel").get_minimum_size().y)      # (clear of the notch)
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
func _paint_burst() -> void:      # the icon's own sunburst. Seen when the title comes up without the studio's intro, after Start over
    var s := back.size
    var c := Vector2(s.x * 0.5, s.y * 0.6)
    var far := s.length()
    back.draw_rect(Rect2(Vector2.ZERO, s), BURST[0])
    for i in range(11):
        var a := TAU * i / 11.0 - 0.1
        back.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * far, c + Vector2.from_angle(a + PI / 11.0) * far]), BURST[1])
    back.draw_colored_polygon(PackedVector2Array([Vector2(0, s.y * 0.66), Vector2(s.x, s.y * 0.72), s, Vector2(0, s.y)]), BURST[2])

func _paint_name() -> void:
    var s := face.size
    for i in range(24): face.draw_rect(Rect2(0, s.y - 240.0 + i * 10.0, s.x, 10.0), Color(0.04, 0.03, 0.03, 0.62 * i / 23.0))      # dark behind the button
    var w := minf(minf(s.x, UI.WIDE) * 0.97, s.y * 0.36 * LOGO.get_width() / LOGO.get_height())      # (clear of the car on an iPad)
    var high := w * LOGO.get_height() / LOGO.get_width()
    face.draw_texture_rect(LOGO, Rect2((s.x - w) / 2.0, UI.safe_edges(face).x + 58.0, w, high), false)
