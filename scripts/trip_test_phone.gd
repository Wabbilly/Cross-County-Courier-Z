extends RefCounted
# The trip test's check of the phone test (folder phone_test, docs/ios-release.md): the normal game has no trace of it, and where it does run
# it plays every scene, writes its table and gives the player's game back untouched.

var t: Node      # trip_test.gd

const OWN_WORK := 700      # ms the test ride's own work for two scenes is made to take longer

func _init(test: Node) -> void: t = test

func run() -> String:
    var main: Node = t.main
    if not OS.has_feature("phonetest") and not OS.get_cmdline_user_args().has("--phone-test") and main.has_node("PhoneTest"): return "the frame-rate readout is in the normal game"
    if FrameRate.high_now() or FrameRate.high_next(): return "the game asks for 120 pictures a second without having been told to"
    if ProjectSettings.get_setting("display/window/ios/hide_home_indicator", true) or not ProjectSettings.get_setting("display/window/ios/suppress_ui_gesture", true): return "one swipe from the lower edge throws you out of a run"
    FrameRate.ask(true)      # (counts from the next start on: the project names the file as its settings override)
    if not FrameRate.high_next() or ProjectSettings.get_setting("application/config/project_settings_override", "") != FrameRate.FILE: return "120 cannot be asked for"
    FrameRate.ask(false)
    if FrameRate.high_next() or FileAccess.file_exists(FrameRate.FILE): return "120 cannot be taken back"
    if FileAccess.file_exists("res://export_presets.cfg"):      # (only next to the source: a pack does not carry it)
        var bad := _presets()
        if bad != "": return bad
    var why: String = await _quality()
    if why != "": return why
    why = await _ahead()
    if why != "": return why
    why = await _smooth()
    Buzz.done()
    Buzz.stand_in = Callable()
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
    for says in ["1", "0"]:      # the part in the iPhone app that tells whether his own music plays: the log and the readout pass it on
        OS.set_environment(Music.YOURS, says)
        await t._frames(3)
        phone.log_file.flush()
        var word := "on" if says == "1" else "off"
        if not FileAccess.get_file_as_string(phone.log_file.get_path()).contains("# your own music %s at" % word) or not phone.reading().contains("your music %s" % word): return "the test app does not say whether the player's own music plays"
    OS.unset_environment(Music.YOURS)
    phone.start_ride("ride")
    var ride: Node = phone.ride
    ride.fast = 0.12
    ride.slow = {"city": OWN_WORK, "boss": OWN_WORK}
    ride.every = true
    var want := {}
    for s in ride.CFG.SCENES: want[s.id] = true
    for p in ride.CFG.PARTS: want["part_" + p.id] = true
    var cut := false
    var touched := false
    var hidden := 0
    var back := false
    var ahead := DrawAhead.new()
    ahead.main = main
    var was_at_work := DrawAhead.at_work
    for i in range(8000):
        await t.get_tree().process_frame
        if FileAccess.get_file_as_string(Game.SAVE_PATH) != saved and i % 20 == 0: return "the test ride wrote over the player's save"
        if ride.taking and is_instance_valid(ride.run):
            if ride.scene.has("tows") and not ride.run.trailer: return "the test ride has no trailer in %s" % ride.scene.name
            if ride.scene.get("id", "") == "pack" and ride.run.raiders.cars.size() > 5: return "the test ride's pack of five bikes is %d" % ride.run.raiders.cars.size()
            if not ride.results.is_empty() and ride.results[-1].id == "part_scale_130_no_msaa":      # (the last one that leaves something out)
                back = true
                for n in [["shadows", ride.run.scenery.sun.shadow_enabled], ["car", ride.run.rig.visible], ["zombies", ride.run.crowd.visible], ["dash", ride.run.hud_ctl.visible], ["scenery", ride.run.scenery.visible], ["ground", ride.run.scenery.land.ground.visible], ["sky", ride.run.scenery.env.background_mode == Environment.BG_SKY]]:
                    if not n[1]: return "the test ride does not put back what it has left out (%s)" % n[0]
            if not ride.results.is_empty() and ride.results[-1].id == "part_paint_high" and (ride.run.takeover.is_valid() or ride.run.rig.finish != Game.state.finish): return "the test ride does not put the car and its camera back after it has measured the paint"
        if ride.taking and ride.scene.get("id", "") == "map" and hidden < 5:      # frames that take long while nothing on the screen moves, because the game gets a run ready: nobody sees those, and they count apart
            hidden += 1
            if hidden == 1:
                ahead.worked = true
                DrawAhead.at_work = ahead
            OS.delay_msec(60)
            if hidden == 5:
                DrawAhead.at_work = was_at_work
                ahead.free()
        if not touched and ride.taking and is_instance_valid(ride.run) and ride.scene.get("id", "") == "plains":      # his hand comes near: the dash must not notice
            touched = true
            var h: RunHud = ride.run.hud_ctl
            var view: int = ride.run.cam_view
            for at in [h._c_fire(), h._c_wheel(), h._c_eye()]:
                for on in [true, false]:
                    var ev := InputEventScreenTouch.new()
                    ev.position = vp.get_final_transform() * (h.get_global_transform_with_canvas() * at)
                    ev.pressed = on
                    Input.parse_input_event(ev)
                    Input.flush_buffered_events()
                    if not h.touches.is_empty() or ride.run.fire_held: return "a finger on the glass works the dash while a test ride plays"
            if ride.run.cam_view != view: return "a finger on the glass changes the camera while a test ride plays"
        if not cut and ride.scene.get("id", "") == "woods" and is_instance_valid(ride.run) and ride.taking:      # a call comes in: that scene is played again
            cut = true
            phone._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
            ride.run._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
            await t._frames(3)
            phone._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
        if ride.card: break
    if ride.card == null: return "the test ride did not finish (at %s)" % ride.what
    if not cut: return "the test ride was never interrupted"
    if not touched: return "nobody touched the glass while the test ride played"
    if not back: return "nobody looked whether the test ride puts back what it leaves out"
    for r in ride.results:
        want.erase(r.id)
        if int(r.frames) == 0: return "the test ride counted no frames in %s" % r.name
    if not want.is_empty(): return "the test ride left out %s" % str(want.keys())
    var on_map: Dictionary = ride.results.filter(func(r): return r.id == "map")[0]
    if on_map.ahead < 3 or on_map.ahead_worst < 55.0 or not ride.table().contains("while nothing moved in Map"): return "frames in which the game gets a run ready while nothing moves are not counted apart (%s)" % str([on_map.ahead, on_map.ahead_worst])
    for r in ride.results:      # what the ride itself has to do for a scene is nothing a player waits for (P6, batch B14)
        if r.wait_ms > 0.0 and (r.wait_ms < r.load_ms or r.after_ms <= 0.0): return "%s was there after %d ms, but took %d to build" % [r.name, int(r.wait_ms), int(r.load_ms)]
        if not ride.slow.has(r.id): continue
        if r.own_ms < OWN_WORK * 2.0: return "the test ride's own work for %s is not counted (%d ms)" % [r.name, int(r.own_ms)]
        for k in ["load_ms", "wait_ms", "after_ms"]: if r[k] > OWN_WORK: return "the test ride's own work is in the loading times of %s (%s is %d ms)" % [r.name, k, int(r[k])]
    if not ride.results.any(func(r): return r.id == "press_boss" and r.wait_ms > 0.0): return "nobody pressed Challenge on the map"
    var were: Array = ride.samples.draw      # what drawing takes by itself, and how often the phone had to wait in there (Dec 29: that wait made it look twice as slow from one second to the next)
    ride.samples.draw = range(40).map(func(i): return 2.0 + 0.01 * i if i < 10 else 12.0)
    var held: Dictionary = ride._sum("held", "Held")
    ride.samples.draw = were
    if held.quick > 2.5 or absf(held.held - 75.0) > 0.1: return "a wait for the chip is not told from the drawing itself (%.1f ms, held in %.0f%%)" % [held.quick, held.held]
    if not ride.table().contains("held%"): return "the test ride's table does not say how often the phone waited for the chip"
    var sizes := func(a: float, b: float) -> String: return ride.chip([{"id": "part_scale_130", "ms": a}, {"id": "part_scale_160", "ms": b}, {"id": "part_scale_130_no_ground", "ms": 99.0}])
    if not sizes.call(23.6, 33.0).contains("about 16 ms") or not sizes.call(23.6, 33.0).contains(" 13 at 85%") or not sizes.call(16.7, 16.7).contains("in time") or not sizes.call(23.0, 20.0).contains("nothing can be said"):
        return "what the graphics chip needs is worked out wrong (%s)" % sizes.call(23.6, 33.0)
    if not ride.table().contains("the graphics chip:"): return "the test ride's table does not say what the graphics chip needs"
    var dear: String = ride.dear([{"id": "part_scale_130", "ms": 23.6}, {"id": "part_scale_130_no_shadow", "ms": 21.5}, {"id": "part_scale_130_no_scenery", "ms": 16.7}, {"id": "part_scale_130_no_hud", "ms": 23.9}])
    if not dear.contains("scenery 6.9+, shadows 2.1, dash 0.0"): return "what costs the graphics chip is worked out wrong (%s)" % dear
    if not ride.table().contains("Boss fight"): return "the test ride's table is missing a scene"
    if not ride.table().contains("complained") or not ride.table().contains("Low Power Mode"): return "the test ride's table does not say what the engine complained about, or whether Low Power Mode was on"
    var c: Logger = phone.complaints
    var said: int = c.count()
    for i in range(3): c._log_error("update", "scene/resources/image_texture.cpp", 100, "", "The new image format must match the texture's image format.", false, Logger.ERROR_TYPE_ERROR, [])
    await t._frames(3)
    if c.count() != said + 3 or not c.told().contains("3 times, error, first at garage"): return "the test app does not keep what the engine complains about"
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
    why = await _first_launch()
    if why != "": return why
    if JSON.stringify(Game.state) != state or FileAccess.get_file_as_string(Game.SAVE_PATH) != saved: return "the first launch check touched the player's game"
    print("TRIP phone: not in the normal game or its export; in the test app %d scenes play by themselves, one cut off by a call is played again, and the player's save is untouched; %d kinds of surface got ready while loading, none turned up later" % [n, RunWarm.kinds.size()])
    return ""

