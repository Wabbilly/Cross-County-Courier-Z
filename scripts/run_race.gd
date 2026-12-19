class_name RunRace
extends Node3D
# Road event: the street race. A small roadster pulls up on the driver's side and offers a bet. Take it and it is
# first to the finish banner, zombies and all. Win: the stake, and wins count toward the race liveries.
# Lose: you pay the stake. Numbers are in Game.CFG.race.

const MODEL_PATH := "res://assets/vehicles/roadster.glb"
const COLORS := [Color("b3261e"), Color("e0a020"), Color("2f7d4f"), Color("d9d6cc"), Color("28509a")]

var run: Node
var state := "idle"          # idle -> offer -> countdown -> racing -> leaving -> done
var at_miles := -1.0
var stake := 0.0
var rival: Node3D
var rz := 30.0               # rival position along the road relative to the car (negative = ahead)
var rx := 0.0
var t := 0.0
var surge_phase := 0.0
var rub_t := 0.0
var finish: Node3D
var finish_z := 0.0
var beeps := 0
var banner: Control
var result := ""

func setup(r: Node) -> void:
    run = r
    var first: Dictionary = Game.stretches(run.run)[0]
    roll(float(first.from), float(first.to))

# Is there a race on the stretch between two depots? Rolled again for every stretch (scripts/run_exits.gd).
func roll(from: float, to: float) -> void:
    if not state in ["idle", "done"]: return
    state = "idle"
    result = ""
    at_miles = -1.0
    var c: Dictionary = Game.CFG.race
    if Game.run_seconds(to - from) >= float(c.min_run_seconds) and randf() < float(c.chance) and float(Game.state.cash) >= 20.0:
        at_miles = from + (to - from) * randf_range(float(c.at[0]), float(c.at[1]))
        stake = minf(roundf(randf_range(float(c.stake[0]), float(c.stake[1])) / 10.0) * 10.0, floorf(float(Game.state.cash) / 10.0) * 10.0)

func busy() -> bool:
    return state in ["offer", "countdown", "racing"]

func _spawn_rival() -> void:
    rival = Node3D.new()
    add_child(rival)
    run.bend.hold(rival)
    if ResourceLoader.exists(MODEL_PATH):
        var m: Node3D = load(MODEL_PATH).instantiate()
        m.rotation.y = PI / 2.0
        rival.add_child(m)
        _tint(m, COLORS.pick_random())
    else:
        run._box(rival, Vector3(1.6, 0.6, 3.8), Vector3(0, 0.5, 0), COLORS[0])
    rx = run.car_x - 3.7 if run.car_x - 3.7 > -run.ROAD_HALF + 1.0 else run.car_x + 3.7
    rz = 30.0

func _tint(n: Node, c: Color) -> void:
    if n is MeshInstance3D and n.mesh:
        for i in range(n.mesh.get_surface_count()):
            var m: Material = n.mesh.surface_get_material(i)
            if m and m.resource_name == "roadster_paint":
                var mine: StandardMaterial3D = m.duplicate()
                mine.albedo_color = c
                n.set_surface_override_material(i, mine)
    for k in n.get_children():
        _tint(k, c)

func accept() -> void:
    if state != "offer":
        return
    Sfx.play("click")
    state = "countdown"
    t = 0.0
    beeps = 0
    _hide_banner()

func decline() -> void:
    if state != "offer":
        return
    Sfx.play("click")
    _hide_banner()
    state = "leaving"
    result = "declined"

func _hide_banner() -> void:
    if banner:
        banner.queue_free()
        banner = null

func _show_banner() -> void:
    banner = UI.panel(Color(UI.BG, 0.92), 14, 10)
    var v := UI.vbox(6)
    banner.add_child(v)
    var l := UI.label("STREET RACE? First to the banner takes %s." % UI.money(stake), 15, UI.WARN)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(l)
    var row := UI.hbox(8)
    v.add_child(row)
    var yes := UI.button("RACE · bet %s" % UI.money(stake), true, 16)
    yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    yes.custom_minimum_size = Vector2(0, 54)
    yes.pressed.connect(accept)
    row.add_child(yes)
    var no := UI.button("No thanks", false, 15)
    no.custom_minimum_size = Vector2(110, 54)
    no.pressed.connect(decline)
    row.add_child(no)
    run.hud.event_slot.add_child(banner)

func _finish_line() -> void:
    var c: Dictionary = Game.CFG.race
    finish = Node3D.new()
    finish_z = -float(Game.CFG.world_speed) * Game.top_speed() * float(c.seconds)
    finish.position = Vector3(0, 0, finish_z)
    add_child(finish)
    run.bend.hold(finish)
    for side in [-1.0, 1.0]:
        run._box(finish, Vector3(0.4, 7.5, 0.4), Vector3(side * (run.ROAD_HALF + 1.2), 3.75, 0), Color("d9d6cc"))
    for i in range(16):          # checkered banner
        for j in range(2):
            run._box(finish, Vector3(1.05, 0.6, 0.12), Vector3(-run.ROAD_HALF - 0.7 + 1.05 * (i + 0.5), 6.4 + j * 0.6, 0), Color("111214") if (i + j) % 2 == 0 else Color("f2f0ea"), true)

