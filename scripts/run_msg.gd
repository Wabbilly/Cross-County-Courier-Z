class_name RunMsg
extends Control
# What the run says, in a few words (note N45): up to three lines without a box, the newest at the bottom and the brightest, older ones pushed up above it,
# smaller and dimmer. Each has its own time and then fades. The same thing said again counts up ("x3") instead of taking a second line. A danger has its own
# colour and sign, stays a moment longer, and is never pushed out by anything that is not one.
# Where: in the sky, under the gauges and whatever bar is up; from the cameras that have no sky to spare, low between the car and the wheel (CFG.messages.views).
# A first-time hint stands right under the gauges, above the messages (scripts/run_hints.gd). Everything here goes by seconds, never by frames.
# run._say() is the way in; the sign and the colour come from the words (LOOK), so nobody who says something has to know about them.
# Numbers: CFG.messages (scripts/messages_cfg.gd).

const TONE := {"danger": Color("f0b41c"), "warn": Color("f0b41c"), "good": Color("7fd08a"), "info": Color("efe5cb")}
# The first entry whose word is in the message wins: [word, sign, tone].
const LOOK := [
    ["VIEW: ", "eye", "info"], ["RADIO: ", "note", "info"], ["RADIO OFF", "note", "info"], ["HOLDS ", "gate", "danger"], ["LAST EXIT", "exit", "warn"], ["IS OPEN", "gate", "good"], ["+$", "coin", "good"], ["-$", "coin", "info"], ["PAINT", "star", "good"], ["DEPOT", "exit", "good"],
    ["OUT OF GAS", "pump", "danger"], ["LOW FUEL", "pump", "danger"], ["LOW GAS", "pump", "danger"], ["TOO LITTLE GAS", "pump", "danger"], ["TANK FULL", "pump", "good"], ["GAS +", "pump", "good"],
    ["PACK AHEAD", "warn", "danger"], ["ROCKET +", "rocket", "good"], ["NO ROCKETS", "rocket", "info"], ["OUT OF AMMO", "shell", "danger"], ["AMMO +", "shell", "good"], ["NITROUS", "bolt", "info"], ["TOW TRUCK", "tow", "info"], ["TURNING BACK", "exit", "info"],
    ["NO MORE", "check", "good"], ["GONE", "check", "good"], ["TIRE FIXED", "check", "good"], ["FELL OFF", "check", "good"], ["HE MISSED", "check", "good"], ["BLOWN OPEN", "check", "good"], ["ARMOR IS COMING OFF", "check", "good"],
    ["OUTLASTED", "check", "good"], ["OUTRAN", "check", "good"], ["HELD OFF", "check", "good"], ["BROKE OFF", "check", "good"], ["GAVE UP", "check", "good"],
    ["YOU WON", "flag", "good"], ["YOU LOST", "flag", "info"], ["GO!", "flag", "good"], ["FLOOR IT", "flag", "good"], ["ROADSTER", "flag", "info"],
    ["SWERVE HARD", "hand", "danger"], ["ON THE TRAILER", "trailer", "danger"], ["ROADBLOCK", "barrier", "danger"], ["MINE", "mine", "danger"],
    ["SHOOT", "aim", "warn"], ["GET BEHIND", "aim", "warn"], ["RAMMER", "truck", "danger"], ["TRUCK", "truck", "danger"], ["TECHNICAL", "truck", "danger"], ["BUGGY", "truck", "danger"], ["RAIDER VAN", "truck", "danger"], ["THE VAN", "truck", "danger"], ["VAN COMING", "truck", "danger"], ["RAIDER BOAT", "truck", "danger"], ["THE BOAT", "truck", "danger"], ["BOAT COMING", "truck", "danger"], ["FLATBED", "truck", "danger"], ["HAULER", "truck", "danger"], ["TRAILER", "truck", "danger"],
    ["BIKE", "bike", "danger"], ["RIDER", "bike", "danger"], ["TORN OFF", "spanner", "info"], ["LOST", "cross", "danger"], ["%", "trunk", "warn"]]

var run: Node
var C: Dictionary = Game.CFG.messages
var lines: Array = []        # oldest first: {text, tone, icon, left, age, n, live, up (rows above the newest, sliding), big (1 = the newest)}
var foot := -1.0             # where the newest line stands, sliding
var mid := 0.0
var wide := 300.0
var signs := {}              # [sign, size, colour] -> its mesh

# What is up, newest first: for the tests and the phone test's log.
var text: String:
    get: return " / ".join(_reversed().map(func(m): return m.text))

func _reversed() -> Array:
    var out := lines.filter(func(m): return m.left > 0.0)
    out.reverse()
    return out

