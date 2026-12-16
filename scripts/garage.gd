extends Node3D
# Home screen: the car in the depot garage, in three tabs. Jobs loads the trunk, back seat and trailer from this depot's
# board; Customize upgrades and paints the car; Service fixes, fuels and reloads. Each tab tags only its own spots on the car.

const TABS := [["jobs", "Jobs"], ["custom", "Customize"], ["service", "Service"]]
const TAB_YAW := {"jobs": 0.72, "custom": -2.2, "service": -0.95}      # each tab turns the car to what it is about

const SPOTS := [
    # id, label, point on the car (car space), camera yaw, kind, tab, row its tag stands in (-1 above the car, 1 below, 0 no tag)
    ["trunk", "Trunk", Vector3(-2.0, 1.12, 0.0), 0.25, "slot", "jobs", -1],
    ["seat", "Back seat", Vector3(-0.75, 1.2, -0.5), -1.25, "slot", "jobs", -1],
    ["trailer", "Trailer", Vector3(-3.12, 0.5, 0.0), 0.5, "slot", "jobs", 1],
    ["engine", "Engine", Vector3(1.75, 1.1, 0.0), 2.6, "group", "custom", -1],
    ["paint", "Paint", Vector3(-0.35, 1.45, 0.0), 0.95, "paint", "custom", -1],
    ["gun", "Gun", Vector3(0.45, 1.2, 1.06), 1.35, "group", "custom", -1],
    ["crew", "Crew", Vector3(0.1, 1.2, -0.78), -1.45, "group", "custom", 1],
    ["armor", "Armor", Vector3(-0.6, 0.62, -1.05), -1.75, "group", "custom", 1],
    ["wheels", "Wheels", Vector3(1.55, 0.4, -1.0), -2.35, "group", "custom", 1],
    ["parts", "Parts you own", Vector3.ZERO, 0.72, "inventory", "custom", 0],
    ["settings", "Settings", Vector3.ZERO, 0.72, "settings", "", 0],
]
# The box the car fills (car space): the tags stand clear of it.
const CAR_BOX := AABB(Vector3(-3.1, 0.0, -1.1), Vector3(5.7, 1.5, 2.3))
const TAG_GAP := 8.0          # between tags in a row
const TAG_CLEAR := 26.0       # between the car and a row of tags
const EDGE := 8.0
const PHONE_SHAPE := 0.56     # width over height of the widest phone

var rig: CarRig
var cam: Camera3D
var yaw := 0.72
var pitch := 0.4
var dist := 9.2
var focus := Vector3(0, 0.75, 0)
var goal := {"yaw": 0.72, "pitch": 0.4, "dist": 9.2, "focus": Vector3(0, 0.75, 0)}
var tab := "jobs"
var sel := ""           # the spot whose sheet is open, "" for the tab's own sheet
var sub := {}            # group id -> which of its slots the sheet is showing
var pins := {}
var pin_root: Control
var pin_lines := []     # [point on the car, edge of its tag], drawn behind the tags
var bottom: PanelContainer
var layer: CanvasLayer
var root: VBoxContainer
var sheet: VBoxContainer
var strip_slot: Control
var dragging := false
var settings_note := ""
var reset_armed := false      # Start over needs a second tap

func _ready() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("121315")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("d8d4c8")
    env.ambient_light_energy = 0.4
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = Color("121315")
    env.fog_density = 0.025
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-1.05, 0.6, 0)
    sun.light_energy = 1.1
    sun.light_color = Color("fff0dc")
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL      # one shadow pass is plenty for one car on a floor
    sun.directional_shadow_max_distance = 30.0
    add_child(sun)
    var fill := DirectionalLight3D.new()
    fill.rotation = Vector3(-0.5, -2.4, 0)
    fill.light_energy = 0.45
    fill.light_color = Color("b8ccff")
    add_child(fill)
    var floor_mesh := MeshInstance3D.new()
    var pm := PlaneMesh.new()
    pm.size = Vector2(60, 60)
    floor_mesh.mesh = pm
    var fm := StandardMaterial3D.new()
    fm.albedo_color = Color("2a2b2d")
    fm.roughness = 0.9
    floor_mesh.material_override = fm
    add_child(floor_mesh)
    rig = CarRig.new()
    add_child(rig)
    cam = Camera3D.new()
    cam.fov = 44
    cam.keep_aspect = Camera3D.KEEP_WIDTH
    add_child(cam)
    _build_ui()
    _place_camera(1.0)
    Store.changed.connect(refresh)
    Store.at_depot()      # the one place a forced ad may show: parked at a depot, after a run

