extends RefCounted
# The trip test's check of the phone test (folder phone_test, docs/ios-release.md): the normal game has no trace of it, and where it does run
# it plays every scene, writes its table and gives the player's game back untouched.

var t: Node      # trip_test.gd

func _init(test: Node) -> void: t = test

func run() -> String:
    var main: Node = t.main
    if not OS.has_feature("phonetest") and not OS.get_cmdline_user_args().has("--phone-test") and main.has_node("PhoneTest"): return "the frame-rate readout is in the normal game"
    if FileAccess.file_exists("res://export_presets.cfg"):      # (only next to the source: a pack does not carry it)
        var bad := _presets()
        if bad != "": return bad
    var why: String = await _quality()
    if why != "": return why
    why = await _hand()
    UI.pretend_edges = Vector2(-1, -1)
    if why != "": return why
    if not ResourceLoader.exists("res://phone_test/phone_test.gd"):
        print("TRIP phone: no trace of the phone test in this pack")
        return ""
    if main.has_node("PhoneTest"): return ""      # (asked for on the command line)
    main.go("garage")
    await t._frames(3)
    Game.save_game()
    var state := JSON.stringify(Game.state)
    var pending := JSON.stringify(Game.pending_run)
    var saved := FileAccess.get_file_as_string(Game.SAVE_PATH)
    var vp: Viewport = t.get_viewport()
    var smooth := vp.msaa_3d
    var phone: Node = load("res://phone_test/phone_test.gd").new()
    main.add_child(phone)
    await t._frames(5)
    phone.hide_it(true)
    if phone.panel.visible or not phone.dot.visible: return "the readout does not hide"
    phone.start_ride("ride")
    var ride: Node = phone.ride
    ride.fast = 0.12
    var want := {}
    for s in ride.CFG.SCENES: want[s.id] = true
    for p in ride.CFG.PARTS: want["part_" + p.id] = true
    var cut := false
    for i in range(8000):
        await t.get_tree().process_frame
        if FileAccess.get_file_as_string(Game.SAVE_PATH) != saved and i % 20 == 0: return "the test ride wrote over the player's save"
        if not cut and ride.scene.get("id", "") == "woods" and is_instance_valid(ride.run) and ride.taking:      # a call comes in: that scene is played again
            cut = true
            phone._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
            ride.run._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
            await t._frames(3)
            phone._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
        if ride.card: break
    if ride.card == null: return "the test ride did not finish (at %s)" % ride.what
    if not cut: return "the test ride was never interrupted"
    for r in ride.results:
        want.erase(r.id)
        if int(r.frames) == 0: return "the test ride counted no frames in %s" % r.name
    if not want.is_empty(): return "the test ride left out %s" % str(want.keys())
    if not ride.table().contains("Boss fight"): return "the test ride's table is missing a scene"
    if RunWarm.kinds.size() < 20: return "only %d kinds of surface were got ready while loading" % RunWarm.kinds.size()
    if ride.late.size() > 0: return "first seen in the middle of a run, so a phone would stop for it (add it to scripts/run_warm.gd): %s" % str(ride.late.values())
    if JSON.stringify(Game.state) != state or JSON.stringify(Game.pending_run) != pending: return "the test ride did not give the player's game back"
    if Game.hold_saves: return "the game does not save any more after a test ride"
    if vp.msaa_3d != smooth or vp.disable_3d or not RenderingServer.render_loop_enabled: return "the test ride left the picture changed"
    if not Array(DirAccess.get_files_at("user://perf")).any(func(f): return f.begins_with("ride-") and f.ends_with(".txt")): return "the test ride wrote no table"
    var n: int = ride.results.size()
    phone.queue_free()
    await t._frames(3)
    if main.has_node("PhoneTest"): return "the readout stays after it is taken off"
    print("TRIP phone: not in the normal game or its export; in the test app %d scenes play by themselves, one cut off by a call is played again, and the player's save is untouched; %d kinds of surface got ready while loading, none turned up later" % [n, RunWarm.kinds.size()])
    return ""

