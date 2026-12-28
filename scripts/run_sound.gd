class_name RunSound
extends Node
# What a run sounds like from one moment to the next: the car's engine with its gears, nitrous, wind, tires, the engines of whatever is
# near, the place you drive through, and the cabin when you look out from inside it. It only reads the run and calls Sfx.loop();
# single sounds (a shot, a crash) are played where they happen. Numbers: Game.SOUND and Game.SOUND_MIX.

var run: Node3D
var M: Dictionary = Game.SOUND_MIX
var tier := 1
var gear := 0
var shift_t := 0.0
var last_speed := 0.5
var pull := 0.5            # 0 = foot off, 1 = flat out
var wobble := FastNoiseLite.new()
var clock := 0.0
var last_z := {}           # vehicle key -> where it was, for the pitch of something passing
var last_over := ""
var gun_out := false
var place := ""
var quiet := false

func _ready() -> void:
    run = get_parent()
    tier = Game.fitted("engine") + 1
    wobble.seed = 7
    wobble.frequency = 0.35
    Sfx.play("depart")

func _exit_tree() -> void:
    Sfx.stop_loops()
    Sfx.cabin(0.0)

func _process(dt: float) -> void:
    if quiet or dt <= 0.0: return
    if run.over != last_over:
        last_over = run.over
        if last_over == "arrive": Sfx.play("arrive")
    if run.hud.has("done"):      # the summary is up: the road is over
        quiet = true
        Sfx.stop_loops()
        Sfx.cabin(0.0)
        return
    clock += dt
    _engine(dt)
    _road()
    _others(dt)
    _place()
    _cabin()
    if run.gun_yaw:
        var out: bool = absf(run.gun_yaw.rotation.y) > 0.5
        if out != gun_out:
            gun_out = out
            Sfx.play("gun_deploy", 0.04, 0.3, 1.0 if out else 0.9)

func _engine(dt: float) -> void:
    var E: Dictionary = M.engine
    var share: float = run.speed / maxf(0.1, Game.top_speed())
    var gain: float = (run.speed - last_speed) / dt
    last_speed = run.speed
    var running: bool = run.over in ["", "arrive"]
    var hill: float = (run.bend.at(-24.0).y - run.bend.at(-2.0).y) / 22.0      # how steep the road is under the nose
    var foot := wobble.get_noise_1d(500.0 + clock * 0.4) * 0.25      # nobody holds a pedal perfectly still
    var want := clampf(float(E.cruise) + float(E.push) * run.throttle + foot + gain * float(E.pull_gain) + hill * float(E.climb), 0.0, 1.0) if running else 0.0
    if run.boost_t > 0.0 and running: want = 1.0
    pull = lerpf(pull, want, minf(1.0, dt * 6.0))
    var G: Array = E.gears
    var g := gear
    while g < G.size() - 1 and share > float(G[g + 1]) + 0.02: g += 1
    while g > 0 and share < float(G[g]) - 0.04: g -= 1
    if g != gear:
        if g > gear: Sfx.play("gear", 0.05, 0.2)
        gear = g
        shift_t = float(E.shift)
    shift_t -= dt
    var from := float(G[gear])
    var span := float(G[gear + 1]) - from if gear < G.size() - 1 else float(E.top_span)
    var low := float(E.low) if gear > 0 else 0.0
    var revs := clampf(low + (1.0 - low) * (share - from) / span, 0.0, 1.25)      # 0 = ticking over, 1 = time to change up
    revs *= 1.0 + wobble.get_noise_1d(clock) * float(E.wander) + hill * float(E.climb_revs)
    var p := pull * (0.25 if shift_t > 0.0 else 1.0)
    var up := smoothstep(0.12, 0.42, revs)      # from the idle recording to the driving ones
    var name := "engine_t%d" % tier
    var dead: bool = run.over == "gas" or (run.over == "wreck" and run.speed < 0.15)
    var deep: float = run.rig.car.engine.pitch      # (a small truck does not sound like the muscle car)
    var pitch := lerpf(float(E.pitch[0]), float(E.pitch[1]), revs) * deep
    Sfx.loop("engine_idle", name + "_idle", 0.0 if dead else 1.0 - up, lerpf(float(E.idle_pitch[0]), float(E.idle_pitch[1]), revs) * deep)
    Sfx.loop("engine", name, 0.0 if dead else up * lerpf(0.0, 1.0, sqrt(p)), pitch)
    Sfx.loop("engine_off", name + "_off", 0.0 if dead else up * sqrt(1.0 - p), pitch)
    if tier == 4: Sfx.loop("blower", "blower", 0.0 if dead else up * (0.35 + 0.65 * p), lerpf(float(E.blower_pitch[0]), float(E.blower_pitch[1]), revs))
    if run.boost_t > 0.0 and running: Sfx.loop("boost_burn", "boost_burn")
    else: Sfx.stop("boost_burn")

