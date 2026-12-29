class_name UI
# The shared kit for every menu: one set of fonts, colours, metal and buttons, so no screen styles itself.
# The look is a tool chest: steel plates, dark enamel, yellow paint for the one next step, chalk for results.
# Yellow means "do this next" or "this is selected". Nothing else is yellow except the gauges.

# on dark (enamel, chalk, the open garage)
const INK := Color("efe5cb")
const MUT := Color("c9bfa6")
const GOOD := Color("7fd08a")
const WARN := Color("f0b41c")
const BAD := Color("ff8f78")
# on steel and on yellow
const DARK := Color("15171a")
const DARK_MUT := Color("33383b")
const DARK_GOOD := Color("0f4a27")
const DARK_BAD := Color("8c1a0e")
# surfaces
const ACC := Color("f0b41c")
const RED := Color("c23522")
const BG := Color("0c0a08")
const PAN := Color("171310")
const CHIP := Color("221c17")
const LINE := Color("4a4238")
const AMMO := Color("8fb4d9")
const SLOT := {"trailer": Color("2d5f93"), "trunk": Color("6d4587"), "seat": Color("1d7470")}      # the paint of each storage spot: on job tags, on the car and on the map

const WIDE := 480.0        # menus are a phone's width; in a wider window they stand in the middle
const TOUCH := 44.0        # the smallest thing a finger has to hit
const ART := "res://assets/ui/"
const FONTS := {      # as they were bought in. What is drawn are the ready letters made from them (LETTERS): once for every size, so nothing is made new while the game runs (tools/fonts/letters.gd)
    "body": "barlow-condensed-latin-600-normal.woff", "bold": "barlow-condensed-latin-700-normal.woff", "heavy": "barlow-condensed-latin-800-normal.woff",
    "stencil": "saira-stencil-one-latin-400-normal.woff", "chalk": "kalam-latin-400-normal.woff", "chalkb": "kalam-latin-700-normal.woff"}
const LETTERS := "res://assets/fonts/letters/%s.res"
# picture: [pixels per layout unit, corners that keep their size, room inside (left, top, right, bottom)]
const SKINS := {
    "btn": [3.0, Vector4(12, 12, 12, 12), Vector4(14, 8, 14, 8)],
    "plate": [3.0, Vector4(22, 22, 22, 22), Vector4(24, 12, 24, 12)],
    "on": [4.0, Vector4(8, 8, 8, 8), Vector4(8, 6, 8, 6)],
    "off": [4.0, Vector4(8, 8, 8, 8), Vector4(8, 6, 8, 6)],
    "spot": [4.0, Vector4(8, 8, 8, 8), Vector4(10, 5, 10, 5)],
    "drawer": [2.0, Vector4(2, 44, 2, 4), Vector4(0, 0, 0, 0)],
    "chalkb": [2.0, Vector4(22, 22, 22, 22), Vector4(26, 20, 26, 20)],
    "pegboard": [2.0, Vector4(0, 0, 0, 0), Vector4(0, 0, 0, 0)],
}
const ICONS := {      # outlines on a 16 by 16 grid, drawn by icon()
    "heart": [[8, 13.8, 2.6, 8.6, 1.5, 6.2, 1.8, 3.9, 3.4, 2.5, 5.3, 2.4, 7.0, 3.2, 8, 4.5, 9.0, 3.2, 10.7, 2.4, 12.6, 2.5, 14.2, 3.9, 14.5, 6.2, 13.4, 8.6]],
    "shell": [[3.0, 14, 3.0, 6.2, 3.7, 3.6, 4.8, 1.6, 5.9, 3.6, 6.6, 6.2, 6.6, 14], [9.5, 14, 9.5, 6.2, 10.2, 3.6, 11.3, 1.6, 12.4, 3.6, 13.1, 6.2, 13.1, 14]],
}

static var _fonts := {}
static var _art := {}

static func font(id: String) -> Font:
    if not _fonts.has(id):
        _fonts[id] = load(LETTERS % id)
    return _fonts[id]

static func art(id: String) -> Texture2D:
    if not _art.has(id):
        var path := ART + id + ".webp"
        _art[id] = load(path) if ResourceLoader.exists(path) else null
    return _art[id]

