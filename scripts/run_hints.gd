class_name RunHints
extends Hints.Line
# The hints of a run (note N37). One at a time, just over the wheel, the same place in every view: never over the road ahead or a control, and nothing
# pauses. A danger beats a hint: it goes away while one is up and its time stands still, unless the danger is what it explains. Anything else that is
# said has a place of its own (scripts/run_msg.gd). A hint whose moment has passed
# before it could be read comes back the next time. What each one waits for is in now(). Numbers and words: CFG.hints (scripts/hints_cfg.gd).

var run: Node
var C: Dictionary = Game.CFG.hints
var id := ""                   # the one that is up or waiting behind a message
var up := 0.0                  # seconds it has been on screen
var did := 0.0                 # seconds since the player did what it says
var behind := 0.0              # seconds a message has stood in its place
var gap := 0.0
var secs := 0.0
var told := {}                 # id -> seconds left in which something that just happened may still be explained
var turned := 0.0              # what the player has done by himself, in seconds
var braked := 0.0
var fired := 0.0
var shown := []                # what this run showed, in order (tests, pictures)

func _init() -> void: super({})

func setup(r: Node) -> void:
    run = r
    gap = float(C.start)
    modulate.a = 0.0

func _place() -> void:
    var hud: RunHud = run.hud_ctl
    size = Vector2(hud.size.x, 28)
    position = Vector2(0, hud._c_wheel().y - 77.0 - float(C.over_wheel) - 28.0)      # (77 = half of the wheel)

# Something just happened that has a hint: tell("sway").
func tell(what: String) -> void: told[what] = float(C.tell)

# Is the moment of this hint now?
func now(what: String) -> bool:
    var driving: bool = run.mode == "drive"
    match what:
        "grab": return driving and run.zs.any(func(z): return z.st in ["grab", "grabT"])
        "steer": return driving
        "fire": return driving and Hints.seen("steer") and (secs > float(C.fire_by) or run.zs.any(func(z): return z.st == "walk" and not z.has("veh") and absf(z.x) < run.ROAD_HALF and z.z > float(C.fire_from[0]) and z.z < float(C.fire_from[1])))
        "brake": return driving and Hints.seen("steer") and Hints.seen("fire") and not run.boss.busy()
        "swap": return not driving
        "gas": return float(Game.state.gas) < Game.tank_gal() * float(Game.CFG.gas_low_warn)
        "ammo": return float(Game.state.ammo) < float(Game.CFG.ammo_max) * float(Game.CFG.hud.ammo_low)
        "raider": return run.raiders.busy() and run.raiders.first() != null and not run.boss.busy()
        "exit": return driving and run.exits.near() and not run.exits.steers_in(run.exits.next)
        "closed":
            var r: Dictionary = run.ramps.next_off(run.exits.metre())
            return not r.is_empty() and not RunBlocks.open(r) and float(r.at) - run.exits.metre() < float(C.closed_from)
        "trailer": return run.trailer != null and secs > float(C.tow_after)
        "roadblock":
            var b: RunRoadblock = run.roadblock
            var away: float = b.at_miles - float(run.prog)
            return b.state == "idle" and b.at_miles >= 0.0 and away > 0.0 and away < run.mi_per_sec * float(C.roadblock_ahead) and not run.race.busy() and not run.raiders.busy()
        "mine": return run.boss.mines != null and (not run.boss.mines.rings.is_empty() or not run.boss.mines.items.is_empty())
        "bet": return run.race.state == "offer"
        "tuck": return run.race.state == "racing" and driving and float(run.race.rz) < float(C.tuck)
        "sway": return told.has(what) and Hints.seen("grab")      # how to shake one off comes before what that costs
    return told.has(what)      # nitro

func done(what: String) -> bool:      # he has got it
    match what:
        "steer": return turned >= float(C.turned)
        "brake": return braked >= float(C.braked)
        "fire": return fired >= float(C.fired)
    return false

func _process(dt: float) -> void:
    if run == null: return
    var busy: bool = run.over != "" or run.ramp_drive.doing != ""
    if not busy: _watch(dt)
    if busy or not Hints.on():
        if id != "": _end(up >= float(C.read))
        modulate.a = 0.0
        return
    if id == "":
        gap -= dt
        if gap <= 0.0: _put(_first())
    elif up <= 0.0 or (up < float(C.read) and not id in ["grab", "mine"]):      # something more pressing came up before this one could be read
        var first := _first()
        if first != id and first in ["grab", "mine"]: _put(first)
    if id == "": return
    _place()
    var free: bool = run.hud.msg.dangers().all(func(sign_): return sign_ in C.beside.get(id, []))
    modulate.a = move_toward(modulate.a, 1.0, dt / float(C.fade)) if free else 0.0
    if free:
        up += dt
        behind = 0.0
    else: behind += dt
    if done(id): did += dt
    if up >= float(C.show) or (up > 0.0 and did >= float(C.did)): _end(true)
    elif id in ["steer", "brake", "fire"]:
        if run.mode != "drive": _end(up >= float(C.read))      # on the gun there is no wheel
    elif not now(id):      # its moment is over: whoever has started to read it can finish, one nobody has seen waits for the next time
        if up >= float(C.read): _end(true)
        elif up <= 0.0 or behind > float(C.read): _end(false)

func _watch(dt: float) -> void:
    secs += dt
    for k in told.keys():
        told[k] -= dt
        if told[k] <= 0.0: told.erase(k)
    if run.mode != "drive": return
    var keys: Vector2 = run._keys()
    if absf(keys.x) > 0.3 or absf(run.car_tx - run.car_x) > 0.7 and run.hud_ctl.down.get("wheel", false): turned += dt
    if maxf(run.brake, keys.y) > 0.3: braked += dt
    if run.fire_held: fired += dt

func _first() -> String:
    for h in C.road:
        if Hints.due(h.id) and now(h.id): return h.id
    return ""

func _put(next: String) -> void:
    id = next
    if id == "": return
    up = 0.0
    did = 0.0
    behind = 0.0
    turned = 0.0
    braked = 0.0
    fired = 0.0
    put(Hints.def(id))

func _end(read: bool) -> void:
    if read:
        Hints.mark(id)
        shown.append(id)
        gap = float(C.gap)
    else: gap = 0.3
    told.erase(id)
    id = ""
    modulate.a = 0.0