# The first launch check (phone_test/first.gd): what the phone keeps of the app is emptied, and nothing else; the app closes itself after every start and goes on where it was, one that
# was cut off is played again, and at the end all of them stand side by side.
func _first_launch() -> String:
    var main: Node = t.main
    var First: GDScript = load("res://phone_test/first.gd")
    if First.folders() != ["user://shader_cache"]: return "the first launch check empties more than Godot's own shaders on a computer: %s" % str(First.folders())
    DirAccess.make_dir_recursive_absolute("user://first_test/deep/er")
    for path in ["a.data", "deep/er/b.data", ".hidden"]: FileAccess.open("user://first_test/" + path, FileAccess.WRITE).store_string("x".repeat(3000))
    var got: Dictionary = First.empty(["user://first_test"])
    if got.files != 3 or got.kb != 8 or DirAccess.dir_exists_absolute("user://first_test/deep") or not DirAccess.dir_exists_absolute("user://first_test"): return "the caches are not emptied (%s)" % str(got)
    var closed := [0]
    First.stand_in = func(): closed[0] += 1
    First.begin([{"fresh": true, "way": "old"}, {"fresh": false, "way": "now"}])
    var on: bool = Game.CFG.warm.draw.on
    var why := ""
    for i in range(3):      # (the first one twice: a call comes in)
        main.go("title")
        var phone: Node = load("res://phone_test/phone_test.gd").new()
        main.add_child(phone)
        for k in range(3): if phone.ride == null: await t._frames(1)
        if phone.ride == null or phone.ride.kind != "first": why = "start %d of the first launch check does not play by itself" % i
        elif bool(Game.CFG.warm.draw.on) != (i == 2): why = "start %d of the first launch check is played the wrong way" % i
        if why == "":
            phone.ride.fast = 0.12
            for k in range(6000):
                await t._frames(1)
                if i == 0 and phone.ride.scene.get("id", "") == "map":
                    phone._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
                    await t._frames(2)
                    phone._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
                if closed[0] > i or phone.ride.card: break
            if closed[0] != mini(i + 1, 2): why = "start %d of the first launch check does not end (at %s)" % [i, phone.ride.scene.get("id", "?")]
            elif i == 0 and not phone.ride.plan.done.is_empty(): why = "a start that was cut off counts"
            elif i == 2 and (phone.ride.card == null or phone.ride.plan.done.size() != 2): why = "the first launch check does not end after its last start"
            elif i == 2 and not (phone.ride.summed.contains("as until Dec 28") and phone.ride.summed.contains("Everything once") and phone.ride.summed.contains("Title") and phone.ride.summed.contains("stood still")): why = "the table of the first launch check is missing something"
        if i == 0 and why == "":      # a phone that does not let it close itself: then the words say what to do
            await t._frames(70)
            if not phone.find_children("*", "Label", true, false).any(func(l): return l.text.contains("swipe it away") and l.text.contains("start 1 of 2")): why = "an app that cannot close itself says nothing"
        phone.queue_free()
        await t._frames(3)
        if why != "": break
    if why == "" and FileAccess.file_exists(First.FILE): why = "the first launch check is never over"
    if why == "":      # one that somebody closed in the middle: the start after it is an ordinary one again
        First.begin([{"fresh": false, "way": "now"}])
        if First.plan().is_empty() or not First.plan().is_empty() or FileAccess.file_exists(First.FILE): why = "a first launch check that was closed in the middle is not forgotten"
    First.stand_in = Callable()
    Game.CFG.warm.draw.on = on
    main.go("garage")
    await t._frames(3)
    return why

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
        if name != "iOS" and String(f.get_value(p + ".options", "application/app_store_team_id", "")) != "": return "a Team ID is written into the preset %s, only the App Store one has it" % name
        for use in ["camera", "microphone", "photolibrary"]:
            if String(f.get_value(p + ".options", "privacy/%s_usage_description" % use, "")) == "": return "the App Store wants words about the %s in the preset %s" % [use, name]
        for api in ["file_timestamp", "system_boot_time", "disk_space"]:
            if int(f.get_value(p + ".options", "privacy/%s_access_reasons" % api, 0)) == 0: return "the privacy entry %s is missing in the preset %s" % [api, name]
        if name == "iOS" and int(f.get_value(p + ".options", "application/targeted_device_family", 0)) != 2: return "the App Store build is not for iPhone and iPad"
        if name == "iOS" and not String(f.get_value(p + ".options", "application/additional_plist_content", "")).contains("NSUserTrackingUsageDescription"): return "the App Store build has no words for Apple's tracking question"
        if name == "iOS" and not String(f.get_value(p + ".options", "application/additional_plist_content", "")).contains("<key>ITSAppUsesNonExemptEncryption</key>"): return "the App Store build does not answer Apple's question about encryption"
        if name == "iOS" and Game.CFG.store.ids != "test": return "the code asks for real ads: only tools/ios/store_release.sh may switch to them, in its own copy"
        if name == "iOS" and (features.contains("phonetest") or not out or id.ends_with(".test")): return "the release export carries the phone test"
        if name == "iOS Test" and (not features.contains("phonetest") or out or not id.ends_with(".test")): return "the test export is missing the phone test or its own app ID"
    return "" if seen.has("iOS") and seen.has("iOS Test") else "an iOS export preset is missing"

