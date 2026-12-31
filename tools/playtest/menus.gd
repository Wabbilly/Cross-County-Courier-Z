extends Node
# Takes a picture of every menu between two runs (arrive, service, jobs, customize, map, set off), each in the same made-up situation every
# time, and counts the words on it. Run it before and after a change to the menus and lay the two folders side by side:
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
#       res://tools/playtest/menus.tscn -- --out=/tmp/menus [--only=service,arrive] [--list] [--store=mock] [--film] [--finish=matte]
# Words = everything a player can read in buttons and labels, without what is printed on the map and on the top plate.

var main: Node
var out := "/tmp/menus"
var only := []

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
    var all: Array = get_method_list().map(func(m): return String(m.name)).filter(func(n): return n.begins_with("at_")).map(func(n): return n.trim_prefix("at_"))
    if OS.get_cmdline_user_args().has("--list"):
        print(" ".join(all))
        return get_tree().quit()
    DirAccess.make_dir_recursive_absolute(out)
    main = load("res://scripts/main.gd").new()
    add_child(main)
    for id in all:
        if not only.is_empty() and not only.has(id): continue
        _new()
        if OS.get_cmdline_user_args().has("--film"): _film(id)
        RenderingServer.render_loop_enabled = OS.get_cmdline_user_args().has("--film")      # (nothing is drawn until the picture is taken: much quicker without a graphics card. Needs --fixed-fps)
        await call("at_" + id)
        await _frames(40)
        RenderingServer.render_loop_enabled = true
        await _frames(5)
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, id])
        var says := _words(main.current, [])
        print("MENU %s words=%d draw_calls=%d triangles=%d | %s" % [id, " ".join(says).split(" ", false).size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " / ".join(says)])
    get_tree().quit()

func _film(id: String) -> void:      # --film: every 4th frame from the moment the screen is put up as well, to see it move
    for k in range(40):
        for i in range(4): await get_tree().process_frame
        await RenderingServer.frame_post_draw
        get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [out, id, k])

func _frames(n: int) -> void:
    for i in range(n): await get_tree().process_frame

func _new(at := "ABQ", cash := 615.0) -> void:
    if Store.ads != null:      # (after the Settings at their longest)
        Store.ads = null
        Store.mode = "off"
        SettingsSheet.pretend_phone = false
    seed(108)
    StandIns.take_back()      # (only the scenes of the shop have other cars)
    Game.new_game(at)
    Game.state.cash = cash
    Game.state.day = 9.0
    for j in Game.state.board: j.due = float(j.due) + 8.0
    for a in OS.get_cmdline_user_args(): if a.begins_with("--finish="): Game.state.finish = a.trim_prefix("--finish=")      # how the paint shines

# Everything there is to read on the screen's own controls. A button that paints its own letters is counted by what a screen reader says of it.
func _words(n: Node, got: Array) -> Array:
    if n is CanvasItem and not n.visible: return got
    if n is CanvasLayer and not n.visible: return got
    var f = main.current.get("frame")
    if f and (n == f.plate or n == f.rail): return got
    if n is Label and n.text != "": got.append(n.text)
    if n is Button:
        var inside := []
        for c in n.get_children(): _words(c, inside)
        if n.text != "": got.append(n.text)
        elif inside.is_empty() and not n.accessibility_name in ["Back", "Settings", "Back to the map"]: got.append(n.accessibility_name)
        got.append_array(inside)
        return got
    for c in n.get_children(): _words(c, got)
    return got

func _hurt() -> void:
    Game.state.merge({"health": 38.0, "gas": 7.0, "ammo": 190.0}, true)
    Game.state.dmg = {"hood": 0.6, "bumpF": 1.0, "dFL": 0.5}
    Game.state.glass = {"ws": 0.6}

func _garage(tab: String, pick := "") -> void:
    main.go("garage", {"tab": tab})
    await _frames(4)
    if pick != "": main.current._pick(pick)

func _map(town := "", card := "") -> void:
    main.go("map", {"town": town})
    await _frames(6)
    if card != "": main.current._select(card, false)
    await _frames(4)

func _load(slots: Array) -> void:
    for slot in slots:
        for j in Game.board_for(slot):
            if Game.take_job(int(j.id)): break

