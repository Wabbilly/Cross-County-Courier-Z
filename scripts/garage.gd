extends Node3D
# Home screen: the car in the depot garage. Jobs loads the trunk, back seat and trailer from this depot's board; Customize
# upgrades and paints the car; Service fixes, fuels and reloads. The yellow button is always the next step.
# The frame (top plate, drawer, tabs) is scripts/screen_frame.gd, the look is scripts/ui.gd, the room is scripts/garage_room.gd.

const TABS := [["jobs", "Jobs"], ["custom", "Customize"], ["service", "Service"]]
# What has a page of its own, after the car's cargo spots: id, label, kind, tab, row its placard stands in (-1 above the car, 1 below, 0 no placard). Where each is on the
# car, and where the camera stands for it, is in the car's file (scripts/cars, "garage").
const PLACES := [
    ["engine", "Engine", "group", "custom", -1], ["paint", "Paint", "paint", "custom", -1], ["gun", "Gun", "group", "custom", -1], ["extras", "Exclusives", "extras", "custom", -1],
    ["armor", "Armor", "group", "custom", 1], ["crew", "Crew", "group", "custom", 1], ["wheels", "Wheels", "group", "custom", 1], ["rockets", "Rockets", "group", "custom", 1],
    ["parts", "Parts you own", "inventory", "custom", 0], ["cars", "Cars", "cars", "custom", 0], ["first", "First parts", "first", "custom", 0], ["settings", "Settings", "settings", "", 0]]
const TAG_GAP := 6.0
const TAG_CLEAR := 22.0
const EDGE := 8.0
const CHIP_COLOR := {"red": Color("c23522"), "green": Color("1c5a33"), "dark": Color("2b2f31"), "amber": Color("7a5410")}

var rig: CarRig
var spots := []          # all of them for this car: [id, label, point on the car (car space), kind, tab, row]
var room: GarageRoom
var cam: Camera3D
var yaw := 0.656
var pitch := 0.189
var dist := 9.76
var focus := Vector3(-0.25, 0.92, 0.7)
var goal := {"yaw": 0.656, "pitch": 0.189, "dist": 9.76, "focus": Vector3(-0.25, 0.92, 0.7)}
var tab := "jobs"
var sel := ""            # the spot whose sheet is open, "" for the tab's own sheet
var sub := {}            # group id -> which of its slots the sheet is showing
var choice := {}         # slot -> the part, tag, paint or livery picked out on its board
var trying := true       # the picked part is shown on the car (false: the car as it is)
var paint_page := "color"
var paint_at := 0          # how far down its list is (-1: at what is picked)
var pins := {}
var pin_root: Control
var pin_lines := []      # [point on the car, edge of its placard, lit], drawn behind the placards
var layer: CanvasLayer
var frame: ScreenFrame
var strip_slot: Control  # the top plate and the drawer: placards keep between them
var bottom: PanelContainer
var sheet: VBoxContainer
var over: Control        # what floats over the scene: the Yours / new part switch
var crew_aboard := false      # the trip test puts the crew back in their seats to look at their hands
var settings := SettingsSheet.new()
var hint := {}                # the first-time hint on this page (Hints.strip)
var guide_says := ""          # a last word of the guided start, up until the page changes (scripts/guide.gd)
var guide_skip: Button
var drop_armed := false       # dropping a load for good needs a second tap
var scroll_at := 0.0
var were_off := []            # the parts that were torn off when the car was last drawn: what is no longer among them has just been bolted back on
var just_loaded := ""         # the spot a load has just gone into: it stays open for a moment
var press := Vector2.INF      # where a finger went down on the room, until it moves
var cars_up := {}             # the other cars that have stood here on the page Cars: id -> its rig, out of sight (scripts/garage_cars.gd)
var arrival: CarArrival       # a new car rolling in (scripts/car_arrival.gd)
var told := {}                # the line that other cars are for sale now, and the page it is on

func _ready() -> void:
    _find_spots()
    room = GarageRoom.new()
    add_child(room)
    room.set_town(String(Game.towns[Game.state.at].name))
    rig = CarRig.new()
    rig.close_up = true
    add_child(rig)
    cam = Camera3D.new()
    cam.environment = room.env
    cam.keep_aspect = Camera3D.KEEP_WIDTH
    add_child(cam)
    layer = CanvasLayer.new()
    add_child(layer)
    pin_root = Control.new()
    pin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    pin_root.draw.connect(_draw_pin_lines)
    layer.add_child(pin_root)
    frame = ScreenFrame.new()
    frame.curtains = true
    layer.add_child(frame)
    frame.tab_picked.connect(open_tab)
    strip_slot = frame.plate
    bottom = frame.bottom
    sheet = frame.sheet
    over = UI.space()
    over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    frame.gap.add_child(over)
    AutoPick.visit()      # the empty spots, once a visit (scripts/auto_pick.gd)
    var start: Dictionary = get_parent().get("opening") if get_parent().get("opening") is Dictionary else {}      # where another screen asked to land
    tab = String(start.get("tab", Guide.tab() if Guide.up() else "jobs"))
    if Guide.up(): guide_skip = GuideCard.skip_button(pin_root, refresh)
    _look_at_tab()
    refresh()
    if start.has("part"): open_thing(start.part)      # the upgrade the arrival board said you can afford, or a boss's checklist
    await get_tree().process_frame
    _place_camera(1.0)
    Store.changed.connect(refresh)
    Store.at_depot()      # the one place a forced ad may show: parked at a depot, after a run

func _find_spots() -> void:      # what the car you drive has a page or a placard for
    var car := Game.car()
    spots = []
    for q in car.spots.map(func(s): return [s.id, s.name, "slot", "jobs", -1]) + PLACES: spots.append([q[0], q[1], car.garage.pins.get(q[0], Vector3.ZERO), q[2], q[3], q[4]])

func settle_in() -> void:      # you have changed into another of your cars (GarageCars): this is the garage of that one now
    _find_spots()
    sub = {}
    room.trailer_kind = "?"      # (it hangs on another ball)

# ---------- building the screen
func refresh() -> void:
    if not is_instance_valid(frame):
        return
    frame.tab = tab if sel != "settings" else ""
    frame.alert = ScreenFrame.needs_service()
    if Guide.now() == "after" and tab == "custom" and sel != "settings": Guide.put("buy")
    if Guide.now() == "buy" and Guide.has_one(): Guide.done()      # (he has bought one already)
    frame.point = Guide.tab()
    frame.refresh()
    _show_car()
    _fill_pins()
    for c in over.get_children():
        UI.drop(c)
    frame.clear()
    match tab if sel == "" else String(_spot(sel)[3]):
        "jobs": _jobs_home()
        "custom": _custom_home()
        "service": _service()
        "slot": _slot_sheet(sel)
        "group": _group_sheet(sel)
        "inventory": _inventory_sheet()
        "settings": _settings_sheet()
        "paint": GaragePaint.fill(self)
        "extras": _extras_sheet()
        "cars": GarageCars.fill(self)
        "first": GarageCars.first_fill(self)
    if _guide() or GarageCars.tell(self): return
    Hints.strip(hint, "%s %s" % [tab, sel], _hints(), sheet)

# ---------- the guided start (note N51, scripts/guide.gd). True when it has the page: no hint then.
func _guide() -> bool:
    if Guide.just_done:
        Guide.just_done = false
        guide_says = "That's all there is to it. The road is yours"
        if is_instance_valid(guide_skip): guide_skip.queue_free()
    if guide_says != "":
        var line := Hints.Line.new({"id": "guide", "icon": "check" if Guide.now() == "" else "coin", "text": guide_says})
        line.custom_minimum_size = Vector2(0, 28)
        sheet.add_child(line)
        sheet.move_child(line, 0)
        return true
    if not Guide.up() or sel == "settings": return false
    var b := _yellow()
    if b == null: return true
    match Guide.now():
        "first":
            if tab != "jobs" or sel != "": pass
            elif Game.state.cargo.is_empty(): GuideCard.over(b, Hints.text(Hints.def("job")))
            else:
                var n: int = Game.state.cargo.size()
                GuideCard.over(b, "This load was picked for you" if n == 1 else "These loads were picked for you", "Rather do it yourself? The switch is above")
                for id in ["auto", "job"]: Hints.mark(id)      # (that was their line)
        "after":
            if tab == "service": GuideCard.over(b, "Fix, fuel and reload before every drive" if Depot.bill() > 0.0 else "Now spend what you earned")
        "buy":
            if _guide_home(): GuideCard.over(b, "Your first upgrade: pick one and pay for it" if Guide.offer(float(Game.state.cash)).size() > 1 else "Your first upgrade: this one you can pay for")
            elif sel in Guide.GROUPS and b.accessibility_name.begins_with("Buy"): GuideCard.ring(b)
    return true

func _yellow() -> Button:      # the next step of the page: the last one in the drawer, alone or beside a pin
    for i in range(sheet.get_child_count() - 1, -1, -1):
        var c := sheet.get_child(i)
        for b in ([c] if c is Button else c.get_children()):
            if b is Button and b.custom_minimum_size.y == 62.0 and not b.disabled: return b
    return null

func _guide_home() -> bool: return Guide.now() == "buy" and tab == "custom" and sel == "" and not Guide.offer(float(Game.state.cash)).is_empty()

func _lit() -> Dictionary:      # the part that is tried on because its tile is lit: on the guide's page and on that of a new car's first parts
    return _guide_pick() if _guide_home() else (GarageCars.lit(self) if sel == "first" else {})

func _guide_pick() -> Dictionary:      # the one of the two that is lit
    var all := Guide.offer(float(Game.state.cash))
    for it in all: if it.slot == choice.get("guide", ""): return it
    return all[0]

