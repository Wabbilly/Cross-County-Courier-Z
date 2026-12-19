extends Node3D
# The run. The car drives away from the camera (GTA-style chase view) and the world scrolls past.
# Drag the wheel to steer (pull it back to brake). One button swaps to the gunner, who looks out the passenger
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
var gun_t := 0.0
var hand_t := 0.5
var over := ""
var over_t := 0.0
var kills := 0
var lost := []
var zs := []
var track := {}                 # what the trip passes, mile by mile: towns, states, state lines, exits, scenery (Game.trip_track)
var scenery: RunScenery
var bend := RunBend.new()       # curves and hills: where the straight road of the rules is drawn (scripts/run_bend.gd)
var signs: RunSigns
var tracers := []
var tracer_pool := []
var tracer_mesh: Mesh
var feel: CarFeel               # lean, camera, shake, dust (scripts/car_feel.gd)
var road: RunRoad               # posts and tar patches (scripts/run_road.gd)
var crowd: ZombieCrowd          # what the zombies look like and how they fall
var spawn_small := 1.5
var spawn_big := 6.0
var threat_n := 1.0              # zombies come this many times as often, from how far the car is upgraded (CFG.threat)
var threat_t := 1.0              # and are this much tougher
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
var win: Node3D
var win_y := 0.0
var hud := {}
var hud_ctl: RunHud             # the dash HUD: gauges on top, buttons and the wheel or grips at the bottom
var brake := 0.0                # 0..1, how far the wheel is pulled back (or the down arrow)
var cam_view := 0               # which chase camera (CFG.run.cams); the eye button steps through them
var gun_view := 0               # gunner seat: 0 = down the barrel, 1 = the same seat with a wider view
var mats := {}
var events := []                # lines for the arrival summary: races, roadblocks, paint cans
var taken := {"gas": 0.0, "ammo": 0.0}
var cash0 := 0.0
var pickups: RunPickups
var race: RunRace
var roadblock: RunRoadblock
var raiders: RunRaiders
var trailer_grabs := 0
var back_t := 0.7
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
    threat_n = Game.zombie_count_mult()
    threat_t = Game.zombie_tough_mult()
    Store.run_started()
    cash0 = float(Game.state.cash) + float(run.get("gas_paid", 0.0))
    cam_view = clampi(int(Game.state.get("settings", {}).get("cam", 0)), 0, R.cams.size() - 1)
    miles = float(run.miles)
    mi_per_sec = miles / Game.run_seconds(miles)
    track = Game.trip_track(run)
    scenery = RunScenery.new()
    add_child(scenery)
    scenery.setup(self)
    bend.setup(self)
    scenery.jump()
    get_tree().process_frame.connect(bend.straighten)      # (before anything else looks at the run this frame)
    rig = CarRig.new()
    add_child(rig)
    gun_yaw = rig.part("Gun_Yaw")
    carriage = rig.part("Gun_Carriage")
    if carriage: carriage_x = carriage.position.x
    win = rig.part("Window_R_Long")
    if win: win_y = win.position.y
    var seat_job = Game.slot_job("seat")
    armed_seat = seat_job != null and seat_job.person == "armed"
    if Game.slot_job("trailer") != null:
        trailer = RunTrailer.new()
        add_child(trailer)
        trailer.setup(self)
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
    cam.near = 0.08
    cam.far = 900
    add_child(cam)
    signs = RunSigns.new()
    add_child(signs)
    signs.setup(self)
    _build_hud()
    pickups = RunPickups.new()
    race = RunRace.new()
    roadblock = RunRoadblock.new()
    raiders = RunRaiders.new()
    for m in [pickups, race, roadblock, raiders]:
        add_child(m)
        m.setup(self)
    _camera(1.0)
    crowd.setup(self)
    add_child(RunSound.new())      # engine, wind, tires, the engines of others, the place (scripts/run_sound.gd)

func _exit_tree() -> void:
    Sfx.stop_engine()
    bend.done()
    get_tree().paused = false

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
    hud.msg = UI.label("", 17, UI.WARN)
    hud.msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.msg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
    hud.msg.add_theme_constant_override("outline_size", 5)
    col.add_child(hud.msg)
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
        _say("NO NITROUS FITTED · BUY IT UNDER ENGINE AT A DEPOT", 2.4)
        return
    boost_t = float(b.seconds)
    boost_cool = float(b.seconds) + float(b.cooldown)
    rig.crew.boost(float(b.seconds))
    feel.shake(float(Game.CFG.feel.knock.boost))
    Sfx.play("boost", 0.03)
    _say("BOOST", 1.0)

func _pause() -> void:
    if over != "" or paused_layer:
        return
    paused_layer = RunPause.new()
    add_child(paused_layer)
    paused_layer.open(self)

func _resume() -> void:
    if paused_layer:
        paused_layer.queue_free()
        paused_layer = null
    get_tree().paused = false