func _build_ui() -> void:
    layer = CanvasLayer.new()
    add_child(layer)
    pin_root = Control.new()
    pin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    pin_root.draw.connect(_draw_pin_lines)
    layer.add_child(pin_root)
    for s in SPOTS:
        if s[6] == 0:
            continue
        var b := UI.button("", false, 14)
        b.custom_minimum_size = Vector2(0, 40)
        b.pressed.connect(_pick.bind(s[0]))
        pin_root.add_child(b)
        pins[s[0]] = b
    root = UI.vbox(0)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(root)
    UI.fit_safe_area(root)
    strip_slot = Control.new()
    root.add_child(strip_slot)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(gap)
    bottom = UI.panel(UI.PAN, 0, 12)
    root.add_child(bottom)
    sheet = UI.vbox(8)
    bottom.add_child(sheet)
    refresh()

func refresh() -> void:
    rig.apply()
    var strip := UI.status_strip()
    root.remove_child(strip_slot)
    strip_slot.queue_free()
    strip_slot = strip
    root.add_child(strip)
    root.move_child(strip, 0)
    for s in SPOTS:
        if not pins.has(s[0]):
            continue
        var b: Button = pins[s[0]]
        var text: String = s[1]
        if s[4] == "slot":
            var n: int = Game.board_for(s[0]).size()
            text += " · loaded" if Game.slot_job(s[0]) != null else (" · %d" % n if n > 0 else " · none")
            b.add_theme_stylebox_override("normal", UI.box(UI.SLOT_COLOR[s[0]].darkened(0.55), 17, 10, UI.SLOT_COLOR[s[0]]))
        elif s[4] == "group" and _group_can_buy(s[0]):
            text += " ↑"
        b.text = text
    _fill_sheet()

func _clear(n: Node) -> void:
    for c in n.get_children():
        n.remove_child(c)
        c.queue_free()

func _fill_sheet() -> void:
    _clear(sheet)
    if sel == "":
        _tab_row()
        match tab:
            "jobs": _jobs_home()
            "custom": _custom_home()
            "service": _pit_sheet()
        _map_button()
        return
    var spot: Array = SPOTS.filter(func(s): return s[0] == sel)[0]
    var head := UI.hbox(8)
    var title := UI.label(spot[1], 20)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(title)
    var back := UI.button("Done", false, 14)
    back.pressed.connect(_pick.bind(""))
    head.add_child(back)
    sheet.add_child(head)
    match spot[4]:
        "slot": _slot_sheet(sel)
        "group": _group_sheet(sel)
        "inventory": _inventory_sheet()
        "settings": _settings_sheet()
        "paint": _paint_sheet()

# ---------- the three tabs
func _tab_row() -> void:
    var row := UI.hbox(6)
    for t in TABS:
        var text: String = t[1]
        if t[0] == "service" and _needs_service():
            text += " !"
        var b := UI.button(text, false, 15)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if t[0] == tab:
            b.add_theme_stylebox_override("normal", UI.box(UI.INK, 12, 10))
            b.add_theme_stylebox_override("hover", UI.box(UI.INK, 12, 10))
            for c in ["font_color", "font_hover_color", "font_pressed_color"]:
                b.add_theme_color_override(c, UI.BG)
        elif text.ends_with("!"):
            b.add_theme_color_override("font_color", UI.WARN)
        b.pressed.connect(open_tab.bind(t[0]))
        row.add_child(b)
    sheet.add_child(row)

func open_tab(id: String) -> void:
    var turn: bool = id != tab
    tab = id
    _pick("")
    if turn:
        goal.yaw = float(TAB_YAW[id])

func _needs_service() -> bool:      # running low on something Service sells
    var low: float = Game.CFG.service_low
    return Game.state.health < Game.max_health() * low or Game.range_miles() < Game.full_range() * low or Game.state.ammo < float(Game.CFG.ammo_max) * low

func _heading(text: String) -> void:
    var row := UI.hbox(8)
    var title := UI.label(text, 18)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(title)
    var gear := UI.button("Settings", false, 13)
    gear.custom_minimum_size = Vector2(0, 36)
    gear.pressed.connect(_pick.bind("settings"))
    row.add_child(gear)
    sheet.add_child(row)