# Customize as the guide shows it: the next engine and the next gun side by side, what each does, and buying the lit one.
func _guide_custom() -> void:
    var all := Guide.offer(float(Game.state.cash))
    var it := _guide_pick()
    _button_row("Engine or gun?" if all.size() > 1 else String(it.name))
    var tiles := []
    for p in all:
        tiles.append(_part_tile(p.slot, int(p.i), p.slot == it.slot, p.name, "%s, %s" % [UI.money(p.cost), Guide.does(p.slot)], UI.WARN, _guide_choose.bind(p.slot)))
    _board(tiles, 2, 108.0)
    _before_after(GarageParts.changes(it.slot, int(it.i)), false)
    _go("Buy and fit it", "%s, leaves you %s" % [UI.money(it.cost), UI.money(float(Game.state.cash) - float(it.cost))], func():
        if Game.buy_part(it.slot, int(it.i)):
            Sfx.play("buy")
            Sfx.soon(0.45, "fit")
        choice = {}
        _look_at_tab()
        refresh())

func _guide_choose(slot: String) -> void:
    choice["guide"] = slot
    _look_at_tab()
    refresh()

# Nothing in reach: it says so once, stays out of the way, and comes back after the next run.
func _guide_wait() -> void:
    guide_says = "Short of a part for now. One more run"
    Guide.put("later")
    if is_instance_valid(guide_skip): guide_skip.queue_free()
    frame.point = ""
    frame.refresh()

# What this page has to explain, once.
func _hints() -> Array:
    var out := []
    match "jobs" if Spots.ids().has(sel) else (sel if sel != "" else tab):
        "jobs":
            if AutoPick.on() and sel == "": out.append("auto")
            if float(Game.state.stats.miles) <= 0.0 and Game.state.cargo.is_empty(): out.append("job")
            if Game.state.cargo.any(func(j): return float(j.cond) < float(Game.CFG.cargo.full_pay)): out.append("damaged")
            if int(Game.state.runs) > 0:
                if _filling() != "" and Game.board_for(_filling()).any(func(j): return String(j.get("special", "")) != ""): out.append("brass")
                out.append("late")
        "service":
            if float(Game.state.cash) < 0.0: out.append("owe")
            var about := {"health": "health", "ammo": "handgun", "gas": "topup"}
            for r in Depot.rows():
                if float(r.share) < 0.995 and about.has(r.id): out.append(about[r.id])
        "custom", "armor", "engine", "gun", "rockets", "wheels", "crew":
            if sel != "" or Game.slots().any(func(s): return Game.owned_count(s) > 1): out.append("parts")
            if sel != "" and Savings.pin().is_empty() and int(Game.state.runs) > 0: out.append("pin")
        "extras": out.append("exclusive")
    return out

func _spot(id: String) -> Array:
    for s in spots:
        if s[0] == id: return s
    return []

# The car with whatever is being tried on.
func _show_car() -> void:
    if GarageCars.show(self): return      # (another one of the cars is being looked at)
    var look: Dictionary = Game.look()
    var it := _lit()
    if not it.is_empty():
        var what: String = {"tank": "fuel", "wheels": "rim"}.get(it.slot, it.slot)
        if look.has(what): look[what] = int(it.i) + (1 if it.slot in ["engine", "gun"] else 0)
    if sel in ["armor", "engine", "gun", "rockets", "wheels", "crew"] and trying:
        var slot := _open_slot(sel)
        if slot == "stance":
            look.stance = int(choice.get("stance", Game.state.stance))
        else:
            var i := _picked(slot)
            match slot:
                "tank": look.fuel = i
                "wheels": look.rim = i
                "engine", "gun": look[slot] = i + 1
                "handgun": look.driver_handgun = i == 1
                "gloves", "shades": look[slot] = i == 1
                _:
                    if look.has(slot): look[slot] = i      # front, plate, win, roof
                    if slot == "warhead" and int(look.rocket) == 0: look.rocket = 1
    elif sel == "paint" and trying and paint_page != "finish":
        if paint_page == "color":
            look.paint = String(Game.paint_def(_picked_paint()).color)
        elif paint_page == "nose": look.nose = GaragePaint.picked(self, "nose")
        else:
            look.livery = Game.livery_look(_picked_livery())[0]
            look.stripe = Game.livery_look(_picked_livery())[1]
    elif sel == "extras" and trying and not _picked_extra().is_empty():
        var id := String(_picked_extra()[1])
        if not look.extras.has(id): look.extras.append(id)
    rig.whole = _under_new_part()
    rig.apply(look)
    var off: Array = rig.car.zones.keys().filter(func(z): return Game.zone_torn(z))
    var back := were_off.filter(func(z): return not off.has(z))
    were_off = off
    if not back.is_empty(): rig.bolt_on(back)
    rig.rocket_out = sel == "rockets"
    rig.nose_out = sel == "gun" and _open_slot("gun") == "headgun"      # run out so they can be seen
    for id in ["Headlamp_L", "Headlamp_R"]: rig.open_part(id, sel == "paint" and paint_page == "nose" and int(look.get("nose", 0)) == 1)      # (headlights that pop up)
    var aboard: Array = rig.car.garage.get("aboard", {}).get(_open_slot("gun") if sel == "gun" else sel, [])      # (who is in it all the same, on this page)
    for id in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]:      # parked: the crew stands beside the car
        var c := rig.part(id)
        if c: c.visible = crew_aboard or aboard.any(func(who): return id.begins_with(who))
    var tow = Game.slot_job("trailer")
    var towing: bool = tab == "jobs" and sel != "settings" and tow != null
    room.set_trailer(String(tow.trailer) if towing else "", String(tow.name) if towing else "")
    var view := tab
    if sel == "crew": view = "crew"
    elif sel == "armor" and _open_slot("armor") in ["plate", "win"]: view = "clear"      # seen from the side where they would stand
    elif not aboard.is_empty(): view = "clear"
    room.place(view, look)

# Parts are tried on the car as it stands, damage and all (note N46). Only a panel that has been torn off and carries the part being tried is there again for as
# long as that lasts, or there would be nothing to see. With the switch on "Yours", and once the part is bought, it is the real car again.
func _under_new_part() -> Array:
    if not trying: return []
    var out := []
    var zones: Dictionary = rig.car.zones
    var under := func(what: String) -> Array: return zones.keys().filter(func(z): return zones[z].get("on", []).has(what))      # the panels that carry that
    match sel:
        "armor", "engine":
            var slot := _open_slot(sel)
            if _picked(slot) != Game.fitted(slot): out = under.call(slot)
        "paint":
            if paint_page == "nose": out = under.call("nose") if GaragePaint.picked(self, "nose") != int(Game.state.nose) else []
            elif paint_page == "livery" and _picked_livery() != String(Game.state.livery): out = under.call("livery")
        "extras":
            var e := _picked_extra()
            if not e.is_empty() and not _extra_on("part", e[1]): out = [CarExtras.zone_of(rig.car, e[1])]
    return out.filter(func(z): return Game.zone_torn(z))

func _button_row(title: String, right: Control = null) -> void:      # the line on top of the drawer: what this is, and the settings gear
    var row := UI.hbox(6)
    row.custom_minimum_size.y = 30
    var t := UI.shaded(UI.line(title, 23, UI.INK, "bold"))
    row.add_child(UI.middle(UI.grow(t)))
    if right: row.add_child(UI.middle(right))
    var gear := Button.new()
    gear.flat = true
    gear.focus_mode = Control.FOCUS_NONE
    gear.accessibility_name = "Settings"
    gear.custom_minimum_size = Vector2(38, 30)
    gear.pressed.connect(_pick.bind("settings"))
    var sign_ := UI.space(38, 44)
    sign_.position = Vector2(0, -7)
    sign_.draw.connect(func(): UI.icon(sign_, "gear", Vector2(12, 11), 22, UI.MUT))
    gear.add_child(sign_)
    row.add_child(gear)
    sheet.add_child(row)

func _note(text: String, color := UI.MUT) -> Label:
    return UI.line(text, 17, color, "body", HORIZONTAL_ALIGNMENT_RIGHT)

func _hint(text: String) -> Label:      # a short note beside a title, as wide as its words
    var l := _note(text)
    l.custom_minimum_size.x = UI.text_width(text, 17) + 3.0
    return l

func _go(title: String, sub_line: String, act: Callable, on := true) -> Button:
    var b := UI.go_button(title, sub_line, on)
    b.pressed.connect(act)
    sheet.add_child(b)
    return b

func _back_row(title := "") -> HBoxContainer:      # back to the tab's own sheet; the caller adds the rest of the row
    var row := UI.hbox(5)
    var b := UI.skin_button("spot", "Back")
    b.custom_minimum_size = Vector2(44, 46)
    b.pressed.connect(_pick.bind(""))
    var sign_ := UI.space()
    sign_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    sign_.draw.connect(func(): sign_.draw_polyline(PackedVector2Array([Vector2(26, 13), Vector2(17, 23), Vector2(26, 33)]), UI.INK, 3.4, true))
    b.add_child(sign_)
    row.add_child(b)
    if title != "":
        var t := UI.shaded(UI.line(title, 23, UI.INK, "bold"))
        t.add_theme_stylebox_override("normal", UI.box(Color("14110f"), 2, 4))      # covers the drawer's slide behind the words
        row.add_child(UI.middle(UI.grow(t)))
    sheet.add_child(row)
    return row

func open_tab(id: String) -> void:
    if id == "map":
        get_parent().go("map")
        return
    guide_says = ""
    tab = id
    _pick("")
    _look_at_tab()

# Opens a spot's sheet ("" goes back to the tab). Picking the open one closes it.
func _pick(id: String) -> void:
    var was := sel
    if just_loaded != "":
        just_loaded = ""
        _look_at_tab.call_deferred()
    sel = "" if id == sel else id
    guide_says = ""
    if sel != "" and String(_spot(sel)[4]) != "":
        tab = String(_spot(sel)[4])
    settings.reset_armed = false
    drop_armed = false
    trying = true
    if sel != was:
        choice = {}
        paint_at = 0
        scroll_at = 0.0
        _look_at_tab()
    refresh()