# Dragging the wheel: sideways steers.
func steer_by(dx: float) -> void:
    if mode == "drive" and over == "":
        car_tx = clampf(car_tx + dx * float(R.steer_drag), -ROAD_HALF - 0.6, ROAD_HALF + 0.6)

# Dragging the grips, or anywhere on the view from the gunner's seat: swings the gun.
func aim_by(rel: Vector2) -> void:
    if mode == "gun":
        aim.x = clampf(aim.x - rel.x * float(R.aim_drag[0]), float(R.aim_swing[0]), float(R.aim_swing[1]))
        aim.y = clampf(aim.y - rel.y * float(R.aim_drag[1]), -0.25, 0.3)

# The eye button: the next camera. Driving steps through the chase cameras; on the gun it swaps between
# looking down the barrel and a wider view from the same seat.
func next_view() -> void:
    if mode == "gun":
        gun_view = 1 - gun_view
        _say("VIEW · %s" % ("DOWN THE BARREL" if gun_view == 0 else "WIDE"), 1.2)
        return
    cam_view = (cam_view + 1) % R.cams.size()
    Game.state.settings.cam = cam_view
    _say("VIEW · %s" % String(R.cams[cam_view].name).to_upper(), 1.2)

func _swap_seat() -> void:
    if over != "": return
    Sfx.play("click")
    mode = "gun" if mode == "drive" else "drive"
    rig.crew.swap()
    hud_ctl.release_all()
    car_tx = car_x
    ai_lane = _nearest_lane(car_x)

func _nearest_lane(x: float) -> int:
    var best := 0
    for i in range(LANES.size()):
        if absf(LANES[i] - x) < absf(LANES[best] - x): best = i
    return best

# Keys held, for playing on a Mac: arrows or WASD. x = steer, y = brake.
func _keys() -> Vector2:
    var x := Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
    return Vector2(clampf(x, -1.0, 1.0), maxf(Input.get_action_strength("ui_down"), float(Input.is_physical_key_pressed(KEY_S))))

func _unhandled_input(ev: InputEvent) -> void:      # the other keys: Space fires (held, see _process)
    if ev is InputEventKey and ev.pressed and not ev.echo:
        if ev.keycode == KEY_TAB or ev.keycode == KEY_G: hud_ctl.tap("swap")
        if ev.keycode == KEY_SHIFT or ev.keycode == KEY_B: _boost()
        if ev.keycode == KEY_V: hud_ctl.tap("eye")
        if ev.keycode == KEY_P or ev.keycode == KEY_ESCAPE: hud_ctl.tap("pause")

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

func _grab(z: Dictionary, c: Dictionary, side: float) -> void:      # it gets hold of the car's side
    z.st = "grab"
    z.side = side
    z.oz = clampf(z.z, -2.2, 2.4)
    z.grip = float(c.grip)
    Sfx.play("grab", 0.1, 0.2)
    Sfx.soon(0.15, "zombie_attack", 0.1, 0.6, 0.75 if z.big else 1.0, Vector3(car_x + side * 1.2, 1.2, z.oz))

# The car runs one down. A small one always goes under. A big one takes what the front end and the speed give it: shot up
# first it goes down and hits softer; a fresh one can live through it and hang on. Returns true if it is still there.
func _ram(z: Dictionary, c: Dictionary) -> bool:
    var share := clampf(float(z.hp) / (float(c.hp) * threat_t), 0.0, 1.0)
    var soft := lerpf(float(R.ram_weak), 1.0, share) if z.big else 1.0      # a half-dead one is half the wall
    var fast := lerpf(float(R.ram_slow), 1.0, clampf(speed, 0.0, 1.0))      # braking first softens it
    _hurt(float(c.hit) * soft * fast * threat_t * Game.ram_factor(), "ram_big" if z.big else "ram", 0.0)
    if z.big:
        z.hp = float(z.hp) - float(R.ram_power) * speed * (2.0 - Game.ram_factor())
        _hurt_cargo(float(R.big_ram_cargo) * soft, float(R.big_ram_cargo) * soft)
    speed *= lerpf(1.0, float(R.ram_keep.big), soft) if z.big else float(R.ram_keep.small)
    Sfx.play("big_hit" if z.big else "hit", 0.1, 0.05)
    if z.big and float(z.hp) > 0.0 and over == "":
        _grab(z, c, -1.0 if z.x < car_x else 1.0)
        return true
    _kill(z, true, "ram", z.x - car_x)
    return false

func _hurt_cargo(dps_fragile: float, dps_person: float) -> void:
    if over != "":      # the run is decided: nothing more is lost while the summary is up
        return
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
            _say("%s LOST · JOB FAILED" % j.name.to_upper(), 3.0)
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
            _say("%s DOWN TO %d%%" % [String(j.name).to_upper(), int(mark)], 2.2)

var msg_t := 0.0
func _say(text: String, secs := 2.0) -> void:
    hud.msg.text = text
    msg_t = secs

