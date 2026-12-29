extends Node
# A film strip of the convertible in a real run, seen from beside the car: what his partner does while things happen. Needs a display (on a server: xvfb-run -a):
#   godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 640x640 res://tools/car_pipeline/convertible/ride.tscn -- --drive=convertible --do=left --out=/tmp/ride --every=6 --frames=120 [--fit=gun:2,roof:3] [--from=1.1,0.25,4.4] [--gun] [--dry] [--rounds=5]
# --do = left, right, back, ahead (zombies from there), bike, technical, turn (hard lane changes), rest, reload (an almost empty magazine), all, board (a raider on the trunk, --side=-1), round (with --gun: once all the way round)
# --track (with --gun): aim at whoever is there, --fire: and shoot. --from = where the camera stands (turn, height in radians, metres), --at = what it looks at. --eyes: the game's own picture instead, with its dash, and --guncam=0 or 1. Any car: --drive=<id>
var run
var a := {"do": "left", "out": "/tmp/ride", "every": "6", "frames": "120", "fit": "", "from": "1.1,0.25,4.4", "rounds": "", "start": "30", "guncam": "0", "at": "-0.45,1.25,0.25"}
func go(_t: String) -> void: pass
func _arg(k: String) -> bool: return OS.get_cmdline_user_args().has("--" + k)
func _ready() -> void:
    process_priority = -20
    for one in OS.get_cmdline_user_args(): if one.contains("="): a[one.get_slice("=", 0).trim_prefix("--")] = one.get_slice("=", 1)
    DirAccess.make_dir_recursive_absolute(a.out)
    _go.call_deferred()

func _cam(cam: Camera3D, _k: float) -> void:
    run.rig.nose_seen = true      # (in a run the guns in the nose are only drawn for a camera that sees them)
    var f: PackedStringArray = String(a.from).split(",")
    var mid: PackedStringArray = String(a.at).split(",")      # what stands in the middle of the picture, in car space
    var at: Vector3 = run.rig.body.global_transform * Vector3(float(mid[0]), float(mid[1]), float(mid[2]))
    var dir := Vector3(cos(float(f[0])) * cos(float(f[1])), sin(float(f[1])), sin(float(f[0])) * cos(float(f[1])))
    cam.position = run.rig.global_position + Vector3(at.x - run.car_x, at.y, at.z) + Basis(Vector3.UP, PI / 2.0) * dir * float(f[2])
    cam.look_at(run.rig.global_position + Vector3(at.x - run.car_x, at.y, at.z))
    cam.fov = 34.0
    cam.near = 0.1
    cam.cull_mask = 1 | CarRig.ON_CAR

func _spawn(from: String, n: int) -> void:
    for i in range(n):
        run._spawn(i % 5 == 4, {"left": "L", "right": "R", "back": "B", "ahead": "F"}[from])
        var z: Dictionary = run.zs[-1]
        z.x = run.car_x + {"left": -5.0, "right": 5.0, "back": 0.6, "ahead": -0.4}[from] + randf_range(-2.0, 2.0)
        z.z = {"left": -8.0, "right": -8.0, "back": 9.0, "ahead": -26.0}[from] + randf_range(-4.0, 4.0) - (12.0 if from == "ahead" else 0.0) * i
        z.st = "walk"

# On the gun: stay on the raiders, or on the zombie that is nearest
func _track() -> void:
    var v = run.raiders.first()
    var at := Vector3.ZERO
    if v: at = run.bend.point(Vector3(v.x, 1.35, v.z))
    else:
        var best := 1e9
        for z in run.zs:
            var d := Vector2(z.x - run.car_x, z.z).length()
            if z.st == "dead" or d > best: continue
            best = d
            at = run.bend.point(Vector3(z.x, 1.2, z.z))
        if best > 1e8: return
    run.aim = run.guns.aim_at(at)

func _go() -> void:
    seed(11)
    Game.new_game("FLG")
    Game.state.cash = 999999.0
    for pair in String(a.fit).split(",", false): for i in range(1, int(pair.get_slice(":", 1)) + 1): Game.buy_part(pair.get_slice(":", 0), i)
    Game.state.ammo = Game.ammo_max()
    Game.state.at = "FLG"
    Game.pending_run = Game.route("FLG", "ABQ")
    Game.state.settings.gun_cam = int(a.guncam)
    run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    run.calm = true
    for one in ["race", "roadblock", "packs"]: run.get(one).at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = run.miles * 0.3
    run.bend.flat = true
    run.scenery.jump()
    run.signs.jump()
    if not _arg("eyes"): run.takeover = _cam
    run.hud_ctl.visible = _arg("eyes")
    RenderingServer.render_loop_enabled = false      # (needs --fixed-fps: only the pictures that are kept get drawn)
    for i in range(int(a.start)): await get_tree().process_frame
    if _arg("gun"): run._swap_seat()
    if _arg("dry"): Game.state.ammo = 0.0
    if a.rounds != "": run.heat = Game.belt() - float(a.rounds)
    match String(a.do):
        "left", "right", "back", "ahead": _spawn(a.do, 6)
        "all": for d in ["left", "right", "back", "ahead"]: _spawn(d, 2)
        "bike", "technical": run.raiders.spawn(a.do, {"quiet": true})
        "board":      # a raider jumps on the trunk
            run.raiders.spawn("bike", {"quiet": true})
            var b = run.raiders.first()
            b.x = run.car_x + 2.4 * float(a.get("side", "1"))
            b.z = 3.0
            run.raiders.board(b, b.people[-1], true)
            run.raiders.boarders[-1].side = float(a.get("side", "1"))
        "reload":
            run.heat = Game.belt() - 4.0
            _spawn("right", 4)
    var n := 0
    var P: PartnerRig = run.rig.crew.him if run.guns.partner else null
    for i in range(int(a.frames)):
        if a.do == "round": run.aim = Vector2(wrapf(PI / 2.0 - TAU * i / float(a.frames), -PI, PI), -0.03)
        if a.do == "turn": run.car_tx = 3.6 if (i / 26) % 2 == 0 else -3.6
        if _arg("track"): _track()
        if _arg("fire"): run.fire_held = i % 12 < 6
        if i % int(a.every) == 0:
            RenderingServer.render_loop_enabled = true
            await get_tree().process_frame
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [a.out, a.do, n], 0.92)
            if P: print("RIDE %2d  %-4s faces %4.0f wants %4.0f  up %.2f rest %.2f duck %.2f hold %.2f sway %.2f  points %5.1f  mag %3.0f/%3.0f cool %.1f  target %s  z %d" % [n, P.mode, RunPartner.round_deg(P.turn.x), P.goal, P.h.x, P.c.x, P.d.x, P.g.x, P.hard, rad_to_deg(P.pitch), Game.belt() - run.heat, Game.belt(), run.cool, run.guns.partner.tgt.st if run.guns.partner.tgt else "none", run.zs.size()])
            RenderingServer.render_loop_enabled = false
            n += 1
        await get_tree().process_frame
    get_tree().quit()