func _view(id: String) -> void:
    var v: Array = rig.car.garage.views[id]
    goal = {"yaw": v[0], "pitch": v[1], "dist": v[2], "focus": v[3]}

func _look_at_tab() -> void:
    var open := sel
    var into := _opened()
    var views: Dictionary = rig.car.garage.views
    for s in rig.car.spots: if s.has("opens"): rig.open_part(s.opens, into == s.id)
    var guided := String(_lit().get("slot", ""))
    rig.open_part(rig.car.engine.lid, open == "engine" or guided in ["engine", "boost", "trans"])
    if open in ["armor", "engine", "gun", "rockets", "wheels", "crew"]:
        var slot := _open_slot(open)
        _view(slot if views.has(slot) else open)
    elif guided != "":
        _view(guided if views.has(guided) else ("engine" if guided in ["boost", "trans"] else "gun"))
    elif open == "paint":
        _view("nose" if paint_page == "nose" and views.has("nose") else "paint")
    elif open == "extras":
        var e := _picked_extra()
        _view("paint" if e.is_empty() else String(rig.car.extras.get(e[1], {}).get("view", "tail")))
    elif tab == "jobs" and open == "trailer" and Game.slot_job("trailer") != null:
        _view("trailer")
    elif views.has(into) and into != "trailer":
        _view(into + "_towing" if views.has(into + "_towing") and Game.slot_job("trailer") != null else into)
    else:
        _view(tab)

# The storage spot that stands open (note N47): the one being filled or looked into, and for a moment the one something has just been put in.
func _opened() -> String:
    if tab != "jobs" or sel == "settings": return ""
    return just_loaded if sel == "" and just_loaded != "" else _filling()

func _put_in(slot: String) -> void:
    just_loaded = slot
    get_tree().create_timer(float(Game.CFG.lid_stays)).timeout.connect(func():
        if not is_inside_tree() or just_loaded != slot: return
        just_loaded = ""
        _look_at_tab())

# ---------- Jobs
# The spot being filled: the open one, or on the tab's own sheet the first empty one with a job you can take (only until something is loaded).
func _filling() -> String:
    if sel in Spots.ids():
        return sel
    if not Game.state.cargo.is_empty():
        return ""
    var waits := Waiting.first()
    if not waits.is_empty(): return Spots.of(waits[0])      # what has been waiting here comes before anything new
    if not Early.pick().is_empty(): return Spots.of(Early.pick())      # early on: the best paid one that is done in one drive
    for slot in Spots.ids():
        if Game.board_for(slot).any(func(j): return Game.job_reach(j).ok):
            return slot
    return ""

func _jobs_home() -> void:
    var slot := _filling()
    if slot != "":
        _tags_sheet(slot)
    elif Game.state.cargo.is_empty():
        _button_row("No loads in range", _auto_button())
        GarageCars.line(self)
        _go("Open the map", "every depot has its own board", func(): get_parent().go("map"))
    else:
        _loaded_sheet()

# The switch for auto-pick (note N52, scripts/auto_pick.gd). On fills the empty spots right away, off leaves everything where it is.
func _auto_button() -> Control:
    return AutoPick.button(func():
        var had: int = Game.state.cargo.size()
        AutoPick.flip()
        if Game.state.cargo.size() > had:
            Sfx.play("load", 0.04)
            choice = {}
            sel = ""
            _look_at_tab()
        refresh())

# Everything on board, one plate per spot, and the way out.
func _loaded_sheet() -> void:
    var jobs: Array = Game.state.cargo
    var total := 0.0
    for j in jobs: total += Early.owed(j)
    var drops: Array = Game.drops()
    AutoPick.saw()
    _button_row("%s on board" % UI.money(total), _auto_button())
    GarageCars.line(self)
    for slot in Spots.ids():
        sheet.add_child(_slot_plate(slot))
    var plan: Dictionary = Game.plan_drive(drops[0].town)
    _go("Open the map", "%s, %s miles" % [Game.towns[plan.run.to].name, UI.miles(plan.run.miles)] if plan.kind != "far" else String(Game.towns[drops[0].town].name), func(): get_parent().go("map"))

func _slot_plate(slot: String) -> Button:
    var j = Game.slot_job(slot)
    var n: int = Game.board_for(slot).size()
    var b := UI.skin_button("plate", "%s: %s" % [Spots.title(slot), String(j.name) + " to " + String(Game.towns[j.dest].name) if j != null else ("empty, " + UI.count(n, "job") if n > 0 else "empty, nothing here")])
    b.custom_minimum_size = Vector2(0, 66)
    b.pressed.connect(_pick.bind(slot))
    var row := UI.hbox(12)
    var hole := UI.space(42, 42)
    hole.draw.connect(func():
        _hole(hole, Rect2(0, 0, 42, 42))
        hole.draw_rect(Rect2(0, 3, 42, 39), UI.SLOT[slot] if j != null else Color(UI.SLOT[slot], 0.35))
        UI.icon(hole, "check" if j != null else slot, Vector2(9, 10), 24, UI.INK if j != null else UI.MUT))
    row.add_child(UI.middle(hole))
    var v := UI.vbox(-2)
    v.alignment = BoxContainer.ALIGNMENT_CENTER
    var where: String = Spots.title(slot) if j == null else "%s by %s" % [Game.towns[j.dest].name, UI.day(float(j.due))]
    v.add_child(UI.stamped(UI.line(String(j.name) if j != null else where, 23, UI.DARK, "heavy")))
    if j != null: v.add_child(UI.stamped(UI.line(where, 18, UI.DARK, "bold")))
    row.add_child(UI.grow(v))
    var side := UI.vbox(-2)
    side.alignment = BoxContainer.ALIGNMENT_CENTER
    side.custom_minimum_size.x = 76
    if j != null:
        side.add_child(UI.stamped(UI.line(UI.money(Early.owed(j)), 25, UI.DARK, "heavy", HORIZONTAL_ALIGNMENT_RIGHT)))
        if float(j.cond) < 100.0:
            side.add_child(UI.stamped(UI.line("%d%%" % int(ceil(float(j.cond))), 17, UI.DARK_BAD, "bold", HORIZONTAL_ALIGNMENT_RIGHT)))
    else:
        side.add_child(UI.stamped(UI.line(UI.count(n, "job") + "  ›" if n > 0 else "no jobs", 19, UI.DARK, "heavy", HORIZONTAL_ALIGNMENT_RIGHT)))
    row.add_child(side)
    _inside(b, row, 22, 4)
    return b

func _hole(c: Control, r: Rect2) -> void:      # a dark window cut in the steel
    c.draw_rect(r.grow(1.0), Color(1, 1, 1, 0.22))
    c.draw_rect(r, Color("0d0e0f"))
    c.draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color(0, 0, 0, 0.7))

func _inside(b: Button, row: Control, side_gap: int, top_gap: int) -> void:      # lays a row of things over the face of a button
    var m := UI.pad(row, side_gap, top_gap, side_gap, top_gap)
    m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    b.add_child(m)

func _slot_sheet(slot: String) -> void:
    if Game.slot_job(slot) != null:
        _load_sheet(slot)
    elif Game.board_for(slot).is_empty():
        _button_row("%s: no jobs" % Spots.title(slot))
        GarageCars.line(self, slot)
        var other := ""
        for s in Spots.ids():
            if other == "" and Game.slot_job(s) == null and not Game.board_for(s).is_empty(): other = s
        if other != "":
            _go("See the %s" % Spots.title(other).to_lower(), UI.count(Game.board_for(other).size(), "job") + " here", _pick.bind(other))
        else:
            _go("Open the map", "", func(): get_parent().go("map"))
    else:
        _tags_sheet(slot)

# Does this job go where the car is going anyway? "same drop as the lumber", "on the way to Dallas" or "".
func _along(j: Dictionary) -> String:
    for c in Game.state.cargo:
        if c.dest == j.dest:
            return "same drop as the %s" % String(c.name).to_lower()
    for c in Game.state.cargo:
        var straight: float = Game.depot_miles(Game.state.at, c.dest)
        if Game.depot_miles(Game.state.at, j.dest) + Game.depot_miles(j.dest, c.dest) <= straight * float(Game.CFG.jobs.same_way):
            return "on the way to %s" % Game.towns[c.dest].name
    return ""

# This depot's jobs for a spot: what waits here for you, the one picked for a new player (Early.pick), then the ones you can take, then by pay.
func _board_in_order(slot: String) -> Array:
    var out: Array = Game.board_for(slot)
    var ok := {}
    for j in out: ok[int(j.id)] = bool(Game.job_reach(j).ok)
    var lead := int(Early.pick().get("id", -1))
    out.sort_custom(func(a, b):
        if Waiting.here(a) != Waiting.here(b): return Waiting.here(a)      # what waits here for you, first of all
        if (int(a.id) == lead) != (int(b.id) == lead): return int(a.id) == lead
        if ok[int(a.id)] != ok[int(b.id)]: return ok[int(a.id)]
        return float(a.pay) > float(b.pay))
    return out

func _tags_sheet(slot: String) -> void:
    var board := _board_in_order(slot)
    var i := clampi(int(choice.get(slot, 0)), 0, board.size() - 1)
    _button_row("%s, %s" % [Spots.title(slot), UI.count(board.size(), "job")] + (" ›" if board.size() > 3 else ""), _auto_button())
    GarageCars.line(self, slot)
    var w := floorf((minf(frame.size.x, UI.WIDE) - 32.0 - 16.0) / 3.0)
    var strip := UI.space(board.size() * (w + 8.0) - 8.0, 246)
    for k in range(board.size()):
        var t := _job_tag(board[k], w, k, k == i)
        t.position = Vector2(k * (w + 8.0), 5)
        t.pressed.connect(func():
            choice[slot] = k
            refresh())
        strip.add_child(t)
    var scroll := _side_scroll(strip, 246)
    sheet.add_child(scroll)
    var j: Dictionary = board[i]
    var reach := Depot.reach_line(j, false)
    var near := _along(j)
    if reach[1]:
        _go("Too far", reach[0], func(): pass, false)
    else:
        _go("Load %s" % j.name, "%s, %s" % [UI.money(j.pay), near if near != "" else reach[0]], func():
            if Game.take_job(int(j.id)):
                Sfx.play("load", 0.04)
                _put_in(slot)
            choice = {}
            sel = ""
            _look_at_tab()
            refresh())