# Tracers share one stretched box and are used again, so a burst makes nothing new.
# a and b are on the straight road of the rules, unless seen = true: then they are where the player sees them.
func _tracer(a: Vector3, b: Vector3, color: Color, seen := false) -> void:
    if not seen:
        a = bend.point(a)
        b = bend.point(b)
    var m: MeshInstance3D = tracer_pool.pop_back() if not tracer_pool.is_empty() else _box(self, Vector3(0.05, 0.05, 1.0), Vector3.ZERO, color, true)
    if tracer_mesh == null: tracer_mesh = m.mesh
    m.mesh = tracer_mesh
    m.material_override = _mat(color, 0.9, true)
    m.scale = Vector3.ONE
    m.look_at_from_position((a + b) / 2.0, b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
    m.scale.z = a.distance_to(b)
    m.visible = true
    tracers.append({"node": m, "life": 0.06})

func _mg_ready() -> bool:
    return cool <= 0.0 and gun_t <= 0.0 and float(Game.state.ammo) > 0.0 and over == ""

func _mg_shot() -> void:
    Game.state.ammo = float(Game.state.ammo) - 1.0
    heat += 1.0
    gun_t = 1.0 / float(Game.CFG.gun_rate)
    rig.crew.mg_shot()
    if mode == "gun": feel.shake(float(Game.CFG.feel.knock.mg))
    Sfx.play("mg", 0.03)
    Sfx.soon(0.35, "casing", 0.12, 0.12)
    if heat >= Game.belt():
        cool = float(Game.CFG.gun_cooldown)

func _damage(z: Dictionary, dmg: float) -> void:
    z.hp = float(z.hp) - dmg
    if z.has("veh"): Sfx.play("bullet_metal", 0.1, 0.05, 1.0, Vector3(z.x, 1.0, z.z))
    if z.hp <= 0.0: _kill(z)
    else: crowd.hit(z)

func _process(dt: float) -> void:
    dt = minf(dt, 0.05)
    var C: Dictionary = Game.CFG
    var out_of_ammo: bool = float(Game.state.ammo) <= 0.0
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
    var target: float = Game.top_speed() * (1.0 + (float(Game.part("boost").power) if boost_t > 0.0 else 0.0)) * (1.0 - minf(float(R.grab_drag.max), drag))
    if absf(car_x) > ROAD_HALF - 0.3: target *= float(Game.stance().shoulder)
    if over == "wreck": target = 0.0
    if over == "gas": target = 0.0
    var braking: float = (maxf(brake, _keys().y) if mode == "drive" else ai_brake) if over == "" else 0.0
    target *= lerpf(1.0, float(R.brake_min), braking)      # the wheel pulled back: slow down, to let something pass or pick a gap
    speed = move_toward(speed, target, ((Game.accel() * (float(R.boost_accel) if boost_t > 0.0 else 1.0)) if target > speed else (maxf(float(R.slow_down), float(R.brake_rate) * braking) if over != "gas" else float(R.coast_down))) * dt)
    var v: float = float(C.world_speed) * speed
    var step_miles: float = mi_per_sec * speed * dt
    prog += step_miles
    bend.straighten()
    bend.tick(prog * scenery.metres_per_mile)
    # ----- gas
    if over == "":
        Game.state.gas = maxf(0.0, float(Game.state.gas) - Game.gallons_for(step_miles))
        if not gas_warned and float(Game.state.gas) < Game.tank_gal() * float(C.gas_low_warn) and Game.range_miles() < miles - prog:
            gas_warned = true
            _say("LOW ON GAS · GRAB A GAS CAN", 3.0)
    rig.smoke_wind(speed)
    # ----- steering (you, or the AI when you are on the gun)
    if over == "":
        if mode == "drive":
            # in a bend the car runs wide unless it is held in
            car_tx = clampf(car_tx + _keys().x * float(R.steer_keys) * dt - bend.curve * v * v * float(R.bend_pull) * dt, -ROAD_HALF - 0.6, ROAD_HALF + 0.6)
        else:
            _ai_drive()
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
                _say("EASY · HARD SWERVING HURTS WHAT YOU CARRY", 2.4)
            _hurt_cargo(float(R.swerve_cargo.fragile) * dt, float(R.swerve_cargo.person) * dt)
    rig.position.x = car_x
    feel.tick(dt, v, braking)
    road.tick()
    var held_in := bend.curve * float(R.bend_wheel)
    rig.crew.steer = clampf(car_vx / float(C.max_lateral) + held_in, -1.0, 1.0)
    rig.crew.steer_goal = clampf((car_tx - car_x) / 3.7 + held_in, -1.0, 1.0)
    rig.crew.player_drives = mode == "drive"
    rig.crew.first_person = view > 0.5
    rig.crew.brace = raiders.brace() if over == "" else 0.0
    rig.crew.roll(v * dt)
    if trailer: trailer.tick(dt, v)
    # ----- spawns
    if over == "" and not calm:
        var ramp := 1.0 + prog / miles * float(R.spawn_ramp)
        spawn_small -= dt * float(C.small_rate) * ramp * threat_n
        if spawn_small <= 0.0:
            spawn_small += randf_range(0.6, 1.4)
            var r := randf()
            var from: Dictionary = R.small_from
            var side := "L" if r < float(from.L) else ("R" if r < float(from.L) + float(from.R) else ("F" if r < float(from.L) + float(from.R) + float(from.F) else "B"))
            if side == "B" and v > float(R.run_speed) * 0.8: side = ["L", "R"].pick_random()      # nobody on foot catches a car at speed; they come from behind only when it is slow
            _spawn(false, side)
        spawn_big -= dt * float(C.big_rate) * ramp * threat_n
        if spawn_big <= 0.0:
            spawn_big += randf_range(0.6, 1.4)
            _spawn(true, "F" if randf() < float(R.big_front) else "R")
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
                z.x = move_toward(z.x, car_x + side * 1.2, z.sp * dt)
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
                        if off > 1.2 and off < float(R.lunge_reach): tx = car_x + side * 1.2
                        sp *= 2.4
                    else: sp *= 0.3
                else:
                    tx = car_x + side * 1.2
                z.x = move_toward(z.x, tx, sp * dt)
            var dx: float = z.x - car_x
            # the trailer: anything that reaches its sides hangs on there and goes for the load
            if trailer and over != "arrive" and z.z > RunTrailer.Z0 and z.z < RunTrailer.Z1 and absf(z.x - trailer.x_at(z.z)) < 1.15 + z.r and trailer_grabs < int(C.trailer_max_grabs):
                z.st = "grabT"
                z.side = -1.0 if z.x < trailer.x_at(z.z) else 1.0
                z.oz = clampf(z.z, RunTrailer.Z0 + 0.4, RunTrailer.Z1 - 0.4)
                z.grip = float(c.grip)
                trailer_grabs += 1
                Sfx.play("grab", 0.1, 0.2)
            elif over != "arrive" and absf(dx) < 1.0 + z.r and z.z > -2.9 - z.r and z.z < 2.9 + z.r:
                if z.from != "B" and float(z.pz) < -2.1 and absf(dx) < 1.0 + z.r * 0.5:
                    if _ram(z, c) and grabs < int(R.max_grabs): grabs += 1
                elif grabs < int(R.max_grabs):      # (a car that is full has no room for another: it is left behind)
                    _grab(z, c, -1.0 if dx < 0.0 else 1.0)
                    grabs += 1
            elif z.z > 40.0:
                z.st = "dead"
        elif z.st == "grab":
            z.x = car_x + z.side * 1.22
            z.z = z.oz
            _hurt(float(c.grab_dps) * threat_t * float(Game.part("win").grab) * dt, _side_source(z.oz), z.side)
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
            if z.st != "veh" and absf(z.z) < 14.0 and absf(z.x - car_x) < 9.0:
                Sfx.play("big_groan" if z.big else "groan", 0.12, 0.9, 1.0, Vector3(z.x, 1.5, z.z))
                break
    # ----- guns
    gun_t -= dt
    hand_t -= dt
    back_t -= dt
    var firing: bool = fire_held or (Input.is_key_pressed(KEY_SPACE) and over == "")      # the FIRE button, or Space
    var muzzle := Vector3(car_x + 1.12, 1.18, -carriage.position.x if mode == "gun" and carriage else -0.6)      # from the gunner's seat a round leaves along the line you look down
    var gun_swing := 0.0          # 0 = stowed pointing forward, PI/2 = straight out the window
    var deployed := false
    if out_of_ammo:
        deployed = _gunner_handgun(C, muzzle)      # the window still comes down, for the handgun
    elif mode == "gun":
        deployed = true
        gun_swing = PI / 2.0 - aim.x
        var dir := Vector3(cos(aim.x) * cos(aim.y), sin(aim.y), -sin(aim.x) * cos(aim.y))
        if (aim_down or firing) and _mg_ready():
            _mg_shot()
            var hit = null
            var best := Game.gun_range()
            for z in zs:
                var center := bend.point(Vector3(z.x, 1.0, z.z))      # you aim at what you see
                var t := (center - muzzle).dot(dir)
                if t > 0.0 and t < best and (muzzle + dir * t).distance_to(center) < z.r + 0.55:
                    best = t
                    hit = z
            _tracer(muzzle, muzzle + dir * best, Color("ffd27a"), true)
            if hit != null: _damage(hit, Game.gun_damage())
    elif firing:
        if _mg_ready():
            _mg_shot()
            var lean := randf_range(-0.05, 0.05)
            var hit = null
            var best := Game.gun_range() * float(C.stowed_range_mult)
            # the gun sits on the side of the car but is set to cross in front of it, so what is dead ahead gets hit
            var line := func(d: float) -> float: return lerpf(muzzle.x, car_x, minf(1.0, d / float(R.stowed_cross))) + lean * d
            for z in zs:
                if z.z < -1.0 and -z.z < best and (absf(z.x - line.call(-z.z)) < z.r + 0.6 or (z.z > -float(R.stowed_cross) and absf(z.x - car_x) < 1.0 + z.r * 0.5)):
                    best = -z.z
                    hit = z
            _tracer(muzzle, Vector3(line.call(best) if hit == null else float(hit.x), 1.0, -best), Color("ffd27a"))
            if hit != null: _damage(hit, Game.gun_damage())
    else:                         # AI gunner covers the passenger side
        var tgt = _nearest(1.0, Game.gun_range() * float(R.ai_gunner_reach), muzzle.x, false, true)
        if tgt != null:
            deployed = true
            gun_swing = PI / 2.0 - atan2(-tgt.z, maxf(0.2, tgt.x + bend.at(tgt.z).x - muzzle.x))
            if _mg_ready():
                _mg_shot()
                _tracer(muzzle, Vector3(tgt.x, 1.0, tgt.z), Color("ffd27a"))
                if randf() < Game.gun_hit(): _damage(tgt, Game.gun_damage())
    if out_of_ammo and firing and mode == "drive":
        Sfx.play("empty", 0.05, 0.35)
        _say("OUT OF AMMO · THE GUNNER IS ON HIS HANDGUN", 1.2)
    if cool > 0.0:
        cool -= dt
        if cool <= 0.0: heat = 0.0
    elif gun_t < -float(R.belt_rest):
        heat = maxf(0.0, heat - Game.belt() * float(R.belt_recover) * dt)
    if gun_yaw: gun_yaw.rotation.y = lerp_angle(gun_yaw.rotation.y, -gun_swing, minf(1.0, dt * 12.0))
    if carriage: carriage.position.x = lerpf(carriage.position.x, -_rail() if (deployed and not out_of_ammo) else carriage_x, minf(1.0, dt * (40.0 if mode == "gun" else 6.0)))      # in your hands it keeps up with your aim, so the view never drifts behind the window posts
    if win: win.position.y = lerpf(win.position.y, win_y - (float(C.rig.window_drop) if deployed else 0.0), minf(1.0, dt * 6.0))
    if over == "" and bool(Game.part("handgun").on):      # driver's handgun, small ones on the left only. He has to get it out of the window first.
        var tgt = _nearest(-1.0, float(C.handgun_range), car_x, true, false)
        if tgt != null and rig.crew.driver_gun(bend.point(Vector3(tgt.x, 1.0, tgt.z))) and hand_t <= 0.0:
            hand_t = 1.0 / float(C.handgun_rate)
            rig.crew.shot("driver")
            _tracer(rig.crew.muzzle("driver"), Vector3(tgt.x, 1.0, tgt.z), Color("fff3c4"))
            Sfx.play("pistol", 0.08)
            if randf() < float(C.handgun_hit) + Game.aim_bonus(): _damage(tgt, float(C.handgun_damage))
    if armed_seat and over == "":      # an armed passenger shoots out the rear driver-side window
        var b: Dictionary = C.back_seat_gun
        var tgt = _nearest(-1.0, float(b.range), car_x, true, false)
        if tgt != null and rig.crew.armed_gun(bend.point(Vector3(tgt.x, 1.0, tgt.z))) and back_t <= 0.0:
            back_t = 1.0 / float(b.rate)
            rig.crew.shot("armed")
            _tracer(rig.crew.muzzle("armed"), Vector3(tgt.x, 1.0, tgt.z), Color("fff3c4"))
            Sfx.play("pistol", 0.1, 0.0, 0.9)
            if randf() < float(b.hit_chance) + Game.aim_bonus(): _damage(tgt, float(b.damage))
    for t in tracers:
        t.life -= dt
        if t.life <= 0.0:
            t.node.visible = false
            tracer_pool.append(t.node)
    tracers = tracers.filter(func(t): return t.life > 0.0)
    # ----- road events and pickups
    pickups.tick(dt, v)
    race.tick(dt, v)
    roadblock.tick(dt, v)
    raiders.tick(dt, v)
    # ----- scenery and signs (scripts/run_scenery.gd, scripts/run_signs.gd): both follow the miles driven
    scenery.tick(dt)
    signs.tick(dt)
    # ----- how it ends
    if over == "":
        if float(Game.state.health) <= 0.0:
            Game.state.health = 0.0
            over = "wreck"
            over_t = float(R.end_wait.wreck)
            _say("WRECKED", 3.0)
            Sfx.play("crash")
            Game.wreck_damage()
            rig.show_damage(self, 0.0)
        elif prog >= miles:
            over = "arrive"
            over_t = float(R.end_wait.arrive)
            for z in zs:      # the depot's guns clear whatever is still hanging on
                if z.st in ["grab", "grabT"]: _kill(z, false, "drop")
            _say("%s DEPOT" % Game.towns[run.to].name.to_upper(), 3.0)
        elif float(Game.state.gas) <= 0.0:
            over = "gas"
            over_t = float(R.end_wait.gas)
            _say("OUT OF GAS", 4.0)
    else:
        over_t -= dt
        if over_t <= 0.0 and not hud.has("done"):
            _summary()
    _camera(1.0 - pow(0.001, dt))
    crowd.tick(dt, v)
    bend.lay()
    _hud(dt)

# The closest zombie on one side of the car (side -1 = driver side, +1 = gun side) within reach, or null.
func _nearest(side: float, reach: float, from_x: float, small_only: bool, prefer_grabbers: bool):
    var tgt = null
    var best := reach
    for z in zs:
        if z.st == "wait" or (small_only and z.big):
            continue
        if (side > 0.0 and z.x < car_x + 0.4) or (side < 0.0 and z.x > car_x - 0.4):
            continue
        var d: float = Vector2(z.x - from_x, z.z).length() - (float(R.grabber_first) if prefer_grabbers and z.st in ["grab", "grabT"] else 0.0)
        if d < best:
            best = d
            tgt = z
    return tgt

# Out of machine gun ammo: the gunner shoots a handgun out the passenger window. Returns true while he is leaning out.
func _gunner_handgun(C: Dictionary, muzzle: Vector3) -> bool:
    var g: Dictionary = C.gunner_handgun
    var from := Vector3(car_x + 1.15, 1.27, 0.0)
    if mode == "gun":
        if (aim_down or fire_held or Input.is_key_pressed(KEY_SPACE)) and gun_t <= 0.0 and over == "":
            gun_t = 1.0 / float(g.rate)
            var dir := Vector3(cos(aim.x) * cos(aim.y), sin(aim.y), -sin(aim.x) * cos(aim.y))
            var hit = null
            var best := float(g.range)
            for z in zs:
                var center := bend.point(Vector3(z.x, 1.0, z.z))      # you aim at what you see
                var t := (center - from).dot(dir)
                if t > 0.0 and t < best and (from + dir * t).distance_to(center) < z.r + 0.5:
                    best = t
                    hit = z
            _tracer(from, from + dir * best, Color("fff3c4"), true)
            Sfx.play("pistol", 0.08)
            if hit != null: _damage(hit, float(g.damage))
        return true
    var tgt = _nearest(1.0, float(g.range), muzzle.x, false, true)
    if tgt == null:
        return rig.crew.gg > 0.0      # the window stays down until he is back inside
    if rig.crew.gunner_gun(bend.point(Vector3(tgt.x, 1.0, tgt.z))) and gun_t <= 0.0 and over == "":      # he has to draw and lean out first
        gun_t = 1.0 / float(g.rate)
        rig.crew.shot("gunner")
        _tracer(rig.crew.muzzle("gunner"), Vector3(tgt.x, 1.0, tgt.z), Color("fff3c4"))
        Sfx.play("pistol", 0.08)
        if randf() < float(g.hit_chance) + Game.aim_bonus(): _damage(tgt, float(g.damage))
    return true

# Every hit on the car goes through here: health comes off, the hit lands on a zone of the body, and anything
# that just dented, tore off or cracked is drawn (torn parts fly off behind the car).
func _hurt(amount: float, source: String, side: float) -> void:
    if over != "":      # the run is decided: the car takes no more damage while the summary is up
        return
    var head_on: bool = source in ["ram", "ram_big", "roadblock"]
    feel.hit(source, side)
    rig.crew.hit(0.0 if (head_on or source == "rear") else side, head_on, amount)
    hud_ctl.hit_from("front" if head_on else ("rear" if source == "rear" else ("left" if side < 0.0 else "right")))
    var changes: Array = Game.hit(amount, source, "L" if side < 0.0 else "R")
    if changes.is_empty():
        return
    rig.show_damage(self, float(Game.CFG.world_speed) * speed)
    for c in changes:
        if c.has("zone") and Game.zone_torn(c.zone):
            Sfx.play("panel_tear", 0.08, 0.2)
            _say("%s TORN OFF" % String(Game.CFG.damage.zones[c.zone].name).to_upper(), 1.8)
        elif c.has("glass"):
            Sfx.play("glass_shatter" if int(c.state) == 2 else "glass_crack", 0.08, 0.2)

# Which stretch of the car's side something is hanging on, front to back (z along the car, front is negative).
func _side_source(along: float) -> String:
    if along < -1.0: return "side_front"
    if along < 0.2: return "side_mid_front"
    if along < 1.2: return "side_mid_rear"
    return "side_rear"

func _hurt_trailer(amount: float) -> void:
    if over != "":
        return
    for j in Game.state.cargo.duplicate():
        if j.slot != "trailer":
            continue
        j.cond = float(j.cond) - amount
        if float(j.cond) <= 0.0:
            Game.state.cargo.erase(j)
            lost.append({"name": j.name, "why": "torn off the trailer"})
            _say("%s LOST · JOB FAILED" % j.name.to_upper(), 3.0)
            if trailer:
                trailer.queue_free()
                trailer = null

# You on the gun: it rides its rail toward where you aim (front or back), so you always look out through the open window
# instead of through the pillars. Metres along the road from the middle of the rail, negative = forward.
func _rail() -> float:
    return clampf(-sin(aim.x) * 0.75, -0.6, 1.0) if mode == "gun" else 0.0

# Sideways speed for this frame. The car has weight: it takes a moment to get going and it starts to straighten out before it is there,
# so it neither snaps to your thumb nor swings past the spot you steered to. Tires, gloves and stance set how hard it can turn.
func _steer(to_go: float, cap: float, dt: float) -> float:
    var grip: float = float(R.grip) * Game.steer()
    if absf(car_x) > ROAD_HALF - 0.3: grip *= float(R.grip_shoulder)
    if trailer: grip *= float(R.grip_towing)
    var want := minf(minf(cap, absf(to_go) * float(R.steer_spring)), sqrt(2.0 * grip * 0.8 * absf(to_go))) * signf(to_go)
    return move_toward(car_vx, want, grip * dt)

# The AI driver, while you are on the gun: keeps to a clear lane, and throws off what is hanging on.
func _ai_drive() -> void:
    var held := 0.0
    for z in zs:
        if z.st in ["grab", "grabT"]:
            z.held = float(z.get("held", 0.0)) + get_process_delta_time()
            held = maxf(held, z.held)
    ai_shaking = held > float(R.ai_shake_after) and mode == "gun"
    if ai_shaking:
        ai_shake_t -= get_process_delta_time()
        if ai_shake_t <= 0.0:
            ai_shake_t = 0.3
            ai_shake_dir = -ai_shake_dir
        if absf(car_x) > ROAD_HALF - 2.0: ai_shake_dir = -signf(car_x)
        car_tx = clampf(car_x + ai_shake_dir * 5.0, -ROAD_HALF + 0.6, ROAD_HALF - 0.6)
        ai_lane = _nearest_lane(car_x)
        return
    var danger := [0.0, 0.0, 0.0, 0.0]
    for z in zs:
        if z.st in ["walk", "wait"] and (z.from == "F" or z.big) and absf(z.x) < ROAD_HALF and z.z < 0.0 and z.z > (-70.0 if z.big else -45.0):
            var l := _nearest_lane(z.x)
            danger[l] += 6.0 if z.big else 0.8
            if z.big and mode == "gun":      # he passes the big ones on the gun side, where you can shoot them
                for i in range(4):
                    if i > l: danger[i] += 1.0
                    if absi(i - l) == 1: danger[i] += 2.0      # and gives them two lanes: they come sideways at you
    for lane in roadblock.blocked_lanes():
        danger[lane] += 100.0
    for lane in raiders.danger_lanes():
        danger[lane] += 60.0
    var best := ai_lane
    for i in range(4):
        if danger[i] + absf(i - ai_lane) * 0.6 < danger[best] + absf(best - ai_lane) * 0.6 - 0.3: best = i
    ai_lane = best
    car_tx = LANES[ai_lane]
    ai_brake = 1.0 if mode == "gun" and danger[ai_lane] >= 6.0 else 0.0      # nowhere clear to go: he lifts off, so it hurts less

func _camera(k: float) -> void:
    view = lerpf(view, 1.0 if mode == "gun" else 0.0, minf(1.0, k * 1.6))
    var room: Vector2 = raiders.camera() if raiders else Vector2.ZERO      # make room to see a raider, and to see the car over a trailer
    if trailer: room.y = maxf(room.y, float(R.tow_camera))
    cam_room = cam_room.lerp(room, minf(1.0, k * 0.5))
    var cv: Dictionary = R.cams[cam_view]      # the chase camera looks down a little, so the car sits above the wheel
    var chase_pos := Vector3(feel.follow_x * 0.8 + cam_room.x, float(cv.y) + cam_room.y * 0.42, float(cv.back) + cam_room.y + feel.back)      # it trails the car through a lane change
    var chase_look := Vector3(feel.follow_x * 0.9 + cam_room.x, float(cv.look_y), float(cv.look_z)) + bend.at(-float(R.look_into)) * float(R.look_share)      # it looks a little way into a bend and over a rise
    var dir := Vector3(cos(aim.x) * cos(aim.y), sin(aim.y), -sin(aim.x) * cos(aim.y))
    var seat := Vector3(car_x + 1.04, 1.17, -carriage.position.x if carriage else _rail()) - dir * (0.85 if gun_view == 0 else 1.0) + Vector3(0, 0.2 if gun_view == 0 else 0.26, 0)     # just behind the gun, looking down the barrel (the wide view sits a little further back)
    for id in ["Crew_Gunner", "Crew_Gunner_Arms"]:
        var crew := rig.part(id)
        if crew: crew.visible = view < 0.5
    cam.position = chase_pos.lerp(seat, view) + Vector3(2.6, 0.5, 0.0) * sin(view * PI)      # changing seats, it swings round outside the gun side instead of through the roof
    cam.look_at(chase_look.lerp(seat + dir * 20.0, view))
    cam.fov = lerpf(float(cv.fov), 62.0 if gun_view == 0 else float(R.gun_wide_fov), view)
    feel.camera(cam, view)
    if test_cam.size() == 6 and view < 0.5:
        cam.position = Vector3(car_x + test_cam[0], test_cam[1], test_cam[2])
        cam.look_at(Vector3(car_x + test_cam[3], test_cam[4], test_cam[5]))
        cam.fov = 40.0
    var g := rig.part("Gunner_Handgun")
    if g and view > 0.5:      # in the gunner seat the crew rig leaves his handgun to the camera: out of ammo, you look down it
        g.visible = float(Game.state.ammo) <= 0.0
        if g.visible:
            g.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).rotated(Vector3.UP, 0.0) * Basis(Vector3.UP, PI / 2.0), cam.position + dir * 0.5 - Vector3(0, 0.13, 0) + dir.cross(Vector3.UP) * 0.05)