# Jobs: one row per storage spot, with what it carries or what this depot has for it.
func _jobs_home() -> void:
    _heading("Cargo and passengers")
    if Store.can_reward():      # a reward ad is only ever started by this button
        var bonus := UI.button("Watch an ad: +%s bonus\nfor delivering %s" % [UI.money(Store.offer.amount), Store.offer.what], false, 14)
        bonus.clip_text = true      # a long cargo name must not push the sheet wider than the screen
        bonus.custom_minimum_size = Vector2(0, 54)
        bonus.pressed.connect(Store.watch_reward)
        sheet.add_child(bonus)
    for s in SPOTS:
        if s[4] != "slot":
            continue
        var j = Game.slot_job(s[0])
        var n: int = Game.board_for(s[0]).size()
        var text := "Empty · no jobs here today"
        if j != null:
            text = "%s to %s" % [j.name, Game.towns[j.dest].name]
        elif n > 0:
            text = "Empty · %d job%s here" % [n, "" if n == 1 else "s"]
        var b := UI.button("", false, 14)
        b.add_theme_stylebox_override("normal", UI.box(UI.CHIP, 12, 10, UI.SLOT_COLOR[s[0]].darkened(0.2)))
        b.pressed.connect(_pick.bind(s[0]))
        var h := UI.hbox(10)
        h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
        h.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var spot := UI.label(s[1], 14, UI.SLOT_COLOR[s[0]].lightened(0.2))
        spot.custom_minimum_size = Vector2(72, 0)
        var what := UI.label(text, 14, UI.WARN if j != null else (UI.INK if n > 0 else UI.MUT))
        what.autowrap_mode = TextServer.AUTOWRAP_OFF
        what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        for l in [spot, what]:
            l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
            h.add_child(l)
        b.add_child(h)
        sheet.add_child(b)

func _custom_home() -> void:
    _heading("Upgrades and paint")
    sheet.add_child(UI.label("Tap a part of the car. An arrow means you can afford the next upgrade.", 13, UI.MUT))
    var owned := 0
    var total := 0
    for slot in Game.CFG.slots:
        owned += Game.owned_count(slot) - 1
        total += Game.CFG.slots[slot].parts.size() - 1
    var inv := UI.button("Parts you own: %d of %d upgrades" % [owned, total], false, 14)
    inv.pressed.connect(_pick.bind("parts"))
    sheet.add_child(inv)

func _map_button() -> void:
    var n: int = Game.drops().size()
    var go := UI.button("Open the map" if n == 0 else "Map: %d drop%s to make" % [n, "" if n == 1 else "s"], n > 0, 18)
    go.custom_minimum_size = Vector2(0, 54)
    go.pressed.connect(func(): get_parent().go("map"))
    sheet.add_child(go)

# How a job can be finished on this car: [text, colour]. A load already on board is only called out of range when
# no chain of depots gets there at all; the long way round is still a way.
func _reach_line(j: Dictionary, loaded: bool) -> Array:
    var r: Dictionary = Game.job_reach(j)
    if float(r.miles) <= 0.0 and not r.ok:
        return ["Out of range, even with fuel stops", UI.BAD]
    if not r.ok and not loaded and r.after != "":
        return ["Too far with this trailer on: %d mi by way of %s" % [int(r.miles), Game.towns[r.after].name], UI.BAD]
    if not r.ok and not loaded:
        return ["Out of range: %d mi by way of the fuel stops" % int(r.miles), UI.BAD]
    var n: int = r.stops.size()
    if r.after != "":
        return ["Drop the trailer in %s first" % Game.towns[r.after].name, UI.WARN]
    if n == 0:
        return ["In range on one tank", UI.GOOD]
    if n <= 2:
        return ["Fuel stop%s: %s" % ["" if n == 1 else "s", ", ".join(r.stops.map(func(id): return Game.towns[id].name))], UI.WARN]
    return ["%d fuel stops on the way" % n, UI.WARN]

func _job_row(j: Dictionary, loaded: bool, can_take: bool) -> Control:
    var p := UI.panel(UI.CHIP, 12, 10)
    var h := UI.hbox(10)
    p.add_child(h)
    var v := UI.vbox(2)
    v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(v)
    v.add_child(UI.label(j.name, 16))
    var extra := ""
    if j.trailer != "": extra += " · %s trailer" % j.trailer
    if j.person == "helpless": extra += " · helpless passenger"
    if j.person == "armed": extra += " · armed, shoots left"
    if j.fragile: extra += " · fragile"
    v.add_child(UI.label("to %s, %s · %d mi · due %s%s" % [Game.towns[j.dest].name, Game.towns[j.dest].st, int(j.miles), UI.day(j.due), extra], 12, UI.MUT))
    var reach := _reach_line(j, loaded)
    v.add_child(UI.label(reach[0], 12, reach[1]))
    var side := UI.vbox(4)
    h.add_child(side)
    var pay := UI.label(UI.money(j.pay), 18, UI.GOOD)
    pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    side.add_child(pay)
    var far: bool = not loaded and not Game.job_reach(j).ok
    var b := UI.button("Unload" if loaded else ("Too far" if far else "Load"), not loaded, 14)
    b.custom_minimum_size = Vector2(84, 40)
    b.disabled = far or (not loaded and not can_take)
    b.pressed.connect(func():
        if loaded: Game.put_back(int(j.id))
        else: Game.take_job(int(j.id))
        refresh())
    side.add_child(b)
    return p

