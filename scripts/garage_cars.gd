class_name GarageCars
extends RefCounted
# The page "Cars" on Customize (note N58): every car there is, side by side. The one that is looked at stands in the garage, the way a part that is looked at sits on the car. Buying one, changing into one
# of yours, and the first parts for a new one are here too. It fills the garage's own drawer (scripts/garage.gd).
# It shows and does not tell (Billy, Dec 28: "overly wordy, very AI like ... more visual"): pictures of the cars, signs and numbers, one word on a button. Before a sentence goes in here, draw it. What is
# drawn has its words in accessibility_name, for who has the screen read out.
# Rules: scripts/car_shop.gd (what is for sale), car_change.gd (what goes with you). The card about a load that does not fit: load_card.gd. A new one rolling in: car_arrival.gd.

const TALL := 92.0      # a tile
const PLATE := 124.0    # the plate under them, the same for every car so that nothing jumps
const METRE := 12.4     # the car from above on it: so many pixels a metre

# ---------- which one is looked at
static func picked(g: Node) -> String:
    var id := String(g.choice.get("car", ""))
    return id if CarShop.all().has(id) else MyCars.driven()

static func things(id: String) -> Dictionary: return Game.state.parked[id] if Game.state.parked.has(id) else MyCars.stock(id)      # what it has: as it was parked, or as it would be new

static func open(g: Node, id := "") -> void:
    g.sel = ""
    g._pick("cars")
    look_at(g, id)

static func look_at(g: Node, id: String) -> void:
    if id != "": g.choice["car"] = id
    g.choice.erase("buy")
    g.refresh()
    g._look_at_tab()

# Where a tap on the tile leads: to what is new in the shop, to the one he is saving up for or working toward, or to his own.
static func start(g: Node) -> void:
    var new := CarShop.news()
    var pin: Dictionary = Savings.pin()
    open(g, String(new[0]) if not new.is_empty() else (String(pin.car) if pin.has("car") else (CarShop.next() if CarShop.next() != "" else MyCars.driven())))

# ---------- the car on show. The garage keeps every one it has put up, so that going back to it costs nothing; only the one that is shown is alive.
static func show(g: Node) -> bool:      # from the garage's _show_car(). True: it is not the one you drive, and there is nothing to try on it
    if g.arrival != null and (g.sel != "cars" or not g.choice.has("new")): g.arrival.done()      # (he has said what he wants, or gone to another page)
    var id := picked(g) if g.sel == "cars" else MyCars.driven()
    if g.sel == "cars": _others(g)
    if reading(id):      # (the one before stands there a moment longer)
        _when_read(g, id)
        return true
    put_up(g, id)
    GarageFloor.under(g.room, g.rig.car, g.arrival != null)
    if id == MyCars.driven(): return false
    MyCars.as_if(id, things(id), func():
        g.rig.whole = []
        g.rig.apply(Game.look())
        g.rig.rocket_out = false
        g.rig.nose_out = false
        g.room.set_trailer("")
        g.room.place("custom" if g.arrival == null else "roll in", Game.look()))      # (nobody stands in its way)
    return true

static func put_up(g: Node, id: String) -> void:
    if g.rig.car.id == id: return
    var up: Dictionary = g.cars_up
    up[g.rig.car.id] = g.rig
    if not up.has(id): _build(g, id)
    for k in up:
        up[k].visible = k == id
        up[k].process_mode = Node.PROCESS_MODE_INHERIT if k == id else Node.PROCESS_MODE_DISABLED
    g.rig = up[id]
    g.were_off = []      # (nothing flies back onto this one because the other one was short of it)

static func _build(g: Node, id: String) -> void:      # out of sight
    var rig := CarRig.new()
    rig.car = Cars.of(id)
    rig.close_up = true
    rig.visible = false
    rig.process_mode = Node.PROCESS_MODE_DISABLED
    MyCars.as_if(id, things(id) if id != MyCars.driven() else {}, func(): g.add_child(rig))
    for who in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]: if rig.part(who): rig.part(who).visible = false      # parked: the crew stands beside it
    g.cars_up[id] = rig

# The first look at a car must not stop the picture. Its file is read in the background from the page before on (Customize); if he is quicker than that, the car before stays where it is until it is there.
# And putting one up takes a few pictures' time, so the ones he has not looked at yet are put up out of sight, one by one, while nothing moves.
const STILL := 0.35      # seconds the picture has to stand still for that
static func read_ahead() -> void:
    for id in CarShop.all():
        var car: Dictionary = Cars.of(id)
        if CarRig.models.has(id): continue
        if ResourceLoader.load_threaded_get_status(car.model) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: ResourceLoader.load_threaded_request(car.model)

static func reading(id: String) -> bool: return not CarRig.models.has(id) and ResourceLoader.load_threaded_get_status(Cars.of(id).model) == ResourceLoader.THREAD_LOAD_IN_PROGRESS

static func _when_read(g: Node, id: String) -> void:
    if g.has_meta("reading"): return
    g.set_meta("reading", id)
    while is_instance_valid(g) and g.is_inside_tree() and reading(id): await Game.get_tree().process_frame
    if not is_instance_valid(g) or not g.is_inside_tree(): return
    g.remove_meta("reading")
    g._show_car()
    g._look_at_tab()