func _hud(dt: float) -> void:      # the gauges draw themselves (scripts/run_hud.gd); this is only the line of text under them
    msg_t -= dt
    if msg_t <= 0.0 and over == "":
        var on_car := zs.any(func(z): return z.st == "grab")
        var on_trailer := zs.any(func(z): return z.st == "grabT")
        if (on_car or on_trailer) and mode == "drive":
            hud.msg.text = "SWERVE HARD TO SHAKE THEM OFF" if on_car else "THEY ARE ON THE TRAILER · SWERVE"
        else:
            hud.msg.text = "DRAG TO AIM · HOLD FIRE" if mode == "gun" and not (aim_down or fire_held) else ""
    if over != "" and not hud_ctl.touches.is_empty():
        hud_ctl.release_all()

func _highway_now() -> String:      # a trip can change highways at a junction town
    var at := 0.0
    for leg in run.legs:
        at += float(leg.miles)
        if prog < at:
            return String(leg.hwy)
    return String(run.legs[-1].hwy)

# The game pauses by itself when the app goes to the background or its window loses focus (a call, a notification).
func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_inside_tree() and not hud.is_empty():
        _pause()

func _summary() -> void:
    hud.done = true
    var card := RunSummary.new()
    hud.mid.get_parent().add_child(card)
    card.open(self)

