extends "res://scripts/run.gd"
# The picture behind the title: your own car on the road out of the depot where it stands, low over the asphalt, late in the day. It is the real run
# with nothing on the road and nobody at the wheel: no zombies, no events, no HUD, no sound, and nothing of it touches the save.
# Numbers: CFG.title.

var T: Dictionary = Game.CFG.title
var clock := 0.0
var from := 0.0                # the mile the picture starts at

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
    for kind in pickups.timers: pickups.timers[kind] = 1e9
    from = miles * float(T.start)
    prog = from
    scenery.hour = T.hour
    scenery.hour_tone = Color(String(scenery.hour.tone))
    scenery.weather.has = {}      # a clear evening, so that the name can be read
    for part in [scenery, signs, ramps, depots, exits]: part.jump()
    speed = float(T.speed)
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

func _process(dt: float) -> void:
    var gas: float = Game.state.gas
    clock += dt
    car_tx = float(T.lane) + float(T.weave) * sin(clock * 0.35)
    if exits.road_left() < mi_per_sec * 6.0 or prog > miles * 0.9:      # before the next depot's exit: back to where the picture started
        prog = from
        for part in [scenery, signs, ramps, depots, exits]: part.jump()
    brake = float(T.brake)
    super(minf(dt, 0.05))
    Game.state.gas = gas
    hud.msg.clear()

func _look(c: Camera3D, _k: float) -> void:
    var drift := sin(clock * float(T.drift)) * 0.5
    c.position = Vector3(car_x + float(T.eye[0]) + drift, float(T.eye[1]), float(T.eye[2]))
    c.look_at(Vector3(car_x + float(T.at[0]) + drift * 0.3, float(T.at[1]), float(T.at[2])))
    c.fov = float(T.fov)
    c.near = 0.08
    c.cull_mask = CarRig.SEEN[""]

func _unhandled_input(_ev: InputEvent) -> void: pass
func _notification(_what: int) -> void: pass
func _pause() -> void: pass
func test_hook() -> void: pass
