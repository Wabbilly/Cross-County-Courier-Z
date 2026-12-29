extends "res://scripts/run.gd"
# The picture behind the title (Billy, Dec 24): your car at its best, coming down the road at you in slow motion, the dead behind it. It wears the
# best part you own in every slot, whole and in your paint, whatever is fitted or broken right now. The road is the real one out of the depot where
# the car stands, late in the day. It is the real run with nothing on the road and nobody at the wheel: no zombies of its own, no events, no HUD, no
# sound, and nothing of it touches the save. Numbers: CFG.title.

var T: Dictionary = Game.CFG.title
var on: Dictionary = Game.car().title      # and what of it goes by the car (scripts/cars)
var clock := 0.0
var from := 0.0                # the mile the picture starts at
var pace := 1.0                # how fast it goes: 0 as long as it stands still for scripts/draw_ahead.gd, then up to 1 (CFG.title.starts)
var shown := 0                 # pictures so far
var dust: Array = []

func _ready() -> void:
    calm = true
    var was: Dictionary = Game.pending_run
    Game.pending_run = road_out()
    super()
    Game.pending_run = was
    Store.in_run = false      # (an ad or a pause has nothing to do with this)
    for c in get_children():
        if c is RunSound: c.queue_free()
    Sfx.stop_loops()
    hud_ctl.get_parent().visible = false
    hud_ctl.set_process(false)
    hud_ctl.set_process_input(false)
    hud.hints.set_process(false)
    raiders.plan.clear()
    race.at_miles = -1.0
    roadblock.at_miles = -1.0
    packs.at_miles = -1.0
    for kind in pickups.timers: pickups.timers[kind] = 1e9
    from = miles * float(T.start)
    prog = from
    scenery.hour = T.hour
    scenery.hour_tone = Color(String(scenery.hour.tone))
    scenery.weather.has = {}      # a clear evening, so that the name can be read
    for part in [scenery, signs, ramps, depots, exits]: part.jump()
    bend.flat = true      # the road runs straight away behind the car
    rig.whole = Game.car().zones.keys()
    rig.apply(best())
    rig.nose_out = int(rig.look.headgun) > 0
    if int(rig.look.get("nose", 0)) == 1 and on.has("pop"):      # headlights that pop up: they are on, so they are up, and shine from there
        on = on.merged(on.pop, true)
        for id in ["Headlamp_L", "Headlamp_R"]: rig.open_part(id, true)
    crowd.rng.seed = int(T.dead)      # the two reaching for it are plainly dead: green, both arms on
    crowd.mat.set_shader_parameter("looks", crowd._roll_looks())
    _dust()
    # light on its face: the sun is behind it. A lamp so far off that its light comes from one side, and not a second sun: with two of those the graphics chip needs another
    # version of every shader, and none of what the title had it make ready was any use to a run (P5, Dec 28). With CFG.warm.draw.on = false it is a sun, as until then.
    var from := Vector3(T.lamp.from[0], T.lamp.from[1], T.lamp.from[2])
    var l: Light3D = OmniLight3D.new() if Game.CFG.warm.draw.on else DirectionalLight3D.new()
    l.light_cull_mask = CarRig.ON_CAR
    l.light_color = Color(String(T.lamp.color))
    l.light_energy = float(T.lamp.energy)
    add_child(l)
    if l is OmniLight3D:
        l.omni_range = 9000.0
        l.omni_attenuation = 0.0      # as strong at any distance
        l.position = from.normalized() * 900.0
    else: l.look_at_from_position(from, Vector3.ZERO)
    for x in on.heads:      # the headlights, on
        for k in [[0.36, Color(1.0, 0.93, 0.75, 0.7)], [1.3, Color(1.0, 0.72, 0.38, 0.13)]]:      # the lamp, and its glare
            var g := MeshInstance3D.new()
            g.mesh = QuadMesh.new()
            g.mesh.size = Vector2.ONE * k[0]
            var m := Fx.puff_material(true)
            m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
            m.vertex_color_use_as_albedo = false
            m.albedo_color = k[1]
            g.material_override = m
            g.position = Vector3(float(x), float(on.high), float(on.ahead))
            rig.add_child(g)
    speed = 0.0
    car_x = float(T.lane)
    car_tx = car_x
    takeover = _look

# The road to a neighbour depot, of a middling length, so there is open country on it.
static func road_out() -> Dictionary:
    var best := {}
    for id in Game.towns:
        if id == Game.state.at or not Game.towns[id].depot or Game.depot_miles(Game.state.at, id) == INF: continue
        var off := absf(Game.depot_miles(Game.state.at, id) - float(Game.CFG.title.miles))
        if best.is_empty() or off < best.off: best = {"off": off, "id": id}
    return Game.route(Game.state.at, best.id)