static func _others(g: Node) -> void:
    if g.has_meta("others"): return
    g.set_meta("others", true)
    var was := Vector3.INF
    while true:
        await Game.get_tree().create_timer(STILL).timeout
        if not is_instance_valid(g) or not g.is_inside_tree(): return
        var left: Array = CarShop.all().filter(func(id): return id != g.rig.car.id and not g.cars_up.has(id))
        if left.is_empty() or g.sel != "cars" or g.arrival != null: break
        var at: Vector3 = g.cam.global_position
        var next: Array = left.filter(func(id): return not reading(id))
        if at.distance_to(was) < 0.01 and not next.is_empty(): _build(g, next[0])
        was = at
    g.remove_meta("others")

# ---------- Customize: the first tile. The car you drive with a wheel on it, and the ones you have not got: behind a lock with a bar that fills, then with a price
static func tile(g: Node) -> void:
    if not CarShop.up(): return
    read_ahead()
    var mine := MyCars.driven()
    var lit := not CarShop.news().is_empty()
    var goal := CarShop.goal()
    var open_ := CarShop.open()
    var rest: Array = CarShop.all().filter(func(id): return id != mine)
    rest.sort_custom(func(a, b): return int(MyCars.has(a)) < int(MyCars.has(b)))      # (what he has not got comes first; the order of the list otherwise)
    var show_: Array = rest.slice(0, 2)
    var locked: bool = not open_ and not show_.is_empty() and not MyCars.has(show_[0])
    var ready := Cars.ready().any(CarShop.can_buy)
    var says := ["you drive the %s" % CarShop.called(mine)]
    for id in show_: says.append("%s: %s" % [CarShop.name_of(id), "%d of %d upgrades" % goal if locked else ("yours" if MyCars.has(id) else "for sale, %s" % UI.money(CarShop.price(id)))])
    var b := UI.skin_button("on" if lit else "spot", "Cars, " + ". ".join(says))
    b.custom_minimum_size = Vector2(0, 70)
    var ink := UI.DARK if lit else UI.INK
    b.draw.connect(func():
        var w := (b.size.x - 14.0) / (show_.size() + (2.0 if locked else 1.0))      # one room for each picture, and one for the bar
        paint(b, Rect2(8, 6, w - 6.0, 48), mine)
        _wheel(b, Vector2(8 + w - 22.0, 54))
        b.draw_line(Vector2(8 + w, 10), Vector2(8 + w, b.size.y - 10.0), Color(ink, 0.25), 1.5)
        for k in range(show_.size()):
            var id: String = show_[k]
            var r := Rect2(12 + w * (k + 1), 6, w - 8.0, 46 if locked else 38)
            paint(b, r, id, 0.55 if locked else 1.0)
            if locked: continue
            var mid := r.position.x + r.size.x / 2.0
            if MyCars.has(id): _parked(b, Vector2(mid - 8.0, 47))
            else:
                var cost := UI.money(CarShop.price(id))
                b.draw_string(UI.font("heavy"), Vector2(r.position.x, 62), cost, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, (UI.DARK_GOOD if lit else UI.GOOD) if CarShop.can_buy(id) else ink)
        if locked:
            var x := 12 + w * (show_.size() + 1.0)
            var n := "%d/%d" % goal
            UI.icon(b, "lock", Vector2(x, 14), 22, ink)
            b.draw_string(UI.font("heavy"), Vector2(x + 26.0, 33), n, HORIZONTAL_ALIGNMENT_LEFT, w - 30.0, UI.fit_size(n, w - 30.0, 21, 13, "heavy"), ink)
            _fill_bar(b, Rect2(x, 44, w - 10.0, 10), float(goal[0]) / float(goal[1]), UI.ACC))
    b.set_meta("tile", "cars")
    if ready: UI.up_mark(b)
    b.pressed.connect(start.bind(g))
    g.sheet.add_child(b)

static func _fill_bar(c: CanvasItem, r: Rect2, share: float, color: Color) -> void:
    c.draw_rect(r, Color("0d0e0f"))
    c.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2.0) * clampf(share, 0.0, 1.0), r.size.y - 2.0)), color)

static func _wheel(c: CanvasItem, at: Vector2, s := 20.0) -> void:      # the one you drive. at = its middle
    c.draw_circle(at, s * 0.62, Color("14110f"), true, -1.0, true)
    UI.icon(c, "wheel", at - Vector2(s, s) / 2.0, s, UI.GOOD)

static func _parked(c: CanvasItem, at: Vector2, s := 17.0) -> void:      # yours, and it stands here: the blue sign of a parking lot
    c.draw_style_box(UI.box(Color("1f5fa8"), 3, 0, Color("e9eef4")), Rect2(at, Vector2(s, s)))
    c.draw_string(UI.font("heavy"), at + Vector2(0, s * 0.84), "P", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.94), Color.WHITE)