func _slot_sheet(slot: String) -> void:
    var cur = Game.slot_job(slot)
    var board: Array = Game.board_for(slot)
    if cur != null:
        sheet.add_child(UI.label("Loaded", 12, UI.MUT))
        if cur.get("from", "") == Game.state.at:
            sheet.add_child(_job_row(cur, true, false))
        else:
            sheet.add_child(UI.label("%s for %s, due %s. %s" % [cur.name, Game.towns[cur.dest].name, UI.day(cur.due), UI.money(cur.pay)], 15))
            var reach := _reach_line(cur, true)
            sheet.add_child(UI.label(reach[0], 12, reach[1]))
        _cargo_care(cur)
    if board.is_empty() and cur == null:
        sheet.add_child(UI.label("Nothing for the %s at this depot today." % Game.SLOT_NAME[slot].to_lower(), 14, UI.MUT))
    elif not board.is_empty():
        sheet.add_child(UI.label("At this depot. A full tank goes %d mi%s." % [int(Game.full_range()), " with the trailer" if Game.slot_job("trailer") != null else ""] if cur == null else "Also on offer (this spot is full)", 12, UI.MUT))
        var scroll := ScrollContainer.new()
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        var list := UI.vbox(6)
        list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.add_child(list)
        for j in board:
            list.add_child(_job_row(j, false, cur == null))
        list.minimum_size_changed.connect(func(): scroll.custom_minimum_size.y = minf(270.0, list.get_combined_minimum_size().y))
        sheet.add_child(scroll)

# How the load (or the passenger) is holding up, and a button to pay for putting it fully right.
# Arriving at a depot already restores some for free (CFG.arrival_restore).
func _cargo_care(j: Dictionary) -> void:
    if float(j.cond) >= 100.0:
        return
    var person: bool = j.person != ""
    var cost: float = Game.cargo_fix_cost(j)
    var row := UI.hbox(8)
    var note := UI.label("%s %d%%. At zero the job fails." % ["Health" if person else "Condition", int(ceil(float(j.cond)))], 13, UI.WARN)
    note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(note)
    var fix := UI.button("%s · %s" % ["Patch them up" if person else "Fix it up", UI.money(cost)], true, 14)
    fix.custom_minimum_size = Vector2(0, 40)
    fix.disabled = float(Game.state.cash) < cost
    fix.pressed.connect(func():
        if Game.fix_cargo(int(j.id)): Sfx.play("cash")
        refresh())
    row.add_child(fix)
    sheet.add_child(row)

func _group(id: String) -> Dictionary:
    for g in Game.CFG.groups:
        if g.id == id:
            return g
    return {}

func _group_can_buy(id: String) -> bool:      # something in this group is next in line and affordable
    for slot in _group(id).slots:
        for i in range(Game.CFG.slots[slot].parts.size()):
            if Game.part_state(slot, i) == "buy":
                return true
    return false

# What a part does, in a few words.
func _part_stat(slot: String, p: Dictionary) -> String:
    match slot:
        "front": return "%d%% ram damage, +%d health" % [int(round(float(p.ram) * 100.0)), int(p.health)]
        "plate": return "+%d health" % int(p.health)
        "win": return "%d%% grab damage" % int(round(float(p.grab) * 100.0))
        "roof": return "+%d health, +%d mi range" % [int(p.health), int(float(p.cans_gal) * float(Game.CFG.mpg))]
        "gun": return "%d damage a round" % int(p.damage)
        "ammo": return "damage ×%.2f" % float(p.mult)
        "sight": return "%d%% hits, %d m reach" % [int(round(float(p.hit) * 100.0)), int(p.range)]
        "belt": return "%d rounds" % int(p.capacity)
        "engine": return "%d%% top speed" % int(round(float(p.speed) * 100.0))
        "boost": return "no boost" if float(p.power) <= 0.0 else "+%d%% for %.1f s, every %d s" % [int(round(float(p.power) * 100.0)), float(p.seconds), int(p.cooldown)]
        "trans": return "%d%% pickup" % int(round(float(p.accel) / float(Game.CFG.slots.trans.parts[0].accel) * 100.0))
        "wheels": return "%d%% steering" % int(round(float(p.steer) * 100.0))
        "tank": return "%d gal, %d mi" % [int(p.gallons), int(float(p.gallons) * float(Game.CFG.mpg))]
        "handgun": return "shoots on the driver's side" if p.on else "the driver does not shoot"
        "gloves": return "+%d%% steering, +%d%% shake" % [int(round((float(p.steer) - 1.0) * 100.0)), int(round((float(p.shake) - 1.0) * 100.0))]
        "shades": return "+%d%% hits" % int(round(float(p.aim) * 100.0))
    return ""

