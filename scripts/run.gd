extends Node3D
# The run. The car drives away from the camera (GTA-style chase view) and the world scrolls past.
# Drag the wheel to steer (push it forward to go faster, pull it back to brake). One button swaps to the gunner, who looks out the passenger
# window down the gun. Everything on screen during a run is drawn by scripts/run_hud.gd.
# World space: the car sits at z = 0 facing -Z; things ahead have negative z.

const ROAD_HALF := 7.4
const LANES := [-5.55, -1.85, 1.85, 5.55]

var rig: CarRig
var cam: Camera3D
var run := {}
var miles := 100.0
var mi_per_sec := 1.0
var prog := 0.0
var speed := 0.5
var car_x := 1.85
var car_tx := 1.85
var thrown := 0.0               # how hard the car is throwing things sideways, as a speed: moving fast sideways and changing direction hard both count
var car_vx := 0.0
var mode := "drive"
var view := 0.0                 # 0 = chase camera, 1 = gunner camera
var aim := Vector2(0.0, 0.02)   # gunner aim: x = swing toward the front, y = up
var aim_down := false
var fire_held := false
var heat := 0.0
var cool := 0.0
var over := ""
var over_t := 0.0
var kills := 0
var lost := []
var zs := []
var track := {}                 # what the trip passes, mile by mile: towns, states, state lines, exits, scenery (Game.trip_track)
var scenery: RunScenery
var bend := RunBend.new()       # curves and hills: where the straight road of the rules is drawn (scripts/run_bend.gd)
var signs: RunSigns
var ramps := RunRamps.new()     # every way off and on, for what is passed and what is driven (scripts/run_ramps.gd)
var exits := RunExits.new()     # driving past depots: the lane, the choice, the gas (scripts/run_exits.gd)
var depots := RunDepot.new()    # the depots beside the road (scripts/run_depot.gd)
var ramp_drive := RunRampDrive.new()      # the car comes down an on-ramp at the start and up an exit at the end (scripts/run_ramp_drive.gd)
var cams := RunCams.new()       # the cameras that ride on the car (scripts/run_cams.gd)
var takeover := Callable()      # the exit camera (note N18): a func(cam: Camera3D, k: float) set here has the camera until it is cleared, whatever view is on
var guns := RunGuns.new()       # every gun on the car (scripts/run_guns.gd)
var tracers := []
var tracer_pool := []
var tracer_mesh: Mesh
var feel: CarFeel               # lean, camera, shake, dust (scripts/car_feel.gd)
var road: RunRoad               # posts and tar patches (scripts/run_road.gd)
var crowd: ZombieCrowd          # what the zombies look like and how they fall
var spawn_small := 1.5
var spawn_big := 6.0
var lane_later := 0             # how many small ones from the front were put in the car's own lane that way: as many later ones stay out of it
var small_later: Array = []      # sides of small ones that were brought forward from the front instead: the next from the front come from there (small_ones)
var threat_n := 1.0              # zombies come this many times as often, from how far the car is upgraded and how dangerous the country is (CFG.threat, CFG.danger)
var threat_t := 1.0              # and are this much tougher
var threat_big := 1.0            # how hard running a big one down hits, on top of that (CFG.threat.big_hit)
var threat_hurt := 1.0           # every hit on the car outside a boss fight (CFG.threat.hurt)
var ai_lane := 2
var ai_shaking := false          # you are on the gun and the AI driver is throwing something off the car
var ai_brake := 0.0
var ai_shake_t := 0.0
var ai_shake_dir := 1.0
var sway := 0.0                  # seconds of hard swerving lately: past CFG.run.sway_free it hurts the load
var sway_told := false
var trailer: RunTrailer
var gun_yaw: Node3D
var carriage: Node3D
var carriage_x := 0.5
var size: CarSize               # how big the car is: everything on the road measures against this (scripts/car_size.gd)
var win: Node3D
var win_y := 0.0
var hud := {}
var hud_ctl: RunHud             # the dash HUD: gauges on top, buttons and the wheel or grips at the bottom
var brake := 0.0                # 0..1, how far the wheel is pulled back (or the down arrow)
var push := 0.0                 # 0..1, how far it is pushed forward (or the up arrow)
var throttle := 0.0             # 0..1, how much of that the car has picked up by now (floored)
var cam_view := 0               # which chase camera (Game.cams()); the eye button steps through them
var gun_view := 0               # which view from the gunner's seat (RunGunView.cams())
var gunview := RunGunView.new() # the camera in the gunner's seat (scripts/run_gunview.gd)
var mats := {}
var events := []                # lines for the arrival summary: races, roadblocks, paint cans
var taken := {"gas": 0.0, "ammo": 0.0}
var cash0 := 0.0
var pickups: RunPickups
var race: RunRace
var roadblock: RunRoadblock
var raiders: RunRaiders
var hazards: RunHazards         # wrecks and small stuff in the road, and the fuel in front of some (scripts/run_hazards.gd)
var boss := RunBoss.new()       # the one who holds the road into a region (scripts/run_boss.gd); idle on every run that does not go through his gate
var director := RunDirector.new()      # brings the next thing forward when the road has been quiet too long (scripts/run_director.gd)
var guide: RunGuide             # a new player's first run, step by step (scripts/run_guide.gd); idle on every other
var wreck := RunWreck.new()     # what losing the car looks like (scripts/run_wreck.gd)
var blast := RunBlast.new()     # what everything that blows up looks like, and who goes with it (scripts/run_blast.gd)
var rockets := RunRockets.new() # the rockets from under the nose (scripts/run_rockets.gd)
var packs := RunPacks.new()     # a pack of zombies right across the road, for who has a launcher (scripts/run_packs.gd)
var shots: RunShots             # brass, sparks, the hot barrel, the aiming mark
var trailer_grabs := 0
var groan_t := 2.0
var gas_warned := false
var armed_seat := false
var boost_t := 0.0
var boost_cool := 0.0
var paused_layer: CanvasLayer
var test_cam := PackedFloat64Array()
var calm := false                # test switch: nothing spawns
var cam_room := Vector2.ZERO    # x = sideways shift, y = pull back, eased toward what the raiders ask for
var R: Dictionary = Game.CFG.run      # how the car handles: every number is in CFG.run