# A car from the side it looks best from, in the paint it wears (tools/menu_art/car_card.gd takes the pictures).
static func paint(on: CanvasItem, r: Rect2, id: String, strong := 1.0) -> void:
    var pic := CarShop.picture(id)
    if pic == null: return
    var color := color_of(id)
    var s := pic.get_size() * minf(r.size.x / pic.get_width(), r.size.y / pic.get_height())
    var at := Rect2(r.position + (r.size - s) / 2.0, s)
    on.draw_texture_rect(pic, Rect2(at.position + Vector2(3, 4), s), false, Color(0, 0, 0, 0.4 * strong))
    on.draw_texture_rect(pic, at, false, Color(strong, strong, strong))
    var coat := CarShop.picture(id, "card_paint")
    if coat: on.draw_texture_rect(coat, at, false, Color(color.r * strong, color.g * strong, color.b * strong))
    var shine := CarShop.picture(id, "card_shine")      # as much of it as this finish has (note N54)
    var much := float(CarPaint.of(String(Game.state.finish)).get("card", 0.0))
    if shine and much > 0.0: on.draw_texture_rect(shine, at, false, Color(1, 1, 1, much * strong))

static func color_of(id: String) -> Color: return Color(String(Game.look().paint if id == MyCars.driven() else MyCars.as_if(id, things(id), func(): return Game.look().paint)))

# ---------- the page
static func fill(g: Node) -> void:
    if g.arrival != null and g.arrival.rolling: return      # (a new one is on its way in: the drawer is empty until it stands)
    CarShop.saw()
    var id := picked(g)
    if g.choice.has("new"): return _ask(g, id)
    g._back_row(CarShop.name_of(id))
    _tiles(g, id)
    g.sheet.add_child(_plate(id))
    _button(g, id)

static func _tiles(g: Node, at: String) -> void:
    var tiles: Array = CarShop.all().map(func(id): return _car_tile(g, id, id == at))
    if tiles.size() <= 3: return g._board(tiles, maxi(2, tiles.size()), TALL)
    # more than fit side by side: the row slides on the pegboard, and the one that is cut off at the edge says so
    var w := minf(g.frame.size.x, UI.WIDE)
    var cell := floorf(w / 3.35)
    var strip := UI.space(tiles.size() * cell, TALL)
    strip.mouse_filter = Control.MOUSE_FILTER_PASS
    for i in range(tiles.size()):
        tiles[i].mouse_filter = Control.MOUSE_FILTER_PASS
        tiles[i].size = Vector2(cell - 6.0, TALL - 4.0)
        tiles[i].position = Vector2(i * cell + 3.0, 3.0)
        var mark: Control = tiles[i].get_node_or_null("UpMark")      # (the row cuts off what stands out of it)
        if mark:
            mark.offset_top += 8.0
            mark.offset_bottom += 8.0
            mark.offset_left -= 8.0
            mark.offset_right -= 8.0
        strip.add_child(tiles[i])
    var back := UI.space(0, TALL + 2.0)
    var pic := UI.art("pegboard")
    back.draw.connect(func():
        var r := Rect2(-16, 0, w, back.size.y)
        back.draw_rect(Rect2(r.position + Vector2(0, r.size.y), Vector2(w, 5)), Color(0, 0, 0, 0.5))
        var px := pic.get_width() / 475.0
        back.draw_texture_rect_region(pic, r, Rect2((475.0 - minf(475.0, w)) / 2.0 * px, 0, minf(475.0, w) * px, minf(238.0, r.size.y) * px)))
    var s: ScrollContainer = g._side_scroll(strip, TALL)
    s.clip_contents = true
    s.position = Vector2(-16, 0)
    s.size = Vector2(w, TALL + 2.0)
    back.add_child(s)
    g.sheet.add_child(back)

# One car on the pegboard: its picture, and under it a wheel (you drive it), a P (yours, parked here), a price, or a lock.
static func _car_tile(g: Node, id: String, on: bool) -> Button:
    var b := Button.new()
    b.focus_mode = Control.FOCUS_NONE
    b.accessibility_name = "%s, %s" % [CarShop.name_of(id), note(id)]
    for st in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
    b.pressed.connect(func(): Sfx.play("click", 0.05, 0.03))
    b.pressed.connect(look_at.bind(g, id))
    b.set_meta("on", on)
    b.draw.connect(func():
        var s := b.size
        var mine := MyCars.has(id)
        paint(b, Rect2(5, 4, s.x - 10, s.y - 32), id, 1.0 if CarShop.open() or mine else 0.6)
        b.draw_rect(Rect2(2, s.y - 26, s.x - 4, 24), Color(0.04, 0.03, 0.025, 0.88))
        var low := Vector2(s.x / 2.0, s.y - 14.0)
        if id == MyCars.driven(): UI.icon(b, "wheel", low - Vector2(10, 10), 20, UI.GOOD)
        elif mine: _parked(b, low - Vector2(9, 9), 18.0)
        elif CarShop.for_cash(id) and not CarShop.open(): UI.icon(b, "lock", low - Vector2(9, 10), 18, UI.MUT)
        else: b.draw_string(UI.font("heavy"), Vector2(2, s.y - 7.0), note(id), HORIZONTAL_ALIGNMENT_CENTER, s.x - 4, UI.fit_size(note(id), s.x - 10.0, 20, 13, "heavy"), UI.WARN if CarShop.can_buy(id) else UI.MUT)
        if on: b.draw_rect(Rect2(0, -1, s.x, s.y + 2), UI.ACC, false, 4.0))
    if CarShop.can_buy(id): UI.up_mark(b, 17.0)
    return b

