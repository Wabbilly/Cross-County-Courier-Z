extends "res://tools/playtest/newplayer.gd"
# Looks for what cannot be, while somebody plays: careers like newplayer.gd (the same switches), with everything a run and the game know looked at in every picture: numbers that are none or
# below zero, a car that goes backwards or off the land, loads in the same spot, boards without a job, a camera under the ground, runs that never end, runs that stay in memory, errors.
#   XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 30 --path . res://tools/playtest/hunt.tscn -- --who=rough --career=30 --seed=1 --home=SEA --parts=24 --gates=open
# --home=SEA  where the career begins. --bad=broke|wreck|dry  a save in that state at the start of every third run. --drive=pickup  another car.
# Every finding is one line, HUNT FOUND, with where it was. "HUNT OK" at the end if there was none. tools/playtest/monkey.gd presses the buttons as well.

class Ear extends Logger:
    var heard := []
    func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, traces: Array) -> void:
        if type == ERROR_TYPE_WARNING: return
        var from := ""
        for tr in traces: if tr.get_frame_count() > 0: from += " < ".join(range(mini(4, tr.get_frame_count())).map(func(i): return "%s:%d" % [tr.get_frame_file(i).get_file(), tr.get_frame_line(i)]))
        heard.append("%s:%d %s %s [%s]" % [file.get_file(), line, code, rationale, from])

const NAME := "HUNT"
var ear := Ear.new()
var found := {}               # finding -> how often
var was_prog := 0.0
var was_ramp := ""
var was_run: Node
var been := {}                # region -> runs that ended there
var nodes := []               # nodes in the tree after each run
var memory := []              # and MB of memory. What a drive reads for the first time stays, so it settles after about ten (30 runs all over the country: 250, 261, 265)
var count := 0

func _go() -> void:
    OS.add_logger(ear)
    if arg.has("home"): Game.start_town = arg.home
    await super()

func _tag() -> String: return "HUNT"
func _where_now() -> String:
    var run = was_run
    if not is_instance_valid(run): return "at %s" % Game.state.at
    return "%s to %s, mile %.1f of %.0f, %s, %s, seed %s run %d" % [run.run.from if run.run.has("from") else Game.state.at, run.run.to, run.prog, run.miles, Game.cams()[run.cam_view].name if run.mode == "drive" else run.mode, run.over if run.over != "" else "%d zombies %d raiders" % [run.zs.size(), run.raiders.cars.size()], arg.seed, count]

func _find(what: String, more := "") -> void:
    found[what] = int(found.get(what, 0)) + 1
    if found[what] == 1 and found.size() < 80: print("%s FOUND %s\n      %s%s" % [_tag(), what, _where_now(), more])

func _heard() -> void:
    for h in ear.heard: _find("engine: " + h)
    ear.heard.clear()

func _bot(run) -> void:
    if run != was_run:
        was_run = run
        was_prog = run.prog
        count += 1
    super(run)
    _road_numbers(run)
    _heard()

func _one(n: int, sd: int) -> void:
    await super(n, sd)
    print("%s career done: %d runs, by region %s" % [_tag(), count, been])

func _fine(v: Variant) -> bool:
    if v is float: return is_finite(v)
    if v is Vector3 or v is Vector2 or v is Transform3D: return v.is_finite()
    return true

func _road_numbers(run: Node) -> void:
    for k in ["car_x", "speed", "prog", "car_tx", "car_vx", "push", "throttle", "aim"]:
        var v: Variant = run.get(k)
        if v != null and not _fine(v): _find("run.%s is %s" % [k, v])
    if run.prog < was_prog - 0.02: _find("the car goes backwards", ", from mile %.3f to %.3f (%s)" % [was_prog, run.prog, run.ramp_drive.doing])
    if run.prog > was_prog + 3.0 and was_ramp == "" and run.ramp_drive.doing == "" and was_prog > 0.0: _find("the car jumps ahead", ", from mile %.3f to %.3f" % [was_prog, run.prog])
    was_prog = run.prog
    was_ramp = run.ramp_drive.doing
    if run.prog > run.miles + 1.0: _find("the car is past the end of the trip")
    if absf(run.car_x) > 14.0 and run.ramp_drive.doing == "": _find("the car is far off the road", ", %.1f m" % run.car_x)
    if run.speed < -0.01 or run.speed > Game.top_speed() * Game.flat_out() * 1.7 + 5.0: _find("the car's speed cannot be", ", %.1f with a top speed of %.1f" % [run.speed, Game.top_speed()])
    if run.zs.size() > 128: _find("too many zombies at once", ", %d" % run.zs.size())
    for z in run.zs:
        if not is_finite(z.x) or not is_finite(z.z): _find("a zombie is nowhere", ", %s" % z.st)
        elif z.z < -900.0 or z.z > 400.0: _find("a zombie is left far off", ", %s at %.0f" % [z.st, z.z])
    if run.raiders.cars.size() > 8: _find("too many raiders at once", ", %d" % run.raiders.cars.size())
    for r in run.raiders.cars:
        if is_instance_valid(r) and (not is_finite(float(r.x)) or not is_finite(float(r.z))): _find("a raider is nowhere", ", %s" % r.kind)
    if run.cam:
        var at: Vector3 = run.cam.global_position
        if not run.cam.global_transform.is_finite(): _find("the camera is nowhere")
        elif at.y < -0.4 + run.bend.at(minf(at.z, 0.0)).y and run.ramp_drive.doing == "" and run.over == "": _find("the camera is under the road", ", %.2f" % at.y)
    _numbers()

