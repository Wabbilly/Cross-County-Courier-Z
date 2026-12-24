class_name MapJobs
extends RefCounted
# The jobs on the map. Every drop on this depot's board has a ticket by its town with what it pays, in the paint of its spot on the car: white paper
# for a job you can take, black with a check for a load on board (note N31). Tapping one shows the way there, the job and Accept.
# "Fill the car" (note N33) shows its picks here too, before anything is loaded: the round trip, each load, and one button for all of them.

const H := 25.0                  # height of a ticket
const PAD := 11.0                # a finger may miss it by this much

var map: Control                 # map_screen.gd
var tickets := []                # [{town, on, jobs, at = from the town's dot to its middle, size}], placed with the names
var at_town := []                # the open jobs of the depot the drawer is about
var focus := {}                  # the one of them being looked at
var picks := []                  # what "Fill the car" found
var out := {}                    # id -> true: left out again

func _init(m: Control) -> void: map = m

static func open_jobs(town: String) -> Array:      # the ones you can take first, then by pay
    var got: Array = Game.state.board.filter(func(j): return j.dest == town)
    got.sort_custom(func(a, b):
        var x := Depot.can_take(a)
        return x if x != Depot.can_take(b) else float(a.pay) > float(b.pay))
    return got

func taking() -> Array: return picks.filter(func(j): return not out.has(int(j.id)))      # the picks still in

func coming() -> Array: return taking() if not picks.is_empty() else ([focus] if not focus.is_empty() and Depot.can_take(focus) else [])      # on board as soon as you say so

# ---------- tickets
func place(taken: Array, lines: Array, open: Rect2, off: Vector2) -> void:
    tickets = []
    var zoom: float = map.zoom
    var by := {}
    for j in (picks if not picks.is_empty() else Game.state.board) + Game.state.cargo:
        var on: bool = Game.state.cargo.has(j)
        var key := "%s %s" % [j.dest, on]
        if j.dest == map.sel: continue      # the drawer is about that one
        if not by.has(key): by[key] = {"town": String(j.dest), "on": on, "jobs": []}
        by[key].jobs.append(j)
    for t in by.values():
        t.jobs.sort_custom(func(a, b): return float(a.pay) > float(b.pay))
        t.far = not t.on and not t.jobs.any(func(j): return Game.job_reach(j).ok)
        t.gone = not picks.is_empty() and not t.on and t.jobs.all(func(j): return out.has(int(j.id)))
        t.text = UI.money(Early.owed(t.jobs[0])) + (" +%d" % (t.jobs.size() - 1) if t.jobs.size() > 1 else "")
        var slots := []
        for j in t.jobs:
            if not slots.has(j.slot): slots.append(j.slot)
        t.slots = slots
        t.size = Vector2(slots.size() * 19.0 + UI.text_width(t.text, 17, "heavy") + (25.0 if t.on else 10.0), H)
    var order: Array = by.values()
    order.sort_custom(func(a, b): return (a.on and not b.on) if a.on != b.on else float(a.jobs[0].pay) > float(b.jobs[0].pay))
    for t in order:
        var p: Vector2 = map._town_pos(t.town) * zoom
        var s: Vector2 = t.size
        var x := s.x / 2.0
        var best := Vector2.INF
        for pass_ in range(3):      # off the route and in view; then in view; then anywhere free
            if best != Vector2.INF: break
            for d in [Vector2(0, -27), Vector2(0, 27), Vector2(x + 15, 0), Vector2(-x - 15, 0), Vector2(x + 8, -20), Vector2(-x - 8, -20), Vector2(x + 8, 20), Vector2(-x - 8, 20), Vector2(0, -54), Vector2(0, 54), Vector2(x + 15, -30), Vector2(-x - 15, 30)]:
                var r := Rect2(p + d - s / 2.0, s).grow(2.0)
                if taken.any(func(q): return q.intersects(r)): continue
                if pass_ < 2 and open.has_point(p + off) and not open.encloses(Rect2(r.position + off, r.size)): continue
                if pass_ == 0 and lines.any(func(l): return map._cuts(l[0], l[1], r)): continue
                best = d
                break
        if best == Vector2.INF: best = Vector2(0, -27)
        t.at = best
        taken.append(Rect2(p + best - s / 2.0, s).grow(2.0))
        tickets.append(t)