static func note(id: String) -> String:      # what is drawn under it, in words; only a price and "App Store" are written
    if id == MyCars.driven(): return "you drive it"
    if MyCars.has(id): return "yours"
    if not CarShop.for_cash(id): return "App Store"
    return UI.money(CarShop.price(id)) if CarShop.open() else "locked"

# What it is like: from above, with where its loads go and how far round its gun reaches, and beside it what it does better and worse than the first car.
static func _plate(id: String) -> Control:
    var p := UI.skinned("plate")
    p.custom_minimum_size.y = PLATE
    var face: SkinBox = p.get_theme_stylebox("panel")
    face.content_margin_left = 10
    face.content_margin_right = 12
    face.content_margin_top = 6
    face.content_margin_bottom = 6
    var h := UI.hbox(8)
    p.add_child(h)
    var top := UI.space(112, PLATE - 12.0)
    top.clip_contents = true
    top.accessibility_name = "Room for: %s. %s" % [", ".join(Cars.of(id).spots.map(func(s): return String(s.name).to_lower())), "Its gun reaches all the way round" if _round(Cars.of(id)) else "Its gun reaches one side"]
    top.draw.connect(func(): plan(top, id))
    h.add_child(top)
    h.add_child(UI.grow(Dials.new(CarShop.dials(id))))
    return p

static func _round(car: Dictionary) -> bool: return car.gun.kind != "side" or car.gun.get("stands_for", "") == "round"      # (a stand-in has the first car's gun, but not its card)

# A car from above, front up: the red with the crosshair is where its gun reaches, the coloured squares are its cargo spots where they are on the car. Every place comes from its file.
static func laid(box: Vector2, id: String) -> Dictionary:      # where the middle of the car goes, its gun, how far the red may go so that all of it fits, and the signs: {mid, gun, far, spots: {id: middle}}
    var car: Dictionary = Cars.of(id)
    var off := func(v: Vector3) -> Vector2: return Vector2(v.z, -v.x) * METRE
    var pin: Vector2 = off.call(car.garage.pins.gun)
    var mid := Vector2(box.x / 2.0 - pin.x if _round(car) else 45.0, clampf(box.y / 2.0 - pin.y, float(car.size.long) * METRE + 2.0, box.y - float(car.size.ball) * METRE - 23.0))
    var gun := mid + pin
    var far := minf(54.0, box.x - gun.x - 1.0)
    if _round(car): far = minf(far, minf(gun.x, gun.y) - 1.0)
    var spots := {}
    for s in car.spots: spots[s.id] = mid + (Vector2(0, float(car.size.ball) * METRE + 13.0) if s.id == "trailer" else off.call(car.garage.pins[s.id]))
    return {"mid": mid, "gun": gun, "far": far, "spots": spots}

static func plan(c: Control, id: String) -> void:
    var car: Dictionary = Cars.of(id)
    var all_round := _round(car)
    var L := laid(c.size, id)
    var mid: Vector2 = L.mid
    var gun: Vector2 = L.gun
    var far: float = L.far
    var a := [0.0, TAU] if all_round else [float(car.gun.swing[0]), float(car.gun.swing[1])]      # (0 is straight out of the gun's side, more is further back)
    for ring in [[1.0, 0.2], [0.76, 0.2], [0.5, 0.22]]:
        var fan := PackedVector2Array() if all_round else PackedVector2Array([gun])
        for i in range(40 if all_round else 41): fan.append(gun + Vector2.RIGHT.rotated(lerpf(a[0], a[1], i / 40.0)) * far * float(ring[0]))
        c.draw_colored_polygon(fan, Color(0.78, 0.16, 0.08, ring[1]))
    UI.icon(c, "aim", gun + Vector2.RIGHT.rotated(-0.7 if all_round else (a[0] + a[1]) / 2.0) * far * 0.76 - Vector2(9, 9), 18, Color("7d160b"))
    var pic := CarShop.picture(id, "top")
    if pic:
        var s := pic.get_size() * METRE / 40.0
        var r := Rect2(mid - s / 2.0, s)
        c.draw_texture_rect(pic, Rect2(r.position + Vector2(2, 3), s), false, Color(0, 0, 0, 0.45))
        c.draw_texture_rect(pic, r, false)
        var coat := CarShop.picture(id, "top_paint")
        if coat: c.draw_texture_rect(coat, r, false, color_of(id))
    for s in car.spots:
        var q: Vector2 = L.spots[s.id]
        if s.id == "trailer": c.draw_line(q, mid + Vector2(0, float(car.size.ball) * METRE - 1.0), UI.DARK, 2.0)
        c.draw_style_box(UI.box(UI.SLOT.get(s.id, UI.CHIP), 3, 0, Color("f2ead2")), Rect2(q - Vector2(9.5, 9.5), Vector2(19, 19)))
        UI.icon(c, s.id, q - Vector2(6, 6), 12, Color("f7f0dc"))