func _ready() -> void:
    run = Game.pending_run
    if run.has("gate"): run = RunBoss.widen(run)      # room for the fight
    _danger()
    Store.run_started()
    cash0 = float(Game.state.cash) + float(run.get("gas_paid", 0.0))
    cam_view = clampi(int(Game.state.get("settings", {}).get("cam", 0)), 0, Game.cams().size() - 1)
    miles = float(run.miles)
    mi_per_sec = miles / Game.trip_seconds(run)
    track = run.track if run.has("track") else Game.trip_track(run)
    scenery = RunScenery.new()
    add_child(scenery)
    scenery.setup(self)
    add_child(ramps)
    ramps.setup(self)
    bend.setup(self)
    scenery.jump()
    get_tree().process_frame.connect(bend.straighten)      # (before anything else looks at the run this frame)
    rig = CarRig.new()
    add_child(rig)
    size = CarSize.new(rig.car)
    gun_yaw = rig.part("Gun_Yaw")
    carriage = rig.part("Gun_Carriage")
    if carriage: carriage_x = carriage.position.x
    win = rig.part("Window_R_Long")
    if win: win_y = win.position.y
    armed_seat = Game.state.cargo.any(func(j): return j.person == "armed")
    if Game.slot_job("trailer") != null:
        trailer = RunTrailer.new()
        add_child(trailer)
        trailer.setup(self)
    guns.setup(self)
    cams.setup(self)
    if String(rig.car.gun.kind) == "partner": gunview = RunGunViewPartner.new()
    gunview.setup(self)
    feel = CarFeel.new()
    add_child(feel)
    feel.setup(self)
    road = RunRoad.new()
    add_child(road)
    road.setup(self)
    crowd = ZombieCrowd.new()
    add_child(crowd)
    cam = Camera3D.new()
    cam.keep_aspect = Camera3D.KEEP_WIDTH
    cam.fov = 54
    cam.near = 0.08      # (each view has its own: Game.cams())
    cam.far = float(R.cam_far)
    add_child(cam)
    signs = RunSigns.new()
    add_child(signs)
    signs.setup(self)
    _build_hud()
    pickups = RunPickups.new()
    race = RunRace.new()
    roadblock = RunRoadblock.new()
    raiders = RunRaiders.new()
    hazards = RunHazards.new()
    for m in [pickups, race, roadblock, raiders, hazards]:
        add_child(m)
        m.setup(self)
    shots = RunShots.new()
    add_child(shots)
    shots.setup(self)
    add_child(blast)
    blast.setup(self)
    add_child(rockets)
    rockets.setup(self)
    add_child(packs)
    packs.setup(self)
    add_child(depots)
    depots.setup(self)
    add_child(exits)
    exits.setup(self)
    add_child(ramp_drive)
    ramp_drive.setup(self)
    add_child(boss)
    boss.setup(self)
    add_child(wreck)
    wreck.setup(self)
    add_child(director)
    director.setup(self)
    guide.clear_road()
    if run.get("depart", false) and not ramps.start().is_empty(): ramp_drive.join(ramps.start())
    _camera(1.0)
    crowd.setup(self)
    RunWings.attend(self)          # something in the pines of New Jersey, rarely (scripts/run_wings.gd)
    add_child(RunSound.new())      # engine, wind, tires, the engines of others, the place (scripts/run_sound.gd)
    CarPaint.follow(self)
    RunWarm.start(self)            # the phone gets every effect ready now, not when it is first seen (scripts/run_warm.gd)

func _exit_tree() -> void:
    Sfx.stop_engine()
    bend.done()
    FxPuffs.road = 0.0
    if paused_layer: get_tree().paused = false      # (only its own pause: the next run may already have one)

func _mat(color: Color, rough := 0.9, glow := false) -> StandardMaterial3D:
    var key := color.to_html() + str(glow)
    if not mats.has(key):
        var m := StandardMaterial3D.new()
        m.albedo_color = color
        m.roughness = rough
        if glow:
            m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mats[key] = m
    return mats[key]

