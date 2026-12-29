class_name GaragePaint
extends RefCounted
# The paint page: every colour in one place, and every livery in one place (note N29). Yours first, however you came by them, then the ones to
# find or to earn, then the ones only one region sells. A tap shows it on the car, the yellow button puts it on.
# Its third page is how the paint shines (note N54): free, so a tap does it and there is nothing to confirm.
# How a can, a livery or a bolt-on part looks on a tile is here too, for the region's own page and for the map's depot card.

const ACROSS := {"color": 5, "livery": 4, "nose": 4}
const TALL := {"color": 88.0, "livery": 86.0, "nose": 86.0}
const LAMPS := ["Fixed", "Pop-up"]      # a car that comes with two noses (parts.noses in its file) has a fourth page for them: free, there and back as often as you like
const HEAD := 25.0        # a group's heading
const SHOWN := 312.0      # how much of the list shows at once

# Everything on a page: [[heading, [thing, ...]], ...]. thing: {what "paint" | "livery" | "nose", key, id, name, st, note}
#   st "on" the car | "yours" | "find" (cans, or a thing to do) | "buy" | "short" | "elsewhere" (another region sells it)
static func groups(page: String) -> Array:
    var yours := []
    var find := []
    var sold := []
    if page == "nose":
        for i in range(LAMPS.size()): _sort({"what": "nose", "key": i, "id": LAMPS[i], "name": LAMPS[i], "def": {"name": LAMPS[i]}, "mine": true, "on": i == int(Game.state.nose)}, yours, find, sold)
        return [["Headlights", yours]]
    if page == "color":
        for i in range(0 if Game.car().paint.is_empty() else -1, Game.CFG.paints.size()):      # (-1 = the colour this car came in)
            if i >= 0 and Game.CFG.paints[i].name == Game.car().paint.get("name", ""): continue      # (that one again)
            var p: Dictionary = Game.paint_def(i)
            _sort({"what": "paint", "key": i, "id": String(p.name), "name": String(p.name).trim_prefix("Factory ").left(1).to_upper() + String(p.name).trim_prefix("Factory ").substr(1), "def": p, "mine": Game.paint_owned(i), "on": i == int(Game.state.paint), "sold": p.has("cost"),
                "note": "%d of %d" % [Game.cans_of(i), int(Game.CFG.paint_cans_needed)]}, yours, find, sold)
    else:
        for l in [{"id": "", "name": "None"}] + Game.liveries():
            _sort({"what": "livery", "key": String(l.id), "id": String(l.id), "name": "None" if l.id == "" else String(l.id), "def": l, "mine": l.id == "" or Game.livery_owned(l.id), "on": String(Game.state.livery) == l.id, "sold": l.has("cost"),
                "note": "" if l.id == "" or not l.has("how") else progress(l)}, yours, find, sold)
    sold.sort_custom(func(a, b): return a.st != "elsewhere" and b.st == "elsewhere")      # what this depot sells comes first
    return [["Yours", yours], ["%d cans each" % int(Game.CFG.paint_cans_needed) if page == "color" else "Earn", find], ["Regional exclusives", sold]].filter(func(g): return not g[1].is_empty())

static func _sort(it: Dictionary, yours: Array, find: Array, sold: Array) -> void:
    if it.mine:
        it.st = "on" if it.on else "yours"
        it.note = "on the car" if it.on else "yours"
        yours.append(it)
    elif it.sold:
        it.st = Game.extra_state(it.what, it.id)
        it.note = UI.money(it.def.cost)
        sold.append(it)
    else:
        it.st = "find"
        find.append(it)

static func picked(g: Node, page: String):      # the one shown on the car: a paint's number, a livery's id, or which headlights
    if page == "nose": return int(g.choice.get("nose", Game.state.nose))
    return int(g.choice.get("paint", Game.state.paint)) if page == "color" else String(g.choice.get("livery", Game.state.livery))