# The picture level that picks itself: a first guess from the model, down when a run is slow, not for one long frame, up again after good runs.
func _quality() -> String:
    var C: Dictionary = Game.CFG.quality
    if not t.main.get_children().any(func(c): return c is Quality): return "nothing looks after the picture level"
    if Quality.guess("iPhone17,2") != 0 or Quality.guess("iPhone11,8") <= Quality.guess("iPhone14,5") or Quality.guess("iPhone99,1") != 0: return "the first guess does not follow the phone's model"
    # (an old iPad started at the finest picture until Dec 30: its first minute on the road was a slide show)
    for pad in [["iPad7,11", 5], ["iPad8,9", 3], ["iPad11,6", 5], ["iPad12,1", 4], ["iPad13,2", 3], ["iPad13,8", 1], ["iPad13,18", 3], ["iPad14,2", 2], ["iPad14,8", 0], ["iPad15,3", 0], ["iPad15,8", 2], ["iPad16,3", 0], ["iPad99,1", 0], ["Mac", 0]]:
        if Quality.guess(pad[0]) != pad[1]: return "the first guess for %s is %d, not %d" % [pad[0], Quality.guess(pad[0]), pad[1]]
    if Quality.level != 0 or Quality.fixed: return "the picture level is not left alone on a computer"
    var vp: Viewport = t.get_viewport()
    var before := vp.msaa_3d
    var q := Quality.new()
    t.main.add_child(q)
    q.set_process(false)
    Quality.driven = 0.0
    for i in range(500): q.frame(30.0)      # a phone that is busy right after installing (Dec 26, 13 seconds): this must not lower the picture
    if Quality.level != 0: return "the first seconds of a session lowered the picture level"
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
        var same: bool = cam.global_transform.is_equal_approx(q.eye.global_transform) if k == "global_transform" else cam.get(k) == q.eye.get(k)      # (a transform is worked out again on the way, so the last digit can differ)
        if not same: return "the lighter picture looks somewhere else than the game's camera (%s)" % k
    for i in range(20000): q.frame(40.0)
    if Quality.level != C.levels.size() - 1: return "a very slow phone does not go to the lowest level"
    q.step(-1)
    if Quality.level != C.levels.size() - 2: return "the picture level does not come up again"
    var why := _comes_back(q)
    if why != "": return why
    Quality.level = 0
    q.use()
    if vp.disable_3d or vp.msaa_3d != before: return "the full picture does not come back"
    q.free()
    DirAccess.remove_absolute(Quality.FILE)
    if JSON.stringify(Game.state).contains("quality"): return "the picture level is in the player's save"
    return ""