# The car as good as you can make it today: the best part you own in every slot.
static func best() -> Dictionary:
    var top := func(slot: String) -> int:
        var i: int = Game.CFG.slots[slot].parts.size() - 1
        while i > 0 and not Game.owns(slot, i): i -= 1
        return i
    var l: Dictionary = Game.look()
    for slot in ["front", "plate", "win", "roof", "headgun"] + Game.car().only: l[slot] = top.call(slot)
    for pair in [["engine", "engine"], ["gun", "gun"]]: l[pair[0]] = top.call(pair[1]) + 1
    l.fuel = top.call("tank")
    l.rim = top.call("wheels")
    l.gloves = top.call("gloves") > 0
    l.shades = top.call("shades") > 0
    l.load = {}
    return l

# Right after an install the phone takes a second or more to get the garage ready, in which every picture comes late. So the car stands still until that is through, and then gets going.
func _process(dt: float) -> void:
    shown += 1
    pace = 0.0 if DrawAhead.holds() else minf(1.0, pace + dt / float(T.starts))
    for p in dust: p.speed_scale = DUST * pace
    if shown > 5:      # (until then everything takes its place)
        if pace <= 0.0: return
        dt *= smoothstep(0.0, 1.0, pace)
    var gas: float = Game.state.gas
    clock += dt
    car_tx = car_x
    speed = 0.0
    var back := float(T.slow) / scenery.metres_per_mile      # slow motion: the road creeps away from you, under a car that comes at you
    prog -= back * dt
    if from - prog > float(T.room) / scenery.metres_per_mile: prog = from
    super(minf(dt, 0.05))
    Game.state.gas = gas
    hud.msg.clear()
    _hero(dt)
    _chasers()

func _hero(dt: float) -> void:
    rig.nose_seen = true      # (from behind the car, as in a run, the guns in its nose are not drawn)
    var H: Dictionary = T.hero
    rig.transform = Transform3D(Basis(Vector3.UP, PI + deg_to_rad(float(H.yaw))), Vector3(car_x, 0.0, 0.0))      # all four wheels on the road (Billy)
    rig.body.rotation.x += deg_to_rad(sin(clock * 1.7) * float(H.rock[0]))      # it rocks on its springs
    rig.body.position.y += sin(clock * 2.6) * float(H.rock[1])
    rig.crew.roll(float(H.wheels) * dt)
    if rig.part("Gun_Yaw"): rig.part("Gun_Yaw").rotation.y = -deg_to_rad(float(H.gun))
    if rig.part("Window_R_Long"): rig.part("Window_R_Long").position.y = -float(rig.car.crew.window_drop)

func _chasers() -> void:      # drawn straight into the crowd's own meshes; the run knows nothing of them
    var c: Dictionary = ZombieCrowd.kit.bodies[0].clips
    for i in range(T.chasers.size()):
        var q: Array = T.chasers[i]
        var b := int(q[3])
        var m: MultiMesh = crowd.mm[b][0 if float(q[1]) > -14.0 else 1]
        var clip: Dictionary = ZombieCrowd.kit.bodies[b].clips[q[2]]
        var at := fposmod(clock * float(T.chase_pace) + i * 0.37, 1.0) * int(clip.frames)
        var n := m.visible_instance_count if crowd.node_of[m].visible else 0
        m.set_instance_transform(n, Transform3D(Basis(Vector3.UP, float(q[4])), Vector3(car_x + float(q[0]), float(q[5]), float(q[1]))))
        m.set_instance_custom_data(n, Color(int(clip.start) + int(at), int(clip.start) + (int(at) + 1) % int(clip.frames), at - floorf(at), i * 2 + b))
        crowd._show(m, n + 1)

const DUST := 0.35
func _dust() -> void:      # what the wheels throw up
    for side in [-1.0, 1.0]:
        var p := Fx.cloud(self, Vector3(car_x + side * float(on.dust[0]), float(on.dust[1]), float(on.dust[2])), 1.5, 14)
        p.color_ramp = null
        p.color = Color(0.86, 0.62, 0.42, 0.22)
        p.speed_scale = DUST
        dust.append(p)

func _look(c: Camera3D, _k: float) -> void:
    var drift := sin(clock * float(T.drift)) * 0.22
    c.keep_aspect = Camera3D.KEEP_WIDTH      # as much of the car on an iPad as on a phone
    c.position = Vector3(car_x + float(on.eye[0]) + drift, float(on.eye[1]), float(on.eye[2]))
    c.look_at(Vector3(car_x + float(on.at[0]) + drift * 0.2, float(on.at[1]), float(on.at[2])))
    c.rotate_object_local(Vector3.FORWARD, deg_to_rad(float(T.roll)))
    c.fov = float(T.fov)
    c.near = 0.08
    c.cull_mask = CarRig.SEEN[""]

func _unhandled_input(_ev: InputEvent) -> void: pass
func _notification(_what: int) -> void: pass
func _pause() -> void: pass
func test_hook() -> void: pass
