extends RefCounted
# The trip test's checks of how a run stops: pausing when the window loses focus (also while the run loads), smoke and flames that stay with what
# they come from (audit U8), and losing the car (audit U6). Run by scripts/trip_test.gd;  --only=losing  runs just these.

var t: Node
var travel: RefCounted

func _init(test: Node) -> void:
    t = test
    travel = load("res://scripts/trip_test_travel.gd").new(test)

func run() -> String:
    for check in ["_focus", "_puffs", "_crash"]:
        var before: Dictionary = Game.state.duplicate(true)
        var error: String = await call(check)
        Game.state = before
        if error != "": return error
    t.main.go("garage")
    await t._frames(3)
    return ""

func _menus(run: Node) -> int: return run.get_children().filter(func(c): return c is RunPause and not c.is_queued_for_deletion()).size()

# Focus is lost the way the system tells the game: from the root of the tree down. In a run, and at three moments while the run is still being built.
func _focus() -> String:
    var tree: SceneTree = t.get_tree()
    var lose := func(): tree.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    var run: Node = await travel._set_out("FLG", "ABQ", ["ABQ"])
    for i in range(2):
        lose.call()
        lose.call()      # (a phone says it twice)
        await t._frames(2)
        if not tree.paused or _menus(run) != 1: return "losing focus opened %d pause menus, paused %s" % [_menus(run), tree.paused]
        run._resume()
        await t._frames(2)
        if tree.paused or _menus(run) != 0: return "the run does not go on after losing focus"
    for moment in ["as it enters", "while its parts are added", "right after"]:
        var told := [false]
        var entered := func(n: Node):
            if n.get_script() != load("res://scripts/run.gd") or told[0]: return
            if moment == "as it enters":
                told[0] = true
                lose.call()
            elif moment == "while its parts are added":
                n.child_entered_tree.connect(func(c: Node):
                    if c is RunRoad and not told[0]:
                        told[0] = true
                        lose.call())
        t.main.child_entered_tree.connect(entered)
        Game.set_off(Game.plan_drive("ABQ").run)
        t.main.go("run")
        if moment == "right after":
            told[0] = true
            lose.call()
        t.main.child_entered_tree.disconnect(entered)
        await t._frames(3)
        run = t.main.current
        if not told[0]: return "the test never lost focus %s" % moment
        if not tree.paused or _menus(run) != 1: return "losing focus %s: paused %s, %d menus" % [moment, tree.paused, _menus(run)]
        run._resume()
        await t._frames(2)
        if tree.paused or run.paused_layer != null: return "the run cannot be picked up after losing focus %s" % moment
        run.hud_ctl.tap("pause")
        run._pause()
        await t._frames(2)
        if not tree.paused or _menus(run) != 1: return "the pause button is dead after losing focus %s" % moment
        run._resume()
    # leaving the screen in the same breath does no harm
    lose.call()
    t.main.go("garage")
    await t._frames(3)
    if tree.paused: return "the garage is paused"
    print("TRIP focus: losing it pauses a run once, also while it is loading, and the pause button works after")
    return ""

# Puffs ride with their source, whichever way it goes and lies; the air takes them back over a moving car and lets them rise from a wreck that stands.
func _puffs() -> String:
    var run: Node = await travel._set_out("FLG", "ABQ", ["ABQ"])
    run.calm = true
    var body := Node3D.new()
    run.add_child(body)
    var on_it := Node3D.new()
    body.add_child(on_it)
    on_it.position = Vector3(0, 1, 0)
    body.rotation = Vector3(0.3, 1.0, 1.4)
    var fire := Fx.fire(on_it, Vector3(0.5, 0, 0), 1.0)
    var smoke := Fx.smoke(on_it, Vector3.ZERO)
    for case in ["drives beside the car", "stands on the road"]:
        body.position = Vector3(4.0, 0.0, -20.0)
        var n := 0
        while n < 24:
            await t._frames(1)
            n += 1
            body.position += Vector3(5.0 / 30.0 if case.begins_with("drives") else 0.0, 0.0, 0.0 if case.begins_with("drives") else run.road_v() / 30.0)
        await t._frames(1)
        if not fire.local_coords or fire.global_position.distance_to(on_it.to_global(Vector3(0.5, 0, 0))) > 0.02: return "flames hang %.2f m beside what %s" % [fire.global_position.distance_to(on_it.to_global(Vector3(0.5, 0, 0))), case]
        if not fire.global_basis.is_equal_approx(Basis.IDENTITY): return "flames lie on their side with the wreck"
        var back: float = smoke.gravity.z / smoke.drag
        if case.begins_with("drives") and (back < run.road_v() * 0.6 or smoke.gravity.x >= 0.0): return "smoke from something that drives is not left behind (%.1f of %.1f m/s, %.1f sideways)" % [back, run.road_v(), smoke.gravity.x]
        if case.begins_with("stands") and absf(back) > run.road_v() * 0.25: return "smoke from something that stands is blown along at %.1f m/s" % back
    body.queue_free()
    Game.state.dmg["hood"] = 0.6
    Game.state.health = Game.max_health() * 0.3
    run.rig.show_damage(run, 0.0)
    await t._frames(10)
    if run.rig.smoke == null or not run.rig.smoke is FxPuffs or run.rig.smoke.global_position.distance_to(run.rig.body.to_global(Vector3(1.75, 1.02, 0.0))) > 0.02: return "the engine's smoke is not at the engine"
    run._boost()
    run.boost_t = 1.0
    await t._frames(3)
    for f in run.feel.flames:
        var out: Vector3 = (f.global_basis * f.direction).normalized()
        if out.z < 0.9 or f.gravity != Vector3.ZERO: return "the nitrous burns %s, not straight back" % str(out)
    print("TRIP puffs: flames and smoke stay with what burns and stand up however it lies")
    return ""