func test_hook() -> void:      # testing:  -- --gunner --finish --race --roadblock --raider=kind --noammo --nogas --pickups --at=miles --calm
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--at="):       # --at=150  start this many miles into the trip (--at=0.5x = half way), to look at a stretch of road
            var where := a.trim_prefix("--at=")
            prog = clampf(float(where.trim_suffix("x")) * (miles if where.ends_with("x") else 1.0), 0.0, miles - 0.5)
            scenery.jump()
            signs.jump()
        if a == "--flat": bend.flat = true      # a straight, level road
        if a == "--calm":                # no zombies, events or raiders: a plain run, for looking at the road and counting draw calls
            calm = true
            zs.clear()
            race.at_miles = -1.0
            roadblock.at_miles = -1.0
            raiders.plan.clear()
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
        if a.begins_with("--raider="):      # --raider=bike | technical | rammer, optionally :hp share, e.g. --raider=technical:0.4
            var rd := a.trim_prefix("--raider=").split(":")
            raiders.force(rd[0])
            if rd.size() > 1: raiders.test_hp = float(rd[1])
            if rd.size() > 2: raiders.test_dir = rd[2]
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
            l.seat = a.trim_prefix("--seat=")
            rig.apply(l)
            armed_seat = l.seat == "armed"
        if a.begins_with("--spawn="):    # --spawn=L:4  small zombies about to reach that side of the car
            var sp := a.trim_prefix("--spawn=").split(":")
            for i in range(int(sp[1])):
                _spawn(false, sp[0])
                zs[-1].z = -14.0 - 7.0 * i
                zs[-1].x = car_x + (-1.0 if sp[0] == "L" else 1.0) * (3.0 + i)
        if a == "--boost": _boost()
        if a.begins_with("--view="): cam_view = clampi(int(a.trim_prefix("--view=")), 0, R.cams.size() - 1)      # --view=1  a chase camera
        if a == "--wide": gun_view = 1
        if a == "--brake": brake = 1.0
        if a.begins_with("--trailer="):      # --trailer=45  a trailer load at that condition, for the HUD's trailer lamp
            Game.state.cargo.append({"id": 990003, "name": "Test trailer", "slot": "trailer", "trailer": "box", "person": "", "fragile": false, "from": Game.state.at,
                "dest": run.to, "miles": miles, "pay": 100.0, "due": 99.0, "cond": float(a.trim_prefix("--trailer="))})
        if a.begins_with("--hold="): hud_ctl.press(a.trim_prefix("--hold="), true)      # --hold=fire  draws a button held down
        if a == "--cutaway": rig.cutaway()
        if a.begins_with("--cam="):      # --cam=x,y,z,lx,ly,lz  a fixed camera beside the car (offsets from the car), for looking at the crew
            test_cam = a.trim_prefix("--cam=").split_floats(",")
        if a == "--pickups":
            for kind in pickups.timers: pickups.timers[kind] = 0.0