# After trouble the picture comes back a level with every good run, as long as the phone can hold it. If it cannot, it asks less and less often.
func _comes_back(q: Quality) -> String:
    var C: Dictionary = Game.CFG.quality
    var a_run := func(late: int, frames := 1800):      # every so many frames one is late (0: none)
        for i in range(frames): q.frame(24.0 if late > 0 and i % late == 0 else 16.7)
        q.over()
    var fresh := func(level: int):
        Quality.level = level
        q.good = 0
        q.wait = 1
        q.climbed = false
        q.slipped = false
        q.use()
    fresh.call(2)
    a_run.call(0, 300)
    if Quality.level != 2: return "five seconds of driving were enough to bring the finer picture back"
    a_run.call(12)
    if Quality.level != 2: return "the finer picture came back after a run with 8% late frames"
    for i in range(2): a_run.call(0)
    if Quality.level != 0: return "after two good runs the picture is still at level %d" % Quality.level
    fresh.call(1)      # a phone that holds level 1 and not level 0: how many runs until it is tried again
    var tries := []
    for i in range(40):
        for k in range(1800): q.frame(24.0 if Quality.level == 0 and k % 2 == 0 else 16.7)
        q.over()
        if Quality.level == 0: tries.append(i)
    if tries.size() < 4 or tries.size() > 9: return "a phone that cannot hold the full picture was given it %d times in 40 runs" % tries.size()
    if tries[-1] - tries[-2] <= int(C.wait_most): return "the tries for a finer picture do not get rarer (%s)" % str(tries)
    var f := FileAccess.open(Quality.FILE, FileAccess.WRITE)      # what the build of Dec 25 left on Billy's phone, and what this one leaves
    f.store_string(JSON.stringify({"good": 1, "level": 2, "model": OS.get_model_name()}))
    f.close()
    if q._remembered() != Quality.guess(OS.get_model_name()): return "a picture level kept by an older build still counts"
    Quality.level = 2
    q._keep()
    if q._remembered() != 2: return "the picture level is not remembered"
    return ""