# The end of a run from Flagstaff: how it ended, what happened on it.
func _end(kind: String, events: Array, cash_on_road: float, load_it := true) -> void:
    Game.state.at = "FLG"
    if load_it:
        Game.state.cargo = [{"id": 900001, "name": "Medicine crate", "slot": "trunk", "trailer": "", "person": "", "special": "", "long": false, "fragile": true, "from": "FLG", "dest": "ABQ", "miles": 325.0, "pay": 385.0, "due": 12.0, "cond": 58.0}]
    var r: Dictionary = Game.plan_drive("ABQ").run
    r.gas_paid = 12.0
    Game.pending_run = r
    main.go("run")
    await _frames(4)
    var run: Node = main.current
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    run.prog = run.miles * (1.0 if kind == "arrive" else 0.4)
    run.over = kind
    run.events = events
    run.kills = 31
    Game.state.cash = float(Game.state.cash) + cash_on_road
    run.taken.gas = 2.5
    run._summary()
    await _frames(60)

func at_01_arrive() -> void:
    _hurt()
    await _end("arrive", ["Wrecked a raider bike: +$40", "Won the street race: +$80"], 120.0)

func at_02_arrive_whole() -> void:
    Game.state.cash = 220.0
    await _end("arrive", [], 0.0)

func at_03_wreck() -> void: await _end("wreck", ["Wrecked a raider bike: +$40"], 40.0)

func at_04_gas() -> void: await _end("gas", [], 0.0)

func at_05_service() -> void:
    _hurt()
    await _garage("service")

func at_06_service_whole() -> void: await _garage("service")

func at_07_service_broke() -> void:
    _hurt()
    Game.state.cash = -120.0
    await _garage("service")

func at_08_jobs() -> void: await _garage("jobs")

func at_09_jobs_loaded() -> void:
    _load(["trunk", "seat"])
    await _garage("jobs")

func at_10_job_on_board() -> void:
    _load(["trunk"])
    Game.state.cargo[0].cond = 64.0
    await _garage("jobs", "trunk")

func at_10b_drop() -> void:      # a load from another depot, one tap on Drop it
    Game.state.cargo = [{"id": 900001, "name": "Medicine crate", "slot": "trunk", "trailer": "", "person": "", "special": "", "long": false, "fragile": true, "from": "FLG", "dest": "DFW", "miles": 650.0, "pay": 385.0, "due": 12.0, "cond": 64.0}]
    await _garage("jobs", "trunk")
    main.current.drop_armed = true
    main.current.refresh()

func at_11_custom() -> void: await _garage("custom")

func at_12_armor() -> void: await _garage("custom", "armor")

func at_13_paint() -> void:
    Game.state.paints.append(Game.paint_named("Bluebonnet"))
    await _garage("custom", "paint")

func at_14_livery() -> void:
    await _garage("custom", "paint")
    main.current.paint_page = "livery"
    main.current.refresh()

func at_14b_finish() -> void:
    await _garage("custom", "paint")
    main.current.paint_page = "finish"
    main.current.refresh()

func at_14c_finish_high() -> void:
    Game.state.finish = "high"
    await at_14b_finish()

func at_14d_finish_matte() -> void:
    Game.state.finish = "matte"
    await at_14b_finish()

func at_15_exclusives() -> void: await _garage("custom", "extras")

func at_16_parts() -> void: await _garage("custom", "parts")

func at_17_map() -> void:
    _load(["trunk"])
    await _map()

func at_18_map_empty() -> void: await _map()

func at_19_map_depot() -> void: await _map("", "DFW")

func at_20_map_gate() -> void:
    Game.state.at = "DFW"
    Game.refresh_board()
    await _map("", "MSY")

func at_21_map_far() -> void:
    Game.state.cargo = [{"id": 900002, "name": "Lumber", "slot": "trailer", "trailer": "Flatbed", "person": "", "special": "", "long": false, "fragile": false, "from": "ABQ", "dest": "ELP", "miles": 265.0, "pay": 385.0, "due": 12.0, "cond": 100.0}]
    await _map("", "SLC")