# Better or worse than the first car, at a glance: it stands on a line, and on that line six signs, always the same ones in the same places. Green goes up from a sign, red goes down, the longer the more.
# Nothing there = the same.
class Dials extends Control:
    const WAY := 0.28      # seconds they take to get there
    const BEAD := 12.0     # half a sign's plate
    static var last: Array = []      # where they stood: the next car's start from there
    var what: Array
    var from: Array
    var t := 1.0
    func _init(what_: Array) -> void:
        what = what_
        from = last if last.size() == what.size() else what.map(func(q): return q[1])
        last = what.map(func(q): return q[1])
        if from != last: t = 0.0
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        accessibility_name = "Next to the %s: %s" % [CarShop.called(Cars.FIRST), ", ".join(what.map(func(q): return "%s %d%%" % [q[2], int(round(float(q[1]) * 100.0))]))]
    func _process(dt: float) -> void:
        if t >= 1.0: return
        t = minf(1.0, t + dt / WAY)
        queue_redraw()
    static func far(share: float) -> float:      # how far an arrow goes: enough to be seen for a few percent, all the way at half as much again
        var d := share - 1.0
        return 0.0 if absf(d) < 0.02 else signf(d) * lerpf(0.36, 1.0, clampf(absf(d) / 0.5, 0.0, 1.0))
    func _draw() -> void:
        var mid := size.y / 2.0
        var room := mid - BEAD - 3.0
        draw_line(Vector2(0, mid), Vector2(size.x, mid), Color(UI.DARK, 0.85), 2.0)
        GarageCars.paint(self, Rect2(0, mid - 22.0, 40, 23), Cars.FIRST)
        var cell := (size.x - 42.0) / what.size()
        for i in range(what.size()):
            var x := 42.0 + cell * (i + 0.5)
            var way := lerpf(far(float(from[i])), far(float(what[i][1])), smoothstep(0.0, 1.0, t))
            if absf(way) > 0.02: _arrow(x, mid, -signf(way), BEAD + room * absf(way), Color("2c9a4b") if way > 0.0 else Color("c23522"))
            draw_circle(Vector2(x, mid), BEAD, UI.DARK, true, -1.0, true)
            UI.icon(self, what[i][0], Vector2(x - 8.0, mid - 8.0), 16, Color("f2ead2"))
    func _arrow(x: float, y: float, up: float, long: float, color: Color) -> void:      # up: -1 or 1, long = from the line to its tip
        var tip := y + up * long
        var neck := tip - up * minf(12.0, long - 2.0)
        draw_colored_polygon(PackedVector2Array([Vector2(x - 6.0, y), Vector2(x - 6.0, neck), Vector2(x - 12.0, neck), Vector2(x, tip), Vector2(x + 12.0, neck), Vector2(x + 6.0, neck), Vector2(x + 6.0, y)]), color)

# What there is to do about it. One yellow button at most, and none at all while there is nothing to press.
static func _button(g: Node, id: String) -> void:
    var cost := CarShop.price(id)
    var cash := float(Game.state.cash)
    if id == MyCars.driven():
        var b := UI.skin_button("spot", "You drive this one", false)
        b.custom_minimum_size = Vector2(0, 62)
        b.draw.connect(func(): UI.icon(b, "wheel", b.size / 2.0 - Vector2(16, 16), 32, UI.GOOD))
        g.sheet.add_child(b)
    elif MyCars.has(id):
        var b: Button = g._go("Drive", "", change.bind(g, id))
        b.accessibility_name = "Drive this one"
        var its: Array = MyCars.as_if(id, things(id), func(): return Depot.rows())
        UI.sub_line(b, its.filter(func(r): return r.id != "rockets").map(func(r): return [r.icon, "%d%%" % int(round(clampf(float(r.share), 0.0, 1.0) * 100.0)), UI.DARK_BAD if Depot.low(r.share) else UI.DARK]))      # (as it was parked: nobody has touched it since)
    elif not CarShop.for_cash(id): g._go("App Store", "", func(): pass, false)
    elif not CarShop.open():
        var goal := CarShop.goal()
        g.sheet.add_child(_not_yet("lock", "spanner", "%d / %d" % goal, float(goal[0]) / float(goal[1]), "For sale at %d upgrades of the %s. You have %d" % [goal[1], CarShop.called(Cars.FIRST), goal[0]]))
    elif cash < cost:
        var keep := UI.money(float(CarShop.C().bare.keep))
        g.sheet.add_child(_not_yet("coin", "", "%s / %s" % [UI.money(cash), UI.money(cost)], cash / cost, "%s of %s. It comes bare: keep about %s for its first parts" % [UI.money(cash), UI.money(cost), keep], "+" + keep))
        g.pin_beside(g.sheet.get_child(-1), {"car": id})
    elif String(g.choice.get("buy", "")) == id:
        g._go("Tap again", "-%s" % UI.money(cost), func():
            if not CarShop.buy(id): return g.refresh()
            Sfx.play("buy")
            CarArrival.begin(g, id))
    else:
        var b: Button = g._go("Buy  %s" % UI.money(cost), "", func():
            g.choice["buy"] = id
            g.refresh())
        b.accessibility_name = "Buy the %s, %s" % [CarShop.called(id), UI.money(cost)]
        UI.sub_line(b, [["spanner", "+" + UI.money(float(CarShop.C().bare.keep)), UI.DARK]])      # (it comes bare)

