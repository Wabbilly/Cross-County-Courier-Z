extends RefCounted
# The trip test's check that the dash is made of ready pieces (batch B14, Dec 29, scripts/run_hud.gd and hud_pen.gd). Drawn stroke by stroke it was half of a run's draw calls, and hundreds of buffers for
# the graphics chip in every picture. Now each piece is made when it looks like that for the first time, and then kept.
#   -- --trip-test --only=smooth_dash

const DEAR := ["draw_circle", "draw_arc", "draw_ellipse", "draw_polyline", "draw_polygon", "draw_colored_polygon", "draw_style_box"]

var t: Node
var run_: Node
var h: RunHud
var seen := 0

func _init(test: Node) -> void: t = test

func run() -> String:
    for file in ["run_hud", "run_hud_rocket", "run_hud_radio", "run_cabin", "run_msg", "run_sight", "raider_warn", "boss_bar"]:
        for line in FileAccess.get_file_as_string("res://scripts/%s.gd" % file).split("\n"):
            var code := line.get_slice("#", 0)
            for call_ in DEAR: if code.contains(call_ + "("): return "%s.gd draws something stroke by stroke again, in every picture (%s). Make a piece of it (scripts/hud_pen.gd)" % [file, code.strip_edges().left(80)]
    # a quiet road: nothing on the dash has to be made
    run_ = await t._stage()
    h = run_.hud_ctl
    for l in RunMsg.LOOK:      # the signs of the messages are drawn with a pen, too
        if RunMsg._signed({"tone": l[2], "icon": l[1]}) and run_.hud.msg._sign(l[1], 20, RunMsg.TONE[l[2]]).get_surface_count() != 1: return "the sign \"%s\" of a message is empty" % l[1]
    run_.cool = 0.0
    Game.state.owned.boost = [0, 1]
    Game.state.fit.boost = 1
    await t._frames(30)
    var before := HudPen.made
    var had := {}
    for id in h.kept: had[id] = h.kept[id].size()
    await t._frames(150)
    var new_ := h.kept.keys().filter(func(id): return id != "gas" and h.kept[id].size() != had.get(id, 0))
    if not new_.is_empty() or HudPen.made - before > 12: return "driving straight on for 5 seconds, the dash made %d of its pieces anew: %s and the gas gauge" % [HudPen.made - before, new_]
    # the exit's card is moved and not painted anew
    run_.prog = float(run_.ramps.list.filter(func(r): return r.kind == "off" and r.depot)[-1].from) / run_.ramps.mpm - 1.5
    for part in [run_.scenery, run_.signs, run_.ramps, run_.depots, run_.exits]: part.jump()
    var card: RunExitCard = run_.exits.card
    var paints := [0, 0]
    card.plate.draw.connect(func(): paints[0] += 1)
    for i in range(60):
        await t._frames(1)
        if card.visible: paints[1] += 1
    if paints[1] < 30: return "the exit's card was up for %d of 60 pictures" % paints[1]
    if paints[0] < 1 or paints[0] > 12: return "the exit's card was painted %d times in %d pictures" % paints
    # everything it can show, twice: the second time all of it is there already
    run_.set_process(false)
    h.set_process(false)
    var made := []
    for again in range(2):
        before = HudPen.made
        await _all()
        made.append(HudPen.made - before)
    if made[1] > 0: return "the dash does not keep its pieces: %d of %d were made a second time" % [made[1], made[0]]
    if made[0] < 100 or seen < 300: return "only %d pieces of the dash were made for %d moments" % [made[0], seen]
    var most := 0
    for id in h.kept:
        most = maxi(most, h.kept[id].size())
        for looks in h.kept[id]: if (h.kept[id][looks] as ArrayMesh).get_surface_count() != 1: return "there is nothing on the piece \"%s\" of the dash when it shows %s" % [id, looks]
    for want in ["top", "ends", "marker", "car", "trailer", "dial", "gas", "pump", "needle", "pause", "swap", "nos", "fire", "eye", "ring31", "ring42", "wheel", "drag", "badge", "sign", "glass", "many"]:
        if not h.kept.has(want): return "no %s on the dash in %d moments" % [want, seen]
    if not h.words.is_empty(): return "\"%s\" is said on the dash and never written" % h.words[0][2]
    print("TRIP smooth: the dash is %d pieces with up to %d looks each, %d meshes for %d moments, and a quiet road needs no new one" % [h.kept.size(), most, made[0], seen])
    return ""

func _shot() -> void:
    seen += 1
    h.queue_redraw()
    await t._frames(1)

func _all() -> void:
    var S: Dictionary = Game.state
    var tank: float = Game.tank_gal()
    for i in range(0, 41):      # speed, gas, health, ammo and what is hitched, from nothing to full
        run_.speed = Game.top_speed() * i / 40.0
        S.gas = tank * i / 40.0
        S.health = Game.max_health() * i / 40.0
        S.ammo = Game.ammo_max() * i / 40.0
        S.cargo = [] if i == 0 else [{"id": 900001, "name": "Drum kit", "slot": "trailer", "trailer": "Flatbed", "person": "", "special": "", "long": false, "fragile": true, "from": "FLG", "dest": "ABQ", "miles": 325.0, "pay": 385.0, "due": 12.0, "cond": i * 2.5}]
        for z in S.dmg: S.dmg[z] = 1.0 - i / 40.0
        for beat in [0.1, 0.5]:
            h.t = beat
            await _shot()
    S.cargo = []
    h.t = 0.1
    for w in ["swap", "nos", "fire", "eye", "pause", "rocket", "radio"]:
        h.down[w] = true
        for wait in [0.0, 0.5]:
            run_.cool = wait
            run_.boost_cool = wait
            await _shot()
        h.down.erase(w)
    for i in range(31):      # the rings of FIRE and NOS
        run_.heat = Game.belt() * i / 30.0
        run_.boost_t = float(Game.part("boost").seconds) * i / 30.0
        await _shot()
        run_.cool = float(Game.CFG.gun_cooldown) * i / 30.0
        run_.boost_t = 0.0
        run_.boost_cool = float(Game.part("boost").cooldown) * i / 30.0
        await _shot()
    run_.heat = 0.0
    run_.cool = 0.0
    run_.boost_cool = 0.0
    var was: Array = run_.zs.duplicate()
    for cam in ["nose", "cabin"]:      # and what the views from the car mark round it
        run_.cams.on = cam
        for e in [["grab", -1.0, 0.0, "", 1], ["grab", -1.0, 1.0, "", 1], ["grabT", 1.0, 3.0, "", 1], ["ride", 1.0, 9.0, "veh", 0], ["ride", -1.0, 12.0, "veh", 1], ["ride", -1.0, 2.0, "veh", 1]]:
            var z := {"st": e[0], "side": e[1], "x": run_.car_x + float(e[1]) * 2.0, "z": e[2], "from": "B", "big": e[4] == 1}
            if e[3] != "": z["veh"] = true
            run_.zs.append(z)
        for lean in [-1.0, 0.0, 1.0]:
            h.wheel_lean = lean
            for held in [false, true]:
                h.down.wheel = held
                await _shot()
        run_.zs = was.duplicate()
    h.down.erase("wheel")
    run_.cams.on = ""
    run_.mode = "gun"
    run_.view = 1.0
    await _shot()
    run_.mode = "drive"
    run_.view = 0.0
    h.wheel_lean = 0.0
    await _shot()