static func skin(id: String, tint := Color.WHITE) -> SkinBox:
    var s: Array = SKINS[id]
    return SkinBox.make(art(id), s[0], s[1], s[2], tint)

# ---------- plain boxes and text (also used by the run's own pop-ups)
static func box(color: Color, radius: int = 6, pad: int = 10, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(radius)
    s.set_content_margin_all(pad)
    if border.a > 0.0:
        s.border_color = border
        s.set_border_width_all(1)
    return s

# Takes something off a page for good. A finger that lifts reaches the button twice, first as a mouse and then as itself; when the first one rebuilds the page,
# the second must still find the button in the tree, or the engine logs an error for every tap. So it waits for the end of the frame out of sight.
static func drop(c: Node) -> void:
    var bin: Control = Game.get_node_or_null("Bin")
    if bin == null:
        bin = Control.new()
        bin.name = "Bin"
        bin.visible = false
        Game.add_child(bin)
    if c.get_parent(): c.get_parent().remove_child(c)
    bin.add_child(c)
    c.queue_free()

static func label(text: String, size: int = 17, color: Color = INK, face := "body") -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_override("font", font(face))
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_constant_override("line_spacing", -1)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l

# One line that never wraps: it is cut with dots when there is no room.
static func line(text: String, size: int = 17, color: Color = INK, face := "body", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var l := label(text, size, color, face)
    l.autowrap_mode = TextServer.AUTOWRAP_OFF
    l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    l.clip_text = true
    l.horizontal_alignment = align
    l.custom_minimum_size.y = size * 1.12
    return l

# Letters stamped into steel: dark with a lit lower edge.
static func stamped(l: Label) -> Label:
    l.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.28))
    l.add_theme_constant_override("shadow_offset_x", 0)
    l.add_theme_constant_override("shadow_offset_y", 1)
    return l

static func shaded(l: Label) -> Label:      # light letters over a picture
    l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
    l.add_theme_constant_override("shadow_offset_x", 0)
    l.add_theme_constant_override("shadow_offset_y", 2)
    l.add_theme_constant_override("shadow_outline_size", 4)
    return l

static func text_width(text: String, size: int, face := "body") -> float:
    return font(face).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func fit_size(text: String, width: float, size: int, smallest: int, face := "body") -> int:      # the biggest size that fits
    while size > smallest and text_width(text, size, face) > width:
        size -= 1
    return size

static func panel(color: Color = PAN, radius: int = 8, pad: int = 12) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", box(color, radius, pad, LINE))
    return p

static func skinned(id: String, tint := Color.WHITE) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", skin(id, tint))
    return p

static func vbox(gap: int = 8) -> VBoxContainer:
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", gap)
    v.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return v

static func hbox(gap: int = 8) -> HBoxContainer:
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", gap)
    h.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return h

static func space(w := 0.0, h := 0.0) -> Control:
    var c := Control.new()
    c.custom_minimum_size = Vector2(w, h)
    c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return c