# Where the button will be: what it takes, and how far he is.
static func _not_yet(sign_: String, of_: String, words_: String, share: float, says: String, parts := "") -> Button:      # parts: what its first ones cost on top
    var c := UI.skin_button("spot", says, false)
    c.custom_minimum_size = Vector2(0, 62)
    c.draw.connect(func():
        UI.icon(c, sign_, Vector2(16, 17), 28, UI.MUT)
        var x := 60.0
        if of_ != "":
            UI.icon(c, of_, Vector2(x, 10), 19, UI.INK)
            x += 25.0
        var room := c.size.x - x - 16.0
        if parts != "":
            var w := UI.text_width(parts, 16, "heavy")
            c.draw_string(UI.font("heavy"), Vector2(c.size.x - 16.0 - w, 26), parts, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.MUT)
            UI.icon(c, "spanner", Vector2(c.size.x - 16.0 - w - 19.0, 12), 16, UI.MUT)
            room -= w + 27.0
        c.draw_string(UI.font("heavy"), Vector2(x, 27), words_, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fit_size(words_, room, 22, 14, "heavy"), UI.INK)
        _fill_bar(c, Rect2(60, 37, c.size.x - 76.0, 13), share, UI.ACC))
    return c

# ---------- changing
static func change(g: Node, id: String, after := Callable()) -> void:      # after = what comes next, once he sits in it
    var out := CarChange.left(id)
    if out.is_empty(): return _change(g, id, after)
    LoadCard.show_on(g.layer, id, out, _change.bind(g, id, after))

static func _change(g: Node, id: String, after: Callable) -> void:
    if not CarChange.into(id): return
    Sfx.play("depart", 0.0, 0.0, 1.0, null, -4.0)
    g.choice.erase("new")
    g.settle_in()
    if after.is_valid(): after.call()
    else: look_at(g, id)

# ---------- a new one has rolled in: two cars, which one do you take? The yellow one is new
static func _ask(g: Node, id: String) -> void:
    g._button_row(CarShop.name_of(id))
    var h := UI.hbox(8)
    var stay := pick_button("Keep", MyCars.driven(), false, "Keep driving the %s" % CarShop.called(MyCars.driven()))
    stay.pressed.connect(func():
        g.choice.erase("new")
        look_at(g, id))
    var take := pick_button("Drive", id, true, "Drive it now")
    take.pressed.connect(change.bind(g, id, func(): g._pick("first")))
    for b in [stay, take]: h.add_child(UI.grow(b))
    take.size_flags_stretch_ratio = 1.35
    g.sheet.add_child(h)

# A button with a car on it and one word: the one you are in, or the one you change into. What happens to a load is on it too: aboard = it rides along (its sign sits on the car), stays = it is left behind
# (its sign stands beside the car, under what becomes of it: the pin, it waits here; two arrows, back on the board; a cross, gone). Both are [[sign of the load, what becomes of it], ...].
static func pick_button(word: String, id: String, main: bool, says: String, aboard: Array = [], stays: Array = []) -> Button:
    var b := UI.skin_button("btn" if main else "spot", says)
    b.custom_minimum_size = Vector2(0, 104)
    b.set_meta("aboard", aboard)
    b.set_meta("stays", stays)
    b.draw.connect(func():
        var left := 8.0 if stays.is_empty() else 14.0 + stays.size() * 25.0
        var r := Rect2(left, 8, b.size.x - left - 8.0, 58)
        paint(b, r, id)
        for k in range(aboard.size()): _badge(b, Vector2(r.end.x - 25.0 * (aboard.size() - k) - 4.0, 42), aboard[k][0])
        for k in range(stays.size()):
            var at := Vector2(10.0 + k * 25.0, 42)
            _badge(b, at, stays[k][0])
            var bad: bool = stays[k][1] == "cross"
            UI.icon(b, stays[k][1], at + Vector2(3, -19), 17, UI.BAD if bad else (UI.DARK if main else UI.INK))
        b.draw_string(UI.font("stencil"), Vector2(6, 92), word.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 12.0, UI.fit_size(word.to_upper(), b.size.x - 20.0, 23, 14, "stencil"), UI.DARK if main else UI.INK))
    return b

static func _badge(c: CanvasItem, at: Vector2, sign_: String) -> void:
    c.draw_style_box(UI.box(UI.SLOT.get(sign_, UI.CHIP), 4, 0, Color("f2ead2")), Rect2(at, Vector2(23, 23)))
    UI.icon(c, sign_, at + Vector2(4, 4), 15, Color("f7f0dc"))