func tick(dt: float, v: float) -> void:
    var c: Dictionary = Game.CFG.race
    match state:
        "idle":
            if at_miles >= 0.0 and run.over == "" and run.prog >= at_miles and not run.roadblock.active() and not run.raiders.busy() and run.exits.road_left() > run.mi_per_sec * (float(c.seconds) * float(c.room) + 12.0):
                state = "offer"
                t = 0.0
                _spawn_rival()
                _show_banner()
                Sfx.play("horn")
        "offer":
            t += dt
            rz = lerpf(rz, 0.5, minf(1.0, dt * 1.6))
            if t > float(c.offer_seconds) or run.over != "":
                decline()
        "countdown":
            t += dt
            rz = lerpf(rz, 0.0, minf(1.0, dt * 3.0))
            if int(t / 0.7) >= beeps and beeps < 3:
                beeps += 1
                Sfx.play("beep", 0.0)
                run._say("%d" % (4 - beeps), 0.6)
            if t >= 2.1:
                state = "racing"
                t = 0.0
                surge_phase = randf() * TAU
                _finish_line()
                Sfx.play("beep", 0.0, 0.0, 1.5)
                run._say("GO! FIRST TO THE BANNER", 1.5)
        "racing":
            t += dt
            var pace: float = Game.top_speed() * float(c.rival_pace) * (1.0 + float(c.rival_surge) * sin(surge_phase + t * 0.9))
            rz += (run.speed - pace) * float(Game.CFG.world_speed) * dt
            finish.position.z += v * dt
            finish_z = finish.position.z
            run.hud.race.text = "RACE · %d m to go · you are %s" % [int(maxf(0.0, -finish_z)), "AHEAD" if rz > 0.0 else "BEHIND"]
            if run.over == "arrive":      # the depot came first: nobody won, nobody pays
                _void()
            elif run.over != "":
                _end(false, "The race was cut short")
            elif rz <= finish_z:
                _end(false, "")
            elif finish_z >= 0.0:
                _end(true, "")
        "leaving":
            t += dt
            rz += (26.0 if result == "won" else -36.0) * dt      # a beaten rival drops back; otherwise it pulls away
            if finish:
                finish.position.z += v * dt
            if absf(rz) > 220.0 and (finish == null or finish.position.z > 40.0):
                rival.queue_free()
                rival = null
                if finish:
                    finish.queue_free()
                    finish = null
                state = "done"
    if rival:
        _rub(dt)
        rival.position = Vector3(rx, 0.0, rz)
        if state == "racing":       # the rival ploughs through whatever stands in its lane
            for z in run.zs:
                if z.st == "walk" and absf(z.x - rx) < 1.1 and absf(z.z - rz) < 2.4:
                    run._kill(z, false)

func _void() -> void:
    state = "leaving"
    result = "void"
    run.hud.race.text = ""
    run.events.append("Street race called off at the depot: bet returned")

# The roadster is solid: lean on it and you both rub, it gives way a little, nobody drives through anybody.
func _rub(dt: float) -> void:
    rub_t -= dt
    var dx: float = run.car_x - rx
    if absf(rz) > 4.3 or absf(dx) >= 1.95:
        return
    var away := 1.0 if dx >= 0.0 else -1.0
    rx = clampf(rx - away * 3.0 * dt, -run.ROAD_HALF + 1.0, run.ROAD_HALF - 1.0)
    run.car_x = rx + away * 1.95
    if (run.car_tx - rx) * away < 1.95: run.car_tx = run.car_x
    if rub_t <= 0.0 and run.over == "":
        rub_t = 0.8
        run._hurt(float(Game.CFG.race.rub), "shove", -away)
        Sfx.play("ram_metal", 0.08, 0.0, 1.15)

func _end(won: bool, why: String) -> void:
    state = "leaving"
    t = 0.0
    run.hud.race.text = ""
    if won:
        result = "won"
        Game.state.cash = float(Game.state.cash) + stake
        Game.state.stats.races_won = int(Game.state.stats.races_won) + 1
        run.events.append("Won the street race: +%s" % UI.money(stake))
        Sfx.play("win")
        var earned: Array = Game.check_liveries()
        if earned.is_empty():
            run._say("YOU WON · +%s" % UI.money(stake), 3.0)
        else:
            for e in earned:
                run.events.append("New livery: %s" % e)
            run._say("YOU WON · +%s\nNEW LIVERY: %s" % [UI.money(stake), String(earned[0]).to_upper()], 4.0)
    else:
        result = "lost"
        Game.state.cash = float(Game.state.cash) - stake
        Game.state.stats.races_lost = int(Game.state.stats.races_lost) + 1
        run.events.append("%s: -%s" % ["Lost the street race" if why == "" else why, UI.money(stake)])
        Sfx.play("lose")
        run._say("THE ROADSTER TOOK IT · -%s" % UI.money(stake), 3.0)