static func pad(inner: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
    var m := MarginContainer.new()
    m.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for side in [["margin_left", left], ["margin_top", top], ["margin_right", right], ["margin_bottom", bottom]]:
        m.add_theme_constant_override(side[0], side[1])
    m.add_child(inner)
    return m

static func grow(c: Control) -> Control:
    c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return c

static func middle(c: Control) -> Control:
    c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    return c

# ---------- buttons
# A bare button wearing one of the skins. "says" is what a screen reader reads (and what the trip test presses by).
static func skin_button(id: String, says := "", on := true) -> Button:
    var b := Button.new()
    b.focus_mode = Control.FOCUS_NONE
    b.custom_minimum_size = Vector2(TOUCH, TOUCH)
    b.accessibility_name = says
    b.clip_contents = false
    b.disabled = not on
    b.add_theme_stylebox_override("normal", skin(id))
    b.add_theme_stylebox_override("hover", skin(id, Color(1.06, 1.06, 1.06)))
    b.add_theme_stylebox_override("pressed", skin(id, Color(0.74, 0.74, 0.74)))
    b.add_theme_stylebox_override("disabled", skin(id))
    b.pressed.connect(func(): Sfx.play("click", 0.05, 0.03))
    return b

static func _letters(b: Button, color: Color, size: int, face: String) -> void:
    b.add_theme_font_override("font", font(face))
    b.add_theme_font_size_override("font_size", size)
    for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
        b.add_theme_color_override(c, color)
    b.add_theme_color_override("font_disabled_color", Color(color, 0.5))

# An ordinary button: dark enamel, or yellow when it is the main one in a pop-up.
static func button(text: String, primary: bool = false, size: int = 18) -> Button:
    var b := skin_button("btn" if primary else "spot")
    b.text = text
    b.custom_minimum_size = Vector2(0, 46)
    _letters(b, DARK if primary else INK, size, "heavy" if primary else "bold")
    b.add_theme_stylebox_override("disabled", skin("spot", Color(0.75, 0.75, 0.75)))
    if primary:
        b.add_theme_color_override("font_disabled_color", Color(INK, 0.55))
    return b

# The one next step of a screen: what it does, and under it what that costs or means.
static func go_button(title: String, sub := "", on := true) -> Button:
    var b := skin_button("btn" if on else "spot", title + (". " + sub if sub != "" else ""), on)
    b.custom_minimum_size = Vector2(0, 62)
    var ink := DARK if on else MUT
    var v := vbox(-3)
    v.alignment = BoxContainer.ALIGNMENT_CENTER
    v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
    v.add_child(_shrinks(line(title.to_upper(), 24, ink, "stencil", HORIZONTAL_ALIGNMENT_CENTER), 24, 15, "stencil"))
    if sub != "": v.add_child(_shrinks(line(sub, 18, ink, "bold", HORIZONTAL_ALIGNMENT_CENTER), 18, 14, "bold"))
    b.add_child(v)
    return b

# A line on a button that gets as small as it has to be for all of it to fit.
static func _shrinks(l: Label, most: int, least: int, face: String) -> Label:
    l.resized.connect(func():
        var s := fit_size(l.text, l.size.x - 24.0, most, least, face)
        if l.get_theme_font_size("font_size") != s: l.add_theme_font_size_override("font_size", s))
    return l

# A line of small signs with a number each under a go button's title, in place of words: [[icon, text, color], ...].
static func sub_line(b: Button, what: Array) -> void:
    var c := space(0, 20)
    c.draw.connect(func():
        var wide := -14.0
        for w in what: wide += 19.0 + text_width(w[1], 18, "bold") + 14.0
        var x := (c.size.x - wide) / 2.0
        for w in what:
            icon(c, w[0], Vector2(x, 2), 15, w[2])
            c.draw_string(font("bold"), Vector2(x + 19.0, 16), w[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, w[2])
            x += 19.0 + text_width(w[1], 18, "bold") + 14.0)
    b.get_child(0).add_child(c)
    b.accessibility_name += ". " + ", ".join(what.map(func(w): return w[1]))

# The same on its own, beside a title: as wide as what is in it.
static func signs(what: Array, fs := 17, gap_ := 12.0) -> Control:
    var wide := -gap_
    for w in what: wide += fs + 3.0 + text_width(w[1], fs, "bold") + gap_
    var c := space(wide + 2.0, fs + 5.0)
    c.draw.connect(func():
        var x := 0.0
        for w in what:
            icon(c, w[0], Vector2(x, 2), fs - 1.0, w[2])
            c.draw_string(font("bold"), Vector2(x + fs + 3.0, fs), w[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, w[2])
            x += fs + 3.0 + text_width(w[1], fs, "bold") + gap_)
    return c

# A short word on a patch of paint: "Low", "fragile".
static func chip(text: String, color: Color, fs := 15) -> Label:
    var l := line(text, fs, Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)
    l.add_theme_stylebox_override("normal", box(color, 2, 0))
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.custom_minimum_size = Vector2(text_width(text, fs, "bold") + 12.0, fs + 4.0)
    return l

# A label in a steel holder: lit card when it is the one showing.
static func tab(text: String, on: bool, size := 19) -> Button:
    var b := skin_button("on" if on else "off")
    b.text = text
    b.clip_text = true
    b.custom_minimum_size = Vector2(0, 46)
    _letters(b, DARK if on else INK, size, "heavy" if on else "body")
    return b

# The green mark: something here can be bought right now. It sits on the top right corner of a button.
const MARK := Color("35b558")
static func up_mark(on: Control, wide := 20.0) -> void:
    var m := space(wide, wide)
    m.name = "UpMark"
    m.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    m.position = Vector2(-wide + 6.0, -6.0)
    m.draw.connect(func():
        var c := Vector2(wide, wide) / 2.0
        var r := wide / 2.0
        m.draw_circle(c + Vector2(0, 1), r + 1.0, Color(0, 0, 0, 0.5), true, -1.0, true)
        m.draw_circle(c, r, MARK, true, -1.0, true)
        var k := wide / 20.0
        m.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6) * k, c + Vector2(5.5, 0) * k, c + Vector2(2, 0) * k, c + Vector2(2, 5.5) * k, c + Vector2(-2, 5.5) * k, c + Vector2(-2, 0) * k, c + Vector2(-5.5, 0) * k]), Color.WHITE))
    on.add_child(m)