# One group of slots (Armor, Gun, Engine, Wheels, Crew): pick a slot on the chip row, then buy the next part or fit one you own.
func _group_sheet(gid: String) -> void:
    var g := _group(gid)
    var slot: String = sub.get(gid, g.slots[0])
    var chips := UI.hbox(6)
    sheet.add_child(chips)
    for sid in g.slots:
        var c := UI.button(String(Game.CFG.slots[sid].short), sid == slot, 13)
        c.custom_minimum_size = Vector2(0, 38)
        c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        c.clip_text = true
        c.pressed.connect(func():
            sub[gid] = sid
            refresh())
        chips.add_child(c)
    var def: Dictionary = Game.CFG.slots[slot]
    sheet.add_child(UI.label("%s %d of %d owned." % [def.what, Game.owned_count(slot), def.parts.size()], 12, UI.MUT))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, minf(236.0, 60.0 * def.parts.size()))
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var list := UI.vbox(6)
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    sheet.add_child(scroll)
    for i in range(def.parts.size()):
        list.add_child(_part_row(slot, i))
    if slot == "wheels":
        sheet.add_child(UI.label("Stance (free to change): %s" % Game.stance().note, 12, UI.MUT))
        var row := UI.hbox(6)
        sheet.add_child(row)
        for i in range(Game.CFG.stances.size()):
            var b := UI.button(String(Game.CFG.stances[i].name), int(Game.state.stance) == i, 13)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            b.pressed.connect(func():
                Game.set_stance(i)
                refresh())
            row.add_child(b)

func _part_row(slot: String, i: int) -> Control:
    var p: Dictionary = Game.CFG.slots[slot].parts[i]
    var st: String = Game.part_state(slot, i)
    var panel := UI.panel(UI.CHIP if st != "fitted" else Color("263326"), 12, 8)
    var h := UI.hbox(8)
    panel.add_child(h)
    var v := UI.vbox(1)
    v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(v)
    v.add_child(UI.label(String(p.name), 14, UI.INK if st != "locked" else UI.MUT))
    var note := _part_stat(slot, p)
    if st == "locked":
        note += " · needs %s first" % String(Game.CFG.slots[slot].parts[i - 1].name).get_slice(" · ", 0)
    var needed: String = Game.refit_strands(slot, i) if st == "owned" else ""
    if needed != "":
        note = "Too little range to deliver %s" % needed
    v.add_child(UI.label(note, 11, UI.MUT if needed == "" else UI.WARN))
    var text := {"fitted": "Fitted", "owned": "Fit · free", "buy": "Buy %s" % UI.money(p.cost), "short": UI.money(p.cost), "locked": "Locked"}
    var b := UI.button(text[st], st == "buy", 13)
    b.custom_minimum_size = Vector2(96, 40)
    b.disabled = st in ["fitted", "short", "locked"] or needed != ""
    if st == "fitted":
        b.add_theme_color_override("font_disabled_color", UI.GOOD)
    b.pressed.connect(func():
        if st == "buy":
            if Game.buy_part(slot, i): Sfx.play("cash")
        else:
            Game.fit_part(slot, i)
        refresh())
    h.add_child(b)
    return panel

# Everything you own, slot by slot. Tap a row to go to that slot.
func _inventory_sheet() -> void:
    sheet.add_child(UI.label("Every part you buy stays yours. Fit any of them here for free.", 12, UI.MUT))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 300)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var list := UI.vbox(4)
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    sheet.add_child(scroll)
    for g in Game.CFG.groups:
        list.add_child(UI.label(String(g.name), 12, UI.WARN))
        for slot in g.slots:
            var def: Dictionary = Game.CFG.slots[slot]
            var b := UI.button("%s: %s   (%d of %d owned)" % [def.name, Game.part(slot).name, Game.owned_count(slot), def.parts.size()], false, 13)
            b.alignment = HORIZONTAL_ALIGNMENT_LEFT
            b.clip_text = true
            b.custom_minimum_size = Vector2(0, 40)
            b.pressed.connect(func():
                sub[g.id] = slot
                sel = ""
                _pick(g.id))
            list.add_child(b)

