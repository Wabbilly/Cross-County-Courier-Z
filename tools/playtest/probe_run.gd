extends "res://scripts/run.gd"
# The real run with a notebook: it plays exactly like scripts/run.gd and writes down what hurt the car, what each zombie
# ended up doing and what happened to the cargo. Used by balance.gd and film.gd, never by the game.

var log_hurt := {}          # cause -> health lost
var log_out := {}           # "F small ram" and so on -> how many zombies ended that way
var log_cargo := 0.0        # condition lost by everything on board
var secs := 0.0
var swerve_secs := 0.0
var fired := 0
var hits := 0
var come := {"small": 0, "big": 0, "gas": 0, "ammo": 0, "paint": 0}      # how many of each this run has had
var tape: Array = []        # tracers, hits and messages since recorder.gd last looked
var why := ""               # set while a hit is being dealt, so _hurt knows who did it

func _note(d: Dictionary, k: String, n := 1.0) -> void:
    d[k] = float(d.get(k, 0.0)) + n

class Watch extends Node:      # looks at the run once a frame, after it has moved
    var run
    func _process(dt: float) -> void: run.watch(dt)

func _ready() -> void:
    super()
    var w := Watch.new()
    w.run = self
    w.process_priority = 10
    add_child(w)

func watch(dt: float) -> void:
    if over != "": return
    secs += dt
    for it in pickups.items:
        if it.kind != "" and not it.has("noted"):
            it.noted = true
            come[it.kind] += 1
    if absf(car_vx) > float(Game.CFG.swerve_speed): swerve_secs += dt
    for z in zs:
        if not z.has("veh") and z.st in ["grab", "grabT"] and not z.has("noted"):
            z.noted = true
            _note(log_out, "%s %s %s" % [z.from, "big" if z.big else "small", z.st])

func _spawn(big: bool, from: String, at_x := 0.0, at_z := 0.0) -> void:
    super(big, from, at_x, at_z)
    if from != "W": come["big" if big else "small"] += 1
    _note(log_out, "%s %s spawned" % ["W" if from == "W" else from, "big" if big else "small"])

func _tracer(a: Vector3, b: Vector3, color: Color, seen := false, wide := 1.0) -> void:
    tape.append(["shot", int(a.z * -1000.0), int(a.y * 1000.0), int(a.x * 1000.0), int(b.z * -1000.0), int(b.y * 1000.0), int(b.x * 1000.0)])
    super(a, b, color, seen, wide)

func _say(text: String, secs := 2.0) -> void:
    tape.append(["say", text, snappedf(secs, 0.1)])
    super(text, secs)

func _hurt(amount: float, source: String, side: float) -> void:
    tape.append(["hurt", snappedf(amount, 0.1), source, int(side)])
    if over == "":
        var k := source
        if source.begins_with("side_"): k = "bike bat" if amount > 1.0 else "hanging on"
        _note(log_hurt, k, amount)
        if source in ["ram", "ram_big"] and (not raiders.busy() or raiders.first().kind != "rammer"): _note(log_out, "%s" % source)
    super(amount, source, side)

func _hurt_cargo(f: float, p: float) -> void:
    var a := _cargo_sum()
    super(f, p)
    log_cargo += a - _cargo_sum()

func _cargo_sum() -> float:
    var s := 0.0
    for j in Game.state.cargo: s += maxf(0.0, float(j.cond))
    return s

func _mg_shot() -> void:
    fired += 1
    super()

func _damage(z: Dictionary, dmg: float) -> void:
    hits += 1
    super(z, dmg)