func _side_scroll(inner: Control, h: float) -> ScrollContainer:
    var s := ScrollContainer.new()
    s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    s.custom_minimum_size.y = h
    s.clip_contents = false
    s.add_child(inner)
    s.get_h_scroll_bar().value_changed.connect(func(v): scroll_at = v)
    var back := scroll_at
    s.set_deferred("scroll_horizontal", int(back))
    return s

# A job as a steel tag on a hook: what it pays, what it is, where it goes, and what it takes.
func _job_tag(j: Dictionary, w: float, k: int, on: bool) -> Button:
    var r: Dictionary = Game.job_reach(j)
    var town := String(Game.towns[j.dest].name)
    var far: bool = not r.ok
    var b := Button.new()
    b.focus_mode = Control.FOCUS_NONE
    b.mouse_filter = Control.MOUSE_FILTER_PASS      # a sideways drag scrolls the row
    b.accessibility_name = "%s to %s, %s, %d miles, due %s" % [j.name, town, UI.money(j.pay), int(j.miles), UI.day(float(j.due))]
    b.size = Vector2(w, 236)
    b.custom_minimum_size = b.size
    b.pivot_offset = Vector2(w / 2.0, 17)
    b.rotation = deg_to_rad([-0.8, 0.6, -0.5, 0.7][k % 4])
    for st in ["normal", "hover", "pressed", "disabled"]:
        b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
    b.pressed.connect(func(): Sfx.play("click", 0.05, 0.03))
    var pic := UI.art(["tagA", "tagC", "tagD"][k % 3])
    b.draw.connect(func():
        var shape := PackedVector2Array([Vector2(w * 0.165, -1), Vector2(w * 0.835, -1), Vector2(w + 1, 25), Vector2(w + 1, 237), Vector2(-1, 237), Vector2(-1, 25)])
        for q in range(4):
            b.draw_colored_polygon(Transform2D(0, Vector2(2 + q * 0.6, 4 + q * 2.0)) * shape, Color(0, 0, 0, 0.16))
        if on:
            b.draw_colored_polygon(Transform2D(0, Vector2(1.035, 1.022), 0, Vector2(-w * 0.0175, -2.6)) * shape, UI.ACC)
        b.draw_texture_rect(pic, Rect2(0, 0, w, 236), false, Color(0.62, 0.62, 0.62) if far else (Color("ffdfa0") if String(j.get("special", "")) != "" else Color.WHITE))      # what only this region ships hangs on a brass tag
        b.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.165, 1), Vector2(w * 0.835, 1), Vector2(w - 1, 25), Vector2(w - 1, 31), Vector2(1, 31), Vector2(1, 25)]), Color(UI.SLOT[Spots.of(j)], 0.45 if far else 0.9))      # the paint of its spot on the car
        b.draw_circle(Vector2(w / 2.0, 17), 9.0, Color(0, 0, 0, 0.45), true, -1.0, true)
        UI.icon(b, Spots.of(j), Vector2(w / 2.0 - 6.5, 10.5), 13, UI.INK))
    var put := func(text: String, y: float, fs: int, face: String):
        var l := UI.stamped(UI.line(text, UI.fit_size(text, w - 10.0, fs, 13, face), UI.DARK, face, HORIZONTAL_ALIGNMENT_CENTER))
        l.position = Vector2(3, y)
        l.size = Vector2(w - 6, fs * 1.15)
        b.add_child(l)
    put.call(UI.money(j.pay), 33, 35, "heavy")
    put.call(String(j.name), 76, 19, "heavy")
    put.call(town, 98, 20, "bold")
    var stops: int = 0 if float(r.miles) <= 0.0 else r.stops.size()
    put.call("%s mi" % UI.miles(j.miles), 133, 20, "bold")
    var signs := []      # one pump for each fuel stop on the way, then a skull for each danger tier above home
    for q in range(mini(stops, 3)): signs.append("pump")
    for q in range(Game.regions.tier_of(j.dest) - 1): signs.append("skull")
    if Early.easy(j) and not far:      # done in one drive, no trailer, no tougher country: the easy ones are green
        var quick := UI.stamped(UI.line("one drive", 18, UI.DARK_GOOD, "heavy", HORIZONTAL_ALIGNMENT_CENTER))
        quick.position = Vector2(3, 155)
        quick.size = Vector2(w - 6, 20)
        b.add_child(quick)
        signs = []
    elif not signs.is_empty():
        var row := UI.space(w, 16)
        row.position = Vector2(0, 157)
        row.draw.connect(func():
            for q in range(signs.size()): UI.icon(row, signs[q], Vector2(w / 2.0 - signs.size() * 8.5 + q * 17.0 + 1.0, 0), 15, UI.DARK if signs[q] == "pump" else UI.DARK_BAD))
        b.add_child(row)
    put.call("by " + UI.day(float(j.due)), 178 if not signs.is_empty() or Early.easy(j) and not far else 160, 20, "bold")
    if far: _chip(b, "too far", "red", 205, w, 8)
    elif Waiting.here(j): _chip(b, "waits for you", "green", 205, w, 8)
    elif r.after != "": _chip(b, "after the trailer", "amber", 205, w, 5)
    elif j.fragile: _chip(b, "fragile", "red", 205, w, 8)
    elif j.person == "helpless": _chip(b, "passenger", "dark", 205, w, 8)
    elif j.person == "armed": _chip(b, "shoots " + Spots.shoots(), "dark", 205, w, 8)
    elif _along(j) != "": _chip(b, "on your way", "green", 205, w, 8)
    return b

func _chip(on: Control, text: String, color: String, y: float, w: float, side_gap: float) -> void:
    var l := UI.line(text, UI.fit_size(text, w - side_gap * 2.0 - 6.0, 17, 13, "bold"), Color.WHITE, "bold", HORIZONTAL_ALIGNMENT_CENTER)
    l.add_theme_stylebox_override("normal", UI.box(CHIP_COLOR[color], 2, 0))
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.position = Vector2(side_gap, y)
    l.size = Vector2(w - side_gap * 2.0, 21 if side_gap > 10 else 24)
    on.add_child(l)

# One spot that is already loaded: the job, how it is holding up, and taking it off again.
func _load_sheet(slot: String) -> void:
    var j: Dictionary = Game.slot_job(slot)
    var here: bool = j.get("from", "") == Game.state.at or Waiting.here(j)      # (taken on right here, or it waited here: it comes off for free)
    _back_row("In the %s" % Spots.title(slot).to_lower() if slot != "trailer" else "On the trailer")
    var p := UI.skinned("plate")
    var v := UI.vbox(2)
    p.add_child(v)
    var top := UI.hbox(8)
    top.add_child(UI.grow(UI.stamped(UI.line(String(j.name), 26, UI.DARK, "heavy"))))
    var pay := UI.stamped(UI.line(UI.money(Early.owed(j)), 28, UI.DARK, "heavy", HORIZONTAL_ALIGNMENT_RIGHT))
    pay.custom_minimum_size.x = UI.text_width(pay.text, 28, "heavy") + 4.0
    top.add_child(pay)
    v.add_child(top)
    v.add_child(UI.stamped(UI.line("%s, %s miles" % [Game.towns[j.dest].name, UI.miles(Game.depot_miles(Game.state.at, j.dest))], 19, UI.DARK, "bold")))
    var reach := Depot.reach_line(j, true)
    if reach[1]: v.add_child(UI.stamped(UI.line(String(reach[0]), 18, UI.DARK_BAD)))
    var left: float = float(j.due) - float(Game.state.day)
    v.add_child(UI.stamped(UI.line(("by %s" if left >= 0.0 else "late, was due %s") % UI.day(float(j.due)), 18, UI.DARK if left >= 0.0 else UI.DARK_BAD, "bold")))
    sheet.add_child(p)
    if here:
        var back := Game.drop_fee(j)      # (only what it has paid on the way, on a car that has come back with it)
        var off := UI.button("Take it off" + (", %s back" % UI.money(back) if back > 0.0 else ""), false, 18)
        off.pressed.connect(func():
            Game.drop_load(j)
            choice = {}
            refresh())
        sheet.add_child(off)
    else: sheet.add_child(_drop_button(j))
    if float(j.cond) < 100.0:
        _cargo_care(j)
    else:
        _go("Keep it", "", _pick.bind(""))

# Leaving a load from another depot here for good (decided Dec 19): the fee is on the button, and it takes a second tap.
func _drop_button(j: Dictionary) -> Button:
    var fee := UI.money(Game.drop_fee(j))
    var b := UI.button("Tap again: drop it for %s" % fee if drop_armed else "Drop it, %s" % fee, false, 18)
    if drop_armed: UI._letters(b, UI.BAD, 18, "bold")
    b.pressed.connect(func():
        if not drop_armed:
            drop_armed = true
            refresh()
            return
        drop_armed = false
        Game.drop_load(j)
        Sfx.play("load", 0.04)
        sel = ""
        choice = {}
        _look_at_tab()
        refresh())
    return b

# How the load (or the passenger) is holding up, and a button to pay for putting it fully right.
# Arriving at a depot already restores some for free (CFG.arrival_restore).
func _cargo_care(j: Dictionary) -> void:
    var person: bool = j.person != ""
    var cost: float = Game.cargo_fix_cost(j)
    var share := clampf(float(j.cond) / 100.0, 0.0, 1.0)
    var row := UI.hbox(8)
    row.add_child(UI.middle(UI.icon_box("heart" if person else "trunk", 18, UI.INK)))
    row.add_child(UI.middle(UI.bar(share, UI.gauge_color(share), 12)))
    row.add_child(_hint("%d%%" % int(ceil(float(j.cond)))))
    if Depot.low(share): row.add_child(UI.middle(UI.chip("Low", UI.RED)))
    sheet.add_child(row)
    var ok: bool = float(Game.state.cash) >= cost
    _go("Patch them up" if person else "Fix it up", UI.money(cost) + ("" if ok else ", you have " + UI.money(Game.state.cash)), func():
        if Game.fix_cargo(int(j.id)): Sfx.play("cash")
        refresh(), ok)