func _box(parent: Node, size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = _mat(color, 0.9, glow)
    mi.position = pos
    parent.add_child(mi)
    return mi

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    hud_ctl = RunHud.new()
    layer.add_child(hud_ctl)
    hud_ctl.setup(self)
    # messages, the race line and a road event's offer sit in a column under the gauges
    var col := UI.vbox(0)
    col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(col)
    UI.fit_safe_area(col)
    var top := Control.new()
    top.custom_minimum_size = Vector2(0, hud_ctl.top_height())
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(top)
    hud.msg = RunMsg.new()      # what the run says (scripts/run_msg.gd)
    hud_ctl.add_child(hud.msg)
    hud.msg.setup(self)
    guide = RunGuide.new()
    hud_ctl.add_child(guide)
    guide.setup(self)
    hud.hints = RunHints.new()      # under the gauges (scripts/run_hints.gd)
    hud_ctl.add_child(hud.hints)
    hud.hints.setup(self)
    hud.race = UI.label("", 15, UI.INK)
    hud.race.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.race.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
    hud.race.add_theme_constant_override("outline_size", 5)
    col.add_child(hud.race)
    var slot_pad := MarginContainer.new()      # where a road event puts its offer (the street race bet)
    for side in ["left", "right", "top"]:
        slot_pad.add_theme_constant_override("margin_" + side, 10)
    slot_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(slot_pad)
    hud.event_slot = slot_pad
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    col.add_child(gap)
    hud.mid = col

func _boost() -> void:
    var b: Dictionary = Game.part("boost")
    if over != "" or boost_cool > 0.0:
        return
    if float(b.power) <= 0.0:      # the empty socket explains itself
        Sfx.play("error", 0.0, 0.3)
        _say("NO NITROUS FITTED", 1.4)
        hud.hints.tell("nitro")
        return
    boost_t = float(b.seconds)
    boost_cool = float(b.seconds) + float(b.cooldown)
    rig.crew.boost(float(b.seconds))
    feel.shake(float(Game.CFG.feel.knock.boost))
    Sfx.play("boost", 0.03)

func _pause() -> void:
    if over != "" or paused_layer or not is_inside_tree() or is_queued_for_deletion():
        return
    hud_ctl.release_all()      # a finger lifted while the menu is up is never heard of
    paused_layer = RunPause.new()
    add_child(paused_layer)
    paused_layer.open(self)

func _resume() -> void:
    if paused_layer:
        paused_layer.queue_free()
        paused_layer = null
    get_tree().paused = false

# Calling the run off (decided Dec 19), from the pause menu: like running out of gas, so a tow back to the last depot passed, the fee, and the load stays
# on board. While a boss fights you it counts as turning back instead, which costs no tow. Not on a ramp, and not while a beaten boss goes down.
func can_quit() -> bool: return over == "" and ramp_drive.doing == "" and not boss.safe()

func quit_costs() -> Dictionary:      # for the button: where you would end up and what it costs
    return {"town": String(Game.last_depot(run, driven()).town), "fee": 0.0 if boss.state in ["fight", "last"] else Game.tow_fee()}

func quit_run() -> bool:
    if not can_quit(): return false
    _resume()
    if boss.state in ["fight", "last"]:
        boss.turn_back("Turned back from %s" % boss.who.name)
        return true
    over = "quit"
    over_t = float(R.end_wait.quit)
    _say("TOW TRUCK COMING", over_t)
    return true

# Dragging the wheel: sideways steers.
func steer_by(dx: float) -> void:
    if mode == "drive" and over == "":
        car_tx = clampf(car_tx + dx * float(R.steer_drag), -ROAD_HALF - 0.6, exits.right())

# Dragging the grips, or anywhere on the view from the gunner's seat: swings the gun.
func aim_by(rel: Vector2) -> void:
    if mode == "gun":
        rel *= guns.aim_scale()
        guns.drag(rel * Vector2(float(R.aim_drag[0]), float(R.aim_drag[1])))

# The eye button: the next camera. Driving steps through the chase cameras; on the gun it swaps between
# over his shoulder and his own eyes.
func next_view() -> void:
    if mode == "gun":
        gunview.next()
        _say("VIEW: %s" % String(gunview.now().name).to_upper(), 1.2)
        return
    cam_view = (cam_view + 1) % Game.cams().size()
    Game.state.settings.cam = cam_view
    _say("VIEW: %s" % String(Game.cams()[cam_view].name).to_upper(), 1.2)

func _swap_seat() -> void:
    if over != "": return
    Sfx.play("click")
    mode = "gun" if mode == "drive" else "drive"
    if guns.ring: guns.ring.change_hands()
    rig.crew.swap()
    hud_ctl.release_all()
    car_tx = car_x
    ai_lane = _nearest_lane(car_x)

func _nearest_lane(x: float) -> int:
    var best := 0
    for i in range(LANES.size()):
        if absf(LANES[i] - x) < absf(LANES[best] - x): best = i
    return best

# Keys held, for playing on a Mac: arrows or WASD. x = steer, y = the wheel: 1 pulled back (brake), -1 pushed forward (faster).
func _keys() -> Vector2:
    var x := Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
    var y := Input.get_axis("ui_up", "ui_down") + float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
    return Vector2(clampf(x, -1.0, 1.0), clampf(y, -1.0, 1.0))

# How far the throttle is asked to open, 0 (the wheel in the middle) to 1. On the gun the AI driver cruises; in a street race he floors it.
func pushing() -> float:
    if over != "": return 0.0
    if mode == "gun": return 1.0 if race.state == "racing" else 0.0
    return maxf(push, -_keys().y)

# What the wheel pushed forward adds right now, on the scale of Game.top_speed(). Whoever is after the car floors it as well and gets the same on top of his
# own top speed (raiders, the boss, the street racer): so between two cars nothing changes, and pushing alone shakes nobody off. Nitrous does.
func floored() -> float: return Game.top_speed() * float(R.push_power) * throttle

# How much sooner than cruising the road comes up with the wheel pushed forward. What waits along it comes as much sooner (zombies, pickups), so a trip holds
# as much of either however fast it is driven, and flooring it saves time but dodges nobody.
func rush() -> float: return 1.0 + float(R.push_power) * throttle

func _unhandled_input(ev: InputEvent) -> void:      # the other keys: Space fires (held, see _process)
    if ev is InputEventKey and ev.pressed and not ev.echo:
        if ev.keycode == KEY_TAB or ev.keycode == KEY_G: hud_ctl.tap("swap")
        if ev.keycode == KEY_SHIFT or ev.keycode == KEY_B: _boost()
        if ev.keycode == KEY_R: rockets.fire()
        if ev.keycode == KEY_V: hud_ctl.tap("eye")
        if ev.keycode == KEY_M and hud_ctl.radio.there(): hud_ctl.tap("radio")
        if ev.keycode == KEY_P or ev.keycode == KEY_ESCAPE: hud_ctl.tap("pause")

func _danger() -> void:      # the country decides how many zombies come and how tough they are, on top of the car (Game.zombie_threat)
    var t := Game.zombie_threat(Game.danger_tier(run, prog))
    threat_n = t.x
    threat_t = t.y
    threat_big = Game.big_hit_mult()
    threat_hurt = Game.hurt_mult()

# ---------- zombies
func _spawn(big: bool, from: String, at_x := 0.0, at_z := 0.0) -> void:
    var c: Dictionary = Game.CFG.big if big else Game.CFG.small
    var z := {"big": big, "hp": float(c.hp) * threat_t, "st": "walk", "from": from, "sp": float(c.speed) * randf_range(0.8, 1.2), "k": 1.0, "r": 0.6 if big else 0.35}
    z.z = -150.0
    match from:
        "L": z.x = -randf_range(ROAD_HALF + 1.0, ROAD_HALF + 7.0); z.k = randf_range(0.5, 0.75)
        "R": z.x = randf_range(ROAD_HALF + 1.0, ROAD_HALF + 7.0); z.k = randf_range(0.5, 0.75)
        "F": z.x = float(LANES.pick_random()) + randf_range(-0.8, 0.8)      # on its feet in the road, coming at the car
        "B": z.x = car_x + randf_range(-6.0, 6.0); z.z = 22.0
        "W":      # stands at a roadblock until the car is close, then comes at it like one from the front
            z.x = at_x
            z.z = at_z
            z.st = "wait"
            z.from = "F"
    crowd.add(z)
    zs.append(z)

# So many small ones now, that were due next, and up the road where you see them coming (the road director asks). The clock gets their time back, and
# the next ones that would have come from the front come from the sides these would have come from. The first is in the car's lane, so there is something to do
# about it, and a later one that would have been is not. So a run meets as many, from the same sides, and no more of them dead ahead.
func small_ones(n: int) -> void:
    for i in range(n):
        spawn_small += randf_range(0.6, 1.4)
        var side := _small_side()
        if side != "F": small_later.append(side)
        _spawn(false, "F")
        zs[-1].z -= 13.0 * i
        if i == 0 and _nearest_lane(zs[-1].x) != _nearest_lane(car_x):
            zs[-1].x += float(LANES[_nearest_lane(car_x)]) - float(LANES[_nearest_lane(zs[-1].x)])
            lane_later += 1

# The next small one waits there, behind a wreck, instead of coming down the road (scripts/run_hazards.gd). The clock gets its time back, the sides stay as they were.
func wait_here(x: float, z: float) -> void:
    spawn_small += randf_range(0.6, 1.4)
    var side := _small_side()
    if side != "F": small_later.append(side)
    _spawn(false, "W", x, z)

# The next small one comes now, from the side and close enough to take hold of the car (the guided run asks, scripts/run_guide.gd). The clock gets its time back.
func side_one(from_z: float) -> void:
    spawn_small += randf_range(0.6, 1.4)
    var side := _small_side()
    if side == "F" and not small_later.is_empty(): side = small_later.pop_front()
    if not side in ["L", "R"]: side = "L"      # (the driver's side, where nobody shoots it first)
    _spawn(false, side)
    zs[-1].z = from_z

func _small_one() -> void:
    var side := _small_side()
    if side == "F" and not small_later.is_empty(): side = small_later.pop_front()
    _spawn(false, side)
    var lane := _nearest_lane(zs[-1].x)
    if side == "F" and lane_later > 0 and lane == _nearest_lane(car_x):
        zs[-1].x += float(LANES[(lane + 2) % LANES.size()]) - float(LANES[lane])
        lane_later -= 1

func _small_side() -> String:
    var r := randf()
    var from: Dictionary = R.small_from
    var side := "L" if r < float(from.L) else ("R" if r < float(from.L) + float(from.R) else ("F" if r < float(from.L) + float(from.R) + float(from.F) else "B"))
    if side == "B" and road_v() > float(R.run_speed) * 0.8: side = ["L", "R"].pick_random()      # nobody on foot catches a car at speed; they come from behind only when it is slow
    return side

# How fast the road goes by, metres a second.
func road_v() -> float:
    return float(Game.CFG.world_speed) * speed

# how = what killed it, for how the body falls: shot, ram, shake (thrown off by a swerve) or drop. side = which way it is thrown.
func _kill(z: Dictionary, mine := true, how := "shot", side := 0.0) -> void:
    if z.st == "dead": return
    if z.has("veh"):      # a raider vehicle: it wrecks instead of vanishing
        raiders.on_kill(z)
        return
    if z.st == "grabT":
        trailer_grabs -= 1
    z.st = "dead"
    if mine:
        kills += 1
    crowd.fall(z, how, side)
    Sfx.soon(float(Game.SOUND_MIX.thud_after), "body_thud", 0.12, 0.08, 0.8 if z.big else 1.0, Vector3(z.x, 0.3, z.z))

# A blast takes all of these at once (scripts/run_blast.gd, scripts/run_rockets.gd): they die together and fly out from its middle, which costs far less than one by one.
func blown(who: Array, at: Vector3, r: float) -> void:
    who = who.filter(func(z): return z.st != "dead" and not z.has("veh"))
    for z in who:
        if z.st == "grabT": trailer_grabs -= 1
        z.st = "dead"
    kills += who.size()
    crowd.blown(who, at, r)
    for i in range(mini(who.size(), 4)): Sfx.soon(float(Game.SOUND_MIX.thud_after) * (1.0 + i), "body_thud", 0.14, 0.08, 0.8 if who[i].big else 1.0, Vector3(who[i].x, 0.3, who[i].z))

func _grab(z: Dictionary, c: Dictionary, side: float) -> void:      # it gets hold of the car's side
    z.st = "grab"
    z.side = side
    z.oz = clampf(z.z, size.hold[0], size.hold[1])
    z.grip = float(c.grip)
    Sfx.play("grab", 0.1, 0.2)
    Sfx.soon(0.15, "zombie_attack", 0.1, 0.6, 0.75 if z.big else 1.0, Vector3(car_x + side * size.aside, 1.2, z.oz))

# The car runs one down. A small one always goes under. A big one takes what the front end and the speed give it: shot up
# first it goes down and hits softer; a fresh one can live through it and hang on. Returns true if it is still there.
func _ram(z: Dictionary, c: Dictionary) -> bool:
    var share := clampf(float(z.hp) / (float(c.hp) * threat_t), 0.0, 1.0)
    var soft := lerpf(float(R.ram_weak), 1.0, share) if z.big else 1.0      # a half-dead one is half the wall
    var fast := lerpf(float(R.ram_slow), 1.0, clampf(speed, 0.0, 1.0))      # braking first softens it
    _hurt(float(c.hit) * soft * fast * threat_t * (threat_big * (float(R.ai_ram) if mode == "gun" else 1.0) if z.big else 1.0) * Game.ram_factor(), "ram_big" if z.big else "ram", 0.0)
    if z.big:
        z.hp = float(z.hp) - float(R.ram_power) * speed * (2.0 - minf(1.0, Game.ram_factor()))
        _hurt_cargo(float(R.big_ram_cargo) * soft, float(R.big_ram_cargo) * soft)
    speed *= lerpf(1.0, float(R.ram_keep.big), soft) if z.big else float(R.ram_keep.small)
    cams.ran_down(z.big)
    Sfx.play("big_hit" if z.big else "hit", 0.1, 0.05)
    if z.big and float(z.hp) > 0.0 and over == "":
        _grab(z, c, -1.0 if z.x < car_x else 1.0)
        return true
    _kill(z, true, "ram", z.x - car_x)
    return false

func _hurt_cargo(dps_fragile: float, dps_person: float) -> void:
    if over != "" or boss.safe():      # the run is decided: nothing more is lost while the summary is up
        return
    dps_fragile /= Game.durability()
    dps_person /= Game.durability()
    for j in Game.state.cargo.duplicate():
        if j.person != "":
            j.cond = float(j.cond) - dps_person
            if j.person == "armed" and float(j.cond) <= 0.0:
                armed_seat = false
        elif j.fragile: j.cond = float(j.cond) - dps_fragile
        _cargo_warn(j)
        if float(j.cond) <= 0.0:
            Game.state.cargo.erase(j)
            lost.append({"name": j.name, "why": "passenger lost on the road" if j.person != "" else "destroyed on the road"})
            _say("%s LOST" % j.name.to_upper(), 3.0)
            rig.apply()
            if j.slot == "trailer" and trailer:
                trailer.queue_free()
                trailer = null

# The trunk and the back seat have no gauge, so the HUD says it when what rides there is getting hurt.
func _cargo_warn(j: Dictionary) -> void:
    if float(j.cond) > float(j.get("warned", 101.0)) + 5.0:      # patched up since the last warning
        j.erase("warned")
    for mark in Game.CFG.hud.cargo_warn:
        if float(j.cond) <= float(mark) and float(j.get("warned", 101.0)) > float(mark) and float(j.cond) > 0.0:
            j.warned = float(mark)
            _say("%s %d%%" % [String(j.name).to_upper(), int(mark)], 2.2)

# Says something in a few words. A line said again every frame gets a short time and stays for as long as it is said. "" takes everything away.
# How the lines stand and when they go: scripts/run_msg.gd.
func _say(text: String, secs := 2.0) -> void: hud.msg.say(text, secs)

# Tracers share one stretched box and are used again, so a burst makes nothing new.
# a and b are on the straight road of the rules, unless seen = true: then they are where the player sees them.
func _tracer(a: Vector3, b: Vector3, color: Color, seen := false, wide := 1.0) -> void:
    if not seen:
        a = bend.point(a)
        b = bend.point(b)
    if a.distance_squared_to(b) < 0.01: return      # what was hit is right at the barrel
    var m: MeshInstance3D = tracer_pool.pop_back() if not tracer_pool.is_empty() else _box(self, Vector3(0.05, 0.05, 1.0), Vector3.ZERO, color, true)
    if tracer_mesh == null: tracer_mesh = m.mesh
    m.mesh = tracer_mesh
    m.material_override = _mat(color, 0.9, true)
    m.scale = Vector3.ONE
    m.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
    m.scale = Vector3(wide, wide, a.distance_to(b))
    m.visible = true
    tracers.append({"node": m, "life": 0.06})

func _fade_tracers(dt: float) -> void:
    for t in tracers:
        t.life -= dt
        if t.life <= 0.0:
            t.node.visible = false
            tracer_pool.append(t.node)
    tracers = tracers.filter(func(t): return t.life > 0.0)

func _mg_shot() -> void:      # (here so that the playtest tools can count the rounds)
    guns.mg_shot()

func _damage(z: Dictionary, dmg: float) -> void:
    if z.has("veh"):      # a raider, or someone on one: scripts/raider.gd works out what the round hits
        Sfx.play("bullet_metal", 0.1, 0.05, 1.0, Vector3(z.x, 1.0, z.z))
        raiders.on_hit(z, dmg)
        return
    z.hp = float(z.hp) - dmg
    if z.hp <= 0.0: _kill(z)
    else: crowd.hit(z)

func _process(dt: float) -> void:
    CarPaint.follow(self)      # what shiny paint mirrors
    dt = boss.slow(raiders.slow(minf(dt, 0.05)))      # (a hit on a bike holds the picture for a blink)
    if over != "": rig.ready_wear()      # the car as the next screen shows it from close by, a panel a frame
    if ramp_drive.drive(dt): return      # coming down the on-ramp or up the exit: the run waits
    var C: Dictionary = Game.CFG
    # ----- speed and distance
    var drag := 0.0
    var grabs := 0
    for z in zs:
        if z.st == "grab":
            grabs += 1
            drag += float(R.grab_drag.big if z.big else R.grab_drag.small)
        elif z.st == "grabT":
            drag += float(R.grab_drag.trailer)
    boost_t -= dt
    boost_cool -= dt
    var braking: float = (maxf(brake, _keys().y) if mode == "drive" else ai_brake) if over == "" else 0.0
    var foot := pushing() if braking <= 0.0 else 0.0
    throttle = move_toward(throttle, foot, dt / float(R.push_secs if foot > throttle else R.push_ease))
    var target: float = (Game.top_speed() * (1.0 + (float(Game.part("boost").power) if boost_t > 0.0 else 0.0)) + floored()) * (1.0 - minf(float(R.grab_drag.max), drag))
    if exits.on_shoulder(): target *= Game.shoulder()
    target *= race.pull()      # in the roadster's slipstream
    if over in ["wreck", "gas", "quit"]: target = 0.0
    target *= lerpf(1.0, float(R.brake_min), braking)      # the wheel pulled back: slow down, to let something pass or pick a gap
    speed = move_toward(speed, target, ((Game.accel() * (float(R.boost_accel) if boost_t > 0.0 else 1.0)) if target > speed else (maxf(float(R.slow_down), float(R.brake_rate) * braking) if over != "gas" else float(R.coast_down))) * dt)
    var v: float = float(C.world_speed) * speed
    var step_miles: float = mi_per_sec * speed * dt
    prog += step_miles
    bend.straighten()
    bend.tick(prog * scenery.metres_per_mile)
    # ----- gas
    if over == "":
        Game.state.gas = maxf(0.0, float(Game.state.gas) - Game.gallons_for(step_miles - boss.extra(prog - step_miles, prog)))
        if not gas_warned and float(Game.state.gas) < Game.tank_gal() * float(C.gas_low_warn) and exits.short():
            gas_warned = true
            _say("LOW GAS", 3.0)
    FxPuffs.road = v
    # ----- steering (you, or the AI when you are on the gun)
    if over == "":
        if mode == "drive":
            # in a bend the car runs wide unless it is held in
            car_tx = clampf(car_tx + _keys().x * float(R.steer_keys) * dt - bend.curve * v * v * float(R.bend_pull) * Game.own("bend") * dt, -ROAD_HALF - 0.6, exits.right())
        else:
            _ai_drive()
        exits.steer()
        var cap: float = float(C.max_lateral) * Game.steer() if mode == "drive" or ai_shaking else float(R.ai_lateral)
        cap = minf(cap, float(R.creep) + v * float(R.turn_in))      # a slow car cannot jump sideways
        var was := car_vx
        car_vx = _steer(car_tx - car_x, cap, dt)
        thrown = maxf(absf(car_vx), absf(car_vx - was) / maxf(dt, 0.001) * float(R.throw))
        car_x += car_vx * dt
    else:
        car_vx *= 0.9
        thrown = 0.0
    var swerving: bool = thrown > float(C.swerve_speed)
    # one lane change or one quick shake is free; the load only suffers when the car keeps being thrown about
    sway = minf(float(R.sway_max), sway + dt) if swerving else maxf(0.0, sway - dt * float(R.sway_calm))
    if swerving:
        if sway > float(R.sway_free):
            if not sway_told and over == "" and Game.state.cargo.any(func(j): return j.fragile or j.person != ""):
                sway_told = true
                hud.hints.tell("sway")
            _hurt_cargo(float(R.swerve_cargo.fragile) * dt, float(R.swerve_cargo.person) * dt)
    rig.position.x = car_x
    feel.tick(dt, v, braking)
    road.tick()
    var held_in := bend.curve * float(R.bend_wheel)
    rig.crew.steer = clampf(car_vx / float(C.max_lateral) + held_in, -1.0, 1.0)
    rig.crew.steer_goal = clampf((car_tx - car_x) / 3.7 + held_in, -1.0, 1.0)
    rig.crew.player_drives = mode == "drive"
    rig.crew.brace = maxf(raiders.brace(), boss.brace()) if over == "" else 0.0
    rig.crew.roll(v * dt)
    if trailer: trailer.tick(dt, v)
    wreck.tick(dt, v)
    # ----- spawns
    if over == "" and not calm:
        _danger()
        var ramp := (1.0 + exits.share() * float(R.spawn_ramp)) * (0.0 if exits.quiet() else 1.0) * boss.crowd() * packs.crowd()
        ramp = director.crowd(ramp, dt)
        spawn_small -= dt * float(C.small_rate) * ramp * threat_n * rush()
        if spawn_small <= 0.0:
            spawn_small += randf_range(0.6, 1.4)
            _small_one()
        spawn_big -= dt * float(C.big_rate) * ramp * threat_n * rush()
        if spawn_big <= 0.0 and not hazards.beside(-150.0, float(Game.CFG.hazards.big_ones)):      # (a big one never stands in the gap beside a wreck: it comes a moment later)
            spawn_big += randf_range(0.6, 1.4)
            _spawn(true, "F" if randf() < float(R.big_front) else ("R" if guns.best_side() > 0.0 else "L"))
    # ----- zombies
    for z in zs:
        var c: Dictionary = C.big if z.big else C.small
        if z.st == "wait":
            z.z += v * dt
            if z.z > -38.0:
                z.st = "walk"
        elif z.st == "walk":
            var side: float = -1.0 if z.x < car_x else 1.0
            z.pz = z.z
            if z.from == "B":
                z.x = move_toward(z.x, car_x + side * size.aside, z.sp * dt)
                z.z = maxf(0.5, z.z - (float(R.run_speed) * z.sp / float(c.speed) - v) * dt)
            else:
                var k: float = z.k
                if z.from != "F" and z.z > -10.0: k = minf(k, 0.45)
                z.z += k * v * dt + maxf(1.0 - minf(1.0, speed), float(R.front_walk) if z.from == "F" else 0.0) * z.sp * 0.7 * dt
                var tx: float = z.x
                var sp: float = z.sp
                if z.from == "F":
                    if z.big: tx = car_x if z.z < -float(R.big_commit) else z.x      # close in it commits to its line: a late swerve beats it
                    elif absf(z.z) < 6.0:      # in the car's path: it gets run over. Just beside it: it lunges for the side.
                        var off := absf(z.x - car_x)
                        if off > size.aside and off < float(R.lunge_reach) + size.extra: tx = car_x + side * size.aside
                        sp *= 2.4
                    else: sp *= 0.3
                else:
                    tx = car_x + side * size.aside
                z.x = move_toward(z.x, tx, sp * dt)
            var dx: float = z.x - car_x
            # the trailer: anything that reaches its sides hangs on there and goes for the load
            if trailer and not over in ["arrive", "wreck"] and z.z > trailer.z0 and z.z < trailer.z1 and absf(z.x - trailer.x_at(z.z)) < 1.15 + z.r and trailer_grabs < int(C.trailer_max_grabs):
                z.st = "grabT"
                z.side = -1.0 if z.x < trailer.x_at(z.z) else 1.0
                z.oz = clampf(z.z, trailer.z0 + 0.4, trailer.z1 - 0.4)
                z.grip = float(c.grip)
                trailer_grabs += 1
                Sfx.play("grab", 0.1, 0.2)
            elif not over in ["arrive", "wreck"] and absf(dx) < size.wide + z.r and z.z > -size.long - z.r and z.z < size.long + z.r:
                if z.from != "B" and float(z.pz) < size.ram and absf(dx) < size.wide + z.r * 0.5:
                    if _ram(z, c) and grabs < int(R.max_grabs): grabs += 1
                elif grabs < int(R.max_grabs):      # (a car that is full has no room for another: it is left behind)
                    _grab(z, c, -1.0 if dx < 0.0 else 1.0)
                    grabs += 1
            elif z.z > 40.0:
                z.st = "dead"
        elif z.st == "grab":
            z.x = car_x + z.side * size.hang
            z.z = z.oz
            _hurt(float(c.grab_dps) * threat_t * float(Game.part("win").grab) * dt, size.side_source(z.oz), z.side)
            if swerving:
                z.grip -= dt * thrown / float(C.swerve_speed) * Game.shake()
                if z.grip <= 0.0: _kill(z, true, "shake", z.side)
        elif z.st == "grabT":
            if trailer == null:
                _kill(z, false, "drop")
            else:
                z.x = trailer.x_at(z.oz) + z.side * 1.28
                z.z = z.oz
                _hurt_trailer(float(C.trailer_grab_dps.big if z.big else C.trailer_grab_dps.small) * threat_t * dt)
                if swerving:
                    z.grip -= dt * thrown / float(C.swerve_speed) * Game.shake()
                    if z.grip <= 0.0: _kill(z, true, "shake", z.side)
    zs = zs.filter(func(z): return z.st != "dead")
    groan_t -= dt
    if groan_t <= 0.0 and over == "":
        groan_t = randf_range(1.2, 3.0)
        for z in zs:
            if not z.has("veh") and absf(z.z) < 14.0 and absf(z.x - car_x) < 9.0:
                Sfx.play("big_groan" if z.big else "groan", 0.12, 0.9, 1.0, Vector3(z.x, 1.5, z.z))
                break
    # ----- guns (scripts/run_guns.gd)
    guns.tick(dt)
    shots.tick(dt, v)
    _fade_tracers(dt)
    # ----- road events and pickups
    pickups.tick(dt, v)
    race.tick(dt, v)
    roadblock.tick(dt, v)
    raiders.tick(dt, v)
    hazards.tick(dt, v)
    boss.tick(dt, v)
    packs.tick(dt, v)
    rockets.tick(dt, v)
    blast.tick(dt, v)      # (last of these: whatever went off in this frame shows in it)
    # ----- scenery and signs (scripts/run_scenery.gd, scripts/run_signs.gd): both follow the miles driven
    scenery.tick(dt)
    signs.tick(dt)
    ramps.tick()
    depots.tick()
    exits.tick(dt)
    director.tick(dt)
    # ----- how it ends
    if over == "":
        if float(Game.state.health) <= 0.0:
            Game.state.health = 0.0
            over = "wreck"
            _say("WRECKED", 3.0)
            Sfx.play("crash")
            Game.wreck_damage()
            rig.show_damage(self, road_v())
            wreck.start()
        elif not exits.taken.is_empty() or prog >= miles:
            over = "arrive"
            over_t = float(R.end_wait.arrive)
            for z in zs:      # the depot's guns clear whatever is still hanging on
                if z.st in ["grab", "grabT"]: _kill(z, false, "drop")
            if exits.taken.is_empty(): _say("%s DEPOT" % Game.towns[run.to].name.to_upper(), 3.0)      # (only a test that jumps to the last mile gets here without its exit)
            else: ramp_drive.leave(exits.taken)
        elif float(Game.state.gas) <= 0.0:
            over = "gas"
            over_t = float(R.end_wait.gas)
            _say("OUT OF GAS", 4.0)
    else:
        over_t -= dt
        if over_t <= 0.0 and not hud.has("done"):
            _summary()
    _camera(1.0 - pow(0.001, dt))
    shots.sight.tick(dt)
    crowd.tick(dt, v)
    bend.lay()
    _hud(dt)

# The closest zombie on one side of the car (side -1 = driver side, +1 = gun side) within reach, or null.
func _nearest(side: float, reach: float, from_x: float, small_only: bool, prefer_grabbers: bool):
    var tgt = null
    var best := reach
    for z in zs:
        if z.st == "wait" or (small_only and z.big) or z.get("idle", false):
            continue
        if (side > 0.0 and z.x < car_x + 0.4) or (side < 0.0 and z.x > car_x - 0.4):
            continue
        var d: float = Vector2(z.x - from_x, z.z).length() - (float(R.grabber_first) if prefer_grabbers and z.st in ["grab", "grabT"] else 0.0)
        if d < best:
            best = d
            tgt = z
    return tgt

# Every hit on the car goes through here: health comes off, the hit lands on a zone of the body, and anything
# that just dented, tore off or cracked is drawn (torn parts fly off behind the car).
func _hurt(amount: float, source: String, side: float) -> void:
    if over != "" or boss.safe():      # the run is decided: the car takes no more damage while the summary is up
        return
    if not boss.busy(): amount *= threat_hurt
    var head_on: bool = source in ["ram", "ram_big", "roadblock", "mine", "wreckage", "junk"]
    feel.hit(source, side)
    rig.crew.hit(0.0 if (head_on or source == "rear") else side, head_on, amount)
    hud_ctl.hit_from("front" if head_on else ("rear" if source == "rear" else ("left" if side < 0.0 else "right")))
    var had := float(Game.state.health)
    var changes: Array = Game.hit(amount, source, "L" if side < 0.0 else "R")
    director.hit(source, had - float(Game.state.health))
    if changes.is_empty():
        return
    rig.show_damage(self, float(Game.CFG.world_speed) * speed)
    for c in changes:
        if c.has("zone") and Game.zone_torn(c.zone):
            Sfx.play("panel_tear", 0.08, 0.2)
            _say("%s TORN OFF" % String(Game.car().zones[c.zone].name).to_upper(), 1.8)
        elif c.has("glass"):
            Sfx.play("glass_shatter" if int(c.state) == 2 else "glass_crack", 0.08, 0.2)

func _hurt_trailer(amount: float) -> void:
    if over != "":
        return
    amount /= Game.durability()
    for j in Game.state.cargo.duplicate():
        if j.slot != "trailer":
            continue
        j.cond = float(j.cond) - amount
        if float(j.cond) <= 0.0:
            Game.state.cargo.erase(j)
            lost.append({"name": j.name, "why": "torn off the trailer"})
            _say("%s LOST" % j.name.to_upper(), 3.0)
            if trailer:
                trailer.queue_free()
                trailer = null

# You on the gun: it rides its rail toward where you aim (front or back), so you always look out through the open window
# instead of through the pillars. Metres along the road from the middle of the rail, negative = forward.
func _rail() -> float:
    var K: Array = rig.car.gun.rail
    return clampf(float(K[3]) - sin(aim.x) * float(K[0]), float(K[1]), float(K[2])) if mode == "gun" else 0.0      # (any further forward and his inside elbow is in the front pillar)

# Sideways speed for this frame. The car has weight: it takes a moment to get going and it starts to straighten out before it is there,
# so it neither snaps to your thumb nor swings past the spot you steered to. Tires, gloves and stance set how hard it can turn.
func _steer(to_go: float, cap: float, dt: float) -> float:
    var grip: float = float(R.grip) * Game.steer()
    if exits.on_shoulder(): grip *= float(R.grip_shoulder)
    if trailer: grip *= float(R.grip_towing)
    grip *= raiders.grip()      # oil on the road
    var want := minf(minf(cap, absf(to_go) * float(R.steer_spring)), sqrt(2.0 * grip * 0.8 * absf(to_go))) * signf(to_go)
    return move_toward(car_vx, want, grip * dt)

# The AI driver, while you are on the gun: keeps to a clear lane, and throws off what is hanging on.
func _ai_drive() -> void:
    var held := 0.0
    for z in zs:
        if z.st in ["grab", "grabT"]:
            z.held = float(z.get("held", 0.0)) + get_process_delta_time()
            held = maxf(held, z.held)
    held = maxf(held, raiders.boarded())
    ai_shaking = held > float(R.ai_shake_after) and mode == "gun"
    if ai_shaking:
        ai_shake_t -= get_process_delta_time()
        if ai_shake_t <= 0.0:
            ai_shake_t = 0.3
            ai_shake_dir = -ai_shake_dir
        if absf(car_x) > ROAD_HALF - 2.0: ai_shake_dir = -signf(car_x)
        car_tx = hazards.hold(clampf(car_x + ai_shake_dir * 5.0, -ROAD_HALF + 0.6, ROAD_HALF - 0.6))
        ai_lane = _nearest_lane(car_x)
        return
    var danger := [0.0, 0.0, 0.0, 0.0]
    for z in zs:
        if z.st in ["walk", "wait"] and (z.from == "F" or z.big) and absf(z.x) < ROAD_HALF and z.z < 0.0 and z.z > (-70.0 if z.big else -45.0):
            var l := _nearest_lane(z.x)
            danger[l] += 6.0 if z.big else 0.8
            if z.big and mode == "gun" and guns.one_side:      # he passes the big ones on the gun side, where you can shoot them
                for i in range(4):
                    if i > l: danger[i] += 1.0
                    if absi(i - l) == 1: danger[i] += 2.0      # and gives them two lanes: they come sideways at you
    for lane in roadblock.blocked_lanes():
        danger[lane] += 100.0
    for lane in raiders.danger_lanes():
        danger[lane] += 60.0
    hazards.danger(danger)
    boss.danger(danger)
    var best := ai_lane
    for i in range(4):
        if danger[i] + absf(i - ai_lane) * 0.6 < danger[best] + absf(best - ai_lane) * 0.6 - 0.3: best = i
    ai_lane = best
    car_tx = LANES[ai_lane]
    ai_brake = 1.0 if mode == "gun" and ((danger[ai_lane] >= 6.0 and not boss.busy()) or danger[ai_lane] >= 60.0 or raiders.ai_brakes() or boss.ai_brakes()) else 0.0      # nowhere clear to go: he lifts off, so it hurts less. He also lets a rammer that leans on the car shoot past

func _camera(k: float) -> void:
    if takeover.is_valid():      # THE hook for the exit and merge cameras: nothing below runs while it is set
        cams.outside()
        takeover.call(cam, k)
        signs.clear_of(cam)
        return
    view = gunview.step(view, 1.0 if mode == "gun" else 0.0, k, String(Game.cams()[cam_view].get("on_car", "")) == "cabin")
    var room: Vector2 = raiders.camera() if raiders else Vector2.ZERO      # make room to see a raider, and to see the car over a trailer
    if trailer: room.y = maxf(room.y, float(R.tow_camera))
    room = boss.camera(room)
    cam_room = cam_room.lerp(room, minf(1.0, k * 0.5))
    var cv: Dictionary = Game.cams()[cam_view]      # the chase camera looks down a little, so the car sits above the wheel
    var chase_pos := Vector3.ZERO
    var chase_look := Vector3.ZERO
    var lean := 0.0
    if cv.has("on_car"):
        var spot := cams.spot()
        chase_pos = spot[0]
        chase_look = spot[1]
        lean = float(spot[2]) * (1.0 - view)
    else:
        chase_pos = Vector3(feel.follow_x * 0.8 + cam_room.x, minf(float(cv.y) + cam_room.y * 0.42, float(R.cam_ceiling)), float(cv.back) + cam_room.y + feel.back)      # it trails the car through a lane change
        chase_look = Vector3(feel.follow_x * 0.9 + cam_room.x, float(cv.look_y), float(cv.look_z)) + bend.at(-float(R.look_into)) * float(R.look_share)      # it looks a little way into a bend and over a rise
    var cabin: bool = cv.get("on_car", "") == "cabin"
    var leaves := gunview.leaves(cabin)      # how far on its way to the gun the camera is when it is out of the driver's seat
    cams._show(cams.riding() if view < leaves else "")
    var seen := gunview.tick(view, cabin)
    var eye := gunview.spot(get_process_delta_time())
    if view >= leaves: cam.cull_mask = CarRig.SEEN[seen]
    elif cabin: cam.cull_mask = CarRig.SEEN["cross" if view > 0.0 else "cabin"]
    cam.position = gunview.way(chase_pos, eye[0], view, cabin)
    if not guns.one_side and view > 0.0: gunview.face(cam, chase_look, eye[1], view)
    else: cam.look_at(chase_look.lerp(eye[0] + (eye[1] as Vector3) * 20.0, view))
    cam.fov = lerpf(cams.fov(), float(eye[2]), view)
    cam.near = float(gunview.now().near) if view >= 0.98 else (float(cv.near) if view < 0.002 else float(rig.car.gunner.way.near))      # each view as far out as it allows, so that far things do not flicker (CFG.run.cams). In the seat the roof is right over your eyes, and so is the window frame on the way there
    if lean != 0.0: cam.rotate_object_local(Vector3.BACK, -lean)
    feel.camera(cam, view)
    cams.cabin.hang(cam)      # (the driver's mirror)
    signs.clear_of(cam)
    if test_cam.size() == 6:
        rig.nose_seen = true
        cam.cull_mask = CarRig.SEEN[""]
    if test_cam.size() == 6 and view < 0.5:
        cam.position = Vector3(car_x + test_cam[0], test_cam[1], test_cam[2])
        cam.look_at(Vector3(car_x + test_cam[3], test_cam[4], test_cam[5]))
        cam.fov = 40.0

func _hud(dt: float) -> void:      # the gauges draw themselves (scripts/run_hud.gd); this is only what it says
    if over == "":
        var on_car := zs.any(func(z): return z.st == "grab")
        var on_trailer := zs.any(func(z): return z.st == "grabT")
        if (on_car or on_trailer) and mode == "drive" and hud.hints.id != "grab":
            _say("SWERVE HARD" if on_car else "ON THE TRAILER · SWERVE", 0.0)
    hud.msg.tick(dt)
    if over != "" and not hud_ctl.touches.is_empty():
        hud_ctl.release_all()

# Real miles from here to a mile of the trip, and those driven so far (the road put in for a boss does not count).
func miles_left(to: float) -> float: return maxf(0.0, to - prog - boss.extra(prog, to))
func driven() -> float: return minf(prog, miles) - boss.extra(0.0, minf(prog, miles))

func _highway_now() -> String:      # a trip can change highways at a junction town
    var at := 0.0
    for leg in run.legs:
        at += float(leg.miles)
        if prog < at:
            return String(leg.hwy)
    return String(run.legs[-1].hwy)

# The game pauses by itself when the app goes to the background or its window loses focus (a call, a notification).
# Not from in here: while Godot hands a notification round the tree, and while the run is still being set up, no node can be added to it. So the
# menu opens as soon as that is over, still within the same frame.
func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: _pause.call_deferred()

func _summary() -> void:
    hud.done = true
    var card := RunSummary.new()
    hud.mid.get_parent().add_child(card)
    card.open(self)

func test_hook() -> void:      # testing:  -- --gunner --finish --race --roadblock --hazard=kind --raider=kind --noammo --nogas --pickups --at=miles --calm
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--at="):       # --at=150  start this many miles into the trip (--at=0.5x = half way), to look at a stretch of road
            var where := a.trim_prefix("--at=")
            prog = clampf(float(where.trim_suffix("x")) * (miles if where.ends_with("x") else 1.0), 0.0, miles - 0.5)
            scenery.jump()
            signs.jump()
            ramps.jump()
            depots.jump()
            exits.jump()
        if a == "--flat": bend.flat = true      # a straight, level road
        if a == "--calm":                # no zombies, events or raiders: a plain run, for looking at the road and counting draw calls
            calm = true
            zs.clear()
            race.at_miles = -1.0
            roadblock.at_miles = -1.0
            packs.at_miles = -1.0
            raiders.plan.clear()
            hazards.clear()
            for kind in pickups.timers: pickups.timers[kind] = 1e9
        if a == "--gunner": _swap_seat()
        if a == "--finish": prog = miles - 0.2
        if a == "--race":
            race.at_miles = prog
            race.stake = 80.0
        if a == "--race-go":
            race.at_miles = prog
            race.stake = 80.0
            race.tick(0.0, 0.0)
            race.accept()
        if a == "--roadblock": roadblock.at_miles = prog
        if a.begins_with("--hazard="):      # --hazard=heli  a wreck (or small stuff: small_tyre) in the road now, optionally :barrel, e.g. --hazard=pile:barrel (kinds: CFG.hazards.kinds and .bits)
            var hz := a.trim_prefix("--hazard=").split(":")
            hazards.clear()
            hazards.put({"d": 0.0, "big": Game.CFG.hazards.kinds.has(hz[0]), "kind": hz[0], "seed": randi(), "look": scenery.look_now()}, -260.0, {"barrel": true} if hz.size() > 1 else {})
        if a.begins_with("--raider="):      # --raider=bike | technical | rammer, optionally :hp share, e.g. --raider=technical:0.4, then :front or :rear, then :move+move for the rammer (swipe, block, push, charge)
            var rd := a.trim_prefix("--raider=").split(":")
            raiders.force(rd[0])
            if rd.size() > 1: raiders.test_hp = float(rd[1])
            if rd.size() > 2: raiders.test_dir = rd[2]
            if rd.size() > 3: raiders.test_moves = Array(rd[3].split("+"))
        if a.begins_with("--body="): raiders.test_body = a.trim_prefix("--body=")      # --body=van --raider=technical  (CFG.raiders.kinds.technical.bodies)
        if a.begins_with("--pack="): raiders.test_pack = int(a.trim_prefix("--pack="))      # --raider=bike --pack=5
        if a == "--horde" or a.begins_with("--horde="): packs.form(110.0, int(a.get_slice("=", 1)) if "=" in a else 0)      # --fit=rocket:2 --horde  a pack of zombies across the road now (note N57), --horde=60 that many
        if a == "--rocket": rockets.fire()
        if a == "--noammo": Game.state.ammo = 0.0
        if a == "--nogas": Game.state.gas = 0.05
        if a == "--pause": _pause()
        if a.begins_with("--hit="):      # --hit=ram_big:40  or  --hit=side_mid_front:30:L
            var h := a.trim_prefix("--hit=").split(":")
            _hurt(float(h[1]), h[0], -1.0 if (h.size() > 2 and h[2] == "L") else 1.0)
        if a.begins_with("--fit="):      # --fit=handgun:1  own and fit a part for this run
            var f := a.trim_prefix("--fit=").split(":")
            Game.state.cash = 99999.0
            for i in range(1, int(f[1]) + 1): Game.buy_part(f[0], i)
            rig.apply()
        if a.begins_with("--seat="):     # --seat=armed | helpless  put a passenger on the back seat
            var l: Dictionary = Game.look()
            l.load.seat = a.trim_prefix("--seat=")
            rig.apply(l)
            armed_seat = l.load.seat == "armed"
        if a.begins_with("--spawn="):    # --spawn=L:4  small zombies about to reach that side of the car
            var sp := a.trim_prefix("--spawn=").split(":")
            for i in range(int(sp[1])):
                _spawn(false, sp[0])
                zs[-1].z = -14.0 - 7.0 * i
                zs[-1].x = car_x + (-1.0 if sp[0] == "L" else 1.0) * (3.0 + i)
        if a == "--boost": _boost()
        if a.begins_with("--view="): cam_view = clampi(int(a.trim_prefix("--view=")), 0, Game.cams().size() - 1)      # --view=1  a chase camera
        if a == "--wide": gunview.next()      # the second view from the gunner's seat
        if a == "--brake": brake = 1.0
        if a == "--push": push = 1.0
        if a.begins_with("--trailer="):      # --trailer=45  a trailer load at that condition, for the HUD's trailer lamp
            Game.state.cargo.append({"id": 990003, "name": "Test trailer", "slot": "trailer", "trailer": "box", "person": "", "fragile": false, "from": Game.state.at,
                "dest": run.to, "miles": miles, "pay": 100.0, "due": 99.0, "cond": float(a.trim_prefix("--trailer="))})
        if a.begins_with("--hold="): hud_ctl.press(a.trim_prefix("--hold="), true)      # --hold=fire  draws a button held down
        if a == "--cutaway": rig.cutaway()
        if a.begins_with("--cam="):      # --cam=x,y,z,lx,ly,lz  a fixed camera beside the car (offsets from the car), for looking at the crew
            test_cam = a.trim_prefix("--cam=").split_floats(",")
        if a == "--pickups":
            for kind in pickups.timers: pickups.timers[kind] = 0.0