func _road() -> void:
    var v: float = run.road_v()
    var fast: float = clampf(v / float(Game.CFG.world_speed), 0.0, 1.6)
    var windy := maxf(0.0, fast - float(M.wind_from)) / (1.0 - float(M.wind_from))
    Sfx.loop("wind", "wind", minf(1.5, windy * windy), 0.85 + 0.2 * fast)
    var off: bool = run.exits.on_shoulder()
    Sfx.loop("gravel", "gravel", clampf(fast, 0.0, 1.0) if off else 0.0, 0.75 + 0.3 * fast)
    var hard: float = run.thrown / float(Game.CFG.swerve_speed) - float(M.skid_from)
    var braking: float = maxf(run.brake, run._keys().y) if run.mode == "drive" and run.over == "" else 0.0
    var slide := 0.0
    if not off and v > 8.0:
        if hard > 0.0: slide = clampf(0.45 + hard, 0.0, 1.0)
        if braking > 0.7 and run.speed > Game.top_speed() * 0.55: slide = maxf(slide, 0.8)
    Sfx.loop("skid", "skid", slide, 0.94 + 0.12 * clampf(hard, 0.0, 1.0))

# Raiders and the rival: each engine sits where its vehicle is. A vehicle in the run's target list needs a "kind" to have one.
func _others(dt: float) -> void:
    var here := {}
    for z in run.zs:
        if not z.has("veh") or z.st == "dead" or not z.has("node") or not is_instance_valid(z.node): continue
        var id: String = M.kinds.get(String(z.get("kind", "")), "")
        if id == "": continue
        _vehicle("veh%d" % z.node.get_instance_id(), id, Vector3(float(z.x), 0.8, float(z.z)), dt, here, 1.0)
    var race: Node = run.race
    if race and race.rival: _vehicle("rival", "engine_t2", Vector3(race.rx, 0.8, race.rz), dt, here, 1.22)
    for key in last_z.keys():
        if not here.has(key):
            Sfx.stop(key)
            last_z.erase(key)

func _vehicle(key: String, id: String, at: Vector3, dt: float, here: Dictionary, pitch: float) -> void:
    here[key] = true
    var coming: float = (absf(float(last_z.get(key, at.z))) - absf(at.z)) / dt      # metres a second toward the car
    last_z[key] = at.z
    var own := 1.0 + wobble.get_noise_2d(clock, float(key.hash() % 997)) * 0.16      # each has its own foot on the pedal, so a pack is not one note
    Sfx.loop(key, id, 1.0, pitch * own * (1.0 + clampf(coming, -60.0, 60.0) * float(M.doppler)), at)

func _place() -> void:
    var id: String = "amb_rain" if run.scenery.weather.amount("rain") > 0.2 else String(M.places.get(run.scenery.look_now(), ""))
    if id == place: return
    if place != "": Sfx.stop("place_" + place)
    place = id
    if id != "": Sfx.loop("place_" + id, id)

# A camera (Game.cams()) that looks out from inside the car carries "cabin": 0..1.
func _cabin() -> void:
    if run.view > 0.5: Sfx.cabin(float(M.cabin.gunner))
    else: Sfx.cabin(float(Game.cams()[run.cam_view].get("cabin", 0.0)))