# ---------- Customize
func _group(id: String) -> Dictionary:
    for g in Game.groups():
        if g.id == id:
            return g
    return {}

func _next_part(gid: String) -> Array:      # the cheapest next upgrade in a group: [slot, part], or [] when everything is owned
    var best := []
    for slot in _group(gid).slots:
        for i in range(Game.CFG.slots[slot].parts.size()):
            if Game.part_state(slot, i) in ["buy", "short"]:
                if best.is_empty() or float(Game.CFG.slots[slot].parts[i].cost) < float(Game.CFG.slots[best[0]].parts[best[1]].cost):
                    best = [slot, i]
                break
    return best

func _can_buy(gid: String) -> bool:
    if gid == "extras": return Game.extra_state("part", String(Game.regions.of_town(Game.state.at).sells.get("part", ""))) == "buy"
    return not _group(gid).is_empty() and Game.can_upgrade(_group(gid).slots)

func _custom_home() -> void:
    if Guide.now() == "buy":
        if not Guide.offer(float(Game.state.cash)).is_empty(): return _guide_custom()
        _guide_wait()
    var owned := 0
    var total := 0
    for slot in Game.slots():
        owned += Game.owned_count(slot) - 1
        total += Game.CFG.slots[slot].parts.size() - 1
    var all := UI.button("%d of %d owned" % [owned, total], false, 17)
    var place := UI.space(124, 30)      # as tall as the title's line, though the button itself is a full finger high
    place.mouse_filter = Control.MOUSE_FILTER_PASS
    all.size = Vector2(124, 44)
    all.position = Vector2(0, -8)
    place.add_child(all)
    all.accessibility_name = "Parts you own"
    all.pressed.connect(_pick.bind("parts"))
    _button_row("", place)
    GarageCars.tile(self)
    var best := []      # the cheapest upgrade you can pay for right now
    for g in Game.groups():
        var n := _next_part(g.id)
        if n.is_empty(): continue
        var cost: float = Game.CFG.slots[n[0]].parts[n[1]].cost
        if float(Game.state.cash) >= cost and (best.is_empty() or cost < float(best[2])): best = [n[0], n[1], cost, g.id]
    _saving_row()
    if best.is_empty() or (guide_says != "" and AutoPick.unseen()):      # (the guided start is over: on to the next load, not to the next part)
        if AutoPick.unseen(): _go(AutoPick.to_jobs(), "picked for you", open_tab.bind("jobs"))
        else: _go("Open the map", "", func(): get_parent().go("map"))
    else:
        _go("Try the %s" % GarageParts.short(best[0], best[1]), UI.money(best[2]), _open_part.bind(best[3], best[0], best[1]))

func open_thing(it: Dictionary) -> void:      # {gid, slot, i}, {extra, what}, {car} or {first}
    if it.has("car"): GarageCars.open(self, it.car)
    elif it.has("first"): _pick("first")
    elif not it.has("extra"): _open_part(it.gid, it.slot, int(it.i))
    elif it.get("what", "part") == "part": _pick("extras")
    else: open_paint(it.what, it.extra)

# Saving up (note N36): the pin stands beside the yellow button of anything that is not owned yet.
func pin_beside(go: Button, it: Dictionary) -> void:
    var row := UI.hbox(8)
    var at := go.get_index()
    sheet.remove_child(go)
    row.add_child(Savings.pin_button(it, refresh))
    row.add_child(UI.grow(go))
    sheet.add_child(row)
    sheet.move_child(row, at)

func _saving_row() -> void:      # what is being saved for, and taking the pin off
    var p := Savings.pin()
    if p.is_empty(): return
    var row := UI.hbox(8)
    var off := Savings.pin_button(p, refresh)
    off.custom_minimum_size = Vector2(52, 52)
    row.add_child(off)
    var to := Savings.opens()
    row.add_child(UI.grow(Savings.meter(func(): if not to.is_empty(): open_thing(to))))
    sheet.add_child(row)

func _open_part(gid: String, slot: String, i: int) -> void:
    sub[gid] = slot
    sel = ""
    _pick(gid)
    choice[slot] = i
    _look_at_tab()
    refresh()

# Tiles on a pegboard, so many across.
func _board(tiles: Array, across: int, h := 94.0) -> void:
    var w := minf(frame.size.x, UI.WIDE)
    var rows := ceili(float(tiles.size()) / across)
    var board := UI.space(w, rows * h + 2.0)
    var pic := UI.art("pegboard")
    board.draw.connect(func():
        var r := Rect2(-16, 0, w, board.size.y)
        board.draw_rect(Rect2(r.position + Vector2(0, r.size.y), Vector2(w, 5)), Color(0, 0, 0, 0.5))
        var px := pic.get_width() / 475.0
        board.draw_texture_rect_region(pic, r, Rect2((475.0 - minf(475.0, w)) / 2.0 * px, 0, minf(475.0, w) * px, minf(238.0, r.size.y) * px)))
    board.custom_minimum_size.x = 0
    var cell := (w - 12.0) / across
    for i in range(tiles.size()):
        var row := i / across
        var in_row := mini(across, tiles.size() - row * across)
        var t: Control = tiles[i]
        t.size = Vector2(cell - 4.0, h - 4.0)
        t.position = Vector2(-16 + (w - in_row * cell) / 2.0 + (i % across) * cell + 2.0, row * h + 3.0)
        board.add_child(t)
    sheet.add_child(board)

# One thing on the pegboard: its picture (or a tag with its number), a name plate, and what it costs or whose it is.
func _tile(says: String, on: bool, title: String, note: String, note_color: Color, act: Callable, paint: Callable) -> Button:
    var b := Button.new()
    b.focus_mode = Control.FOCUS_NONE
    b.accessibility_name = says
    for st in ["normal", "hover", "pressed", "disabled"]:
        b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
    b.pressed.connect(func(): Sfx.play("click", 0.05, 0.03))
    b.pressed.connect(act)
    b.set_meta("on", on)
    b.draw.connect(func():
        var s := b.size
        paint.call(b, Rect2(4, 3, s.x - 8, s.y - 46))
        b.draw_rect(Rect2(2, s.y - 41, s.x - 4, 39), Color(0.04, 0.03, 0.025, 0.88))
        if on:
            b.draw_rect(Rect2(0, -1, s.x, s.y + 2), UI.ACC, false, 4.0))
    var lay := func(text: String, y: float, fs: int, color: Color, face: String):
        var l := UI.line(text, fs, color, face, HORIZONTAL_ALIGNMENT_CENTER)
        l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
        l.offset_left = 0
        l.offset_right = 0
        l.offset_top = -41 + y
        l.offset_bottom = l.offset_top + fs * 1.15
        l.resized.connect(func():
            var want := UI.fit_size(text, l.size.x - 1.0, fs, 13, face)
            if l.get_theme_font_size("font_size") != want: l.add_theme_font_size_override("font_size", want))
        b.add_child(l)
    lay.call(title, 0.0, 18, UI.INK, "bold")
    lay.call(note, 19.0, 16, note_color, "bold")
    return b

func _part_tile(slot: String, i: int, on: bool, title: String, note: String, note_color: Color, act: Callable) -> Button:
    var locked: bool = Game.part_state(slot, i) == "locked"
    var pic := GarageParts.picture(slot, i)
    var num := GarageParts.number(slot, i)
    return _tile("%s, %s" % [title, note], on, title, note, note_color, act, func(b: Button, r: Rect2):
        if pic:
            var k := minf(r.size.x / pic.get_width(), r.size.y / pic.get_height())
            var s := pic.get_size() * k
            var at := r.position + (r.size - s) / 2.0
            if not locked:
                b.draw_texture_rect(pic, Rect2(at + Vector2(5, 7), s), false, Color(0, 0, 0, 0.42))
            b.draw_texture_rect(pic, Rect2(at, s), false, Color(0.02, 0.016, 0.012, 0.8) if locked else Color.WHITE)
        elif num[0] == "-":
            UI.icon(b, "cross", r.position + r.size / 2.0 - Vector2(11, 11), 22, Color(0, 0, 0, 0.35))
        else:      # no model for this one: a stamped tag with what it does
            var tag := UI.art("tagD")
            var w := 62.0
            var at := Vector2(r.position.x + (r.size.x - w) / 2.0, r.position.y)
            b.draw_rect(Rect2(at + Vector2(4, 5), Vector2(w, r.size.y)), Color(0, 0, 0, 0.3))
            b.draw_texture_rect_region(tag, Rect2(at, Vector2(w, r.size.y)), Rect2(0, 260, tag.get_width(), tag.get_width() * r.size.y / w), Color(0.25, 0.22, 0.2) if locked else Color.WHITE)
            var ink := UI.MUT if locked else UI.DARK
            b.draw_string(UI.font("heavy"), at + Vector2(0, r.size.y / 2.0 + 5.0), num[0], HORIZONTAL_ALIGNMENT_CENTER, w, 25, ink)
            b.draw_string(UI.font("bold"), at + Vector2(0, r.size.y / 2.0 + 19.0), num[1], HORIZONTAL_ALIGNMENT_CENTER, w, 14, ink))

func _open_slot(gid: String) -> String:
    var slots: Array = _group(gid).slots
    return String(sub.get(gid, slots[0]))

# The part picked out on a slot's board: the next one to buy, until another is tapped.
func _picked(slot: String) -> int:
    if choice.has(slot):
        return int(choice[slot])
    for i in range(Game.CFG.slots[slot].parts.size()):
        if Game.part_state(slot, i) in ["buy", "short"]:
            return i
    return Game.fitted(slot)

