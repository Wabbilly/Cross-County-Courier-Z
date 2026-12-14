extends Node3D
# Home screen: the car in the depot garage. Tap a storage spot to load a job from this depot's
# board, tap a part to upgrade it, then open the map to drive to a drop.

const SPOTS := [
    # id, label, point on the car (car space), camera yaw, kind
    ["trailer", "Hitch", Vector3(-3.12, 0.5, 0.0), 0.5, "slot"],
    ["trunk", "Trunk", Vector3(-2.0, 1.12, 0.0), 0.25, "slot"],
    ["seat", "Back seat", Vector3(-0.75, 1.2, -0.5), -1.25, "slot"],
    ["engine", "Engine", Vector3(1.75, 1.1, 0.0), 2.6, "up"],
    ["armor", "Armor", Vector3(0.35, 0.7, -1.05), -1.75, "up"],
    ["gun", "Gun", Vector3(0.45, 1.2, 1.06), 1.35, "up"],
    ["fuel", "Service", Vector3(-1.95, 0.9, -1.02), -0.7, "pit"],
    ["paint", "Paint", Vector3(-0.35, 1.45, 0.0), 0.95, "paint"],
]
const UP_WHAT := {"engine": "Top speed", "armor": "Health", "gun": "Rounds before the gun has to cool"}

var rig: CarRig
var cam: Camera3D
var yaw := 0.72
var pitch := 0.4
var dist := 9.2
var focus := Vector3(0, 0.75, 0)
var goal := {"yaw": 0.72, "pitch": 0.4, "dist": 9.2, "focus": Vector3(0, 0.75, 0)}
var sel := ""
var pins := {}
var layer: CanvasLayer
var root: VBoxContainer
var sheet: VBoxContainer
var strip_slot: Control
var dragging := false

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

func _build_ui() -> void:
    layer = CanvasLayer.new()
    add_child(layer)
    var pin_root := Control.new()
    pin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(pin_root)
    for s in SPOTS:
        var b := UI.button("", false, 13)
        b.custom_minimum_size = Vector2(0, 34)
        b.pressed.connect(_pick.bind(s[0]))
        pin_root.add_child(b)
        pins[s[0]] = b
    root = UI.vbox(0)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(root)
    strip_slot = Control.new()
    root.add_child(strip_slot)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(gap)
    var bottom := UI.panel(UI.PAN, 0, 12)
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
        var b: Button = pins[s[0]]
        var text: String = s[1]
        if s[4] == "slot":
            var j = Game.slot_job(s[0])
            var n: int = Game.board_for(s[0]).size()
            text = "%s: %s" % [s[1], j.name] if j != null else ("%s · %d job%s" % [s[1], n, "" if n == 1 else "s"] if n > 0 else "%s · empty" % s[1])
            var on: bool = sel == s[0]
            b.add_theme_stylebox_override("normal", UI.box(UI.SLOT_COLOR[s[0]].darkened(0.0 if on else 0.55), 17, 8, UI.SLOT_COLOR[s[0]]))
        elif s[4] == "up":
            text = "%s %d/%d" % [s[1], int(Game.state.up[s[0]]) + 1, Game.CFG[s[0]].size()]
        elif s[4] == "pit" and Game.range_miles() < Game.full_range() * 0.5:
            text = "Service · gas low"
        b.text = text
    _fill_sheet()

func _clear(n: Node) -> void:
    for c in n.get_children():
        n.remove_child(c)
        c.queue_free()

func _fill_sheet() -> void:
    _clear(sheet)
    if sel == "":
        var drops: Array = Game.drops()
        sheet.add_child(UI.label("Your car, %s depot" % Game.towns[Game.state.at].name, 19))
        if drops.is_empty():
            sheet.add_child(UI.label("Tap the trunk, back seat or trailer hitch to load a job from this depot. Tap any other part to upgrade it.", 14, UI.MUT))
        else:
            for d in drops:
                var names := []
                for j in d.jobs: names.append(j.name)
                sheet.add_child(UI.label("%s to %s, %d mi" % [", ".join(names), Game.towns[d.town].name, int(d.miles)], 14, UI.WARN))
        var go := UI.button("Open the map" if drops.is_empty() else "Map: %d drop%s to make" % [drops.size(), "" if drops.size() == 1 else "s"], not drops.is_empty(), 18)
        go.custom_minimum_size = Vector2(0, 54)
        go.pressed.connect(func(): get_parent().go("map"))
        sheet.add_child(go)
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
        "up": _upgrade_sheet(sel)
        "pit": _pit_sheet()
        "paint": _paint_sheet()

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
    var side := UI.vbox(4)
    h.add_child(side)
    var pay := UI.label(UI.money(j.pay), 18, UI.GOOD)
    pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    side.add_child(pay)
    var b := UI.button("Unload" if loaded else "Load", not loaded, 14)
    b.custom_minimum_size = Vector2(84, 40)
    b.disabled = not loaded and not can_take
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
    if board.is_empty() and cur == null:
        sheet.add_child(UI.label("Nothing for the %s at this depot today." % Game.SLOT_NAME[slot].to_lower(), 14, UI.MUT))
    elif not board.is_empty():
        sheet.add_child(UI.label("At this depot" if cur == null else "Also on offer (this spot is full)", 12, UI.MUT))
        var scroll := ScrollContainer.new()
        scroll.custom_minimum_size = Vector2(0, minf(220.0, 74.0 * board.size()))
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        var list := UI.vbox(6)
        list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.add_child(list)
        for j in board:
            list.add_child(_job_row(j, false, cur == null))
        sheet.add_child(scroll)