# What the first run needs is read in the menus, one file at a time and never under a finger, and the boss's road loads like any other (P3, Dec 22).
func _ahead() -> String:
    t.main.go("garage")
    await t._frames(3)
    ReadAhead.todo = ReadAhead.steps()
    var all := ReadAhead.todo.size()
    var r := ReadAhead.new()
    t.main.add_child(r)
    var W: Dictionary = Game.CFG.warm.ahead
    r.wait = 0.0
    for i in range(20):      # a thumb turns the car all the while
        var ev := InputEventScreenDrag.new()
        r._input(ev)
        r._process(float(W.quiet) * 0.5)
    if ReadAhead.todo.size() != all: return "files are read while a finger is on the screen"
    var n := 0
    while not ReadAhead.todo.is_empty() and n < all + 5:
        var left := ReadAhead.todo.size()
        r._process(maxf(float(W.quiet), float(W.every)) + 0.01)
        n += 1
        if left - ReadAhead.todo.size() > 1: return "more than one file is read in one frame"
    r.queue_free()
    if not ReadAhead.todo.is_empty(): return "not everything is read ahead"
    for path in RunWarm.paths(): if not ResourceLoader.has_cached(path): return "%s is not read ahead of the first run" % path
    for i in range(Game.SOUND.size() + 5): await t._frames(1)      # (one a frame)
    if not Sfx.ahead.is_empty() or Sfx.files.size() < Game.SOUND.size(): return "not every sound is read ahead"
    var before: Dictionary = Game.state.duplicate(true)
    var ms := {}
    for what in ["road", "boss"]:      # each once to get everything in, then the time
        for again in range(3):
            Game.new_game("FLG")
            Game.pending_run = BossBot.stage("heartland") if what == "boss" else Game.route("HOU", "ABQ")
            var t0 := Time.get_ticks_usec()
            t.main.go("run")
            if again > 0: ms[what] = minf(float(ms.get(what, INF)), (Time.get_ticks_usec() - t0) / 1000.0)
            if what == "boss" and t.main.current.boss.state != "ahead": return "the boss is not on his road"
            await t._frames(3)
    Game.state = before
    Game.gates_changed()
    if ms.boss > ms.road * 2.0 + 60.0: return "the boss's road takes %d ms to load, a long ordinary one %d" % [int(ms.boss), int(ms.road)]
    print("TRIP phone: %d files read ahead in the menus, none under a finger; loading takes %d ms for a long road and %d for the boss's" % [all, int(ms.road), int(ms.boss)])
    return ""