func _chips(options: Array, on: String, act: Callable) -> void:      # back, then one label holder per page: [[id, text], ...]
    var row := _back_row()
    for o in options:
        var b := UI.tab(o[1], o[0] == on, 18 if options.size() < 4 else 17)
        b.pressed.connect(act.bind(o[0]))
        if Game.CFG.slots.has(o[0]) and Game.can_upgrade([o[0]]): UI.up_mark(b, 17.0)
        row.add_child(UI.grow(b))

# One group (Armor, Gun, Engine, Wheels, Crew): a page per slot, its parts on the pegboard, what the picked one changes, and buying or fitting it.
func _group_sheet(gid: String) -> void:
    var slot := _open_slot(gid)
    var pages: Array = _group(gid).slots.map(func(s): return [s, String(Game.slot_def(s).short)])
    if gid == "wheels": pages.append(["stance", "Stance"])
    _chips(pages, slot, func(id: String):
        sub[gid] = id
        trying = true
        _look_at_tab()
        refresh())
    if slot == "stance":
        _stance_sheet()
        return
    var parts: Array = Game.CFG.slots[slot].parts
    var at := _picked(slot)
    var lone := Game.needs_launcher(slot)      # a warhead or a rack, and no launcher to put it in yet (note N57)
    var tiles := []
    for i in range(parts.size()):
        var st: String = Game.part_state(slot, i)
        var note: String = {"fitted": "worn" if gid == "crew" else ("torn off" if slot == "front" and Game.zone_torn("bumpF") else ("comes with one" if lone else "on the car")), "owned": "yours", "buy": UI.money(parts[i].cost), "short": UI.money(parts[i].cost), "locked": "locked"}[st]
        tiles.append(_part_tile(slot, i, i == at, GarageParts.short(slot, i), note, {"fitted": UI.GOOD if note != "torn off" else UI.BAD, "owned": UI.GOOD, "buy": UI.WARN}.get(st, UI.MUT), func():
            choice[slot] = i
            trying = true
            refresh()))
    _board(tiles, 4 if parts.size() == 4 else 3)
    var st: String = Game.part_state(slot, at)
    _before_after(GarageParts.changes(slot, at), st == "fitted")
    if st != "fitted" and (GarageParts.picture(slot, at) != null or slot == "handgun"):
        _switch(GarageParts.short(slot, at))
    var cost: float = parts[at].cost
    var cash: float = Game.state.cash
    var needed: String = Game.refit_strands(slot, at) if st in ["owned", "buy"] else ""
    if needed != "":
        _go("Not with this load", "too little range to deliver the %s" % needed.to_lower(), func(): pass, false)
        return
    match st:
        _ when lone: _go("See the launchers", "you need one first", func():
            sub[gid] = "rocket"
            choice = {}
            _look_at_tab()
            refresh())
        "buy": _go("Buy and fit it", "%s, leaves you %s" % [UI.money(cost), UI.money(cash - cost)], func():
            if Game.buy_part(slot, at):
                Sfx.play("buy")
                Sfx.soon(0.45, "fit")
            choice.erase(slot)
            choice[slot] = at
            refresh())
        "owned": _go("Fit it", "free", func():
            Game.fit_part(slot, at)
            Sfx.play("fit")
            refresh())
        "short": _go("%s short" % UI.money(cost - cash), "costs %s" % UI.money(cost), func(): pass, false)
        "locked": _go("Locked", "get the %s first" % GarageParts.short(slot, at - 1).to_lower(), func(): pass, false)
        _ when slot == "front" and Game.zone_torn("bumpF"): _go("Put it back on", "Service, %s" % UI.money(Depot.rows()[0].cost), open_tab.bind("service"))
        _: _go("Back to the car", "", _pick.bind(""))
    if not Game.owns(slot, at): pin_beside(sheet.get_child(-1), {"slot": slot, "i": at})

# The plate with what changes: the car now, and with the picked part.
func _before_after(rows: Array, same: bool) -> void:
    if rows.is_empty():
        return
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
        var changed: bool = r[1] != r[2] and not same
        var v := UI.vbox(-3)
        v.add_child(UI.stamped(UI.line(r[0], 17, UI.DARK, "bold", HORIZONTAL_ALIGNMENT_CENTER)))
        var line := UI.hbox(7)
        line.alignment = BoxContainer.ALIGNMENT_CENTER
        if changed:
            line.add_child(UI.middle(_word(r[1], 21, UI.DARK_MUT, "body")))
            var arrow := UI.space(26, 14)
            arrow.draw.connect(func(): arrow.draw_polyline(PackedVector2Array([Vector2(1, 7), Vector2(23, 7), Vector2(16, 1), Vector2(23, 7), Vector2(16, 13)]), UI.DARK, 2.4, true))
            line.add_child(UI.middle(arrow))
        line.add_child(UI.middle(_word(r[2], 29, UI.DARK_GOOD if changed else UI.DARK, "heavy")))
        v.add_child(line)
        h.add_child(UI.grow(v))
    sheet.add_child(p)

func _word(text: String, fs: int, color: Color, face: String) -> Label:
    var l := UI.stamped(UI.label(text, fs, color, face))
    l.autowrap_mode = TextServer.AUTOWRAP_OFF
    return l

# The switch over the car: as it is, or with what is picked out.
func _switch(name_: String) -> void:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.04, 0.03, 0.88), 5, 0, Color("6f6b60")))
    var row := UI.hbox(0)
    p.add_child(row)
    for o in [["Yours", false], [name_, true]]:
        var b := Button.new()
        b.text = o[0]
        b.focus_mode = Control.FOCUS_NONE
        b.custom_minimum_size = Vector2(maxf(92.0, UI.text_width(o[0], 18, "heavy") + 22.0), 44)
        var lit: bool = o[1] == trying
        for st in ["normal", "hover", "pressed"]:
            b.add_theme_stylebox_override(st, UI.box(UI.INK if lit else Color(0, 0, 0, 0), 4, 0))
        UI._letters(b, UI.DARK if lit else UI.INK, 18, "heavy" if lit else "body")
        b.pressed.connect(func():
            Sfx.play("click", 0.05, 0.03)
            trying = o[1]
            refresh())
        row.add_child(b)
    over.add_child(p)
    p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 8)

func _stance_sheet() -> void:
    var at := int(choice.get("stance", Game.state.stance))
    var tiles := []
    for i in range(Game.CFG.stances.size()):
        var s: Dictionary = Game.CFG.stances[i]
        tiles.append(_tile(String(s.name), i == at, String(s.name), "on the car" if i == int(Game.state.stance) else "free", UI.GOOD, func():
            choice["stance"] = i
            trying = true
            refresh(), func(b: Button, r: Rect2):
                var c := r.position + r.size / 2.0 + Vector2(0, 4)
                var lift: float = [5.0, 0.0, -7.0][i]
                b.draw_rect(Rect2(r.position.x + 12, r.end.y - 3, r.size.x - 24, 3), Color(0, 0, 0, 0.5))
                var T: Dictionary = Game.car().hud.tile
                for x in T.wheels: b.draw_circle(Vector2(c.x + x, r.end.y - 11), 9.0, Color("15120f"))
                b.draw_colored_polygon(PackedVector2Array(T.body.map(func(p): return c + Vector2(p[0], p[1] + lift))), Color(Game.look().paint))))
    _board(tiles, 3)
    var now: Dictionary = Game.stance()
    var then: Dictionary = Game.CFG.stances[at]
    var own: Dictionary = Game.car().share
    var off_road := func(st: Dictionary) -> String: return GarageParts.pct(minf(1.0, float(st.shoulder) * float(own.shoulder)))
    _before_after([["Lane changes", GarageParts.pct(float(now.steer) * float(own.steer)), GarageParts.pct(float(then.steer) * float(own.steer))], ["Speed on the shoulder", off_road.call(now), off_road.call(then)]], at == int(Game.state.stance))
    if at == int(Game.state.stance):
        _go("Back to the car", "", _pick.bind(""))
    else:
        _switch(String(then.name))
        _go("Set it %s" % String(then.name).to_lower(), "free", func():
            Game.set_stance(at)
            refresh())

