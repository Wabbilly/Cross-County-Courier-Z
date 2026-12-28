class_name RunRace
extends Node3D
# Road event: the street race. A small roadster pulls up on the driver's side and offers a bet. Take it and it is
# first to the finish banner, zombies and all. Win: the stake, and wins count toward the race liveries. Lose: you pay the stake.
# It is a little faster than you are flat out (the wheel pushed all the way forward): cruising loses by far, and so does holding your lane. What beats it:
# tuck in behind it and the hole in the air pulls you along (pull, used by run.gd), then swing out and keep that speed for the pass; nitrous; leaning on it;
# and keeping zombies off. It moves over to cover you a couple of times and has one shot of nitrous itself. From the gunner's seat your crew drives, flat out:
# keep the road clear for him.
# Numbers are in Game.CFG.race.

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
var rv := 0.0                # its speed, on the same scale as run.speed
var worn := 0.0              # speed it has lost to zombies and to being leaned on
var draft := 0.0             # 0..1: how much its slipstream pulls you
var drafting := false
var nos_at := 0.0            # seconds into the race when it uses its nitrous
var nos_t := 0.0
var covers := 0
var cover_t := 0.0           # > 0: it is moving over; < 0: it has seen you swing out and is about to
var covering := false
var rub_t := 0.0
var finish: Node3D
var finish_z := 0.0
var beeps := 0
var slack := 0.0             # seconds you have been racing without the wheel pushed forward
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
    if Game.stretch_seconds(run.run, from, to) >= float(c.min_run_seconds) and randf() < float(c.chance) and float(Game.state.cash) >= 20.0:
        at_miles = from + (to - from) * randf_range(float(c.at[0]), float(c.at[1]))
        stake = minf(roundf(randf_range(float(c.stake[0]), float(c.stake[1])) / 10.0) * 10.0, floorf(float(Game.state.cash) / 10.0) * 10.0)

# For the road director (scripts/run_director.gd): the mile it is due (-1 = none), the seconds of road it needs, and moving it.
func due() -> float: return at_miles if state == "idle" else -1.0
func needs() -> float: return float(Game.CFG.race.seconds) * float(Game.CFG.race.room) + 12.0
func bring() -> void: at_miles = run.prog
func put_off(mile: float) -> void: at_miles = mile

func busy() -> bool:
    return state in ["offer", "countdown", "racing"]

# What pushing the wheel all the way forward adds to your car (Run.floored, all of it). In a race the roadster always has it, on top of its own pace.
func _floored() -> float: return Game.top_speed() * (Game.flat_out() - 1.0)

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
    var l := UI.label("STREET RACE · %s" % UI.money(stake), 19, UI.WARN, "heavy")
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    v.add_child(l)
    var row := UI.hbox(8)
    v.add_child(row)
    var yes := UI.button("Race", true, 20)
    yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    yes.custom_minimum_size = Vector2(0, 54)
    yes.pressed.connect(accept)
    row.add_child(yes)
    var no := UI.button("No", false, 18)
    no.custom_minimum_size = Vector2(110, 54)
    no.pressed.connect(decline)
    row.add_child(no)
    run.hud.event_slot.add_child(banner)

func _finish_line() -> void:
    var c: Dictionary = Game.CFG.race
    finish = Node3D.new()
    finish_z = -float(Game.CFG.world_speed) * (Game.top_speed() + _floored()) * float(c.seconds)
    for i in range(4):      # not in the same spot as a sign that hangs over the road
        var mile: float = run.prog - finish_z / run.signs.metres_per_mile
        if not run.signs.queue.any(func(q): return not String(q.kind) in ["shield", "marker", "speed"] and absf(float(q.at) - mile) * run.signs.metres_per_mile < 30.0): break
        finish_z += 35.0
    finish.position = Vector3(0, 0, finish_z)
    add_child(finish)
    run.bend.hold(finish)
    finish.add_child(RoadProp.make("finish"))

# How much faster than usual the car goes, behind the roadster or just out from behind it.
func pull() -> float: return 1.0 + draft * float(Game.CFG.race.draft.power) * Game.top_speed() / (Game.top_speed() + run.floored()) if state == "racing" else 1.0      # (the same metres a second however far the wheel is pushed)