# Wrecked: it ends by itself in a few seconds, the car moves, stays on the ground and near the road, nothing more is lost, and a tap skips it.
func _crash() -> String:
    var told := []
    for how in ["roll", "spin", "tow", "skip", "gun"]:
        var run: Node = await travel._set_out("FLG", "ABQ", ["ABQ"])
        if how == "tow":
            Game.state.cargo.append(t._test_job("trailer", "ABQ"))
            t.main.go("run")
            await t._frames(3)
            run = t.main.current
        run.calm = true
        run.speed = 1.0
        if how == "gun":
            run._swap_seat()
            await t._frames(20)
        for i in range(2):
            run._spawn(false, "L")
            run._grab(run.zs[-1], Game.CFG.small, -1.0)
        run._hurt(99999.0, "ram_big", 0.0)
        await t._frames(1)
        if run.over != "wreck" or run.wreck.kind == "": return "losing all health does not start the crash (%s)" % how
        if how in ["roll", "spin"]: run.wreck.start(how)
        if how == "tow" and run.wreck.kind != "spin": return "a car with a trailer on rolls over"
        if run.zs.any(func(z): return z.st == "grab"): return "zombies still hang on a car that is crashing"
        var n := 0
        var most := 0.0
        var low := 9.0
        var health: float = Game.state.health
        while not run.hud.has("done") and n < 300:
            var up: Vector3 = run.rig.global_basis.y
            most = maxf(most, acos(clampf(up.y, -1.0, 1.0)) if how == "roll" else absf(wrapf(run.rig.rotation.y, -PI, PI)))
            # the corners of the car's box: none of them far under the road
            for c in [Vector3(0.9, 0.05, 0), Vector3(-0.9, 0.05, 0), Vector3(0.9, 1.4, 0), Vector3(-0.9, 1.4, 0)]: low = minf(low, (run.rig.global_transform * c).y)
            if absf(run.car_x) > float(Game.CFG.wreck.edge) + 0.01: return "the wreck left the road (x %.1f)" % run.car_x
            if how == "skip" and n == 20:
                var ev := InputEventScreenTouch.new()
                ev.position = Vector2(200, 600)
                ev.pressed = true
                run.wreck._unhandled_input(ev)
            await t._frames(1)
            n += 1
        if not run.hud.has("done"): return "a wreck never ends (%s)" % how
        if how == "skip" and n > 26: return "a tap does not skip the crash (%d frames)" % n
        if how != "skip" and (n < 50 or n > 110): return "the crash takes %.1f seconds (%s)" % [n / 30.0, how]
        if how == "roll" and most < 1.5 or how in ["spin", "tow"] and most < 0.7: return "the car hardly moves when it crashes (%s, %.1f)" % [how, most]
        if low < -0.35: return "the car goes %.2f m into the road (%s)" % [-low, how]
        if Game.state.at == "" or Game.last_summary.kind != "wreck" or not Game.state.cargo.is_empty(): return "a crash is not settled as a wreck"
        told.append("%s %.1f s" % [how, n / 30.0])
    print("TRIP crash: %s; on the road, above it, whatever hangs on is thrown off" % ", ".join(told))
    return ""