# ---------- its first parts: the cheapest next step of every slot, one tap each, until it can take a rough road
static func lit(g: Node) -> Dictionary:      # the one that is tried on
    var all := CarShop.first_parts()
    for it in all: if it.slot == g.choice.get("first", ""): return it
    return {} if all.is_empty() else all[0]

static func first_fill(g: Node) -> void:
    var need := int(CarShop.C().bare.first)
    var have := mini(need, CarShop.own_parts(MyCars.driven()))
    var row: HBoxContainer = g._back_row()
    row.add_child(UI.grow(UI.middle(pips(have, need))))
    var all := CarShop.first_parts()
    if all.is_empty():
        if AutoPick.unseen() or Game.state.cargo.is_empty(): g._go(AutoPick.to_jobs(), "", g.open_tab.bind("jobs"))
        else: g._go("Open the map", "", func(): g.get_parent().go("map"))
        return
    var it := lit(g)
    var cash := float(Game.state.cash)
    var tiles := []
    for p in all:
        tiles.append(g._part_tile(p.slot, int(p.i), p.slot == it.slot, p.name, UI.money(p.cost), UI.WARN if cash >= p.cost else UI.MUT, func():
            g.choice["first"] = p.slot
            g._look_at_tab()
            g.refresh()))
    g._board(tiles, 4)
    g.sheet.add_child(_numbers(GarageParts.changes(it.slot, int(it.i))))
    if cash < it.cost:
        g.sheet.add_child(_not_yet("coin", "", "%s / %s" % [UI.money(cash), UI.money(it.cost)], cash / float(it.cost), "%s of %s" % [UI.money(cash), UI.money(it.cost)]))
        g.pin_beside(g.sheet.get_child(-1), {"slot": it.slot, "i": int(it.i)})
        return
    var b: Button = g._go("Buy  %s" % UI.money(it.cost), "", func():
        if Game.buy_part(it.slot, int(it.i)):
            Sfx.play("buy")
            Sfx.soon(0.45, "fit")
        g.choice.erase("first")
        g._look_at_tab()
        g.refresh())
    b.accessibility_name = "Buy and fit it, %s" % UI.money(it.cost)

# What a part changes, before and after: with a sign for what it is where there is one that says it, in words otherwise.
const SIGNS := {"Ram damage to you": "ram", "Car health": "heart", "Miles on a tank": "pump", "Top speed": "speed", "Lane changes": "wheel", "Rounds that hit": "aim", "Hurt by zombies hanging on": "hand",
    "Damage a round": "shell", "Shots you carry": "rocket", "To fill it": "coin", "Burst of speed": "bolt", "Ready every": "clock"}
static func _numbers(rows: Array) -> Control:
    var p := UI.skinned("plate")
    var face: SkinBox = p.get_theme_stylebox("panel")
    face.content_margin_top = 6
    face.content_margin_bottom = 6
    var h := UI.hbox(0)
    p.add_child(h)
    for i in range(rows.size()):
        if i > 0:
            var bar := ColorRect.new()
            bar.color = Color(0.08, 0.09, 0.09, 0.4)
            bar.custom_minimum_size = Vector2(2, 40)
            h.add_child(UI.middle(bar))
        var r: Array = rows[i]
        var c := UI.space(0, 46)
        c.accessibility_name = "%s: %s, now %s" % [r[0], r[2], r[1]]
        c.draw.connect(_number.bind(c, r))
        h.add_child(UI.grow(c))
    return p

static func _number(c: Control, r: Array) -> void:
    var sign_: String = SIGNS.get(r[0], "")
    var was := String(r[1])
    var then := String(r[2])
    var fit := 1.0
    var head := 0.0 if sign_ == "" else 36.0
    var wide := head + UI.text_width(was, 21, "body") + 38.0 + UI.text_width(then, 29, "heavy")
    if wide > c.size.x - 6.0: fit = (c.size.x - 6.0) / wide
    var x := (c.size.x - wide * fit) / 2.0
    var y := 33.0
    if sign_ != "": UI.icon(c, sign_, Vector2(x, 23.0 - 14.0 * fit), 28.0 * fit, UI.DARK)
    else:
        c.draw_string(UI.font("bold"), Vector2(0, 14), r[0], HORIZONTAL_ALIGNMENT_CENTER, c.size.x, UI.fit_size(r[0], c.size.x - 4.0, 16, 13, "bold"), UI.DARK)
        y = 41.0
    x += head * fit
    c.draw_string(UI.font("body"), Vector2(x, y - 2.0), was, HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * fit), UI.DARK_MUT)
    x += UI.text_width(was, 21, "body") * fit + 7.0 * fit
    var a := Vector2(x, y - 9.0)
    c.draw_polyline(PackedVector2Array([a, a + Vector2(22, 0) * fit, a + Vector2(15, -6) * fit, a + Vector2(22, 0) * fit, a + Vector2(15, 6) * fit]), UI.DARK, 2.4, true)
    c.draw_string(UI.font("heavy"), Vector2(x + 31.0 * fit, y), then, HORIZONTAL_ALIGNMENT_LEFT, -1, int(29 * fit), UI.DARK_GOOD)

