class_name UI
# Small helpers so every screen builds its controls the same way.

const INK := Color("efece6")
const MUT := Color("a4a9ae")
const ACC := Color("e8352b")
const BG := Color("141517")
const PAN := Color("1c1e21")
const CHIP := Color("26292d")
const LINE := Color("2e3135")
const GOOD := Color("6fbf73")
const WARN := Color("e3b341")
const BAD := Color("ff6b5e")
const AMMO := Color("8fb4d9")
const SLOT_COLOR := {"trailer": Color("b9804c"), "trunk": Color("8296a6"), "seat": Color("8fb4d9")}

static func box(color: Color, radius: int = 12, pad: int = 10, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(radius)
    s.set_content_margin_all(pad)
    if border.a > 0.0:
        s.border_color = border
        s.set_border_width_all(1)
    return s

static func label(text: String, size: int = 15, color: Color = INK) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

static func button(text: String, primary: bool = false, size: int = 16) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(0, 46)
    b.add_theme_font_size_override("font_size", size)
    var base := ACC if primary else CHIP
    b.add_theme_stylebox_override("normal", box(base, 12, 10, Color(0, 0, 0, 0) if primary else LINE))
    b.add_theme_stylebox_override("hover", box(base.lightened(0.06), 12, 10))
    b.add_theme_stylebox_override("pressed", box(base.darkened(0.15), 12, 10))
    b.add_theme_stylebox_override("disabled", box(Color(CHIP, 0.6), 12, 10))
    b.add_theme_color_override("font_color", Color.WHITE if primary else INK)
    b.add_theme_color_override("font_disabled_color", Color(MUT, 0.6))
    b.pressed.connect(func(): Sfx.play("click", 0.05, 0.03))
    return b

static func panel(color: Color = PAN, radius: int = 16, pad: int = 12) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", box(color, radius, pad, LINE))
    return p

static func vbox(gap: int = 8) -> VBoxContainer:
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", gap)
    return v

static func hbox(gap: int = 8) -> HBoxContainer:
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", gap)
    return h

static func bar(value: float, color: Color, height: int = 8) -> ProgressBar:
    var p := ProgressBar.new()
    p.min_value = 0.0
    p.max_value = 1.0
    p.value = clampf(value, 0.0, 1.0)
    p.show_percentage = false
    p.custom_minimum_size = Vector2(40, height)
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    p.add_theme_stylebox_override("background", box(Color("2c2f33"), 4, 0))
    p.add_theme_stylebox_override("fill", box(color, 4, 0))
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return p

static func money(n: float) -> String:
    var v := int(round(absf(n)))
    var s := str(v)
    var out := ""
    while s.length() > 3:
        out = "," + s.substr(s.length() - 3) + out
        s = s.substr(0, s.length() - 3)
    return ("-$" if n < 0 else "$") + s + out

static func day(d: float) -> String:
    return "Day %d" % int(d) if is_equal_approx(d, floorf(d)) else "Day %.1f" % d

# The strip every screen shows on top: where you are, the day, cash and three gauges.
static func status_strip() -> PanelContainer:
    var p := panel(PAN, 0, 10)
    var v := vbox(6)
    p.add_child(v)
    var top := hbox(8)
    v.add_child(top)
    var t: Dictionary = Game.towns[Game.state.at]
    var where := label("%s, %s" % [t.name, t.st], 20)
    where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    where.autowrap_mode = TextServer.AUTOWRAP_OFF
    top.add_child(where)
    for extra in [label(day(Game.state.day), 13, MUT), label(money(Game.state.cash), 20, BAD if Game.state.cash < 0 else INK)]:
        extra.autowrap_mode = TextServer.AUTOWRAP_OFF
        top.add_child(extra)
    var g := hbox(10)
    v.add_child(g)
    var hf: float = Game.state.health / Game.max_health()
    for item in [["Health %d" % int(ceil(Game.state.health)), hf, GOOD if hf > 0.5 else (WARN if hf > 0.25 else BAD)],
            ["Gas %d mi" % int(Game.range_miles()), float(Game.state.gas) / Game.tank_gal(), WARN],
            ["Ammo %d" % int(Game.state.ammo), float(Game.state.ammo) / Game.CFG.ammo_max, AMMO]]:
        var col := vbox(2)
        col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        col.add_child(bar(item[1], item[2]))
        col.add_child(label(item[0], 11, MUT))
        g.add_child(col)
    return p

# On a phone, keep a full-screen layout clear of the notch and the home bar. Does nothing on a Mac or PC.
# Call it on a control that fills the screen, after it has been added to the scene.
static func fit_safe_area(c: Control) -> void:
    if not OS.has_feature("mobile"):
        return
    var win := DisplayServer.window_get_size()
    var safe := DisplayServer.get_display_safe_area()
    if win.y <= 0 or safe.size.y <= 0:
        return
    var k: float = c.get_viewport_rect().size.y / float(win.y)      # screen pixels to layout units
    c.offset_top = maxf(0.0, float(safe.position.y)) * k
    c.offset_bottom = -maxf(0.0, float(win.y - safe.end.y)) * k
