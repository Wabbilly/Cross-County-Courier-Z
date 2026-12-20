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
    ride.fast = 0.06
    var want := {}
    for s in ride.CFG.SCENES: want[s.id] = true
    for p in ride.CFG.PARTS: want["part_" + p.id] = true
    var cut := false
    for i in range(4000):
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
    if JSON.stringify(Game.state) != state or JSON.stringify(Game.pending_run) != pending: return "the test ride did not give the player's game back"
    if Game.hold_saves: return "the game does not save any more after a test ride"
    if vp.msaa_3d != smooth or vp.scaling_3d_scale != 1.0 or not RenderingServer.render_loop_enabled: return "the test ride left the picture changed"
    if not Array(DirAccess.get_files_at("user://perf")).any(func(f): return f.begins_with("ride-") and f.ends_with(".txt")): return "the test ride wrote no table"
    var n: int = ride.results.size()
    phone.queue_free()
    await t._frames(3)
    if main.has_node("PhoneTest"): return "the readout stays after it is taken off"
    print("TRIP phone: not in the normal game or its export; in the test app %d scenes play by themselves, one cut off by a call is played again, and the player's save is untouched" % n)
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
        if name == "iOS" and (features.contains("phonetest") or not out or id.ends_with(".test")): return "the release export carries the phone test"
        if name == "iOS Test" and (not features.contains("phonetest") or out or not id.ends_with(".test")): return "the test export is missing the phone test or its own app ID"
    return "" if seen.has("iOS") and seen.has("iOS Test") else "an iOS export preset is missing"