func _upgrade_sheet(track: String) -> void:
    var list: Array = Game.CFG[track]
    var lv := int(Game.state.up[track])
    var cur: Dictionary = list[lv]
    sheet.add_child(UI.label("%s. Now: %s (%s)" % [UP_WHAT[track], cur.name, _up_value(track, cur)], 14, UI.MUT))
    if lv + 1 < list.size():
        var nx: Dictionary = list[lv + 1]
        var b := UI.button("Upgrade to %s (%s) · %s" % [nx.name, _up_value(track, nx), UI.money(nx.cost)], Game.state.cash >= nx.cost, 15)
        b.disabled = Game.state.cash < nx.cost
        b.pressed.connect(func():
            Game.buy_upgrade(track)
            refresh())
        sheet.add_child(b)
        if Game.state.cash < nx.cost:
            sheet.add_child(UI.label("You need %s more." % UI.money(nx.cost - Game.state.cash), 12, UI.MUT))
    else:
        sheet.add_child(UI.label("Top of this track for now.", 14, UI.GOOD))

func _up_value(track: String, u: Dictionary) -> String:
    match track:
        "armor": return "%d health" % int(u.health)
        "engine": return "%d%% speed" % int(round(float(u.speed) * 100.0))
    return "%d rounds" % int(u.capacity)

func _pit_sheet() -> void:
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
    rig.open_part("TrunkLid", -1.1 if sel == "trunk" else 0.0)
    rig.open_part("Hood", 0.95 if sel == "engine" else 0.0)
    if sel == "":
        goal = {"yaw": yaw, "pitch": 0.4, "dist": 9.2, "focus": Vector3(0, 0.75, 0)}
    else:
        var spot: Array = SPOTS.filter(func(s): return s[0] == sel)[0]
        goal = {"yaw": spot[3], "pitch": 0.5, "dist": 5.6, "focus": rig.at(spot[2])}
        if spot[4] == "paint":      # stand back: paint and liveries are about the whole car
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
    cam.position = look + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
    cam.look_at(look)

func _process(dt: float) -> void:
    _place_camera(1.0 - pow(0.002, dt))
    var placed := []
    for s in SPOTS:
        var b: Button = pins[s[0]]
        var w := rig.at(s[2])
        b.visible = not cam.is_position_behind(w) and (sel == "" or sel == s[0])
        if b.visible:
            b.position = cam.unproject_position(w) - b.size / 2.0
            b.position.x = clampf(b.position.x, 6.0, get_viewport().get_visible_rect().size.x - b.size.x - 6.0)
            placed.append(b)
    # labels that land on top of each other step down until they are clear
    placed.sort_custom(func(a, c): return a.position.y < c.position.y)
    for i in range(placed.size()):
        for j in range(i):
            if Rect2(placed[i].position, placed[i].size).grow(3.0).intersects(Rect2(placed[j].position, placed[j].size)):
                placed[i].position.y = placed[j].position.y + placed[j].size.y + 6.0

func test_hook() -> void:      # testing:  -- --pick=engine --cam=yaw,pitch,dist --noui --look={"front":3}
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--pick="):
            _pick(a.trim_prefix("--pick="))
        elif a.begins_with("--cam="):
            var v := a.trim_prefix("--cam=").split_floats(",")
            goal = {"yaw": v[0], "pitch": v[1], "dist": v[2], "focus": Vector3(0, 0.75, 0)}
            _place_camera(1.0)
        elif a == "--noui":
            layer.visible = false
        elif a.begins_with("--look="):
            var l: Dictionary = Game.look()
            l.merge(JSON.parse_string(a.trim_prefix("--look=")), true)
            rig.apply(l)
