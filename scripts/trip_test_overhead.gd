extends RefCounted
# The trip test's check that nothing over the road gets in front of the lens (Billy's note of Dec 23: towing, an overhead sign filled the picture for three
# frames): every camera, the gunner's seat too, with nothing, each kind of trailer and a raider or a boss that pulls the camera back, under every sign that hangs over the road.
# Run by scripts/trip_test.gd;  --only=overhead

var t: Node

func _init(test: Node) -> void:
    t = test

func run() -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var error := await _all()
    Game.state = before
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return error

func _all() -> String:
    var S: Dictionary = Game.CFG.signs.see_through
    var kinds := {}
    var passed := 0
    var under := 0
    var towed := []
    for tow in ["", "Flatbed", "Box", "Tanker"]:
        Game.state.cargo = []
        Game.state.at = "FLG"
        Game.state.gas = Game.tank_gal()
        for i in range(400):
            if tow == "" or Game.slot_job("trailer") != null: break
            Game.refresh_board()
            for j in Game.board_for("trailer"):
                if j.trailer == tow and Game.take_job(int(j.id)): break
        if tow != "" and Game.slot_job("trailer") == null: continue      # (this depot has none; which ones it has differs by region)
        if tow != "": towed.append(tow)
        Game.state.at = "FLG"
        Game.pending_run = Game.route("FLG", "ABQ")
        t.main.go("run")
        await t._frames(6)
        var r: Node = t.main.current
        r.set_process(false)
        r.takeover = Callable()
        var mpm: float = r.signs.metres_per_mile
        for c in range(Game.cams().size()):
            r.cam_view = c
            for i in range(60): r._camera(0.2)
            for extra in [0.0, 6.0]:      # (the most a raider or a boss pulls it back)
                if extra > 0.0 and Game.cams()[c].has("on_car"): continue
                for s in r.signs.plan(r.run, r.track):
                    if not s.kind in ["advance", "exit", "guide", "welcome", "mileage", "closed"] or kinds.has("%s %d %s %d" % [s.kind, c, tow, int(extra)]): continue
                    kinds["%s %d %s %d" % [s.kind, c, tow, int(extra)]] = true
                    r.signs.queue = []
                    for n in r.signs.standing: n.queue_free()
                    r.signs.standing = []
                    r.signs._stand(s)
                    var n: Node3D = r.signs.standing[0]
                    if not n.has_meta("low"): return "the %s sign hangs over the road and does not say how low" % s.kind
                    var hit := false
                    for k in range(90):      # past it a metre at a time
                        r.prog = float(s.at) - (60.0 - k) / mpm
                        r.signs.road.position.z = r.prog * mpm
                        r.cam_room.y = maxf(r.cam_room.y, extra)
                        r._camera(0.0)
                        var eye: Vector3 = r.cam.global_position
                        if eye.y > float(r.R.cam_ceiling) + 0.35: return "camera %s stands %.1f m high with %s: in the roads that cross over" % [Game.cams()[c].name, eye.y, tow if tow != "" else "no trailer"]
                        var gap: float = eye.z - n.global_position.z
                        var over: float = eye.y + float(S.room) - n.global_position.y - float(n.get_meta("low"))
                        var thin: bool = n.material_override == RunSigns.thin()
                        if over <= 0.0:
                            if thin: return "camera %s passes under the %s sign, yet it goes see-through" % [Game.cams()[c].name, s.kind]
                        elif gap > 0.0 and gap < 3.0:
                            hit = true
                            if not thin or RunSigns.thin().distance_fade_min_distance < 5.0: return "camera %s with %s goes through the %s sign: it fills the picture" % [Game.cams()[c].name, tow if tow != "" else "no trailer", s.kind]
                    if n.material_override != null: return "the %s sign stays see-through once it is passed" % s.kind
                    passed += 1
                    under += int(not hit)
    if passed < 60 or under == passed or towed.is_empty(): return "only %d passes under overhead signs, %d of them clear of the camera" % [passed, under]
    print("TRIP overhead: %d passes under the signs over the road, all cameras, with nothing and with %s: %d with air above the lens, in the other %d the sign is gone before the lens gets to it" % [passed, ", ".join(towed), under, passed - under])
    return ""