# Sound, and when the store is switched on: remove ads, Restore Purchases, privacy choices.
func _settings_sheet() -> void:
    var snd := UI.button("Sound: on" if Sfx.on() else "Sound: off", false, 15)
    snd.pressed.connect(func():
        Sfx.set_on(not Sfx.on())
        refresh())
    sheet.add_child(snd)
    if Store.enabled():
        if Store.no_ads():
            sheet.add_child(UI.label("Ads removed. Thank you. Reward ads stay available if you want a bonus.", 14, UI.GOOD))
        else:
            var price: String = Store.price_text()
            var buy := UI.button("Remove ads" + (" · " + price if price != "" else ""), true, 16)
            buy.custom_minimum_size = Vector2(0, 50)
            buy.disabled = Store.busy
            buy.pressed.connect(Store.buy_remove_ads)
            sheet.add_child(buy)
            sheet.add_child(UI.label("One purchase, kept for good. It removes the ads that show at a depot after a run. Reward ads you choose to watch stay.", 13, UI.MUT))
        var restore := UI.button("Restore Purchases", false, 15)
        restore.disabled = Store.busy
        restore.pressed.connect(func():
            Store.restore(func(found: int):
                settings_note = "Purchases restored." if found > 0 else "Nothing to restore on this account."
                refresh()))
        sheet.add_child(restore)
        if settings_note != "":
            sheet.add_child(UI.label(settings_note, 13, UI.MUT))
        if Store.privacy_available():
            var privacy := UI.button("Privacy choices", false, 15)
            privacy.pressed.connect(Store.show_privacy)
            sheet.add_child(privacy)
    var again := UI.button("Tap again to erase this save and start over" if reset_armed else "Start over", false, 15)
    if reset_armed:
        again.add_theme_color_override("font_color", UI.BAD)
    again.pressed.connect(func():
        if reset_armed:
            Game.new_game(Game.start_town, true)      # the sound switch and a remove-ads purchase are kept
            reset_armed = false
            settings_note = ""
            _pick("")
        else:
            reset_armed = true
            refresh())
    sheet.add_child(again)
    var stamp := FileAccess.get_file_as_string("res://build.txt").strip_edges()
    sheet.add_child(UI.label("Build %s" % (stamp if stamp != "" else "unknown"), 12, UI.MUT))

func _pit_sheet() -> void:
    _heading("Fix, fuel and reload")
    var c: Dictionary = Game.fill_cost()
    var t: Dictionary = Game.towns[Game.state.at]
    var total: float = c.ammo + c.repair + c.gas
    var all := UI.button("Fix, fuel and reload everything · %s" % UI.money(total) if total >= 0.5 else "Tank and ammo are full and the car is fixed", total >= 0.5, 16)
    all.disabled = total < 0.5
    all.pressed.connect(func():
        Game.repair()
        Game.buy_gas(Game.tank_gal())
        Game.buy_ammo()
        refresh())
    sheet.add_child(all)
    var row := UI.hbox(6)
    sheet.add_child(row)
    for item in [["Gas %s" % UI.money(c.gas), c.gas >= 0.5, func(): Game.buy_gas(Game.tank_gal())], ["Ammo %s" % UI.money(c.ammo), c.ammo >= 0.5, func(): Game.buy_ammo()],
            ["Repair %s" % UI.money(c.repair), c.repair >= 0.5, func(): Game.repair()]]:
        var b := UI.button(item[0], false, 13)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.disabled = not item[1]
        var act: Callable = item[2]
        b.pressed.connect(func():
            act.call()
            refresh())
        row.add_child(b)
    var body: Array = Game.damage_report()
    if not body.is_empty():
        sheet.add_child(UI.label("Body: " + "; ".join(body) + ". Repair puts panels and glass back as it restores health.", 12, UI.WARN))
    sheet.add_child(UI.label("Here: gas $%.2f a gallon, ammo %s per 100 rounds. A full tank is %d mi%s. If the tank is short when you leave, the map buys just what the trip needs." % [
        float(t.gas), UI.money(t.ammo), int(Game.full_range()), " with the trailer" if Game.slot_job("trailer") != null else ""], 12, UI.MUT))