static func fill(g: Node) -> void:
    var noses: bool = Game.car().parts.has("noses")
    if g.paint_page == "nose" and not noses: g.paint_page = "color"
    var page: String = g.paint_page
    g._chips([["color", "Colors"], ["livery", "Liveries"], ["finish", "Finish"]] + ([["nose", "Headlights"]] if noses else []), page, func(id: String):
        g.paint_page = id
        g.paint_at = 0
        g.trying = true
        g._look_at_tab()
        g.refresh())
    if page == "finish": return _finishes(g)
    var at = picked(g, page)
    var all := groups(page)
    var cur := {}
    for gr in all:
        for it in gr[1]:
            if it.key == at: cur = it
    g.sheet.add_child(_list(g, all, page, at))
    if page == "livery" and Game.car().liveries.is_empty(): g.sheet.add_child(UI.line("All other liveries only fit the %s" % Cars.only_on("livery", String(Game.CFG.liveries[0].id)), 17, UI.MUT))
    if cur.st != "on": g._switch(String(cur.def.name))
    var put := func(title: String, sub: String, buy: bool): g._go(title, sub, func():
        if buy:
            if Game.buy_extra(cur.what, cur.id): Sfx.play("buy")
        elif cur.what == "paint": Game.set_paint(int(cur.key))
        elif cur.what == "nose": Game.set_nose(int(cur.key))
        else: Game.set_livery(cur.id)
        g.refresh())
    var verb := "Paint it %s" % String(cur.def.name).to_lower() if cur.what == "paint" else ("Put them on" if cur.what == "nose" else ("Take it off" if cur.id == "" else "Put it on"))
    match String(cur.st):
        "on": g._go("Back to the car", "", g._pick.bind(""))
        "yours": put.call(verb, "free", false)
        "buy": put.call("Buy %s" % String(cur.def.name).to_lower(), "%s, %s" % [UI.money(cur.def.cost), Depot.only_in(cur.what, cur.id).to_lower().left(1) + Depot.only_in(cur.what, cur.id).substr(1)], true)
        "short": g._go("%s short" % UI.money(float(cur.def.cost) - float(Game.state.cash)), "costs %s" % UI.money(cur.def.cost), func(): pass, false)
        "elsewhere": g._go(Depot.only_in(cur.what, cur.id), UI.money(cur.def.cost), func(): pass, false)
        _:
            if cur.what == "paint": g._go("%s to go" % UI.count(int(Game.CFG.paint_cans_needed) - Game.cans_of(int(cur.key)), "can"), String(Game.CFG.region_names[cur.def.region]), func(): pass, false)
            else: g._go(String(cur.def.hint), progress(cur.def), func(): pass, false)
    if cur.st in ["buy", "short", "elsewhere"]: g.pin_beside(g.sheet.get_child(-1), {"extra": cur.what, "id": cur.id})

static func _finishes(g: Node) -> void:
    var tiles := []
    for f in Game.CFG.finishes:
        var on: bool = f.id == Game.state.finish
        var note := "on the car" if on else "free"
        tiles.append(g._tile("%s, %s" % [f.name, note], on, String(f.name), note, UI.GOOD, func():
            Game.set_finish(String(f.id))
            g.refresh(), func(b: Button, r: Rect2): finish(b, r, String(f.id))))
    g._board(tiles, 3)
    g._go("Back to the car", "", g._pick.bind(""))