func _numbers() -> void:
    var s: Dictionary = Game.state
    for k in ["cash", "health", "gas", "ammo", "day", "rockets"]:
        if not is_finite(float(s[k])): _find("%s is %s" % [k, s[k]])
        elif float(s[k]) < -0.001 and k != "cash" and k != "health": _find("%s is below zero" % k, ", %.2f" % float(s[k]))
    if float(s.health) > Game.max_health() + 0.01: _find("more health than the car has", ", %.1f of %.1f" % [s.health, Game.max_health()])
    if float(s.gas) > Game.tank_gal() + 0.01: _find("more gas than the tank holds", ", %.2f of %.2f" % [s.gas, Game.tank_gal()])
    if float(s.ammo) > Game.ammo_max() + 0.01: _find("more rounds than fit", ", %.0f of %.0f" % [s.ammo, Game.ammo_max()])
    var spots := {}
    for j in s.cargo:
        if spots.has(j.slot): _find("two loads in one spot", ", %s" % j.slot)
        spots[j.slot] = true
        if not is_finite(float(j.pay)) or float(j.pay) < 0.0: _find("a load's pay cannot be", ", %s" % j.pay)
        if not is_finite(float(j.cond)) or float(j.cond) > 100.001: _find("a load's condition cannot be", ", %s" % j.cond)

func _depot() -> void:      # parked: what the board says
    var s: Dictionary = Game.state
    if s.board.is_empty(): _find("no job on the board", ", %s" % s.at)
    for j in s.board:
        if j.dest == s.at: _find("a job from a town to itself", ", %s" % s.at)
        if not (float(j.pay) > 0.0 and float(j.miles) > 0.0): _find("a job pays nothing", ", %s for %s miles" % [j.pay, j.miles])
        if not Game.towns.has(j.dest) or not Game.towns[j.dest].depot: _find("a job to no depot", ", %s" % j.dest)
    for j in s.cargo: if j.dest == s.at: _find("a load is still on board in the town it was for", ", %s" % s.at)
    if not Game.towns.has(s.at) or not Game.towns[s.at].depot: _find("parked where there is no depot", ", %s" % s.at)
    if float(s.health) < 1.0: _find("parked with a dead car", ", %.1f" % float(s.health))
    if not is_finite(float(s.cash)): _find("cash is %s" % s.cash)

func _choose() -> Array:      # (before every run)
    _depot()
    var here := String(Game.regions.of_town(Game.state.at).id)
    been[here] = int(been.get(here, 0)) + 1
    nodes.append(get_tree().get_node_count())
    if nodes.size() > 6 and nodes[-1] > nodes[2] + 60: _find("the tree grows from run to run", ", %d nodes, it was %d" % [nodes[-1], nodes[2]])
    memory.append(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
    if memory.size() > 12 and memory[-1] > memory[10] + 25.0: _find("the memory grows from run to run", ", %d MB, it was %d" % [memory[-1], memory[10]])
    if arg.has("bad") and count % 3 == 0: _spoil(arg.bad)
    var out: Array = super()
    if Game.state.cargo.is_empty() and Game.drops().is_empty(): _find("nothing to load at all", ", %s" % Game.state.at)
    return out

func _spoil(how: String) -> void:
    var s: Dictionary = Game.state
    match how:
        "broke": s.merge({"cash": 0.0, "health": 3.0, "ammo": 0.0, "gas": 0.3, "rockets": 0}, true)
        "wreck":
            Game.wreck_damage()
            for z in Game.car().zones: s.dmg[z] = 1.0
            for k in Game.car().panes: s.glass[k] = 1.0
            s.merge({"health": 2.0, "cash": 40.0}, true)
        "dry": s.merge({"ammo": 0.0, "gas": 0.5}, true)

func _notification(what: int) -> void:
    if what != NOTIFICATION_EXIT_TREE: return
    _heard()
    print("%s OK, %d runs" % [_tag(), count] if found.is_empty() else "%s %d findings: %s" % [_tag(), found.size(), found])