func at_22_on_your_way() -> void:
    for sd in range(1, 60):
        seed(sd)
        Game.new_game("DEN")
        var best = null
        for j in Game.state.board:
            if Game.job_reach(j).ok and (best == null or float(j.miles) > float(best.miles)): best = j
        if best == null: continue
        Game.take_job(int(best.id))
        if Game.jobs_along(best.dest).size() >= 2: break
    await _map()
    main.current._drive(false)

func at_23_paint_locked() -> void:
    Game.state.paints.append(Game.paint_named("Bluebonnet"))
    await _garage("custom")
    main.current.open_paint("paint", "Flamingo")

func at_24_paint_here() -> void:
    await _garage("custom")
    main.current.open_paint("paint", "Turquoise")

func at_25_livery_locked() -> void:
    await _garage("custom")
    main.current.open_paint("livery", "Nightrider")

# The convertible's own pages and pictures
func _third() -> void:
    MyCars.add("convertible")
    MyCars.take("convertible")

func _its_page(group: String, slot: String) -> void:
    _third()
    main.go("garage", {"tab": "custom"})
    await _frames(4)
    main.current.sub[group] = slot
    main.current._pick(group)

func at_94_wing() -> void: await _its_page("wheels", "wing")
func at_94b_cage() -> void: await _its_page("armor", "roof")
func at_94c_windows() -> void: await _its_page("armor", "win")
func at_94d_rifles() -> void: await _its_page("gun", "gun")
func at_94e_magazines() -> void: await _its_page("gun", "belt")

func at_60_title_popups() -> void:
    _third()
    Game.set_nose(1)
    await at_60_title()

func at_25_headlights() -> void:      # (a page only a car with two noses has)
    _third()
    await _garage("custom", "paint")
    main.current.paint_page = "nose"
    main.current.choice["nose"] = 1
    main.current._look_at_tab()
    main.current.refresh()

func at_26_exclusives_owned() -> void:
    Game.state.at = "DFW"
    Game.state.extras = ["skull", "flaps", "airhorn", "spare", "toolbox"]
    Game.state.extras_on = ["airhorn"]
    await _garage("custom", "extras")

func at_27_custom_long_name() -> void:
    Game.state.at = "DFW"
    await _garage("custom")

func at_28_map_job() -> void: await _map("", "LAX")

func at_29_map_jobs_two() -> void: await _map("", "OKC")

func at_30_map_both() -> void:
    _load(["seat"])
    await _map()

func _auto(at := "ABQ") -> void:      # auto-pick on, as a player has it (_new starts without it)
    if at != "ABQ": Game.new_game(at)
    Game.state.settings.auto_pick = true
    Game.state.hints = Hints.all().map(func(h): return h.id)

func at_31_auto() -> void:      # a new car: only what is done in one drive
    _auto("FLG")
    await _garage("jobs")

func at_31b_auto_later() -> void:      # with more than five upgrades: the best paid set
    _auto()
    Game.state.cash = 99999.0
    for slot in ["gun", "engine", "belt", "sight", "gloves"]: Game.buy_part(slot, 1)
    Game.state.cash = 615.0
    await _garage("jobs")

func at_31c_auto_line() -> void:      # the one line that says so, once
    _auto()
    Game.state.hints.erase("auto")
    await _garage("jobs")

func at_31d_auto_off() -> void:
    Game.state.hints = Hints.all().map(func(h): return h.id)
    await _garage("jobs")

func at_31e_auto_spot() -> void:      # an empty spot opened by hand
    _auto()
    await _garage("jobs")
    for slot in Spots.ids():
        if Game.slot_job(slot) == null and not Game.board_for(slot).is_empty(): return main.current._pick(slot)

func at_32_auto_service() -> void:      # something was picked: Service leads there
    _auto()
    await _garage("service")

func at_32b_auto_map() -> void:
    _auto()
    await _garage("jobs")
    await _map()

func _way(merge: Dictionary, cash: float, cards: bool) -> void:
    for sd in range(1, 80):
        seed(sd)
        Game.new_game("DEN")
        var best = null
        for j in Game.state.board:
            if Game.job_reach(j).ok and (best == null or float(j.miles) > float(best.miles)): best = j
        if best == null: continue
        Game.take_job(int(best.id))
        if (Game.jobs_along(best.dest).size() >= 2) == cards: break
    Game.state.merge(merge, true)
    Game.state.cash = cash
    await _map()
    main.current._drive(false)