# The groups one under the other on one board that scrolls.
static func _list(g: Node, all: Array, page: String, at) -> Control:
    var w := minf(g.frame.size.x, UI.WIDE)
    var across: int = ACROSS[page]
    var tall: float = TALL[page]
    var cell := (w - 12.0) / across
    var inner := UI.space(w, 0)
    inner.mouse_filter = Control.MOUSE_FILTER_PASS
    var y := 2.0
    for gr in all:
        var l := UI.shaded(UI.line(gr[0], 17, UI.INK, "bold"))
        l.position = Vector2(12, y)
        l.size = Vector2(w - 24.0, 20)
        inner.add_child(l)
        y += HEAD
        for k in range(gr[1].size()):
            var it: Dictionary = gr[1][k]
            var shut: bool = it.st == "elsewhere"
            var color: Color = UI.GOOD if it.mine else (UI.WARN if it.st == "buy" else UI.MUT)
            var t: Button = g._tile("%s, %s" % [it.name, it.note if not shut else Depot.only_in(it.what, it.id)], it.key == at, it.name, it.note, color, func():
                g.choice[it.what] = it.key
                g.trying = true
                g.refresh(), func(b: Button, r: Rect2):
                    if it.what == "paint": can(b, r, Color(String(it.def.color)), it.st == "find")
                    elif it.what == "nose": lamps(b, r, it.key == 1)
                    else: livery(b, r, it.id, it.st != "find")
                    if shut:
                        var c := r.position + Vector2(r.size.x / 2.0 + (19.0 if it.what == "paint" else 30.0), r.size.y - 7.0)
                        b.draw_circle(c, 9.0, Color(0, 0, 0, 0.82), true, -1.0, true)
                        UI.icon(b, "lock", c - Vector2(5.5, 6.5), 11, UI.INK))
            t.mouse_filter = Control.MOUSE_FILTER_PASS      # a finger can drag the list by its tiles
            t.size = Vector2(cell - 4.0, tall - 4.0)
            t.position = Vector2(6.0 + (k % across) * cell + 2.0, y + (k / across) * tall + 2.0)
            inner.add_child(t)
        y += ceili(float(gr[1].size()) / across) * tall + 4.0
    inner.custom_minimum_size = Vector2(w, y)
    var shown := minf(y, SHOWN)
    var wrap := UI.space(0, shown)
    var pic := UI.art("pegboard")
    wrap.draw.connect(func():
        var r := Rect2(-16, 0, w, shown)
        wrap.draw_rect(Rect2(r.position + Vector2(0, shown), Vector2(w, 5)), Color(0, 0, 0, 0.5))
        var px := pic.get_width() / 475.0
        wrap.draw_texture_rect_region(pic, r, Rect2((475.0 - minf(475.0, w)) / 2.0 * px, 0, minf(475.0, w) * px, minf(238.0, shown) * px)))
    var s := ScrollContainer.new()
    s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    s.position = Vector2(-16, 0)
    s.size = Vector2(w, shown)
    s.add_child(inner)
    wrap.add_child(s)
    s.get_v_scroll_bar().value_changed.connect(func(v): g.paint_at = int(v))
    var back: int = g.paint_at
    if back < 0:      # opened on one thing: bring it into view
        back = 0
        for t in inner.get_children():
            if t is Button and t.get_meta("on", false): back = int(maxf(0.0, t.position.y + t.size.y + 8.0 - shown))
    (func(): s.scroll_vertical = back).call_deferred()
    if y > shown:      # there is more below: the board's lower edge lies in shadow
        var more := UI.space(w, 22)
        more.position = Vector2(-16, shown - 22.0)
        more.draw.connect(func():
            if s.scroll_vertical < y - shown - 4.0:
                for i in range(11): more.draw_rect(Rect2(0, i * 2.0, w, 2.0), Color(0.04, 0.03, 0.02, i * 0.055)))
        s.get_v_scroll_bar().value_changed.connect(func(_v): more.queue_redraw())
        wrap.add_child(more)
    return wrap

static func progress(l: Dictionary) -> String:
    var have: float = minf(Game.livery_progress(l), float(l.need))
    match String(l.how):
        "race": return "%d of %d wins" % [int(have), int(l.need)]
        "passengers": return "%d of %d riders" % [int(have), int(l.need)]
        "sold": return ""
    return "%s of %s mi" % [UI.miles(have), UI.miles(l.need)]

# ---------- how things look on a tile
static func thing(b: CanvasItem, r: Rect2, what: String, id: String) -> void:      # anything a region sells
    if what == "paint": return can(b, r, Color(String(Game.extra_def(what, id).color)), false)
    if what == "livery": return livery(b, r, id, true)
    var pic := UI.art("extra_" + id)      # taken from the part itself by tools/view_extras.gd
    if pic == null: return
    var s := pic.get_size() * minf(r.size.x / pic.get_width(), r.size.y / pic.get_height())
    var at := r.position + (r.size - s) / 2.0
    b.draw_texture_rect(pic, Rect2(at + Vector2(4, 5), s), false, Color(0, 0, 0, 0.42))
    b.draw_texture_rect(pic, Rect2(at, s), false)