# A setting that is on or off: its sign, its name, and a switch. The whole row is the button.
static func switch(sign_: String, name_: String, on: bool, act: Callable, words := true) -> Button:      # (words: without them only the sign says what it is, for a narrow one)
    var b := skin_button("spot", "%s: %s" % [name_, "on" if on else "off"])
    b.custom_minimum_size = Vector2(0, 46)
    b.draw.connect(func():
        var y := b.size.y / 2.0
        icon(b, sign_, Vector2(14, y - 10), 20, INK if on else MUT)
        if words: b.draw_string(font("bold"), Vector2(46, y + 7), name_, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 116.0, switch_letters(name_, b.size.x), INK if on else MUT)
        var r := Rect2(b.size.x - 62.0, y - 12.0, 48, 24)
        b.draw_style_box(box(MARK if on else Color("0d0e0f"), 12, 0, LINE), r)
        b.draw_circle(Vector2(r.end.x - 12.0 if on else r.position.x + 12.0, y), 9.0, INK if on else MUT, true, -1.0, true))
    b.pressed.connect(act)
    return b

static func switch_letters(name_: String, wide: float) -> int: return fit_size(name_, wide - 116.0, 19, 14, "bold")      # as large as the whole word fits beside the knob

static func bar(value: float, color: Color, height: int = 8) -> ProgressBar:
    var p := ProgressBar.new()
    p.min_value = 0.0
    p.max_value = 1.0
    p.value = clampf(value, 0.0, 1.0)
    p.show_percentage = false
    p.custom_minimum_size = Vector2(40, height)
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    p.add_theme_stylebox_override("background", box(Color("0d0e0f"), 2, 0))
    p.add_theme_stylebox_override("fill", box(color, 2, 0))
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return p

# A slider a thumb can hold: a dark groove, filled up to a round yellow knob.
static func slider(least: float, most: float, step: float, says: String) -> HSlider:
    var s := HSlider.new()
    s.min_value = least
    s.max_value = most
    s.step = step
    s.accessibility_name = says
    s.focus_mode = Control.FOCUS_NONE
    s.custom_minimum_size = Vector2(120, 48)
    s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var groove := box(Color("0d0e0f"), 5, 0, LINE)
    groove.content_margin_top = 5
    groove.content_margin_bottom = 5
    s.add_theme_stylebox_override("slider", groove)
    for id in ["grabber_area", "grabber_area_highlight"]: s.add_theme_stylebox_override(id, box(ACC.darkened(0.25), 5, 0))
    var knob := GradientTexture2D.new()
    knob.width = 30
    knob.height = 30
    knob.fill = GradientTexture2D.FILL_RADIAL
    knob.fill_from = Vector2(0.5, 0.5)
    knob.fill_to = Vector2(0.5, 0.0)
    var g := Gradient.new()
    g.offsets = PackedFloat32Array([0.0, 0.76, 0.82, 0.93, 1.0])
    g.colors = PackedColorArray([ACC, ACC, Color("2a2008"), Color("2a2008"), Color(0.16, 0.13, 0.03, 0.0)])
    knob.gradient = g
    for id in ["grabber", "grabber_highlight", "grabber_disabled"]: s.add_theme_icon_override(id, knob)
    return s