# Paint and liveries: tap an owned colour or livery to fit it; the rest show how to earn them.
func _paint_sheet() -> void:
    sheet.add_child(UI.label("Paint: %s. Three cans of a colour from the road unlock it for good." % Game.paint().name, 13, UI.MUT))
    var grid := GridContainer.new()
    grid.columns = 5
    grid.add_theme_constant_override("h_separation", 6)
    grid.add_theme_constant_override("v_separation", 6)
    sheet.add_child(grid)
    for i in range(Game.CFG.paints.size()):
        var p: Dictionary = Game.CFG.paints[i]
        var owned: bool = Game.paint_owned(i)
        var b := Button.new()
        b.focus_mode = Control.FOCUS_NONE
        b.custom_minimum_size = Vector2(0, 46)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var col := Color(String(p.color))
        b.add_theme_stylebox_override("normal", UI.box(col if owned else col.darkened(0.6), 10, 4, Color.WHITE if int(Game.state.paint) == i else UI.LINE))
        b.add_theme_stylebox_override("hover", UI.box(col if owned else col.darkened(0.6), 10, 4, Color.WHITE))
        b.add_theme_stylebox_override("pressed", UI.box(col.darkened(0.2), 10, 4, Color.WHITE))
        b.add_theme_stylebox_override("disabled", UI.box(col.darkened(0.6), 10, 4, UI.LINE))
        b.add_theme_font_size_override("font_size", 11)
        b.add_theme_color_override("font_color", Color.BLACK if col.get_luminance() > 0.45 else Color.WHITE)
        b.add_theme_color_override("font_disabled_color", Color("c9ccd0"))
        b.text = "" if owned else "%d/%d" % [Game.cans_of(i), int(Game.CFG.paint_cans_needed)]
        b.tooltip_text = String(p.name)
        b.disabled = not owned
        b.pressed.connect(func():
            Sfx.play("click")
            Game.set_paint(i)
            refresh())
        grid.add_child(b)
    var here: String = Game.region_of(Game.state.at)
    var local := []
    var elsewhere := []
    for i in range(Game.CFG.paints.size()):
        var p: Dictionary = Game.CFG.paints[i]
        if Game.paint_owned(i):
            continue
        if p.region == here:
            local.append(p.name)
        elif not elsewhere.has(Game.CFG.region_names[p.region]):
            elsewhere.append(Game.CFG.region_names[p.region])
    var hint := ""
    if not local.is_empty():
        hint = "Cans on the roads round here (%s): %s. " % [Game.CFG.region_names[here], ", ".join(local)]
    if not elsewhere.is_empty():
        hint += "Other colours turn up on %s." % ", ".join(elsewhere)
    if hint != "":
        sheet.add_child(UI.label(hint, 12, UI.MUT))
    sheet.add_child(UI.label("Livery", 12, UI.MUT))
    var row := GridContainer.new()
    row.columns = 3
    row.add_theme_constant_override("h_separation", 6)
    row.add_theme_constant_override("v_separation", 6)
    sheet.add_child(row)
    var none := UI.button("None", String(Game.state.livery) == "", 13)
    none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    none.pressed.connect(func():
        Game.set_livery("")
        refresh())
    row.add_child(none)
    for l in Game.CFG.liveries:
        var owned: bool = Game.livery_owned(l.id)
        var b := UI.button(String(l.name) if owned else "%s\n%s" % [l.name, _livery_progress(l)], String(Game.state.livery) == l.id, 12)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.clip_text = true
        b.disabled = not owned
        b.pressed.connect(func():
            Game.set_livery(l.id)
            refresh())
        row.add_child(b)

func _livery_progress(l: Dictionary) -> String:
    var have: float = minf(Game.livery_progress(l), float(l.need))
    match String(l.how):
        "race": return "%d of %d race wins" % [int(have), int(l.need)]
        "passengers": return "%d of %d riders" % [int(have), int(l.need)]
    return "%d of %d mi" % [int(have), int(l.need)]

func _pick(id: String) -> void:
    sel = "" if id == sel else id
    for s in SPOTS:
        if s[0] == sel and s[5] != "":
            tab = s[5]
    reset_armed = false
    rig.open_part("TrunkLid", -1.1 if sel == "trunk" else 0.0)
    rig.open_part("Hood", 0.95 if sel == "engine" else 0.0)
    if sel in ["", "parts", "settings"]:
        goal = {"yaw": goal.yaw, "pitch": 0.4, "dist": 9.2, "focus": Vector3(0, 0.75, 0)}
    else:
        var spot: Array = SPOTS.filter(func(s): return s[0] == sel)[0]
        goal = {"yaw": spot[3], "pitch": 0.5, "dist": 5.6, "focus": rig.at(spot[2])}
        if spot[4] == "paint" or sel in ["armor", "wheels"]:      # stand back: these are about the whole car
            goal = {"yaw": spot[3], "pitch": 0.42, "dist": 9.0, "focus": Vector3(0, 0.75, 0)}
    refresh()