static func can(b: CanvasItem, r: Rect2, color: Color, locked: bool) -> void:      # a paint can
    var h := minf(r.size.y - 4.0, 40.0)
    var w := h * 0.92
    var at := r.position + Vector2((r.size.x - w) / 2.0, (r.size.y - h) / 2.0 + 2.0)
    b.draw_rect(Rect2(at + Vector2(4, 6), Vector2(w, h - 2)), Color(0, 0, 0, 0.35))
    b.draw_rect(Rect2(at, Vector2(w, h)), Color("8d918e") if not locked else Color("3a3733"))
    b.draw_rect(Rect2(at + Vector2(0, h * 0.24), Vector2(w, h * 0.56)), color if not locked else color.darkened(0.45))
    for q in range(6):      # round it off
        var sh := Color(0, 0, 0, 0.10)
        b.draw_rect(Rect2(at, Vector2(w * (0.04 + q * 0.045), h)), sh)
        b.draw_rect(Rect2(at + Vector2(w * (0.96 - q * 0.05), 0), Vector2(w * (0.04 + q * 0.05), h)), sh)
    b.draw_rect(Rect2(at + Vector2(w * 0.34, 0), Vector2(w * 0.08, h)), Color(1, 1, 1, 0.16))
    b.draw_rect(Rect2(at + Vector2(-1.5, -2), Vector2(w + 3, 4)), Color("a9ada9") if not locked else Color("4a4641"))
    b.draw_rect(Rect2(at + Vector2(-1, h - 2), Vector2(w + 2, 3)), Color("6c706d") if not locked else Color("33302c"))

static func finish(b: CanvasItem, r: Rect2, id: String) -> void:      # a hood panel in the car's own colour, with as much of the sky in it as this finish shows
    var h := Rect2(r.position + Vector2(r.size.x / 2.0 - 40, 3), Vector2(80, r.size.y - 6))
    b.draw_rect(Rect2(h.position + Vector2(4, 5), h.size), Color(0, 0, 0, 0.35))
    b.draw_rect(h, Color(String(Game.paint().color)))
    var fade := func(from: float, to: float, a: Color, z: Color):
        var y := h.position.y + h.size.y * from
        var y2 := h.position.y + h.size.y * to
        b.draw_polygon([Vector2(h.position.x, y), Vector2(h.end.x, y), Vector2(h.end.x, y2), Vector2(h.position.x, y2)], [a, a, z, z])
    match id:
        "matte": fade.call(0.0, 1.0, Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.3))
        "gloss":
            fade.call(0.0, 0.46, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.42))
            fade.call(0.46, 0.6, Color(1, 1, 1, 0.42), Color(0, 0, 0, 0.22))
            fade.call(0.6, 1.0, Color(0, 0, 0, 0.22), Color(0, 0, 0, 0.05))
        _:
            fade.call(0.0, 0.46, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.85))
            fade.call(0.46, 0.5, Color(1, 1, 1, 1.0), Color(0, 0, 0, 0.45))
            fade.call(0.5, 1.0, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.1))
    b.draw_rect(h, Color(0, 0, 0, 0.5), false, 1.5)