# ---------- small drawn signs. at = top left, s = size of the square they fill
static func icon(c, id: String, at: Vector2, s: float, color: Color) -> void:      # c: the Control that is being drawn, or a HudPen
    var k := s / 16.0
    match id:
        "pump":      # body with a window, foot, hose and nozzle
            var w := maxf(1.2, 1.5 * k)
            c.draw_rect(Rect2(at + Vector2(1.6, 2) * k, Vector2(7.6, 12) * k), color, false, w)
            c.draw_rect(Rect2(at + Vector2(2.6, 3.6) * k, Vector2(5.6, 3.4) * k), color)
            c.draw_line(at + Vector2(0.6, 14.4) * k, at + Vector2(10.2, 14.4) * k, color, w)
            var hose := PackedVector2Array()
            for p in [[9.2, 8.4], [11.2, 8.4], [11.2, 11.8], [12.3, 12.8], [13.6, 11.8], [13.6, 5.6], [11.4, 3.2]]: hose.append(at + Vector2(p[0], p[1]) * k)
            c.draw_polyline(hose, color, w * 0.85, true)
        "check":
            c.draw_polyline(PackedVector2Array([at + Vector2(2, 8.6) * k, at + Vector2(6.4, 13) * k, at + Vector2(14.4, 3) * k]), color, 3.0 * k, true)
        "cross":
            c.draw_line(at + Vector2(3, 3) * k, at + Vector2(13, 13) * k, color, 3.2 * k, true)
            c.draw_line(at + Vector2(13, 3) * k, at + Vector2(3, 13) * k, color, 3.2 * k, true)
        "skull":      # how dangerous a region is
            c.draw_circle(at + Vector2(8, 6.6) * k, 5.8 * k, color, true, -1.0, true)
            c.draw_rect(Rect2(at + Vector2(4.6, 9.4) * k, Vector2(6.8, 4.8) * k), color)
            var hole := Color("1b1512") if color.get_luminance() > 0.3 else Color("d8d2c2")
            for x in [5.5, 10.5]: c.draw_circle(at + Vector2(x, 7.0) * k, 1.75 * k, hole, true, -1.0, true)
            for x in [6.6, 9.4]: c.draw_line(at + Vector2(x, 11.4) * k, at + Vector2(x, 14.4) * k, hole, 0.9 * k)
        "ring":
            c.draw_arc(at + Vector2(8, 8) * k, 5.6 * k, 0, TAU, 24, color, 2.4 * k, true)
            c.draw_circle(at + Vector2(8, 8) * k, 2.2 * k, color)
        "lock":
            c.draw_arc(at + Vector2(8, 6.5) * k, 3.4 * k, PI, TAU, 14, color, 1.8 * k, true)
            c.draw_rect(Rect2(at + Vector2(3, 7) * k, Vector2(10, 7.4) * k), color)
        "play":      # watch something
            c.draw_rect(Rect2(at + Vector2(0.8, 2.6) * k, Vector2(14.4, 10.8) * k), color, false, 1.7 * k)
            c.draw_colored_polygon(PackedVector2Array([at + Vector2(6, 5.2) * k, at + Vector2(11.4, 8) * k, at + Vector2(6, 10.8) * k]), color)
        "trailer":      # what goes on the hitch, in the trunk and on the back seat
            c.draw_rect(Rect2(at + Vector2(0.6, 3.4) * k, Vector2(11.6, 7.2) * k), color)
            c.draw_line(at + Vector2(12, 10) * k, at + Vector2(15.8, 10) * k, color, 1.6 * k)
            c.draw_circle(at + Vector2(6.4, 12) * k, 2.6 * k, color, true, -1.0, true)
        "trunk":
            c.draw_rect(Rect2(at + Vector2(1.6, 2.8) * k, Vector2(12.8, 11) * k), color, false, 1.9 * k)
            c.draw_line(at + Vector2(2, 3.2) * k, at + Vector2(14, 13.4) * k, color, 1.7 * k, true)
            c.draw_line(at + Vector2(14, 3.2) * k, at + Vector2(2, 13.4) * k, color, 1.7 * k, true)
        "seat":
            c.draw_circle(at + Vector2(8, 4.6) * k, 3.2 * k, color, true, -1.0, true)
            c.draw_colored_polygon(PackedVector2Array([at + Vector2(2, 15) * k, at + Vector2(2.6, 11) * k, at + Vector2(5, 8.8) * k, at + Vector2(11, 8.8) * k, at + Vector2(13.4, 11) * k, at + Vector2(14, 15) * k]), color)
        "star":
            var pts := PackedVector2Array()
            for i in range(10):
                pts.append(at + (Vector2(8, 8.4) + Vector2.UP.rotated(TAU * i / 10.0) * (7.2 if i % 2 == 0 else 3.0)) * k)
            c.draw_colored_polygon(pts, color)
        "gear":
            for i in range(8):
                var d := Vector2.UP.rotated(TAU * i / 8.0)
                c.draw_line(at + (Vector2(8, 8) + d * 4.0) * k, at + (Vector2(8, 8) + d * 7.2) * k, color, 2.6 * k)
            c.draw_arc(at + Vector2(8, 8) * k, 4.0 * k, 0, TAU, 24, color, 2.6 * k, true)
        _:
            if UiIcons.has(id): return UiIcons.draw(c, id, at, s, color)
            for ring in ICONS[id]:
                var pts := PackedVector2Array()
                for i in range(0, ring.size(), 2): pts.append(at + Vector2(ring[i], ring[i + 1]) * k)
                c.draw_colored_polygon(pts, color)