func draw(ink: Control) -> void:
    for t in tickets:
        var p: Vector2 = map._to_screen(map._town_pos(t.town))
        var r := Rect2(p + t.at - t.size / 2.0, t.size)
        if hidden(r): continue
        var soft: float = 0.5 if t.far or t.gone else 1.0
        ink.draw_line(p, r.get_center(), Color(map.PEN, 0.8 * soft), 2.0, true)
        if not map.drops.has(t.town) and not map.chain.has(t.town):
            ink.draw_circle(p, 6.5, Color(map.PEN, soft), true, -1.0, true)
            ink.draw_circle(p, 4.6, UI.SLOT[t.slots[0]], true, -1.0, true)
        ink.draw_rect(Rect2(r.position + Vector2(1, 2.5), r.size), Color(0.2, 0.12, 0.04, 0.35 * soft))
        ink.draw_rect(r, map.PEN if t.on else Color(1.0, 0.98, 0.94, 1.0) if soft == 1.0 else Color(0.86, 0.82, 0.74, 0.9))
        for i in range(t.slots.size()):
            var q := Rect2(r.position + Vector2(i * 19.0, 0), Vector2(19, H))
            ink.draw_rect(q, Color(UI.SLOT[t.slots[i]], 1.0 if soft == 1.0 else 0.55))
            UI.icon(ink, t.slots[i], q.position + Vector2(3, 6), 13, UI.INK)
        var x: float = r.position.x + t.slots.size() * 19.0 + 4.0
        if t.on:
            UI.icon(ink, "check", Vector2(x, r.position.y + 6), 13, UI.GOOD)
            x += 16.0
        ink.draw_string(UI.font("heavy"), Vector2(x, r.position.y + 18.5), t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.INK if t.on else Color(UI.DARK, 1.0 if soft == 1.0 else 0.7))
        ink.draw_rect(r, map.PEN, false, 1.4)

func hidden(r: Rect2) -> bool:      # under a card, or cut off by the side
    return (map.card.visible and Rect2(map.card.position, map.card.size).intersects(r)) or (map.legend.visible and Rect2(map.legend.position, map.legend.size).intersects(r)) or r.position.x < 2.0 or r.end.x > map.size.x - 2.0

func tapped(at: Vector2) -> String:      # the town whose ticket is under the finger, or ""
    var best := ""
    var near := INF
    for t in tickets:
        var r := Rect2(map._to_screen(map._town_pos(t.town)) + t.at - t.size / 2.0, t.size)
        if hidden(r) or not r.grow(PAD).has_point(at): continue
        if r.get_center().distance_to(at) < near:
            near = r.get_center().distance_to(at)
            best = t.town
    return best

# ---------- one depot's jobs in the drawer
func look_at(town: String) -> void:
    at_town = open_jobs(town) if town != "" else []
    focus = at_town[0] if not at_town.is_empty() else {}

func sheet() -> void:      # the jobs side by side, and taking the lit one
    var sheet_: VBoxContainer = map.sheet
    var full := minf(map.frame.size.x, UI.WIDE) - 32.0
    var w := full if at_town.size() == 1 else floorf(full * (0.5 if at_town.size() == 2 else 0.46)) - 4.0
    var strip := UI.space(at_town.size() * (w + 8.0) - 8.0, 60)
    for i in range(at_town.size()):
        var j: Dictionary = at_town[i]
        var b := _plate(j, w, j == focus and at_town.size() > 1)
        b.position = Vector2(i * (w + 8.0), 0)
        b.pressed.connect(func():
            focus = j
            map.replan())
        strip.add_child(b)
    if at_town.size() > 2:
        var s := ScrollContainer.new()
        s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
        s.custom_minimum_size.y = 60
        s.add_child(strip)
        sheet_.add_child(s)
        (func(): s.scroll_horizontal = int(maxf(0.0, at_town.find(focus) * (w + 8.0) - 40.0))).call_deferred()
    else: sheet_.add_child(strip)

func accept_button() -> void:
    map._go("Accept, %s" % UI.money(focus.pay), "%s, %s" % [String(Game.SLOT_NAME[focus.slot]).to_lower(), Depot.reach_line(focus, false)[0]], func():
        if Game.take_job(int(focus.id)): Sfx.play("load", 0.04)
        map.reload(String(focus.dest)))

static func why_not(j: Dictionary) -> String:      # why it cannot be taken, or ""
    if Game.slot_job(j.slot) != null: return "%s full" % String(Game.SLOT_NAME[j.slot]).to_lower()
    return "" if Game.job_reach(j).ok else "too far"