func setup(r: Node) -> void:
    run = r
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

# secs: how long it is worth saying. A danger that goes on (said again every frame with a short time) stays as long as it is said.
func say(says: String, secs: float) -> void:
    if says == "": return clear()
    for part in says.split("\n", false): _add(part.trim_prefix("VIEW: ").trim_prefix("RADIO: "), secs, look(part))

func _add(says: String, secs: float, it: Dictionary) -> void:
    var goes_on: bool = secs <= float(C.goes_on)
    var stay := secs
    if goes_on: stay = float(C.goes_on)
    elif secs >= float(C.quick): stay = maxf(secs, float(C.stay)) + (float(C.danger_more) if urgent(it) else 0.0)      # (a count like 3, 2, 1 keeps its own time)
    for m in lines:
        if m.text != says: continue
        if goes_on and m.live and m.left > 0.0:      # still going on: it keeps its place
            m.left = stay
            return
        if m.left <= 0.0 and goes_on: break
        if not goes_on: m.n = int(m.n) + 1
        m.left = stay
        m.live = goes_on
        m.age = 0.0
        if m != lines[-1]:      # said again: it is the newest now
            lines.erase(m)
            m.up = _next_up()
            lines.append(m)
        return
    if it.icon in C.only_one: lines = lines.filter(func(m): return m.icon != it.icon)
    if says.contains("%"):      # a new count of the same thing ("MEDICINE CRATE 50%" after 75%) takes the place of the old
        lines = lines.filter(func(m): return _bare(m.text) != _bare(says))
    if secs < float(C.quick) and not goes_on:      # the next number of a count takes the place of the last
        lines = lines.filter(func(m): return not (m.get("quick", false)))
    lines.append({"text": says, "tone": it.tone, "icon": it.icon, "left": stay, "age": 0.0, "n": 1, "live": goes_on, "quick": secs < float(C.quick) and not goes_on, "up": _next_up(), "big": 1.0})
    _make_room()

# A new line comes in from below and moves up with the others, so no two ever lie on each other.
func _next_up() -> float: return 0.0 if lines.is_empty() else minf(0.0, float(lines[-1].up)) - 1.0

func _bare(says: String) -> String:
    for d in "0123456789": says = says.replace(d, "")
    return says

# Never more than there is room for: the oldest goes, but a danger only for another danger.
func _make_room() -> void:
    var most := room()
    while lines.size() > most:
        var out := -1
        for i in range(lines.size()):
            if lines[i].left <= 0.0:
                out = i
                break
        if out < 0:
            for i in range(lines.size()):
                if not urgent(lines[i]):
                    out = i
                    break
        lines.remove_at(maxi(out, 0))

func clear() -> void: lines.clear()

static func urgent(m: Dictionary) -> bool: return m.tone in ["danger", "warn"]
static func _signed(m: Dictionary) -> bool: return urgent(m) or m.icon == "note"      # shown with its sign: every danger, and what the radio plays

# The sign and the tone of a message: {icon, tone}.
static func look(says: String) -> Dictionary:
    if says.is_valid_int(): return {"icon": "", "tone": "info"}      # (a count)
    for l in LOOK:
        if says.contains(l[0]): return {"icon": l[1], "tone": l[2]}
    return {"icon": "warn", "tone": "danger"}

# The signs of every danger that is up: what the player is being warned about right now.
func dangers() -> Array:
    var out := []
    for m in lines:
        if urgent(m) and m.left > 0.0 and not out.has(m.icon): out.append(m.icon)
    return out

func tick(dt: float) -> void:
    run.hud.race.visible = run.hud.race.text != ""      # (an empty line would keep the bars from moving up)
    for m in lines:
        m.left -= dt
        m.age += dt
    lines = lines.filter(func(m): return m.left > -float(C.fade))
    _make_room()
    var k := 1.0 - exp(-dt / float(C.slide))
    for i in range(lines.size()):
        var up := float(lines.size() - 1 - i)
        lines[i].up = lerpf(lines[i].up, up, k)
        lines[i].big = lerpf(lines[i].big, 1.0 if up == 0.0 else 0.0, k)
    var to := goal()
    var fresh: bool = foot < 0.0 or lines.is_empty() or absf(to.y - foot) > float(C.row) * 3.0
    foot = to.y if fresh else lerpf(foot, to.y, k)
    mid = to.x if fresh else lerpf(mid, to.x, k)
    visible = not lines.is_empty()
    if visible: queue_redraw()

# ---------- where
func _over_wheel(up: float) -> float: return run.hud_ctl._c_wheel().y - 77.0 - up      # (77 = half of the wheel)