# The roadster's own driving: how fast, when the nitrous, and where across the road.
func _drive(dt: float) -> void:
    var c: Dictionary = Game.CFG.race
    var top := Game.top_speed()
    var pace := top * float(c.rival_pace) * (1.0 + float(c.rival_surge) * sin(surge_phase + t * 0.9))
    if rz < -float(c.wait[0]): pace -= top * float(c.wait[1])
    if rz > float(c.chase[0]): pace += top * float(c.chase[1])
    if run.mode == "gun": pace *= float(c.gunner)
    if nos_at > 0.0 and t >= nos_at:
        nos_at = 0.0
        nos_t = float(c.nitrous.secs)
        Sfx.play("boost", 0.03, 0.0, 1.1, Vector3(rx, 0.8, rz))
        run._say("ROADSTER ON NITROUS", 1.4)
    if nos_t > 0.0:
        nos_t -= dt
        pace += top * float(c.nitrous.power)
        for side in [-0.35, 0.35]: run.shots.puff(run.bend.point(Vector3(rx + side, 0.42, rz + 2.0)), Vector3(0, 0.2, 5.0), 0.3, 0.5, 0.14, Color(0.45, 0.7, 1.0, 0.95), false, true)
    worn = move_toward(minf(worn, float(c.worst)), 0.0, float(c.recover) * dt)
    if absf(rx) > run.ROAD_HALF - 1.3:      # pushed onto the edge of the road: it loses ground until it is back on
        pace *= 1.0 - float(c.edge)
        if absf(run.car_x - rx) > run.size.wide + 1.2 or absf(rz) > run.size.solid + 1.8: rx = move_toward(rx, 0.0, float(c.cover.speed) * dt)
    rv = move_toward(rv, pace + _floored() - top * worn, float(c.rival_accel) * dt * (2.0 if nos_t > 0.0 else 1.0))
    # ----- its slipstream
    var D: Dictionary = c.draft
    drafting = rz < -float(D.near) and rz > -float(D.far) and absf(run.car_x - rx) < float(D.wide)
    draft = move_toward(draft, 1.0 if drafting else 0.0, dt / float(D.build if drafting else D.fade))
    if draft > 0.5:      # the air comes past in streaks
        if randf() < dt * 30.0: run.shots.puff(Vector3(run.car_x + [-run.size.wide - 0.05, run.size.wide + 0.05].pick_random(), randf_range(0.5, 1.3), 0.2 - run.size.solid), Vector3.ZERO, 0.1, 0.5, 0.3, Color(1, 1, 1, 0.35 * draft))
    # ----- you swing out to pass: it moves over in front of you, but not for ever, and slower than you can go round it
    var V: Dictionary = c.cover
    if covering:
        cover_t -= dt
        if cover_t < float(V.secs): rx = move_toward(rx, clampf(run.car_x, -run.ROAD_HALF + 1.2, run.ROAD_HALF - 1.2), float(V.speed) * dt)
        if cover_t <= 0.0 or rz > -4.8: covering = false
    elif draft > 0.5 and not drafting and covers < int(V.times) and rz < -5.0 and rz > -13.0 and absf(run.car_x - rx) > 1.5:
        covers += 1
        covering = true
        cover_t = float(V.secs) + float(V.after)

func tick(dt: float, v: float) -> void:
    var c: Dictionary = Game.CFG.race
    match state:
        "idle":
            if at_miles >= 0.0 and run.over == "" and run.prog >= at_miles and not run.roadblock.active() and not run.raiders.busy() and not run.packs.busy() and not run.hazards.in_way() and run.exits.road_left() > run.mi_per_sec * needs():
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
                rv = run.speed
                worn = 0.0
                draft = 0.0
                covers = 0
                covering = false
                slack = 0.0
                nos_t = 0.0
                nos_at = float(c.seconds) * randf_range(float(c.nitrous.at[0]), float(c.nitrous.at[1]))
                _finish_line()
                Sfx.play("beep", 0.0, 0.0, 1.5)
                run._say("GO!", 1.5)
        "racing":
            t += dt
            _drive(dt)
            slack = 0.0 if run.pushing() > 0.5 or run.brake > 0.0 else slack + dt      # cruising never wins it: say so, now and then
            if slack > float(c.nudge[0]):
                slack = -float(c.nudge[1])
                run._say("FLOOR IT · WHEEL FORWARD", 2.2)
            rz += (run.speed - rv) * float(Game.CFG.world_speed) * dt
            if rz > -run.size.solid - 2.0 and rz < -run.size.solid - 0.8 and absf(run.car_x - rx) < run.size.wide + 0.3:      # nose to tail: you push it along instead of driving into it
                rz = -run.size.solid - 2.0
                run.speed = minf(run.speed, rv)
            finish.position.z += v * dt
            finish_z = finish.position.z
            run.hud.race.text = "%d m TO GO · %s%s" % [int(maxf(0.0, -finish_z)), "SIDE BY SIDE" if absf(rz) < 1.5 else "%d m %s" % [roundi(absf(rz)), "AHEAD" if rz > 0.0 else "BEHIND"], "\nSLIPSTREAM" if drafting else ""]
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
                    run._kill(z, false, "ram", z.x - rx)
                    worn += float(c.zombie) * (2.0 if z.big else 1.0)

func _void() -> void:
    state = "leaving"
    result = "void"
    run.hud.race.text = ""
    run.events.append("Street race called off at the depot: bet returned")

# The roadster is solid: lean on it and you both rub, it gives way a little, nobody drives through anybody.
func _rub(dt: float) -> void:
    rub_t -= dt
    var dx: float = run.car_x - rx
    var apart: float = run.size.wide + 0.95      # (half of it, half of the car)
    if absf(rz) > run.size.solid + 1.7 or absf(dx) >= apart:
        return
    var away := 1.0 if dx >= 0.0 else -1.0
    rx = clampf(rx - away * 3.0 * dt, -run.ROAD_HALF + 1.0, run.ROAD_HALF - 1.0)
    run.car_x = rx + away * apart
    if (run.car_tx - rx) * away < apart: run.car_tx = run.car_x
    if state == "racing": worn += float(Game.CFG.race.lean) * dt
    if rub_t <= 0.0 and run.over == "":
        rub_t = 0.8
        run._hurt(float(Game.CFG.race.rub), "shove", -away)
        Sfx.play("ram_metal", 0.08, 0.0, 1.15)
        Fx.sparks(run, run.bend.point(Vector3((run.car_x + rx) / 2.0, 0.6, clampf(rz, -2.0, 2.0))), run.road_v(), 18)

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
        run._say("YOU LOST · -%s" % UI.money(stake), 3.0)
