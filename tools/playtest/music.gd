extends Node
# Records what the music does, so that it can be measured without ears (note N64): the title, the garage, a run that turns into a fight and back, the radio's
# stations, a boss. Writes the sound as a film and every change with its second as JSON:
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 160x346 --fixed-fps 30 --write-movie /tmp/music.avi res://tools/playtest/music.tscn -- --notes=/tmp/music.json [--only=screens,fight,radio,boss] [--mute]
# --mute: only the music, without the engine, the guns and the rest.

var main: Node
var notes := ""
var only := []
var log_ := []
var last := ""
var clock := 0.0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--notes="): notes = a.trim_prefix("--notes=")
        if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
    _go.call_deferred()

func _say(what: String) -> void:
    log_.append([snappedf(clock, 0.001), what])
    print("MUSIC %8.3f  %s" % log_[-1])

func _process(dt: float) -> void:
    clock += dt
    var now := []
    for id in Music.decks: now.append("%s%s" % [id if id != "radio" else "radio:" + Music.on_air, "" if Music.decks[id].goal > 0.0 else " (going)"])
    var line := " + ".join(now) if not now.is_empty() else "quiet"
    if line != last:
        last = line
        _say(line + "  at " + ", ".join(Music.decks.values().map(func(d): return "%.3f" % d.t)))

func _wait(secs: float) -> void:
    var to := clock + secs
    while clock < to: await get_tree().process_frame

func _run(to := "ABQ") -> Node:
    Game.new_game("FLG")
    if OS.get_cmdline_user_args().has("--mute"): Game.state.settings.sound = false
    Game.state.settings.hints = false
    Game.pending_run = Game.route("FLG", to)
    main.go("run")
    var run = main.current
    run.calm = true
    for e in [run.race, run.roadblock, run.packs]: e.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    return run

func _go() -> void:
    seed(7)
    main = load("res://scripts/main.gd").new()
    main.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(main)
    RenderingServer.render_loop_enabled = false
    if OS.get_cmdline_user_args().has("--mute"): Game.state.settings.sound = false
    if only.is_empty() or only.has("screens"):
        _say("== title")
        main.go("title")
        await _wait(14.0)
        _say("== garage")
        main.go("garage")
        await _wait(10.0)
        _say("== map")
        main.go("map")
        await _wait(4.0)
    if only.is_empty() or only.has("fight"):
        _say("== run")
        var run := _run()
        await _wait(16.3)
        _say("== raiders")
        run.raiders.force("technical")
        for i in range(24):
            Game.state.health = Game.max_health()
            run.fire_held = i % 3 != 2
            await _wait(0.7)
        run.fire_held = false
        for r in run.raiders.cars.duplicate(): r.leave("")
        _say("== raiders told to go")
        await _wait(16.0)
    if only.is_empty() or only.has("radio"):
        _say("== radio")
        var run := _run()
        await _wait(9.0)
        for i in range(6):
            run.hud_ctl.tap("radio")
            _say("== tap: station %d, %s" % [Music.station, run.hud.msg.text])
            await _wait(7.0)
        await _wait(6.0)
        run.hud_ctl.tap("radio")
        await _wait(3.0)
        run._pause()
        _say("== pause")
        await _wait(2.0)
        run._resume()
        _say("== back on the road")
        await _wait(3.0)
        run.prog = run.miles - 0.5
        _say("== the depot")
        await _wait(14.0)
        run.hud_ctl.tap("radio")
        Music.station = -1
    if only.is_empty() or only.has("boss"):
        _say("== a road with a boss on it")
        Game.new_game("FLG")
        if OS.get_cmdline_user_args().has("--mute"): Game.state.settings.sound = false
        Game.state.settings.hints = false
        Game.pending_run = BossBot.stage("heartland")
        main.go("run")
        var run = main.current
        run.calm = true
        await _wait(1.0)
        BossBot.skip_to_fight(run, 700.0)
        await _wait(3.0)
        run.hud_ctl.tap("radio")
        _say("== tap: station %d" % Music.station)
        var told := ""
        for i in range(600):
            Game.state.health = Game.max_health()
            await _wait(0.1)
            var is_now: String = run.boss.state + (" and he is there" if run.boss.state == "ahead" and run.boss.hauler else "")
            if is_now != told:
                told = is_now
                _say("== boss: " + told)
            if run.boss.state == "fight" and run.boss.fight_secs > 9.0:
                run.boss.turn_back("Turned back")
                break
        await _wait(8.0)
        Music.station = -1
    if notes != "":
        var f := FileAccess.open(notes, FileAccess.WRITE)
        f.store_string(JSON.stringify(log_))
    get_tree().quit()