func _unhandled_input(ev: InputEvent) -> void:
    if ev is InputEventScreenDrag:
        goal.yaw -= ev.relative.x * 0.008
        goal.pitch = clampf(goal.pitch + ev.relative.y * 0.005, 0.12, 1.2)
    elif ev is InputEventMagnifyGesture:
        goal.dist = clampf(goal.dist / ev.factor, 4.5, 16.0)
    elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
        goal.dist = clampf(goal.dist * (0.92 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08), 4.5, 16.0)

func _place_camera(k: float) -> void:
    yaw = lerp_angle(yaw, goal.yaw, k)
    pitch = lerpf(pitch, goal.pitch, k)
    dist = lerpf(dist, goal.dist, k)
    focus = focus.lerp(goal.focus, k)
    # the sheet covers the lower part of the screen, so look a little below the car to lift it into view
    var look := focus - Vector3(0, dist * 0.16, 0)
    var screen := get_viewport().get_visible_rect().size      # the car is framed for a phone's shape: in a wider window, stand back
    var away := dist * maxf(1.0, screen.x / screen.y / PHONE_SHAPE)
    cam.position = look + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * away
    cam.look_at(look)

func _process(dt: float) -> void:
    _place_camera(1.0 - pow(0.002, dt))
    _place_tags()

# The tags stand in one row above the car and one below it, each with a line to its spot. In a row they keep the order of
# their spots on screen and push each other aside, so they never overlap and their lines do not cross.
func _place_tags() -> void:
    pin_lines = []
    var rows := {-1: [], 1: []}
    for s in SPOTS:
        if not pins.has(s[0]):
            continue
        var b: Button = pins[s[0]]
        var w := rig.at(s[2])
        b.visible = sel == "" and s[5] == tab and not cam.is_position_behind(w)
        if b.visible:
            b.size = b.get_combined_minimum_size()
            rows[s[6]].append({"tag": b, "spot": cam.unproject_position(w)})
    var top := INF
    var low := -INF
    for i in range(8):
        var y := cam.unproject_position(rig.at(CAR_BOX.get_endpoint(i))).y
        top = minf(top, y)
        low = maxf(low, y)
    var area_top := strip_slot.get_global_rect().end.y + EDGE
    var area_low := bottom.get_global_rect().position.y - EDGE
    var width := pin_root.size.x
    for side in rows:
        var row: Array = rows[side]
        if row.is_empty():
            continue
        row.sort_custom(func(a, c): return a.spot.x < c.spot.x)
        var left := []      # where each tag starts: centred on its spot, then moved clear of the one before it
        var x := EDGE
        for it in row:
            x = maxf(x, it.spot.x - it.tag.size.x / 2.0)
            left.append(x)
            x += it.tag.size.x + TAG_GAP
        var right := width - EDGE
        for i in range(row.size() - 1, -1, -1):      # and back from the right edge
            left[i] = minf(left[i], right - row[i].tag.size.x)
            right = left[i] - TAG_GAP
        var h: float = row[0].tag.size.y
        var y := maxf(area_top, top - TAG_CLEAR - h) if side < 0 else minf(area_low - h, low + TAG_CLEAR)
        for i in range(row.size()):
            var tag: Button = row[i].tag
            tag.position = Vector2(left[i], y)
            pin_lines.append([row[i].spot, Vector2(left[i] + tag.size.x / 2.0, y + h if side < 0 else y)])
    pin_root.queue_redraw()

func _draw_pin_lines() -> void:
    for l in pin_lines:
        pin_root.draw_line(l[0], l[1], Color(UI.BG, 0.8), 4.0, true)
        pin_root.draw_line(l[0], l[1], UI.INK, 1.5, true)
        pin_root.draw_circle(l[0], 5.5, UI.BG)
        pin_root.draw_circle(l[0], 4.0, UI.INK)

func test_hook() -> void:      # testing:  -- --pick=engine --cam=yaw,pitch,dist --focus=x,y,z --noui --cutaway --look={"front":3}
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--tab="):
            open_tab(a.trim_prefix("--tab="))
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
                elif Game.CFG.damage.glass.has(kv[0]): Game.state.glass[kv[0]] = float(kv[1])
                else: Game.state.dmg[kv[0]] = float(kv[1])
            rig.apply()
        elif a == "--noui":
            layer.visible = false
        elif a == "--cutaway":
            rig.cutaway()
        elif a.begins_with("--offer="):      # with --store=mock: a reward ad on offer for this many dollars
            Store.offer = {"amount": float(a.trim_prefix("--offer=")), "what": "Medicine crate"}
            refresh()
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