func _presets() -> String:
    var f := ConfigFile.new()
    if f.load("res://export_presets.cfg") != OK: return "export_presets.cfg does not load"
    var seen := {}
    for i in range(8):
        var p := "preset.%d" % i
        if not f.has_section(p): break
        var name: String = f.get_value(p, "name")
        var id: String = f.get_value(p + ".options", "application/bundle_identifier", "")
        var features: String = f.get_value(p, "custom_features", "")
        var out: bool = String(f.get_value(p, "exclude_filter", "")).contains("phone_test/*")
        seen[name] = true
        if String(f.get_value(p + ".options", "application/app_store_team_id", "")) != "": return "a Team ID is written into export_presets.cfg"
        for use in ["camera", "microphone", "photolibrary"]:
            if String(f.get_value(p + ".options", "privacy/%s_usage_description" % use, "")) == "": return "the App Store wants words about the %s in the preset %s" % [use, name]
        for api in ["file_timestamp", "system_boot_time", "disk_space"]:
            if int(f.get_value(p + ".options", "privacy/%s_access_reasons" % api, 0)) == 0: return "the privacy entry %s is missing in the preset %s" % [api, name]
        if name == "iOS" and (features.contains("phonetest") or not out or id.ends_with(".test")): return "the release export carries the phone test"
        if name == "iOS Test" and (not features.contains("phonetest") or out or not id.ends_with(".test")): return "the test export is missing the phone test or its own app ID"
    return "" if seen.has("iOS") and seen.has("iOS Test") else "an iOS export preset is missing"

# The picture level that picks itself: a first guess from the model, down when a run is slow, not for one long frame, up again after good runs.
func _quality() -> String:
    var C: Dictionary = Game.CFG.quality
    if not t.main.get_children().any(func(c): return c is Quality): return "nothing looks after the picture level"
    if Quality.guess("iPhone17,2") != 0 or Quality.guess("iPhone11,8") <= Quality.guess("iPhone14,5") or Quality.guess("iPhone99,1") != 0: return "the first guess does not follow the phone's model"
    if Quality.level != 0 or Quality.fixed: return "the picture level is not left alone on a computer"
    var vp: Viewport = t.get_viewport()
    var before := vp.msaa_3d
    var q := Quality.new()
    t.main.add_child(q)
    q.set_process(false)
    for i in range(400): q.frame(16.7)
    for i in range(5): q.frame(900.0)
    if Quality.level != 0: return "a few long frames lowered the picture level"
    for i in range(800): q.frame(24.0)
    var low := Quality.level
    if low < 1 or not vp.disable_3d or q.small == null: return "a slow phone did not get a lighter picture"
    t.main.go("garage")      # the smaller picture must show exactly what the game's camera sees, the garage's shifted view included
    await t._frames(6)
    q._follow()
    var cam: Camera3D = vp.get_camera_3d()
    if cam.frustum_offset == Vector2.ZERO: return "the garage's camera is not a shifted one any more: check the lighter picture some other way"
    for k in ["global_transform", "projection", "keep_aspect", "fov", "size", "near", "far", "cull_mask", "h_offset", "v_offset", "frustum_offset"]:
        if cam.get(k) != q.eye.get(k): return "the lighter picture looks somewhere else than the game's camera (%s)" % k
    for i in range(20000): q.frame(40.0)
    if Quality.level != C.levels.size() - 1: return "a very slow phone does not go to the lowest level"
    q.step(-1)
    if Quality.level != C.levels.size() - 2: return "the picture level does not come up again"
    Quality.level = 0
    q.use()
    if vp.disable_3d or vp.msaa_3d != before: return "the full picture does not come back"
    q.free()
    DirAccess.remove_absolute(Quality.FILE)
    if JSON.stringify(Game.state).contains("quality"): return "the picture level is in the player's save"
    return ""