static func icon_box(id: String, s: float, color: Color) -> Control:
    var c := space(s, s)
    c.draw.connect(func(): icon(c, id, (c.size - Vector2(s, s)) / 2.0, s, color))
    return c

# ---------- words
static func money(n: float) -> String:
    var v := int(round(absf(n)))
    var s := str(v)
    var out := ""
    while s.length() > 3:
        out = "," + s.substr(s.length() - 3) + out
        s = s.substr(0, s.length() - 3)
    return ("-$" if n < 0 and v > 0 else "$") + s + out

static func miles(n: float) -> String: return money(n).trim_prefix("$")

static func count(n: int, one: String, many := "") -> String:
    return "%d %s" % [n, one if n == 1 else (many if many != "" else one + "s")]

static func day(d: float) -> String:      # days run in halves: a whole number is a morning
    return "Day %d" % int(d) if is_equal_approx(d, floorf(d)) else "Day %d, evening" % int(d)

static func gauge_color(share: float) -> Color:
    return Color("d8412a") if share < float(Game.CFG.service_low) else Color("e9ae1e")      # red from the line where Service calls it low

# ---------- the phone's notch and home bar
# How much of the top and bottom of the screen to keep clear, in layout units. A Mac or PC window has neither.
static var pretend_edges := Vector2(-1, -1)      # for the trip test: top and bottom as on a phone
static func safe_edges(c: Control) -> Vector2:
    if pretend_edges.x >= 0.0: return pretend_edges
    for a in OS.get_cmdline_user_args():      # testing:  -- --notch=59,34
        if a.begins_with("--notch="):
            var v := a.trim_prefix("--notch=").split_floats(",")
            return Vector2(v[0], v[1])
    if not OS.has_feature("mobile"):
        return Vector2.ZERO
    var win := DisplayServer.window_get_size()
    var safe := DisplayServer.get_display_safe_area()
    if win.y <= 0 or safe.size.y <= 0:
        return Vector2.ZERO
    var k: float = c.get_viewport_rect().size.y / float(win.y)      # screen pixels to layout units
    return Vector2(maxf(0.0, float(safe.position.y)), maxf(0.0, float(win.y - safe.end.y))) * k

# Keeps a full-screen layout clear of both. Call it on a control that fills the screen, after it has been added to the scene.
static func fit_safe_area(c: Control) -> void:
    var e := safe_edges(c)
    c.offset_top = e.x
    c.offset_bottom = -e.y