# Nothing stops the picture in the middle of a run (P1 and P2, Dec 22). Phoenix to Tucson at mile 38 is where the first boost of the test ride buzzed a phone whose
# buzzer had gone to sleep: 67 ms. The same drive here, with a buzzer that takes 300 ms to wake, then what else a run used to make or read at first sight.
const SLOW_BUZZ := 300
const LONGEST := 120.0      # ms. Headless frames here take 2 to 20; this leaves room for a busy computer and none for the buzzer
func _smooth() -> String:
    for f in DirAccess.get_files_at("res://scripts"):
        if f.ends_with(".gd") and f != "buzz.gd" and not f.begins_with("trip_test") and FileAccess.get_file_as_string("res://scripts/" + f).contains("vibrate_handheld"): return "%s buzzes the phone by itself: that stops the picture, use Buzz.go()" % f
    var before: Dictionary = Game.state.duplicate(true)
    var travel: RefCounted = load("res://scripts/trip_test_travel.gd").new(t)
    var why := ""
    for again in range(2):      # (another program can hold up one frame: twice in a row it is ours)
        why = await _over_mile_38(travel)
        if not why.begins_with("a frame"): break
    Game.state = before
    return why

func _over_mile_38(travel: RefCounted) -> String:
    var run: Node = await travel._set_out("PHX", "TUS", ["TUS"])
    if run == null: return "no run from Phoenix to Tucson"
    Game.state.cash = 99999.0
    Game.buy_part("boost", 1)
    Game.state.settings.vibrate = true
    run.calm = true
    run.raiders.plan.clear()
    run.hazards.clear()
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.prog = 36.0
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    run.speed = Game.top_speed()
    await t._frames(10)
    var buzzed := [0]
    Buzz.done()
    Buzz.stand_in = func(_ms, _k):
        OS.delay_msec(SLOW_BUZZ)
        buzzed[0] += 1
    var sounds := Sfx.files.size()
    var steps := {37.5: "boost", 38.5: "driver", 39.0: "splat", 39.5: "pickups", 40.5: "chase"}
    var longest := 0.0
    var where := ""
    var doing := "driving"
    var last := Time.get_ticks_usec()
    for i in range(4000):
        for m in steps.keys():
            if run.prog < m: continue
            doing = steps[m]
            steps.erase(m)
            match doing:
                "boost": run._boost()
                "driver": run.cam_view = 4
                "splat": run.cams.ran_down(true)
                "pickups": for k in ["gas", "ammo", "paint"]: if k != "paint" or run.pickups.paint_index >= 0: run.pickups._spawn(k)
                "chase": run.cam_view = 0
        await t.get_tree().process_frame
        var now := Time.get_ticks_usec()
        if (now - last) / 1000.0 > longest:
            longest = (now - last) / 1000.0
            where = "mile %.1f, %s" % [run.prog, doing]
        last = now
        if run.prog > 41.0 or run.over != "": break
    if run.prog <= 41.0: return "the drive over mile 38 stopped at mile %.1f" % run.prog
    if Buzz.asked == 0: return "the boost does not buzz the phone"
    if longest > LONGEST: return "a frame of %d ms at %s, on the road from Phoenix to Tucson" % [int(longest), where]
    Buzz.done()
    if buzzed[0] == 0: return "a buzz was asked for and never sent"
    if Sfx.files.size() != sounds: return "sounds are read from storage in the middle of a run: %s" % str(Sfx.files.keys().slice(sounds))
    var blood = run.cams.cabin.blood
    if blood == null: return "nothing bursts on the windscreen any more: the check for its surface means nothing"
    var late := RunWarm.missing(run)
    if not late.is_empty(): return "first seen in the middle of a run, so a phone would stop for it (add it to scripts/run_warm.gd): %s" % str(late)
    print("TRIP phone: Phoenix to Tucson over mile 38 with a buzzer that sleeps %d ms, the longest frame took %d ms; blood on the windscreen, words over pickups and every sound were ready" % [SLOW_BUZZ, int(ceilf(longest))])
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
    off = await _tongues()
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
    # two fingers on one button: it stays down until the second is up. And a finger the phone never said was lifted lets go as soon as that one is heard of again
    touch.call(0, h._c_fire(), true)
    touch.call(1, h._c_fire() + Vector2(9, 0), true)
    touch.call(1, h._c_fire() + Vector2(9, 0), false)
    if not run.fire_held: return "FIRE lets go when the second of two fingers on it is lifted"
    touch.call(0, h._c_wheel(), true)      # (no word of its going up before)
    if run.fire_held or h.touches.size() != 1: return "FIRE goes on by itself when the phone forgets to say that the finger was lifted"
    touch.call(0, h._c_wheel(), false)
    if not h.touches.is_empty(): return "a finger stays on the wheel after it was lifted"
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
    off = await _left(travel)
    if off != "": return off
    off = await _dark(travel)
    if off != "": return off
    Game.state = before
    Game.save_game()
    print("TRIP phone: clear of the notch and the home bar, two thumbs work, nothing stays pressed after a pause or a lost finger, closing the app in a run is safe, coming back to it opens the pause menu, a phone that was put down goes dark, and the pages look the same in every language of a phone")
    return ""

