class_name Hints
extends RefCounted
# First-time hints (note N37): one short line with a sign the first time something comes up, then never again. Which ones a player has seen is
# state.hints in the save, a list of ids; Settings can switch them off (settings.hints) or show them all again.

static func all() -> Array: return Game.CFG.hints.road + Game.CFG.hints.menu

static func def(id: String) -> Dictionary:
    for h in all():
        if h.id == id: return h
    return {}

static func on() -> bool: return bool(Game.state.settings.get("hints", true))
static func seen(id: String) -> bool: return Game.state.hints.has(id)
static func due(id: String) -> bool: return not seen(id) and (on() or bool(def(id).get("always", false)))

static func mark(id: String) -> void:
    if not seen(id): Game.state.hints.append(id)

static func again() -> void:      # Settings: show them again
    Game.state.hints = []
    Game.state.settings.hints = true
    Game.save_game()

static func text(h: Dictionary) -> String:
    match String(h.id):
        "late": return h.text % int(round(float(Game.CFG.late_fee_per_day) * 100.0))
        "damaged": return h.text % int(Game.CFG.cargo.full_pay)
    return h.keys if h.has("keys") and not SettingsSheet.phone() else h.text

# A save from before the hints: what it knows already by the miles behind it, so nobody is told how to steer on his hundredth run.
static func known(miles: float) -> Array:
    return all().filter(func(h): return int(h.miles) >= 0 and miles >= float(h.miles)).map(func(h): return h.id)

# ---------- in the menus: the first of these that is due, as a line on top of the drawer. It counts as seen at once, but stays up as long as the
# same page does (host keeps "page" and which one it shows). candidates = ids in order of need.
static func strip(host: Dictionary, page: String, candidates: Array, sheet: VBoxContainer) -> void:
    if Guide.up(): return      # the guided start speaks: never both at once
    if host.get("page", "") != page:
        host.page = page
        host.id = ""
    if host.id == "":
        for id in candidates:
            if due(id):
                host.id = id
                mark(id)
                Game.save_game()
                break
    if host.id == "" or not (on() or bool(def(host.id).get("always", false))): return
    var line := Line.new(def(host.id))
    line.custom_minimum_size = Vector2(0, Line.TALL)
    sheet.add_child(line)
    sheet.move_child(line, 0)

# The line itself, the same on the road and in the menus: dark letters on a card the colour of paper, a sign in front.
class Line extends Control:
    const TALL := 28.0
    var fs := 18               # letters and height; on the road both are bigger (scripts/run_hints.gd)
    var tall := TALL
    var h: Dictionary
    var says := ""
    func _init(hint: Dictionary) -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        put(hint)
    func put(hint: Dictionary) -> void:
        h = hint
        says = Hints.text(h) if not h.is_empty() else ""
        accessibility_name = says
        queue_redraw()
    func px() -> int: return UI.fit_size(says, size.x - 64.0, fs, 13, "bold")
    func face() -> Rect2:      # the card, in the middle of its row
        var w := UI.text_width(says, px(), "bold") + tall + 18.0
        return Rect2((size.x - w) / 2.0, 0, w, tall)
    func _draw() -> void:
        if says == "": return
        var r := face()
        var ic := tall - 10.0
        draw_style_box(UI.box(Color(0, 0, 0, 0.4), 5, 0), Rect2(r.position + Vector2(1, 2), r.size))
        draw_style_box(UI.box(UI.INK, 5, 0), r)
        UI.icon(self, h.icon, r.position + Vector2(10, 5), ic, UI.DARK)
        draw_string(UI.font("bold"), r.position + Vector2(ic + 17.0, tall * 0.5 + px() * 0.34), says, HORIZONTAL_ALIGNMENT_LEFT, -1, px(), UI.DARK)