func _plate(j: Dictionary, w: float, lit: bool) -> Button:      # spot, load, day, pay
    var b := UI.skin_button("plate", "%s, %s, %s, %s" % [j.name, Game.SLOT_NAME[j.slot].to_lower(), UI.money(j.pay), "by " + UI.day(float(j.due)) if why_not(j) == "" else why_not(j)])
    b.mouse_filter = Control.MOUSE_FILTER_PASS
    b.size = Vector2(w, 60)
    b.custom_minimum_size = b.size
    var no := why_not(j)
    var gone := no != ""
    for st in ["normal", "hover", "pressed"]: b.get_theme_stylebox(st).edge = Vector4(18, 18, 18, 18)
    b.draw.connect(func():
        b.draw_rect(Rect2(3, 3, 32, 54), Color(UI.SLOT[j.slot], 0.45 if gone else 1.0))
        UI.icon(b, j.slot, Vector2(9, 20), 20, UI.INK)
        var ink := Color(UI.DARK, 0.5) if gone else UI.DARK
        var pay := UI.money(j.pay)
        var pw := UI.text_width(pay, 22, "heavy")
        var room := w - 35.0 - 18.0
        var tag := "fragile" if j.fragile else ("passenger" if j.person == "helpless" else ("shoots left" if j.person == "armed" else ""))
        var name_ := String(j.name)
        b.draw_string(UI.font("bold"), Vector2(43, 25), name_, HORIZONTAL_ALIGNMENT_LEFT, room - pw - 8.0 if w > 250.0 else room, UI.fit_size(name_, room - pw - 8.0 if w > 250.0 else room, 20, 13, "bold"), ink)
        var by := "by " + UI.day(float(j.due)) + (", " + tag if tag != "" and w > 250.0 else "")
        b.draw_string(UI.font("body" if no == "" else "bold"), Vector2(43, 47), by if no == "" else no, HORIZONTAL_ALIGNMENT_LEFT, -1, 17 if w > 250.0 else 15, ink if no == "" else UI.DARK_BAD)
        b.draw_string(UI.font("heavy"), Vector2(w - pw - 12.0, 36 if w > 250.0 else 48), pay, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
        if lit: b.draw_rect(Rect2(1, 1, w - 2, 58), UI.ACC, false, 4.0))
    return b

# ---------- fill the car: the picks, before anything is loaded
func offer() -> void:
    picks = Depot.best_fill()
    out = {}

func offer_sheet() -> void:
    var sheet_: VBoxContainer = map.sheet
    var pay := 0.0
    for j in taking(): pay += float(j.pay)
    var row := UI.hbox(8)
    row.add_child(UI.middle(UI.grow(UI.shaded(UI.line("%s, %s" % [UI.count(taking().size(), "load"), UI.money(pay)], 23, UI.INK, "bold")))))
    if not map.plan.is_empty():
        var says := "%s miles, %s" % [UI.miles(map.plan.marks[-1].total), UI.day(float(map.plan.marks[-1].day)).get_slice(",", 0).to_lower()]
        var l := UI.shaded(UI.line(says, 18, UI.GOOD, "bold", HORIZONTAL_ALIGNMENT_RIGHT))
        l.custom_minimum_size.x = UI.text_width(says, 18, "bold") + 4.0
        row.add_child(UI.middle(l))
    var shut := UI.skin_button("spot", "Load none of them")
    shut.draw.connect(func(): UI.icon(shut, "cross", Vector2(14, 14), 16, UI.INK))
    shut.pressed.connect(func(): map.get_parent().go("garage", {"tab": "jobs"}))
    row.add_child(shut)
    sheet_.add_child(row)
    var w := minf(map.frame.size.x, UI.WIDE) - 32.0
    for j in picks:
        var gone: bool = out.has(int(j.id))
        var b := UI.skin_button("plate", "%s %s to %s, %s" % ["Take" if gone else "Leave out", j.name, Game.towns[j.dest].name, UI.money(j.pay)])
        b.custom_minimum_size = Vector2(0, 54)
        for st in ["normal", "hover", "pressed"]: b.get_theme_stylebox(st).edge = Vector4(18, 18, 18, 18)
        b.draw.connect(func():
            b.draw_rect(Rect2(3, 3, 32, 48), Color(UI.SLOT[j.slot], 0.45 if gone else 1.0))
            UI.icon(b, j.slot, Vector2(9, 17), 20, UI.INK)
            var ink := Color(UI.DARK, 0.5) if gone else UI.DARK
            var cost := UI.money(j.pay)
            var pw := UI.text_width(cost, 22, "heavy")
            var c := Vector2(w - 24.0, 27)
            b.draw_string(UI.font("heavy"), Vector2(w - pw - 46.0, 35), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
            var room := w - pw - 46.0 - 43.0 - 8.0
            b.draw_string(UI.font("bold"), Vector2(43, 24), j.name, HORIZONTAL_ALIGNMENT_LEFT, room, UI.fit_size(j.name, room, 20, 13, "bold"), ink)
            var to := "%s by %s" % [Game.towns[j.dest].name, UI.day(float(j.due))]
            b.draw_string(UI.font("body"), Vector2(43, 44), to, HORIZONTAL_ALIGNMENT_LEFT, room, UI.fit_size(to, room, 17, 13), ink)
            b.draw_rect(Rect2(c - Vector2(12, 12), Vector2(24, 24)), Color(0, 0, 0, 0.75) if not gone else Color(0, 0, 0, 0.25))
            if not gone: UI.icon(b, "check", c - Vector2(8, 8), 16, UI.GOOD))
        b.pressed.connect(func():
            if gone: out.erase(int(j.id))
            else: out[int(j.id)] = true
            map.replan())
        sheet_.add_child(b)
    var n := taking().size()
    if n == 0: map._go("Back to the jobs", "", func(): map.get_parent().go("garage", {"tab": "jobs"}))
    else: map._go("Take %s" % ("it" if n == 1 else ("both" if n == 2 else "all %d" % n)), UI.money(pay), func():
        Depot.take(taking())
        Sfx.play("load", 0.04)
        picks = []
        map.reload(""))