# In a hand: everything to touch and read keeps clear of the notch and the home bar, nothing stays pressed after a pause, a second finger can answer
# the street race while the first one steers, and an app closed in the middle of a run comes back with the car at the depot it left from.
const NOTCH := Vector2(55, 30)      # iPhone 16 Pro Max, the tallest there is
func _hand() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var travel: RefCounted = load("res://scripts/trip_test_travel.gd").new(t)
    UI.pretend_edges = NOTCH
    for tab in ["jobs", "custom", "service"]:
        t.main.go("garage", {"tab": tab})
        await t._frames(6)
        var bad := _clear(t.main.current, tab)
        if bad != "": return bad
    t.main.go("map")
    await t._frames(6)
    var off := _clear(t.main.current, "map")
    if off != "": return off
    var run: Node = await travel._set_out("FLG", "ABQ", ["ABQ"])
    var h: Control = run.hud_ctl
    if h._r_pause().position.y < NOTCH.x: return "the pause button is under the notch"
    if h._c_fire().y + 43.0 > h.size.y - NOTCH.y: return "FIRE reaches into the home bar"
    if run.hud.event_slot.get_global_rect().position.y < NOTCH.x: return "a road event's card is under the notch"
    var touch := func(i: int, at: Vector2, on: bool):      # the whole way through the engine, which makes a mouse out of the first finger only
        var ev := InputEventScreenTouch.new()
        ev.index = i
        ev.position = t.get_viewport().get_final_transform() * at
        ev.pressed = on
        Input.parse_input_event(ev)
        Input.flush_buffered_events()
    touch.call(0, h._c_wheel(), true)
    touch.call(1, h._c_fire(), true)
    if not run.fire_held: return "FIRE does not work with a thumb on the wheel"
    run._pause()
    await t._frames(2)
    touch.call(0, h._c_wheel(), false)
    touch.call(1, h._c_fire(), false)
    run._resume()
    await t._frames(2)
    if run.fire_held or not h.touches.is_empty(): return "FIRE stays pressed after a pause"
    var card := Button.new()
    card.custom_minimum_size = Vector2(200, 60)
    run.hud.event_slot.add_child(card)
    var hits := [0]
    card.pressed.connect(func(): hits[0] += 1)
    await t._frames(2)
    var mid := card.get_global_rect().get_center()
    touch.call(0, mid, true)
    touch.call(0, mid, false)
    if hits[0] != 1: return "one tap answers a road event %d times" % hits[0]
    touch.call(0, h._c_wheel(), true)
    touch.call(1, mid, true)
    touch.call(1, mid, false)
    if hits[0] != 2: return "a road event cannot be answered with a thumb on the wheel (%d)" % (hits[0] - 1)
    h.release_all()
    for i in range(60): await t._frames(1)
    Game.save_game()      # the sound switch in the pause menu saves, then the phone closes the app
    if not Game.load_game(): return "a game saved in the middle of a run does not load"
    if Game.state.at != "FLG" or not Game.towns.has(Game.state.at): return "after closing the app in a run the car is at %s" % Game.state.at
    t.main.go("garage")
    await t._frames(4)
    if t.main.current.get("frame") == null: return "the garage does not open after the app was closed in a run"
    Game.state = before
    Game.save_game()
    print("TRIP phone: clear of the notch and the home bar, two thumbs work, nothing stays pressed after a pause, closing the app in a run is safe")
    return ""

func _clear(screen: Node, name: String) -> String:      # no button and no words under the notch or on the home bar
    var tall: float = t.get_viewport().get_visible_rect().size.y
    for c in screen.find_children("*", "Control", true, false):
        if not c.is_visible_in_tree() or not (c is BaseButton or (c is Label and c.text != "")): continue
        var r: Rect2 = c.get_global_rect()
        if r.size.y <= 0.0 or r.size.y > 200.0 or r.position.y < 0.0 or r.position.y > tall: continue      # (scrolled out of sight)
        if r.position.y < NOTCH.x - 1.0: return "%s: %s is under the notch" % [name, c.text if "text" in c else c.name]
        if c is BaseButton and r.end.y > tall - NOTCH.y + 2.0 and not _scrolls(c): return "%s: %s reaches into the home bar" % [name, c.text if "text" in c else c.name]
    return ""

func _scrolls(c: Node) -> bool:
    while c:
        if c is ScrollContainer: return true
        c = c.get_parent()
    return false