static func lamps(b: CanvasItem, r: Rect2, up: bool) -> void:      # a low, wide nose from the front: its lamps under clear covers, or raised out of the hood
    var m := Vector2(r.get_center().x, r.end.y - 9.0)
    var base := Color(String(Game.paint().color))
    var hull := func(o: Vector2) -> PackedVector2Array: return PackedVector2Array([Vector2(-40, 0), Vector2(-42, -9), Vector2(-37, -16), Vector2(-24, -20), Vector2(24, -20), Vector2(37, -16), Vector2(42, -9), Vector2(40, 0)].map(func(q): return m + o + q))
    b.draw_colored_polygon(hull.call(Vector2(3, 4)), Color(0, 0, 0, 0.35))
    for s in [-1.0, 1.0]:
        b.draw_rect(Rect2(m + Vector2(s * 31.0 - 6.5, -2.0), Vector2(13, 8)), Color("15171a"))      # tires
        if up:
            var at := Rect2(m + Vector2(s * 27.0 - 8.5, -29.0), Vector2(17, 13))
            b.draw_rect(at.grow(1.5), Color("15171a"))
            b.draw_rect(Rect2(at.position, Vector2(17, 3)), base.lightened(0.12))
            b.draw_rect(Rect2(at.position + Vector2(1.5, 4.0), Vector2(14, 8)), Color("fff3c9"))
    b.draw_colored_polygon(hull.call(Vector2.ZERO), base)
    b.draw_line(m + Vector2(-25, -18.5), m + Vector2(25, -18.5), base.lightened(0.25), 2.0)
    b.draw_rect(Rect2(m + Vector2(-17, -8), Vector2(34, 5)), Color("15171a"))      # the mouth
    if not up:
        for s in [-1.0, 1.0]:
            var lamp := PackedVector2Array([Vector2(20, -12), Vector2(24, -16.5), Vector2(36, -14), Vector2(39, -9)].map(func(q): return m + Vector2(q.x * s, q.y)))
            b.draw_colored_polygon(lamp, Color("fff3c9"))
            b.draw_polyline(lamp + PackedVector2Array([lamp[0]]), Color("15171a"), 1.5, true)

static func livery(b: CanvasItem, r: Rect2, id: String, mine: bool) -> void:
    var h := Rect2(r.position + Vector2(r.size.x / 2.0 - 32, 3), Vector2(64, r.size.y - 6))      # a hood panel
    var base := Color(String(Game.paint().color))
    var own := Color(String(Game.livery_look(id)[1])) if Game.livery_look(id)[1] != "" else Color(0, 0, 0, 0)
    id = Game.livery_look(id)[0]
    b.draw_rect(Rect2(h.position + Vector2(4, 5), h.size), Color(0, 0, 0, 0.35))
    b.draw_rect(h, base)
    if not Game.car().comes.is_empty():      # (a car with stripes of its own wears them on its side: a piece of that, over its second colour)
        var below: Array = Game.car().parts.coats.values()
        if not below.is_empty(): b.draw_rect(Rect2(h.position + Vector2(0, h.size.y * 0.62), Vector2(h.size.x, h.size.y * 0.38)), Color(String(below[0])))
        for l in Game.car().comes:
            if l.id == id: for i in range(l.colors.size()): b.draw_rect(Rect2(h.position + Vector2(0, h.size.y * 0.62 - 15.0 + i * 5.0), Vector2(h.size.x, 4.0)), Color(String(l.colors[i])))
    match id:
        "Stripes":
            for x in [-11.0, 4.0]: b.draw_rect(Rect2(h.position.x + 32 + x, h.position.y, 8, h.size.y), own if own.a > 0.0 else Color("e9e6da"))
        "Bumblebee":
            b.draw_rect(Rect2(h.position.x + 40, h.position.y, 14, h.size.y), own if own.a > 0.0 else Color("15171a"))
            b.draw_rect(Rect2(h.position.x + 57, h.position.y, 3, h.size.y), own if own.a > 0.0 else Color("15171a"))
        "Taxi":
            b.draw_rect(h, Color("efbd2c"))
            for i in range(8): b.draw_rect(Rect2(h.position.x + i * 8.0, h.position.y + h.size.y / 2.0 - (6.0 if i % 2 == 0 else 0.0), 8, 6), Color("15171a"))
        "Police":
            b.draw_rect(h, Color("15171a"))
            b.draw_rect(Rect2(h.position + Vector2(16, 0), Vector2(32, h.size.y)), Color("e9e6da"))
    if not mine:
        b.draw_rect(h, Color(0, 0, 0, 0.45))
    b.draw_rect(h, Color(0, 0, 0, 0.5), false, 1.5)