# So many of its own upgrades out of the ones it needs: a socket for each, filled or empty. Green once it is through.
static func pips(have: int, need: int, s := 19.0, color := UI.ACC) -> Control:
    var c := UI.space(26.0 + need * s, 30)
    c.accessibility_name = "%d of its first %d upgrades" % [have, need]
    c.draw.connect(func():
        UI.icon(c, "spanner", Vector2(0, 5), 20, UI.GOOD if have >= need else UI.INK)
        for i in range(need):
            var r := Rect2(27.0 + i * s, 8, s - 4.0, 14)
            c.draw_style_box(UI.box(Color("0d0e0f"), 3, 0, UI.LINE), r)
            if i < have: c.draw_style_box(UI.box(UI.MARK if have >= need else color, 2, 0), r.grow(-2.0)))
    return c

# ---------- Jobs: one line, when a load waits here that is not to be seen among the tags, or when another car of yours could take more of this board. shown = the spot whose tags are up
static func line(g: Node, shown := "") -> void:
    var wait := Waiting.at(Game.state.at)
    wait.sort_custom(func(a, b): return Early.owed(a) > Early.owed(b))
    for j in wait:
        var spot := Spots.of(j)
        if spot != "" and spot == shown and Game.slot_job(spot) == null: continue      # (it hangs there, first of all)
        var kind := spot if spot != "" else String(j.get("made", j.slot))
        if spot == "":
            var fits := Boards.who_takes(j)
            return _line(g, "clock", [kind], UI.money(Early.owed(j)), fits, "%s waits here%s" % [j.name, " for the %s" % CarShop.called(fits) if fits != "" else ""], open.bind(g, fits))
        return _line(g, "clock", [kind], UI.money(Early.owed(j)), "", "%s waits here" % j.name, g._pick.bind(spot))
    var more := Boards.more()
    if more.is_empty(): return
    var kinds := []
    for j in more.jobs: if not kinds.has(String(j.slot)): kinds.append(String(j.slot))
    _line(g, "", kinds, "+%d" % more.jobs.size(), more.car, "%d more fit%s the %s" % [more.jobs.size(), "s" if more.jobs.size() == 1 else "", CarShop.called(more.car)], open.bind(g, more.car))

# [clock] [what goes where] $1,785 ............ [the car that can take it] >
static func _line(g: Node, sign_: String, kinds: Array, text: String, car: String, says: String, act: Callable) -> void:
    var b := UI.skin_button("spot", says)
    b.custom_minimum_size = Vector2(0, 46)
    b.draw.connect(func():
        var x := 13.0
        if sign_ != "":
            UI.icon(b, sign_, Vector2(x, 13), 20, UI.GOOD)
            x += 28.0
        for k in kinds:
            b.draw_style_box(UI.box(UI.SLOT.get(k, UI.CHIP), 3, 0), Rect2(x, 11, 24, 24))
            UI.icon(b, k, Vector2(x + 4.0, 15), 16, UI.INK)
            x += 29.0
        b.draw_string(UI.font("heavy"), Vector2(x + 4.0, 31), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.INK)
        if car != "": paint(b, Rect2(b.size.x - 112.0, 4, 82, 38), car)
        b.draw_string(UI.font("heavy"), Vector2(b.size.x - 24.0, 31), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.MUT))
    b.pressed.connect(act)
    g.sheet.add_child(b)

# ---------- said once, when they go on sale: a cream strip on top of the drawer, like a first-time hint, with the new cars on it. True when it is there
static func tell(g: Node) -> bool:
    if g.tab != "custom" or g.sel in ["cars", "settings"]: return false
    var page := "%s %s" % [g.tab, g.sel]
    if g.told.get("page", "") != page: g.told = {"page": page, "new": []}
    if g.told.new.is_empty():
        g.told.new = CarShop.untold()
        if g.told.new.is_empty(): return false
        CarShop.tell()
    var new: Array = g.told.new
    var line := UI.space(0, 44)
    line.accessibility_name = words(new)
    line.set_meta("tells", true)
    line.draw.connect(func():
        var some := new.slice(0, 3)
        var wide := 112.0 + some.size() * 82.0
        var r := Rect2((line.size.x - wide) / 2.0, 0, wide, 42)
        line.draw_style_box(UI.box(Color(0, 0, 0, 0.4), 5, 0), Rect2(r.position + Vector2(1, 2), r.size))
        line.draw_style_box(UI.box(UI.INK, 5, 0), r)
        line.draw_string(UI.font("stencil"), r.position + Vector2(12, 29), "FOR SALE", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UI.DARK_GOOD)
        for k in range(some.size()): paint(line, Rect2(r.position + Vector2(108.0 + k * 82.0, 3), Vector2(76, 36)), some[k]))
    g.sheet.add_child(line)
    g.sheet.move_child(line, 0)
    return true

static func words(new: Array) -> String:      # "The pickup and the convertible are for sale"
    if new.size() > 2: return "%d more cars are for sale now" % new.size()
    return "The %s %s for sale now" % [" and the ".join(new.map(CarShop.called)), "is" if new.size() == 1 else "are"]