# The player was in another app: an iPhone does not say so (scripts/was_away.gd). The clock is the test's own here, [its own, the time of day].
func _left(travel: RefCounted) -> String:
    var at := [100.0, 5000.0]
    var away := WasAway.new()
    t.main.add_child(away)
    away.set_process(false)
    var play := func(n: int, own: float, day := -1.0) -> int:      # n pictures, each so long after the one before. Returns how often it has spoken
        var was: int = away.said
        for i in range(n):
            at[0] += own
            at[1] += own if day < 0.0 else day
            away.picture(at[0], at[1])
            await t._frames(1)
        return away.said - was
    var bad := ""
    var run: Node = await travel._set_out("FLG", "ABQ", ["ABQ"])
    OS.set_environment(Music.YOURS, "0")
    for how in [["he was in another app", 12.0, 12.0], ["his phone was locked", 0.05, 600.0], ["he looked at a message", 1.4, 1.4]]:
        if await play.call(40, 1.0 / 60.0) != 0 or t.get_tree().paused: bad = "the pause menu opens by itself"
        run.fire_held = true
        var n: int = await play.call(1, how[1], how[2])
        if bad == "" and (n != 1 or not t.get_tree().paused or run.paused_layer == null): bad = "%s, and the run goes on by itself when he is back" % how[0]
        if bad == "" and run.fire_held: bad = "%s, and FIRE is still pressed" % how[0]
        if bad == "" and not Music.away: bad = "%s, and the music does not hear of it" % how[0]
        await play.call(1, 1.0 / 60.0)
        if bad == "" and (Music.away or Music.back <= 0.0): bad = "%s, and the music does not come back" % how[0]
        run._resume()
        await t._frames(2)
    OS.unset_environment(Music.YOURS)
    if bad == "" and await play.call(60, 1.0 / 20.0) + await play.call(1, 0.7) + await play.call(5, 0.4) + await play.call(1, 3.0) + await play.call(10, 0.02) + await play.call(1, 2.0) != 0: bad = "a slow phone counts as one that was left"
    if bad == "":      # where the system says it, once is enough
        await play.call(40, 1.0 / 60.0)
        var was: int = away.said
        for what in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_FOCUS_IN, Node.NOTIFICATION_APPLICATION_RESUMED]: t.get_tree().root.propagate_notification(what)
        await play.call(1, 30.0)
        if away.said != was or not t.get_tree().paused: bad = "the phone says that it was left, and it is said again"
        run._resume()
    t.main.go("garage")
    await t._frames(4)
    if bad == "" and await play.call(40, 1.0 / 60.0) + await play.call(1, 1.6) != 0: bad = "a page that takes 1.6 seconds counts as being away"
    if bad == "" and (await play.call(40, 1.0 / 60.0) + await play.call(1, 8.0) != 1 or t.get_tree().paused): bad = "being away while the garage is up is not noticed, or stops it"
    await play.call(2, 1.0 / 60.0)
    away.free()
    return bad