func at_33_rough() -> void: await _way({"health": 38.0, "ammo": 190.0}, 640.0, false)

func at_34_rough_and_jobs() -> void: await _way({"health": 38.0, "ammo": 190.0}, 640.0, true)

func at_35_rough_short() -> void: await _way({"health": 38.0}, 60.0, false)

func at_36_map_risk() -> void:
    Game.state.at = "FLG"
    Game.state.cargo = [{"id": 900002, "name": "Lumber", "slot": "trunk", "trailer": "", "person": "", "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "SAN", "miles": 265.0, "pay": 385.0, "due": 12.0, "cond": 100.0}]
    await _map("", "SAN")

# With --store=mock
func at_37_ad_arrive() -> void:
    _hurt()
    await _end("arrive", ["Wrecked a raider bike: +$40", "Won the street race: +$80"], 120.0)

func at_38_ad_taken() -> void:
    _hurt()
    await _end("arrive", ["Wrecked a raider bike: +$40", "Won the street race: +$80"], 120.0)
    for c in main.current.hud.mid.get_parent().get_children():
        if c is RunSummary: c._boosted(Depot.boost(c.haul))

func at_39_ad_service() -> void:
    _hurt()
    Game.state.free_used = ["ammo"]
    await _garage("service")

func at_40_ad_arrive_whole() -> void:
    Game.state.cash = 40.0
    await _end("arrive", [], 0.0)

func at_41_quit() -> void: await _end("quit", [], 0.0)

func at_42_job_after_trailer() -> void:
    Game.state.cargo = [{"id": 900002, "name": "Lumber", "slot": "trailer", "trailer": "Flatbed", "person": "", "special": "", "long": false, "fragile": false, "from": "ABQ", "dest": "FLG", "miles": 330.0, "pay": 385.0, "due": 12.0, "cond": 100.0}]
    await _map("", "LAX")

func _loads(n: int) -> void:      # what is on board for the three below
    Game.state.cargo = [{"id": 900001, "name": "Medicine crate", "slot": "trunk", "trailer": "", "person": "", "special": "", "long": false, "fragile": true, "from": "FLG", "dest": "ABQ", "miles": 325.0, "pay": 385.0, "due": 12.0, "cond": 88.0},
        {"id": 900002, "name": "Tied-up informant", "slot": "seat", "trailer": "", "person": "helpless", "special": "", "long": false, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 325.0, "pay": 540.0, "due": 12.0, "cond": 41.0},
        {"id": 900003, "name": "Lumber", "slot": "trailer", "trailer": "Flatbed", "person": "", "special": "", "long": true, "fragile": false, "from": "FLG", "dest": "ABQ", "miles": 325.0, "pay": 1260.0, "due": 12.0, "cond": 100.0}].slice(0, n)

func at_43_save_load() -> void:
    _loads(1)
    await _end("wreck", ["Wrecked a raider bike: +$40"], 40.0, false)

func at_44_save_load_full() -> void:
    _hurt()
    _loads(3)
    await _end("wreck", ["Wrecked a raider bike: +$40", "Won the street race: +$80"], 120.0, false)

func at_46_save_load_crowded() -> void:
    _hurt()
    _loads(3)
    await _end("wreck", ["Wrecked a raider bike: +$40", "Won the street race: +$80", "Wrecked a rammer: +$160", "Blew a hole in a roadblock"], 280.0, false)

func at_46b_many_raiders() -> void:      # nine raiders, as in one of the test runs, and a full car: what they paid goes in one line when the board gets too tall
    _hurt()
    _loads(3)
    await _end("arrive", ["Wrecked a raider bike: +$40", "Wrecked a raider bike: +$45", "Shot a raider pillion: +$25", "Wrecked a raider bike: +$40", "Wrecked a raider bike: +$40", "Wrecked a raider bike: +$40",
        "Shot a raider pillion: +$20", "Wrecked a raider bike: +$40", "Wrecked a raider bike: +$45"], 335.0, false)

func at_46c_everything() -> void:      # as full as it can get
    _hurt()
    _loads(3)
    for j in Game.state.cargo: j.merge({"due": 6.0, "cond": 58.0}, true)
    Game.state.day = 14.0
    await _end("arrive", ["Beat The Harvester: +$960", "Every road into Heartland is open", "Wrecked a raider bike: +$40", "Shot a gunman off the trailer: +$30", "Wrecked a raider bike: +$40", "Shot a gunman off the trailer: +$30",
        "Wrecked a rammer: +$160", "Won the street race: +$80", "Blew a hole in a roadblock"], 1340.0, false)

func at_45_load_saved() -> void:
    await at_44_save_load_full()
    for c in main.current.hud.mid.get_parent().get_children():
        if c is RunSummary: c._load_saved()

# ---------- batch B6, chat hints: the title, saving up, the boss checklist, hints
func at_60_title() -> void:
    main.go("title")
    await _frames(6)

func at_61_title_settings() -> void:
    main.go("title")
    await _frames(4)
    main.current.open_settings()

func at_62_pin_part() -> void:
    Game.state.pin = {"slot": "plate", "i": 3}
    Game.state.runs = 5
    Hints.mark("parts")
    Hints.mark("pin")
    await _garage("custom")
    main.current._open_part("armor", "plate", 3)

func at_63_pin_customize() -> void:
    Game.state.pin = {"slot": "plate", "i": 3}
    await _garage("custom")

func at_64_pin_arrive() -> void:
    Game.state.cash = 480.0
    Game.state.pin = {"slot": "gun", "i": 2}
    await _end("arrive", ["Wrecked a raider bike: +$40"], 40.0)

func at_65_pin_full() -> void:
    Game.state.cash = 1500.0
    Game.state.pin = {"slot": "gun", "i": 2}
    await _end("arrive", ["Wrecked a raider bike: +$40"], 40.0)

func at_66_gate() -> void:
    Game.new_game("DEN")
    Game.state.cash = 900.0
    Game.state.hints = Hints.all().map(func(h): return h.id)
    var town: String = Game.towns.keys().filter(func(id): return Game.towns[id].depot and Game.held_by(id) == "heartland")[0]
    await _map("", town)

func at_67_first_garage() -> void:
    Game.new_game("FLG")
    await _garage("jobs")

func at_68_settings() -> void: await _garage("jobs", "settings")

# Settings at their longest: a phone's switches, the store on and the law asking for Google's form. Ends the same way as it began, so it can stand among the others.
func _longest() -> void:
    SettingsSheet.pretend_phone = true
    Store.mode = "live"
    Store.ads = load("res://scripts/trip_test_links.gd").Law.new()

func at_69_settings_longest() -> void:
    _longest()
    await at_68_settings()

func at_69b_settings_longest_end() -> void:      # dragged to its end
    await at_69_settings_longest()
    await _frames(6)
    main.current.settings.fold.scroll.scroll_vertical = 9999

func at_69c_title_settings_longest() -> void:
    _longest()
    await at_61_title_settings()

# Rockets (note N57): the three pages under the nose, Service's fourth row, and the board after a run
func _launcher(l: int, head := 0, rack := 1, left := -1) -> void:
    for q in [["rocket", l], ["warhead", head], ["rack", rack]]:
        Game.state.owned[q[0]] = range(int(q[1]) + 1)
        Game.state.fit[q[0]] = int(q[1])
    Game.state.rockets = Game.rack() if left < 0 else left

func _rockets(slot: String, i := -1) -> void:
    await _garage("custom", "rockets")
    main.current.sub["rockets"] = slot
    if i >= 0: main.current.choice[slot] = i
    main.current._look_at_tab()
    main.current.refresh()

func at_70_rockets_first() -> void: await _rockets("rocket")

func at_71_rockets_locked() -> void: await _rockets("warhead")

func at_72_rockets_next() -> void:
    _launcher(2, 1)
    Game.state.cash = 1400.0
    await _rockets("rocket")

func at_73_rockets_last() -> void:
    _launcher(3, 3, 3)
    Game.state.cash = 2400.0
    await _rockets("rocket", 4)

func at_74_rockets_warhead() -> void:
    _launcher(2, 1)
    Game.state.cash = 1400.0
    await _rockets("warhead")

func at_75_rockets_rack() -> void:
    _launcher(2, 1)
    await _rockets("rack")

func at_76_rockets_service() -> void:
    _hurt()
    _launcher(2, 1, 2, 1)
    await _garage("service")

func at_76b_ad_rockets_service() -> void: await at_76_rockets_service()      # with --store=mock

func at_77_rockets_arrive() -> void:
    _hurt()
    _launcher(2, 1, 2, 1)
    await _end("arrive", ["Wrecked a raider bike: +$40"], 40.0)

# Part pay on the way (note N49): a long load at its fuel stop, on the map before that, and three of them
func _long(slot: String, dest: String, name_: String, pay: float) -> Dictionary:
    return {"id": 900100 + int(pay), "name": name_, "slot": slot, "trailer": "Flatbed" if slot == "trailer" else "", "person": "", "special": "", "long": false, "fragile": false, "from": "FLG", "dest": dest, "miles": Game.depot_miles("FLG", dest), "pay": pay, "due": 16.0, "cond": 100.0}

func at_47_part_map() -> void:
    Game.state.at = "FLG"
    Game.state.cargo = [_long("trunk", "OKC", "Tool chest", 1240.0)]
    await _map()

func at_48_part_board() -> void:
    Game.state.at = "FLG"
    Game.state.cargo = [_long("trunk", "OKC", "Tool chest", 1240.0)]
    await _end("arrive", [], 0.0, false)

func at_49_part_board_full() -> void:
    _hurt()
    Game.state.cash = 12615.0
    Game.state.at = "FLG"
    Game.state.cargo = [_long("trunk", "OKC", "Tool chest", 1240.0), _long("seat", "OKC", "Generator", 1595.0), _long("trailer", "AMA", "Lumber", 1450.0)]
    await _end("arrive", ["Wrecked a raider bike: +$40", "Won the street race: +$80"], 120.0, false)

# The App Store pictures (tools/ios/store_shots.sh): a car somebody has been building for a while.
func _built(at: String, paint: String, livery := "") -> void:
    Game.new_game(at)
    Game.state.settings.auto_pick = true      # (as it stands for every player; what is on board here was loaded for the picture)
    Game.state.auto.done = true
    Hints.mark("auto")
    Game.state.settings.hints = false
    Game.state.cash = 99999.0
    for pair in [["front", 3], ["plate", 3], ["win", 2], ["roof", 3], ["gun", 3], ["engine", 3], ["headgun", 2], ["wheels", 2], ["tank", 1], ["boost", 2], ["handgun", 1], ["gloves", 1], ["shades", 1]]:
        for k in range(1, int(pair[1]) + 1): Game.buy_part(pair[0], k)
    Game.state.paint = Game.paint_named(paint)
    Game.state.livery = livery
    Game.state.cash = 2380.0
    Game.state.day = 34.0
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    Game.refresh_board()

func at_80_store_garage() -> void:
    _built("DEN", "Sunset orange", "Stripes")
    await _garage("custom")

func at_80b_store_pickup() -> void:      # another car of his in there, for the App Store
    _built("DFW", "Barn red")
    MyCars.add("pickup")
    MyCars.add("convertible")
    CarChange.into("pickup")
    for slot in Game.slots():
        for k in range(1, mini(4, (Game.CFG.slots[slot].parts as Array).size())):
            Game.state.cash = 99999.0
            Game.buy_part(slot, k)
    Game.state.livery = "Side stripes"
    Game.state.finish = "high"
    Game.state.cash = 6140.0
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    await _garage("custom")

func at_81_store_armor() -> void:
    _built("DEN", "Sunset orange", "Stripes")
    await _garage("custom", "armor")

func at_82_store_jobs() -> void:
    _built("DFW", "Oxidized red")
    _load(["trailer"])
    AutoPick.fill()
    await _garage("jobs")

func at_83_store_map() -> void:
    _built("DEN", "Sunset orange")
    var far = null
    for j in Game.state.board:
        if Game.job_reach(j).ok and (far == null or float(j.miles) > float(far.miles)): far = j
    Game.take_job(int(far.id))
    await _map()

func at_84_store_gun() -> void:
    _built("DEN", "Sunset orange", "Stripes")
    await _garage("custom", "gun")

func at_85_store_paint() -> void:
    _built("DEN", "Flamingo", "Sunburst")
    await _garage("custom", "paint")

# ---------- buying and changing cars (note N58), with stand-ins for the cars that are not in the game yet
func _shop(upgrades: int, cash: float, own := [], at := "ABQ") -> void:
    StandIns.lend()
    Game.new_game(at)
    TryShop.buy_cheapest(upgrades)
    CarShop.look()
    Game.state.merge({"cash": cash, "day": 61.0, "runs": 36, "health": Game.max_health(), "gas": Game.tank_gal(), "ammo": Game.ammo_max(), "rockets": Game.rack()}, true)
    Game.state.stats.miles = 8000.0
    Game.state.hints = Hints.all().map(func(h): return h.id)
    for id in own: MyCars.add(id)
    Game.refresh_board()

func _cars(id: String, buy := false) -> void:
    await _garage("custom")
    GarageCars.open(main.current, id)
    if buy:
        main.current.choice["buy"] = id
        main.current.refresh()

func _from_far(slot: String, dest: String, name_: String, pay: float, due: float, person := "") -> Dictionary:
    return {"id": 900001 + Game.state.cargo.size() + Game.state.waiting.size(), "name": name_, "slot": slot, "trailer": "Flatbed" if slot == "trailer" else "", "person": person, "special": "", "long": false, "fragile": false, "from": "FLG", "dest": dest, "miles": 920.0, "pay": pay, "due": due, "cond": 100.0}

func at_90_cars_tile() -> void:
    _shop(31, 840.0)
    await _garage("custom")

func at_90b_cars_tile_lit() -> void:
    _shop(44, 840.0)
    await _garage("custom")

func at_90c_cars_tile_saving() -> void:
    _shop(47, 8200.0)
    CarShop.saw()
    Savings.toggle({"car": "pickup"})
    await _garage("custom")

func at_90d_cars_tile_all() -> void:
    _shop(50, 8200.0, ["pickup", "convertible"])
    await _garage("custom")

func at_91_cars_goal() -> void:
    _shop(31, 840.0)
    await _cars("pickup")

func at_92_cars_short() -> void:
    _shop(44, 8200.0)
    await _cars("pickup")

func at_93_cars_buy() -> void:
    _shop(46, 21300.0)
    await _cars("pickup")

func at_93b_cars_again() -> void:
    _shop(46, 21300.0)
    await _cars("pickup", true)

func at_94_cars_convertible() -> void:
    _shop(46, 21300.0)
    await _cars("convertible")

func at_95_cars_mine() -> void:
    _shop(46, 6300.0, ["pickup"])
    CarChange.into("pickup")
    Game.state.parked.muscle.merge({"health": 88.0, "gas": 11.0, "ammo": 640.0, "dmg": {"hood": 0.6, "bumpF": 1.0, "dFL": 0.5}, "glass": {"ws": 0.6}}, true)
    await _cars("muscle")

func at_95b_cars_driven() -> void:
    _shop(46, 6300.0, ["pickup"])
    CarChange.into("pickup")
    await _cars("pickup")

func at_96_cars_six() -> void:
    _shop(46, 21300.0)
    for k in range(3):
        var car: Dictionary = StandIns.make(["pickup", "convertible", "pickup"][k])
        car.merge({"id": "more%d" % k, "name": ["Van", "Coupe", "Wagon"][k], "had": [{"how": "cash", "price": 32000.0}, {"how": "store", "product": "coupe"}, {"how": "cash", "price": 28000.0}][k], "paint": {"name": "x", "color": ["#3f6b52", "#d8d3c4", "#4a4f8c"][k]}}, true)
        Cars.lend(car)
    await _cars("convertible")
    await _frames(30)

func at_97_cars_new() -> void:
    _shop(46, 21300.0)
    await _cars("pickup")
    CarShop.buy("pickup")
    CarArrival.begin(main.current, "pickup")
    await _frames(120)

func at_98_first_parts() -> void:
    _shop(46, 3400.0, ["pickup"])
    CarChange.into("pickup")
    Game.buy_part("win", 1)
    Game.buy_part("roof", 1)
    await _garage("custom", "first")

func at_99_wont_fit() -> void:
    _shop(46, 6300.0, ["convertible"])
    Game.state.cargo = [_from_far("seat", "OKC", "Prisoner", 1785.0, 64.0, "helpless")]
    await _cars("convertible")
    GarageCars.change(main.current, "convertible")

func at_99b_wont_fit_two() -> void:
    _shop(46, 6300.0, ["pickup"])
    Game.state.cargo = [_from_far("trunk", "OKC", "Medicine crate", 1240.0, 66.0)]
    Game.state.cargo.append(_from_far("seat", "DFW", "Captured raider", 1785.0, 64.0, "helpless"))
    Game.state.cargo.append(_from_far("trailer", "SEA", "Lumber", 3120.0, 70.0))
    Game.state.cargo[1].from = "ABQ"
    Game.state.parked.pickup.fit.tank = 0
    await _cars("pickup")
    GarageCars.change(main.current, "pickup")

func _left_behind() -> void:      # a prisoner waits in Albuquerque since the convertible took over
    _shop(46, 6300.0, ["convertible"])
    Game.state.cargo = [_from_far("seat", "OKC", "Prisoner", 1785.0, 64.0, "helpless")]
    CarChange.into("convertible")

func at_100_waits_jobs() -> void:      # back in the muscle car
    _left_behind()
    CarChange.into("muscle")
    await _garage("jobs")

func at_100b_waits_jobs_other() -> void:      # still in the car that has no seat for him
    _left_behind()
    await _garage("jobs")

func at_101_waits_map() -> void:
    _left_behind()
    Game.state.at = "FLG"
    Game.refresh_board()
    await _map("", "ABQ")

func at_101b_waits_map_ticket() -> void:
    _left_behind()
    Game.state.at = "FLG"
    Game.refresh_board()
    await _map()

func at_102_more_fit() -> void:
    _shop(46, 6300.0, ["convertible"])
    CarChange.into("convertible")
    for k in range(2): Game.state.board.append(Game.new_job("ABQ", ["PHX", "ELP"][k], 420.0, "seat", Game.CARGO.seat[2 + k], 1.0))
    await _garage("jobs")

func at_103_tag_car() -> void:
    _shop(46, 15600.0)
    await _end("arrive", [], 120.0)

func at_103b_given_up() -> void:
    _shop(46, 6300.0)
    var j := _from_far("seat", "OKC", "Prisoner", 1785.0, 57.0, "helpless")
    j.waits = "DEN"
    Game.state.waiting = [j]
    await _end("arrive", [], 120.0)

func at_104_bare() -> void:
    _shop(46, 6300.0, ["pickup"])
    CarChange.into("pickup")
    Game.state.board = []
    await _map("", "DEN")
    main.current._drive(false)

# The toll roads and the US route have plates on the map as well (note N62)
func _near(at: String, by: float) -> void:
    Game.state.board = []
    await _map()
    await _frames(30)
    main.current._zoom_at(main.current._to_screen(main.current._town_pos(at)), by / main.current.zoom)

func at_99_map_shore() -> void:
    _new("PHL", 2400.0)
    await _map("", "ACY")

func at_99b_map_plates() -> void:
    _new("PHL", 2400.0)
    await _near("ACY", 5.0)

func at_99c_map_florida() -> void:
    _new("ORL", 2400.0)
    await _near("MIA", 2.6)

func _casino(at: String, load_: String) -> void:      # what only a casino town ships, on its brass tag
    _new(at, 2400.0)
    for i in range(60):
        Game.refresh_board()
        if Game.state.board.any(func(j): return j.special == load_): break
    await _garage("jobs", String(Game.CFG.town_jobs[load_].slot))

func at_99d_jobs_slots() -> void: await _casino("LAS", "slots")
func at_99e_jobs_cash() -> void: await _casino("ACY", "chips")
func at_99f_jobs_roller() -> void: await _casino("ACY", "roller")