# Everything you own, slot by slot. Tap a row to go to that slot.
func _inventory_sheet() -> void:
    _back_row("Parts you own")
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 330)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var list := UI.grow(UI.vbox(4))
    scroll.add_child(list)
    sheet.add_child(scroll)
    for g in Game.groups():
        list.add_child(UI.line(String(g.name), 18, UI.WARN, "bold"))
        for slot in g.slots:
            var def: Dictionary = Game.slot_def(slot)
            var b := UI.skin_button("spot", "%s: %s" % [def.name, GarageParts.short(slot, Game.fitted(slot))])
            b.mouse_filter = Control.MOUSE_FILTER_PASS
            b.custom_minimum_size = Vector2(0, 46)
            var row := UI.hbox(8)
            row.add_child(UI.grow(UI.line(String(def.name), 18, UI.MUT)))
            row.add_child(UI.grow(UI.line(GarageParts.short(slot, Game.fitted(slot)), 18, UI.INK, "bold")))
            var n := UI.line("%d of %d" % [Game.owned_count(slot), def.parts.size()], 18, UI.INK, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
            n.custom_minimum_size.x = 46
            row.add_child(n)
            _inside(b, row, 14, 2)
            b.pressed.connect(func():
                sub[g.id] = slot
                sel = ""
                _pick(g.id))
            list.add_child(b)

# ---------- paint and liveries (scripts/garage_paint.gd)
func _picked_paint() -> int: return GaragePaint.picked(self, "color")
func _picked_livery() -> String: return GaragePaint.picked(self, "livery")

# Opens the paint page on one colour or livery.
func open_paint(what: String, id: String) -> void:
    sel = ""
    _pick("paint")
    paint_page = "color" if what == "paint" else "livery"
    paint_at = -1
    choice[what] = (-1 if id == Game.car().paint.get("name", "") else Game.paint_named(id)) if what == "paint" else id
    refresh()

# ---------- the region's exclusives: what only this region sells, and the bolt-on parts you own from the others. Its paint and livery hang here
# to be seen; a tap opens them on the paint page, where every colour is.
func _exclusives() -> Array:      # [[kind, id], ...], this region's first
    var out := []
    for what in ["part", "paint", "livery"]:
        var id: String = Game.regions.sells(Game.state.at, what)
        if id != "" and Game.fits_car(what, id): out.append([what, id])
    for id in Game.state.extras:
        if not out.has(["part", String(id)]) and Game.fits_car("part", id): out.append(["part", String(id)])
    return out

func _picked_extra() -> Array:
    var want := String(choice.get("extra", ""))
    for e in _exclusives():
        if e[0] == "part" and (want == "" or e[1] == want): return e
    return []

func _extras_sheet() -> void:
    _back_row(Depot.exclusives(Game.state.at))
    var e := _picked_extra()
    var here := []
    var mine := []
    for x in _exclusives():
        var what := String(x[0])
        var id := String(x[1])
        var d: Dictionary = Game.extra_def(what, id)
        var st: String = Game.extra_state(what, id)
        var note := "on the car" if _extra_on(what, id) else ("yours" if st == "owned" else UI.money(d.cost))
        var local: bool = Game.regions.sells(Game.state.at, what) == id
        (here if local else mine).append(_tile("%s, %s" % [d.name, note], x == e, String(d.name), note, UI.GOOD if st == "owned" else (UI.WARN if st == "buy" else UI.MUT), func():
            if what != "part":
                open_paint(what, id)
                return
            choice["extra"] = id
            trying = true
            _look_at_tab()
            refresh(), func(b: Button, r: Rect2): GaragePaint.thing(b, r, what, id)))
    _board(here, 3)
    var bolt_on: String = Game.regions.sells(Game.state.at, "part")
    if bolt_on != "" and not Game.fits_car("part", bolt_on): sheet.add_child(UI.line("%s: only fits the %s" % [Game.extra_def("part", bolt_on).name, Cars.only_on("part", bolt_on)], 17, UI.MUT))
    if not mine.is_empty():      # from the other regions: one row that slides
        sheet.add_child(UI.line("Yours from other regions", 17, UI.MUT, "bold"))
        var strip := UI.space(mine.size() * 92.0 - 4.0, 92)
        for i in range(mine.size()):
            mine[i].size = Vector2(88, 88)
            mine[i].position = Vector2(i * 92.0, 2)
            mine[i].mouse_filter = Control.MOUSE_FILTER_PASS
            strip.add_child(mine[i])
        sheet.add_child(_side_scroll(strip, 92))
    if e.is_empty():
        _go("Back to the car", "", _pick.bind(""))
        return
    var d: Dictionary = Game.extra_def("part", e[1])
    var p := UI.skinned("plate")      # what it does, and where it comes from
    var v := UI.vbox(-2)
    v.add_child(UI.stamped(UI.line(String(d.says), 22, UI.DARK, "heavy", HORIZONTAL_ALIGNMENT_CENTER)))
    v.add_child(UI.stamped(UI.line(Depot.only_in("part", e[1]), 18, UI.DARK, "bold", HORIZONTAL_ALIGNMENT_CENTER)))
    p.add_child(v)
    sheet.add_child(p)
    var on := _extra_on("part", e[1])
    if not on: _switch(String(d.name))
    match Game.extra_state("part", e[1]):
        "buy": _go("Buy the %s" % String(d.name).to_lower(), UI.money(d.cost), func():
            if Game.buy_extra("part", e[1]): Sfx.play("buy")
            refresh())
        "short": _go("%s short" % UI.money(float(d.cost) - float(Game.state.cash)), "costs %s" % UI.money(d.cost), func(): pass, false)
        _: _go("Take it off" if on else "Put it on", "free", func():
            Game.fit_extra(e[1], not on)
            Sfx.play("fit")
            refresh())
    if not Game.extra_owned("part", e[1]): pin_beside(sheet.get_child(-1), {"extra": "part", "id": e[1]})

func _extra_on(what: String, id: String) -> bool:
    match what:
        "part": return Game.state.extras_on.has(id)
        "paint": return int(Game.state.paint) == Game.paint_named(id)
    return String(Game.state.livery) == id

# ---------- Service: what is low and what it costs
func _service() -> void:
    var t: Dictionary = Game.towns[Game.state.at]
    var cash: float = Game.state.cash
    var total := Depot.bill()
    var costs := [["pump", "$%.2f" % float(t.gas), UI.MUT], ["shell", "%s per 100" % UI.money(t.ammo), UI.MUT]]
    if Game.rack() > 0: costs.append(["rocket", UI.money(Game.shot_price()), UI.MUT])
    _button_row("Service", UI.signs(costs))
    for r in Depot.rows(): sheet.add_child(_service_plate(r, cash))
    if total <= 0.0 or cash < 1.0:      # nothing to do here, or nothing to do it with: on to the jobs, and from there to the map. With auto-pick on Jobs is next only while there is something new to see there, or nothing on board
        var why := "" if total <= 0.0 else ("no cash for this" if cash >= 0.0 else "you owe %s" % UI.money(-cash))
        if Guide.now() == "after":      # a new player's first upgrade comes next, if there is one he can pay for
            if Guide.offer(cash).is_empty(): _guide_wait()
            else: return _go_on("Upgrade the car", "engine or gun")
        var can: bool = Spots.ids().any(func(s): return Game.slot_job(s) == null and Game.board_for(s).any(func(j): return Game.job_reach(j).ok))
        if AutoPick.unseen(): _go(AutoPick.to_jobs(), why if why != "" else "picked for you", open_tab.bind("jobs"))
        elif can and (not AutoPick.on() or Game.state.cargo.is_empty()): _go("Pick jobs", why, open_tab.bind("jobs"))
        else: _go("Open the map", why, func(): get_parent().go("map"))
    else:
        _go("Fix, fuel and reload", UI.money(total) if cash >= total else "%s of %s" % [UI.money(cash), UI.money(total)], func():
            for r in Depot.rows(): Depot.fill(r.id)
            Sfx.play("cash")
            refresh())

func _go_on(title: String, sub_line: String) -> void: _go(title, sub_line, open_tab.bind("custom"))

func _service_plate(r: Dictionary, cash: float) -> PanelContainer:
    var p := UI.skinned("plate")
    var face: SkinBox = p.get_theme_stylebox("panel")
    face.content_margin_top = 8
    face.content_margin_bottom = 8
    face.content_margin_left = 18
    face.content_margin_right = 16
    var h := UI.hbox(11)
    p.add_child(h)
    var share: float = clampf(r.share, 0.0, 1.0)
    var need: bool = float(r.cost) >= 0.5
    var hole := UI.space(34, 46)      # a window that fills up with what is left
    hole.draw.connect(func():
        _hole(hole, Rect2(0, 0, 34, 46))
        var f := 43.0 * share
        hole.draw_rect(Rect2(2, 45 - f, 30, f), UI.gauge_color(share).darkened(0.12))
        for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1.6)]: UI.icon(hole, r.icon, Vector2(8, 14) + d, 18, UI.BG)
        UI.icon(hole, r.icon, Vector2(8, 14), 18, UI.INK))
    h.add_child(UI.middle(hole))
    var v := UI.vbox(-2)
    var top := UI.hbox(8)
    top.add_child(_word(r.name, 22, UI.DARK, "heavy"))
    if Depot.low(share): top.add_child(UI.middle(UI.chip("Low", UI.RED)))
    elif r.id == "health" and need and share >= 1.0: top.add_child(UI.middle(UI.chip("Dents", UI.DARK_MUT)))
    v.add_child(top)
    v.add_child(UI.stamped(UI.line("%d of %d%s" % [int(r.has), int(r.full), " mi" if r.id == "gas" else ""], 19, UI.DARK, "bold")))
    h.add_child(UI.middle(UI.grow(v)))
    var b := UI.button("%s %s" % [r.does, UI.money(r.cost)] if need else "Full", false, 18)
    b.custom_minimum_size = Vector2(86, 46)
    b.disabled = not need or cash < 1.0
    b.pressed.connect(func():
        Depot.fill(r.id)
        Sfx.play("cash")
        refresh())
    h.add_child(UI.middle(b))
    if Store.enabled() and need:      # the same fill for watching an ad, once a visit (note N40)
        h.add_theme_constant_override("separation", 8)
        b.custom_minimum_size.x = 80
        var free := UI.button("", false, 18)
        free.accessibility_name = "Free %s: watch an ad" % String(r.name).to_lower()
        free.custom_minimum_size = Vector2(72, 46)
        free.disabled = not Depot.free_left(r.id) or not Store.can_reward()
        free.draw.connect(func():
            var ink := Color(UI.GOOD, 0.35) if free.disabled else UI.GOOD
            UI.icon(free, "play", Vector2(9, 15), 17, ink)
            free.draw_string(UI.font("heavy"), Vector2(31, 29), "Free", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink))
        free.pressed.connect(func(): Store.reward("Watch it to the end for the free fill.", Depot.fill_free.bind(r.id)))
        h.add_child(UI.middle(free))
    return p

# ---------- Settings (scripts/settings_sheet.gd)
func _settings_sheet() -> void:
    _back_row("Settings")
    settings.fill(sheet, refresh, func(): get_parent().go("garage"), func(): return frame.sheet_room())

# ---------- placards on the car
func _fill_pins() -> void:
    for id in pins:
        UI.drop(pins[id])
    pins = {}
    var lit := _filling() if tab == "jobs" else ""
    for s in spots:
        if s[5] == 0 or s[4] != tab or sel in ["settings", "parts"] or (tab == "custom" and sel != "") or _guide_home():
            continue
        var title := String(s[1]) if s[0] != "extras" else String(Game.regions.of_town(Game.state.at).name)
        var note := "" if s[0] != "extras" else "exclusives"
        var done := false
        if s[3] == "slot":
            var j = Game.slot_job(s[0])
            var n: int = Game.board_for(s[0]).size()
            done = j != null
            note = String(j.name) if done else (UI.count(n, "job") if n > 0 else "no jobs")
        pins[s[0]] = _placard(s[0], title, note, done, lit == s[0] and not done, s[3] in ["group", "extras"] and _can_buy(s[0]))
        pin_root.add_child(pins[s[0]])