func under_bars() -> float:      # below the gauges, the bars and a race offer
    var hud: RunHud = run.hud_ctl
    var y: float = hud.top_origin().y + 50.0 + hud.top_height()
    for c in run.hud.mid.get_children():
        if c == run.hud.event_slot:
            if c.get_child_count() > 0 and c.visible: y = maxf(y, c.get_global_rect().end.y)
            break
        if c.visible and c.get_index() > 0 and c.size.y > 2.0: y = maxf(y, c.get_global_rect().end.y)
    return y + float(C.under)

# [foot of the newest line, how many lines]. In the sky if two lines fit there (not from every camera, and not under a race offer), else low over the wheel.
func place() -> Array:
    var v: Dictionary = C.views["gun" if run.view > 0.5 else String(Game.cams()[run.cam_view].name)]
    var row := float(C.row)
    if v.has("low") and run.hud.has("mid"):
        var top: float = under_bars() + run.hud.hints.room()
        var rows := mini(int((size.y * float(v.low) - top) / row + float(C.squeeze)), int(C.most))
        if rows >= 2: return [top + row * rows, rows]      # (always at the same line, so nothing jumps when another one comes)
    return [_over_wheel(float(C.over_wheel)), int(C.most)]

func room() -> int: return int(place()[1])

func goal() -> Vector2:
    var y := float(place()[0])
    var x := size.x * 0.5
    wide = size.x - float(C.side) * 2.0
    if run.guide.on: wide = minf(wide, 2.0 * (run.guide.skip_rect().position.x - 6.0 - size.x * 0.5))      # (clear of Skip)
    var card = run.exits.card if run.exits else null
    if card and card.is_visible_in_tree() and card.box().end.y > y - float(C.row) * int(C.most) and card.box().position.y < y and card.box().end.x > 0.0:      # beside the exit's card
        var from: float = maxf(float(C.side), card.box().end.x + 8.0)
        x = (from + size.x - float(C.side)) * 0.5
        wide = size.x - float(C.side) - from
    return Vector2(x, y)

# What they cover, for the tests.
func area() -> Rect2:
    var out := Rect2()
    for m in lines:
        var r := _spot(m)
        out = r if out.size == Vector2.ZERO else out.merge(r)
    return out

func _says(m: Dictionary) -> String: return m.text if int(m.n) < 2 else "%s  x%d" % [m.text, m.n]
func _px(m: Dictionary) -> int:
    var px := roundi(lerpf(float(C.size[1]), float(C.size[0]), m.big))
    return UI.fit_size(_says(m), wide - (float(px) + 6.0 if _signed(m) else 0.0), px, int(C.size[2]), "heavy")

func _spot(m: Dictionary) -> Rect2:
    var px := _px(m)
    var w := UI.text_width(_says(m), px, "heavy") + (px + 6.0 if _signed(m) else 0.0)
    var row := float(C.row)
    return Rect2(mid - w / 2.0, foot - row * (float(m.up) + 1.0), w, row)

# A sign in one size and colour, made once and kept (scripts/hud_pen.gd): drawn anew in every picture a truck and its shadow were 24 draw calls.
func _sign(id: String, px: int, col: Color) -> ArrayMesh:
    var key := [id, px, col]
    if not signs.has(key):
        if signs.size() > 150: signs.clear()
        var p := HudPen.new()
        UI.icon(p, id, Vector2.ZERO, px, col)
        signs[key] = p.done()
    return signs[key]

func _draw() -> void:
    var f := UI.font("heavy")
    for m in lines:
        var a := clampf(1.0 + float(m.left) / float(C.fade), 0.0, 1.0) * minf(1.0, float(m.age) / float(C.come) + (1.0 if int(m.n) > 1 or m.live else 0.0))
        a *= lerpf(float(C.dim), 1.0, m.big)
        var r := _spot(m)
        var px := _px(m)
        var base := Vector2(r.position.x, r.end.y - 5.0)
        var ink := Color(TONE[m.tone], a)
        var edge := Color(0.02, 0.02, 0.02, 0.85 * a * a)
        if _signed(m):
            var at := base + Vector2(0, -px * 0.86)
            draw_mesh(_sign(m.icon, px, Color.BLACK), null, Transform2D(0.0, at + Vector2(1.2, 1.4)), Color(1, 1, 1, 0.75 * a))
            draw_mesh(_sign(m.icon, px, TONE[m.tone]), null, Transform2D(0.0, at), Color(1, 1, 1, a))
            base.x += px + 6.0
        draw_string_outline(f, base, _says(m), HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(C.edge), edge)
        draw_string(f, base, _says(m), HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