# The game speaks English on every phone, and its pages look the same on every phone. On one that is set to Arabic or Hebrew Godot turned every row round: the tabs, the jobs, the town and
# the cash were off the screen, and nobody could play (until Dec 30, project.godot, root_node_layout_direction).
func _tongues() -> String:
    var was := TranslationServer.get_locale()
    var first := {}
    var bad := ""
    for tongue in ["en", "ar", "he", "tr"]:
        TranslationServer.set_locale(tongue)
        for page in ["jobs", "custom", "service", "map"]:
            if page == "map": t.main.go("map")
            else: t.main.go("garage", {"tab": page})
            await t._frames(40)
            var there: Array = t.main.current.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return Rect2i(b.get_global_rect()))
            if not first.has(page): first[page] = there
            elif bad == "" and first[page] != there: bad = "on a phone that is set to \"%s\" the page %s looks different: %d buttons, %s, in English %d, %s" % [tongue, page, there.size(), there.slice(0, 4), first[page].size(), first[page].slice(0, 4)]
    TranslationServer.set_locale(was)
    return bad

# A phone that was put down goes dark, but not in the middle of a run (scripts/stay_awake.gd).
func _dark(travel: RefCounted) -> String:
    var it := StayAwake.new()
    t.main.add_child(it)
    it.set_process(false)
    var bad := ""
    var most := float(Game.CFG.awake)
    t.main.go("garage")
    await t._frames(4)
    it.still = 0.0
    it._process(most - 5.0)
    if not it.lit: bad = "the phone goes dark while somebody reads the job board"
    it._process(10.0)
    if it.lit: bad = "a phone that was put down in the garage never goes dark"
    var ev := InputEventScreenTouch.new()
    ev.position = Vector2(4, 4)
    ev.pressed = true
    Input.parse_input_event(ev)
    Input.flush_buffered_events()
    it._process(0.1)
    if bad == "" and not it.lit: bad = "a finger on the screen does not keep it lit"
    ev.pressed = false
    Input.parse_input_event(ev)
    Input.flush_buffered_events()
    var run: Node = await travel._set_out("FLG", "ABQ", ["ABQ"])
    it._process(most * 3.0)
    if bad == "" and not it.lit: bad = "the phone goes dark in the middle of a run"
    run._pause()
    await t._frames(2)
    it._process(1.0)
    if bad == "" and it.lit: bad = "a phone that was put down with the pause menu up never goes dark"
    run._resume()
    t.main.go("garage")
    await t._frames(4)
    it.free()
    return bad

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