func _placard(id: String, title: String, note: String, done: bool, lit: bool, up: bool) -> Button:
    var b := UI.skin_button("on" if lit else "spot", title + (": " + note if note != "" else ""))
    b.pressed.connect(_pick.bind(id))
    var ink := UI.DARK if lit else UI.INK
    var ts := UI.fit_size(title, 98.0 - (22.0 if done else 0.0), 18, 13, "heavy")
    var w := maxf(UI.text_width(title, ts, "heavy") + (22.0 if done else 0.0), UI.text_width(note, 18))
    b.custom_minimum_size = Vector2(clampf(w + 24.0, 78.0, 122.0), 54.0 if note != "" else 44.0)
    b.draw.connect(func():
        var x := (b.size.x - UI.text_width(title, ts, "heavy") - (20.0 if done else 0.0)) / 2.0
        var y := 22.0 if note != "" else 28.0
        if done: UI.icon(b, "check", Vector2(x, y - 14), 16, UI.GOOD)
        b.draw_string(UI.font("heavy"), Vector2(x + (20.0 if done else 0.0), y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, ink)
        if note != "":
            var fs := UI.fit_size(note, b.size.x - 14.0, 18, 13)
            b.draw_string(UI.font("body"), Vector2(0, 42), note, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, fs, ink))
    b.set_meta("lit", lit)
    if up: UI.up_mark(b)
    return b

# The placards stand in one row above the car and one below it, each with a line to its spot. In a row they keep the order of
# their spots on screen and push each other aside, so they never overlap and their lines do not cross.
# Where a spot is on the screen. One that has gone behind the camera (turned round beside the open back seat) counts as off to its side, so its placard waits at the edge.
func _spot_on_screen(w: Vector3) -> Vector2:
    var seen := cam.global_transform.affine_inverse() * w
    if seen.z < -cam.near: return _on_screen(w)
    var open := frame.open_rect()
    return Vector2(open.position.x if seen.x < 0.0 else open.end.x, open.get_center().y)

func _place_tags() -> void:
    pin_lines = []
    var rows := {-1: [], 1: []}
    for s in spots:
        if not pins.has(s[0]):
            continue
        var b: Button = pins[s[0]]
        b.visible = true
        b.size = b.custom_minimum_size
        rows[s[5]].append({"tag": b, "spot": _spot_on_screen(rig.at(s[2]))})
    var top := INF
    var low := -INF
    var box := AABB(rig.car.garage.box[0], rig.car.garage.box[1])
    for i in range(8):
        var y := _on_screen(rig.at(box.get_endpoint(i))).y
        top = minf(top, y)
        low = maxf(low, y)
    var open := frame.open_rect()
    var area_top := open.position.y + 14.0
    var skip := Rect2(guide_skip.position, guide_skip.size) if is_instance_valid(guide_skip) and not guide_skip.is_queued_for_deletion() else Rect2()
    var area_low := open.end.y - EDGE
    var from := open.position.x + EDGE
    var to := open.end.x - EDGE
    for side in rows:
        var row: Array = rows[side]
        if row.is_empty():
            continue
        row.sort_custom(func(a, c): return a.spot.x < c.spot.x)
        var edge := to
        var under := area_top
        if side < 0 and skip.size.x > 0.0:      # Skip stands up there: they keep left of it, or below it when they do not fit
            var wide := -TAG_GAP
            for it in row: wide += it.tag.size.x + TAG_GAP
            if from + wide <= skip.position.x - TAG_GAP: edge = skip.position.x - TAG_GAP
            else: under = maxf(area_top, skip.end.y + TAG_GAP)
        var left := []      # where each placard starts: centred on its spot, then moved clear of the one before it
        var x := from
        for it in row:
            x = maxf(x, it.spot.x - it.tag.size.x / 2.0)
            left.append(x)
            x += it.tag.size.x + TAG_GAP
        var right := edge
        for i in range(row.size() - 1, -1, -1):      # and back from the right edge
            left[i] = minf(left[i], right - row[i].tag.size.x)
            right = left[i] - TAG_GAP
        var h := 0.0      # the tallest in the row; the others stand level with its edge nearest the car
        for it in row: h = maxf(h, it.tag.size.y)
        var y := clampf(top - TAG_CLEAR - h, under, maxf(under, area_low - h)) if side < 0 else clampf(low + TAG_CLEAR, area_top, area_low - h)
        for i in range(row.size()):
            var tag: Button = row[i].tag
            tag.position = Vector2(left[i], y + (h - tag.size.y if side < 0 else 0.0))
            var spot: Vector2 = row[i].spot
            spot.x = clampf(spot.x, from, to)
            pin_lines.append([spot, Vector2(left[i] + tag.size.x / 2.0, y + h - 4.0 if side < 0 else y + 4.0), tag.get_meta("lit", false)])
    pin_root.queue_redraw()

func _draw_pin_lines() -> void:
    for l in pin_lines:
        var c := UI.INK if l[2] else Color("a9a596")
        pin_root.draw_line(l[0], l[1], Color(0, 0, 0, 0.55), 4.5, true)
        pin_root.draw_line(l[0], l[1], c, 2.0, true)
        pin_root.draw_circle(l[0], 6.0, UI.BG)
        pin_root.draw_circle(l[0], 4.2, c)

func _on_screen(p: Vector3) -> Vector2: return room.on_screen(cam, frame.open_rect(), p)

# ---------- camera. The picture is centred in the open space between the plate and the drawer (GarageRoom.aim).
func _place_camera(k: float) -> void:
    yaw = lerp_angle(yaw, goal.yaw, k)
    pitch = lerpf(pitch, goal.pitch, k)
    dist = lerpf(dist, goal.dist, k)
    focus = focus.lerp(goal.focus, k)
    room.aim(cam, frame.open_rect(), yaw, pitch, dist, focus)

func _process(dt: float) -> void:
    _place_camera(1.0 - pow(0.002, dt))
    _place_tags()

func _unhandled_input(ev: InputEvent) -> void:
    if ev is InputEventScreenTouch:
        if ev.pressed:
            if not rig.bolting.is_empty(): rig.finish_bolts()      # a tap skips it
            else: press = ev.position
        elif press != Vector2.INF:
            press = Vector2.INF
            _tap(ev.position)
    if ev is InputEventScreenDrag:
        if press != Vector2.INF and ev.position.distance_to(press) > 12.0: press = Vector2.INF
        goal.yaw -= ev.relative.x * 0.008
        goal.pitch = clampf(goal.pitch + ev.relative.y * 0.005, 0.05, 1.2)
    elif ev is InputEventMagnifyGesture:
        goal.dist = clampf(goal.dist / ev.factor, 4.5, 12.0)
    elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        goal.dist = clampf(goal.dist * (0.92 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 4.5, 12.0)

# A tap on a damaged spot of the car opens Service (note N46). The placards and the drawer take their own taps, and on a part's page the car is only looked at.
func _tap(p: Vector2) -> void:
    if sel != "" or tab == "service": return
    var places := rig.hurt_places(cam.global_position)
    for id in places:
        if _on_screen(places[id]).distance_to(p) > float(Game.CFG.damage.close.tap): continue
        Sfx.play("click", 0.05, 0.03)
        open_tab("service")
        return

func test_hook() -> void:      # testing:  -- --pick=engine --cam=yaw,pitch,dist --focus=x,y,z --noui --cutaway --look={"front":3}
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--tab="):
            open_tab(a.trim_prefix("--tab="))
        elif a.begins_with("--sub="):        # --sub=armor:plate:3  a group's page, and the part picked out on it
            var v := a.trim_prefix("--sub=").split(":")
            sub[v[0]] = v[1]
            _pick(v[0])
            if v.size() > 2: choice[v[1]] = int(v[2])
            _look_at_tab()
            refresh()
        elif a.begins_with("--livery="):
            open_paint("livery", a.trim_prefix("--livery="))
        elif a.begins_with("--paint="):
            _pick("paint")
            choice["paint"] = int(a.trim_prefix("--paint="))
            refresh()
        elif a.begins_with("--pick="):
            _pick(a.trim_prefix("--pick="))
        elif a.begins_with("--cam="):
            var v := a.trim_prefix("--cam=").split_floats(",")
            goal = {"yaw": v[0], "pitch": v[1], "dist": v[2], "focus": Vector3(0, 0.75, 0)}
            _place_camera(1.0)
        elif a.begins_with("--dmg="):      # --dmg=hood:1,dFL:0.6,ws:0.5,health:30
            for pair in a.trim_prefix("--dmg=").split(","):
                var kv := pair.split(":")
                if kv[0] == "health": Game.state.health = float(kv[1])
                elif rig.car.panes.has(kv[0]): Game.state.glass[kv[0]] = float(kv[1])
                else: Game.state.dmg[kv[0]] = float(kv[1])
            rig.apply()
        elif a == "--noui":
            layer.visible = false
        elif a == "--cutaway":
            rig.cutaway()
        elif a == "--ad":                    # with --store=mock: the forced ad is due now
            Game.state.stats["runs"] = 99
            Store.runs_since_ad = 99
            Store.at_depot()
        elif a.begins_with("--focus="):      # --focus=x,y,z  look at this point of the car instead of its middle
            var f := a.trim_prefix("--focus=").split_floats(",")
            goal.focus = Vector3(f[0], f[1], f[2])
            _place_camera(1.0)
        elif a.begins_with("--look="):
            var l: Dictionary = Game.look()
            l.merge(JSON.parse_string(a.trim_prefix("--look=")), true)
            rig.apply(l)
