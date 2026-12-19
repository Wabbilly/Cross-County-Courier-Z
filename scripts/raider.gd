class_name Raider
extends RefCounted
# One raider vehicle on the road: where it is, how fast it goes, what it is doing (st), and the people on it. The kinds build on this:
# raider_bike.gd, raider_technical.gd, raider_rammer.gd. RunRaiders owns the list of them.
# Places are the run's: x across the road, z along it, the car at z = 0 and things ahead at negative z. side = -1 driver side, 1 gun side.

const HALF_CAR := RunRaiders.HALF_CAR

var ev: RunRaiders
var run: Node
var kind := ""
var c: Dictionary              # its numbers: CFG.raiders.kinds[kind]
var rig: EnemyRig              # its model (null if the file is missing: then it is a plain box)
var node: Node3D
var tg := {}                   # its entry in run.zs
var hp_max := 1.0
var bounty := 0.0
var x := 0.0
var z := 300.0
var vx := 0.0                  # sideways speed
var own := 0.0                 # how fast it drives, m/s over the road
var side := 1.0
var st := "arrive"
var t := 0.0                   # seconds since it turned up
var next := 0.0
var gone := false              # off the list: wrecked or left
var swipe_t := 0.0

func begin(owner: RunRaiders, k: String, opts: Dictionary) -> void:
    ev = owner
    run = owner.run
    kind = k
    c = owner.C.kinds[k]
    rig = EnemyRig.make(k)
    node = rig
    if rig == null:
        node = Node3D.new()
        run._box(node, Vector3(float(c.r) * 1.4, 1.4, float(c.r) * 3.0), Vector3(0, 0.8, 0), Color("6b5a3a"))
    owner.add_child(node)
    run.bend.hold(node)
    var mile: float = run.prog
    hp_max = float(c.hp) * owner._tier(owner.C.tier.tough, mile) * lerpf(1.0, float(c.get("with_car", 1.0)), Game.upgrade_share())
    bounty = roundf(float(c.bounty) * owner._tier(owner.C.tier.bounty, mile) / 5.0) * 5.0
    tg = {"veh": true, "car": self, "kind": k, "big": bool(c.get("big", true)), "hp": hp_max * owner.test_hp * float(opts.get("hp", 1.0)), "st": "veh", "x": 0.0, "z": 300.0, "r": float(c.r), "node": node, "from": "V"}
    run.zs.append(tg)
    x = run.car_x
    own = run.road_v()
    start(opts)
    if opts.has("x"): x = float(opts.x)
    if opts.has("z"): z = float(opts.z)
    if not opts.get("quiet", false): Sfx.play(String(c.arrives), 0.03)
    node.position = Vector3(x, 0.0, z)

# ---------- what each kind fills in
func start(_opts: Dictionary) -> void: pass
func tick(_dt: float, _v: float) -> void: pass
func camera() -> Vector2: return Vector2.ZERO
func bracing() -> bool: return false
func danger_lanes() -> Array: return []
func ai_brakes() -> bool: return false
func about_to_hit() -> bool: return bracing()      # (its badge in the bumper and driver's views blinks)
func title() -> String: return String(c.name)

# ---------- every frame, after tick
func settle(_dt: float, v: float) -> void:
    tg.x = x
    tg.z = z
    node.position = Vector3(x, 0.0, z)
    if rig and rig.state == "ok" and float(tg.hp) <= hp_max * float(ev.C.damaged_at):
        rig.set_state("damaged", run, v)
        Sfx.play("panel_tear", 0.1, 0.3, 1.1, Vector3(x, 1.0, z))

# Moves it sideways toward a spot; it picks up and loses sideways speed instead of jumping to it.
func steer_to(want_x: float, speed: float, dt: float, pull := 30.0) -> void:
    var to_go := want_x - x
    vx = move_toward(vx, signf(to_go) * minf(speed, absf(to_go) * 5.0), pull * dt)
    x += vx * dt

# Drives it toward a place along the road. It has weight: it can only speed up and brake so hard, and only go so fast, so a car that
# brakes hard is overshot and one that boosts is lost. close and fall = how fast it gains on the car and drops back, m/s.
func drive_to(want_z: float, close: float, fall: float, top: float, dt: float, v: float) -> void:
    var want := clampf(v - clampf((want_z - z) * float(c.eager), -close, fall), 0.0, top)
    own = move_toward(own, want, float(c.accel if want > own else c.brakes) * dt)
    z += (v - own) * dt

# Flat out, without a run up to speed: the car's engine lifts it some of the way too.
func top_speed() -> float:
    return float(Game.CFG.world_speed) * (float(c.top) + (Game.top_speed() - 1.0) * float(c.top_share))

func back_of_car() -> float:
    return RunTrailer.Z1 if run.trailer else HALF_CAR

# Damage to the vehicle itself, whatever did it.
func hurt_self(amount: float) -> void:
    tg.hp = float(tg.hp) - amount
    if float(tg.hp) <= 0.0 and not gone: run._kill(tg)

# ---------- how it ends
# It is done with the car without being wrecked. why "" = the run is over, say nothing.
func leave(why: String, say := true) -> void:
    tg.st = "dead"
    gone = true
    if why != "":
        run.events.append(why)
        if say: run._say(why.to_upper(), 2.2)
    ev.husk(node, own, float(Game.CFG.world_speed) * 0.45, 6.0, 0.0, 12.0)
    node.visible = true

func pay(why: String, shout: String, money: float) -> void:
    Game.state.cash = float(Game.state.cash) + money
    run.events.append("%s: +%s" % [why, UI.money(money)])
    run._say("%s · +%s" % [shout, UI.money(money)], 2.6)

func wreck() -> void:
    tg.st = "dead"
    gone = true
    ev.wrecked += 1
    Game.state.stats["raiders"] = int(Game.state.stats.get("raiders", 0)) + 1
    pay("Wrecked a %s" % title().to_lower(), "%s WRECKED" % title().to_upper(), bounty)
    Sfx.play(String(c.wreck.sound), 0.05, 0.0, 1.0, Vector3(x, 1.0, z))
    if rig: rig.set_state("wrecked", run, run.road_v())
    var away: float = -1.0 if x < run.car_x else 1.0
    var w: Dictionary = c.wreck
    ev.husk(node, own, 0.0, float(w.brake), away * float(w.aside), 14.0)
