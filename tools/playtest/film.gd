extends Node
# Films a driving situation as a row of still frames, so motion can be judged without a Mac:
#   xvfb-run -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 res://tools/playtest/film.tscn -- --scene=swerve --out=/tmp/film
# Writes <out>/<scene>_000.jpg and so on (every 3rd frame, 10 a second), and prints what the renderer drew.
# Scenes are in _scene(). --list prints them. Each one is: set the game up, then call the player's hands every frame.

var EVERY := 3
var run
var scene := "drive"
var out := "/tmp/film"
var car := 0.0
var road := "FLG:ABQ"
var f := 0
var at := -1.0      # --at=miles  start there
var in_bend := false      # --bend  start any scene in the tightest bend of the trip
var gun := false    # --gun  watch from the gunner's seat (he holds his aim straight out)
var gun_cam := 0   # --guncam=1  which of the gunner's views (the car's file, gunner.views); --guncam=2 goes from one to the other all the time
var arms := false   # --arms   print how far the gunner's arms go into the door, and how fast his elbows jump, over the whole film
var arm_in := []
var arm_jump := []
var arm_was := {}
var track := false  # --track  from the gunner's seat: swing on to whatever is nearest on the gun side and shoot it, as a player does
var flat := false   # --flat  a straight, level road
var tow := false              # --tow: with a trailer on
var load_as := ""   # --load="Flatbed:Old cedar logs"  a trailer of that type with that on it
var fit := ""       # --fit=headgun:2,front:3  own and fit these parts
var pack := 5       # --pack=3  bikes in the pack scenes
var record := ""    # --record=file.json  no pictures: write the raiders' movement down instead (recorder.gd), for the Dev Tool
var tapes           # the recorder
var region := "heartland"      # --region=south  whose boss, in the boss scenes
var bot: BossBot
var long := 0                  # --frames=900  film this many frames
var view := -1      # --view=3  film through this driver's camera (Game.cams())
var cam := ""       # --cam=x,y,z,lx,ly,lz  a fixed camera beside the car (offsets from it)
var how := ""                  # --how=roll  how the car goes in the wreck scene: roll or spin
var keep := []                 # --keep=45,60  only these frames, as PNG at full size (the App Store pictures: tools/ios/store_shots.sh)
var quiet := false             # --quiet  no first-time hints
var body := ""                 # --body=van  what the raiders' gun truck looks like: technical (when it is recorded), buggy, van or boat
var paint := ""                # --paint="Sunset orange"  --livery=Stripes  --extras=horns,sidepipes  how the car looks
var livery := ""
var near := 44.0               # --near=26  roadblock_fuel and roadblock_gun: shoot the drums from this many metres, with no zombies at the block and no brass (for a still)
var fire_from := 1000000       # --fire=120  the pack scenes: the crew holds its fire up to this frame (without it to the end)
var finish := ""               # --finish=high  how the paint shines (CFG.finishes)
var extras := []
var what := "pile"             # the hazard scene: --what=heli  what lies in the road (CFG.hazards.kinds or .bits), --row=1 its first lane, --die=3 which one of its kind, --fuel with fuel in front of it, --off=170 metres ahead
var row := 0
var die := 1
var fuel := false
var off := 170.0
var does := "pass"             # --do=pass | hit | scrape | shoot | gun  steer round it, into it, along it, shoot the fuel from the driver's seat or from the gunner's
var lies := {}
var draws := []
var tris := []

const SCENES := ["drive", "swerve", "brake", "push", "shoulder", "cam_close", "cam_high", "gunner", "swap", "z_front", "z_left", "z_right", "z_back", "z_big", "z_big_shot", "trailer", "trailer_grab",
    "bike", "bike_swerve", "technical", "technical_wreck", "rammer_rear", "rammer_front", "rammer_swipe", "rammer_block", "rammer_push", "rammer_swipe_out", "rammer_block_out", "rammer_push_out", "rammer_fight", "technical_gunner", "technical_driver", "bike_pillion", "bike_rider", "smg_pillion", "smg_rider", "rammer_driver", "bodies",
    "pack", "pack_bats", "pack_pincer", "pack_ahead_caltrops", "pack_ahead_oil", "pack_ahead_bottle", "pack_leap", "pack_hit_run", "pack_smg", "bike_side", "bike_rear", "bike_head", "bike_tail", "flatbed", "flatbed_men", "flatbed_driver", "race", "roadblock", "roadblock_hit", "pickups", "noammo", "boost", "lowhealth", "tearing", "lookchange",
    "start", "arrive", "wreck", "gas", "busy", "crowd", "crowd_gun",
    "bend_right", "bend_left", "crest", "dip", "exit", "bend_gunner",
    "nose", "nose_ai",
    "boss", "boss_road", "boss_exit", "boss_zombies", "boss_bikes", "boss_gunmen", "boss_swing", "boss_mines", "boss_last", "boss_crash", "boss_lost", "boss_busy",
    "hazard", "look_wreck", "quiet_on", "quiet_off", "depart", "exit_stop", "exit_take", "exit_pass", "exit_low", "exit_gunner"]

func go(_to: String) -> void: pass

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a == "--list":
            print(" ".join(SCENES))
            get_tree().quit()
            return
        if a.begins_with("--scene="): scene = a.trim_prefix("--scene=")
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--car="): car = float(a.trim_prefix("--car="))
        if a.begins_with("--road="): road = a.trim_prefix("--road=")
        if a.begins_with("--at="): at = float(a.trim_prefix("--at="))
        if a == "--gun": gun = true
        if a.begins_with("--guncam="): gun_cam = int(a.trim_prefix("--guncam="))
        if a.begins_with("--every="): EVERY = int(a.trim_prefix("--every="))      # --every=1  keep every frame
        if a == "--flat": flat = true
        if a == "--track": track = true
        if a == "--arms": arms = true
        if a == "--tow": tow = true
        if a.begins_with("--load="): load_as = a.trim_prefix("--load=")
        if a.begins_with("--fit="): fit = a.trim_prefix("--fit=")
        if a.begins_with("--view="): view = int(a.trim_prefix("--view="))
        if a.begins_with("--cam="): cam = a.trim_prefix("--cam=")
        if a.begins_with("--record="): record = a.trim_prefix("--record=")
        if a.begins_with("--pack="): pack = int(a.trim_prefix("--pack="))
        if a == "--bend": in_bend = true
        if a.begins_with("--how="): how = a.trim_prefix("--how=")
        if a.begins_with("--region="): region = a.trim_prefix("--region=")
        if a.begins_with("--what="): what = a.trim_prefix("--what=")
        if a.begins_with("--row="): row = int(a.trim_prefix("--row="))
        if a.begins_with("--die="): die = int(a.trim_prefix("--die="))
        if a.begins_with("--off="): off = float(a.trim_prefix("--off="))
        if a == "--fuel": fuel = true
        if a.begins_with("--do="): does = a.trim_prefix("--do=")
        if a.begins_with("--frames="): long = int(a.trim_prefix("--frames="))
        if a.begins_with("--keep="): keep = Array(a.trim_prefix("--keep=").split(",")).map(func(n): return int(n))
        if a == "--quiet": quiet = true
        if a.begins_with("--body="): body = a.trim_prefix("--body=")
        if a.begins_with("--paint="): paint = a.trim_prefix("--paint=")
        if a.begins_with("--livery="): livery = a.trim_prefix("--livery=")
        if a.begins_with("--fire="): fire_from = int(a.trim_prefix("--fire="))
        if a.begins_with("--near="): near = float(a.trim_prefix("--near="))
        if a.begins_with("--finish="): finish = a.trim_prefix("--finish=")
        if a.begins_with("--extras="): extras = Array(a.trim_prefix("--extras=").split(","))
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

func _own(slot: String, i: int) -> void:
    Game.state.cash = 999999.0
    for k in range(1, i + 1): Game.buy_part(slot, k)

func _job(slot: String, person := "", fragile := false) -> void:
    Game.state.cargo.append({"id": 900 + Game.state.cargo.size(), "name": {"trailer": "Lumber", "trunk": "Medicine crate", "seat": "Passenger"}[slot], "slot": slot, "trailer": "Box" if slot == "trailer" else "",
        "person": person, "fragile": fragile, "from": Game.state.at, "dest": "ABQ", "miles": 325.0, "pay": 300.0, "due": 99.0, "cond": 100.0})

func _go() -> void:
    seed(7)
    Game.new_game("FLG")
    if load_as != "": tow = true
    if tow or scene in ["trailer", "trailer_grab", "busy"]: _job("trailer")
    if load_as != "":
        Game.state.cargo[-1].trailer = load_as.get_slice(":", 0)
        Game.state.cargo[-1].name = load_as.get_slice(":", 1)
    if scene in ["busy"]: _job("seat", "armed")
    if scene in ["boost", "busy"]: _own("boost", 1)
    if scene in ["z_left", "bike", "busy"]: _own("handgun", 1)
    if car > 0.0:
        for s in Game.slots(): _own(s, int(round((Game.CFG.slots[s].parts.size() - 1) * car)))
    for pair in fit.split(",", false): _own(pair.get_slice(":", 0), int(pair.get_slice(":", 1)))
    if scene in ["nose", "nose_ai"] and Game.fitted("headgun") == 0: _own("headgun", 2)
    if scene == "hazard":      # (on any road)
        Game.state.gates = Game.regions.guarded()
        Game.gates_changed()
    if quiet: Game.state.settings.hints = false
    if paint != "": Game.state.paint = Game.paint_named(paint)
    if livery != "": Game.state.livery = livery
    if finish != "": Game.state.finish = finish
    for x in extras:
        Game.state.extras.append(x)
        Game.state.extras_on.append(x)
    Game.state.cash = 500.0
    Game.state.health = Game.max_health()
    Game.state.gas = Game.tank_gal()
    if car > 0.0: Game.state.ammo = Game.ammo_max()
    var ends := road.split(":")
    if scene == "lookchange": ends = "ABQ:AMA".split(":")
    if ends.size() < 2: ends = ["FLG", "ABQ"]
    Game.state.at = ends[0]
    if scene in ["exit_take", "exit_pass", "exit_low"] and road == "FLG:ABQ": ends = ["FLG", "AMA"]      # past Albuquerque
    Game.pending_run = Game.route(ends[0], ends[1])
    if scene.begins_with("boss"):
        Game.state.stats.miles = 2000.0
        Game.pending_run = BossBot.stage(region)
    Game.pending_run.depart = scene == "depart"
    run = load("res://tools/playtest/probe_run.gd").new()
    add_child(run)
    if OS.get_cmdline_user_args().has("--same=1"):      # the dice for looks fall the same way every time too, as in balance.tscn: to compare two builds picture by picture
        for one in [run.feel, run.crowd, run.cams.cabin, run.wreck, run.raiders, run.shots, run.rockets, run.blast, run.boss.mines]:
            if one != null and one.get("rng") is RandomNumberGenerator: one.rng.seed = 5
        run.hazards.dice.seed = 5
    run.calm = not scene in ["busy"]
    run.raiders.test_body = body if body != "" or record == "" else "technical"
    if view >= 0: run.cam_view = view
    if cam != "": run.test_cam = cam.split_floats(",")
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    if not scene in ["start", "depart"]:
        run.speed = Game.top_speed()
        run.prog = run.miles * 0.3
        if scene == "lookchange": run.prog = 230.4
        if at >= 0.0: run.prog = at
        _find()
        if flat: run.bend.flat = true
        run.scenery.jump()
        run.signs.jump()
        for i in range(20): await get_tree().process_frame
    var frames: int = _scene()
    if gun_cam == 1: run.gunview.next()
    if long > 0: frames = long
    if gun: run._swap_seat()
    var name_out := scene + ("_gun" if gun else "") + ("_bend" if in_bend else "")
    if record != "":
        tapes = load("res://tools/playtest/recorder.gd").new()
        tapes.run = run
        for i in range(frames):
            _hands(i)
            await get_tree().process_frame
            if i % 2 == 0: tapes.take()
        tapes.save(record)
        return get_tree().quit()
    if not keep.is_empty():
        frames = int(keep.max()) + 1
        EVERY = 1000000
    for i in range(frames):
        _hands(i)
        if track and run.mode == "gun": _track()
        if gun_cam == 2 and run.mode == "gun" and i % 75 == 74: run.gunview.next()
        if arms: _arms(i)
        RenderingServer.render_loop_enabled = i % EVERY == 0 or keep.has(i)      # only the frames that are kept are drawn
        await get_tree().process_frame
        if keep.has(i):
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [out, name_out, i])
        if i % EVERY == 0:
            await RenderingServer.frame_post_draw
            draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
            tris.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
            get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [out, name_out, i / EVERY], 0.85)
            if run.hud.has("done") and i > 30 and scene != "boss_lost": break
    if scene.begins_with("crowd") and run.get("crowd") != null:      # what the crowd costs the processor, with every ragdoll in use
        for i in range(7): run._kill(run.zs[i], false, "ram", 1.0)
        await get_tree().process_frame
        var t0 := Time.get_ticks_usec()
        for i in range(200): run.crowd.tick(0.0, 30.0)
        print("FILM crowd upkeep: %.2f ms a frame for %d zombies and %d ragdolls; physics %.2f ms a step" % [(Time.get_ticks_usec() - t0) / 200000.0, run.zs.size(), run.crowd.dolls.size(), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
    draws.sort()
    tris.sort()
    if arms:
        arm_in.sort_custom(func(a, b): return a[0] > b[0])
        arm_jump.sort_custom(func(a, b): return a[0] > b[0])
        print("FILM arms: in the door %d times, worst %s" % [arm_in.size(), str(arm_in.slice(0, 4))])
        print("FILM arms: elbow jumps most %s" % str(arm_jump.slice(0, 6)))
    print("FILM %s: %d pictures, draw calls %d middle %d most, triangles %d middle %d most, health %d, kills %d, over '%s', zombies %s, hurt %s" % [scene, draws.size(), draws[draws.size() / 2], draws[-1],
        tris[tris.size() / 2], tris[-1], int(Game.state.health), run.kills, run.over, str(run.log_out), str(run.log_hurt)])
    if run.raiders.seen.size() > 0: print("FILM raiders: seen %s" % str(run.raiders.seen))
    if run.raiders.seen.size() > 0: print("FILM raiders: events %s" % str(run.events))
    get_tree().quit()

func _arms(i: int) -> void:
    if i < 10: return
    for hit in RunGunView.arms_in_door(run.rig): arm_in.append([hit[1], hit[0], i, run.aim, hit[2]])
    for a in run.rig.crew.GN.arms:
        if arm_was.has(a.s): arm_jump.append([((a.el - a.wrist) as Vector3).distance_to(arm_was[a.s]), a.s, i, run.aim])
        arm_was[a.s] = a.el - a.wrist

func _turn(t: Dictionary) -> void:      # a gun that turns all the way round, a step nearer to it
    run.guns.aim_toward(run.guns.aim_at(run.bend.point(run.guns._mid(t))), 0.1, 0.05)

func _track() -> void:
    if not run.guns.one_side:
        var t = run.guns.pick(30.0)
        run.aim_down = t != null and run.guns.aim_off(run.guns.aim_at(run.bend.point(run.guns._mid(t)))) < 0.15
        if t != null: _turn(t)
        return
    var best = null
    for z in run.zs:
        if z.x < run.car_x + 0.3 or absf(z.z) > 30.0: continue
        if best == null or Vector2(z.x - run.car_x, z.z).length() < Vector2(best.x - run.car_x, best.z).length(): best = z
    run.aim_down = false
    if best == null: return
    var d: Vector3 = run.bend.point(run.guns._mid(best)) - run.guns.aim_from()
    var want := Vector2(clampf(atan2(-d.z, maxf(0.02, d.x)), -1.3, 1.5), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.25, 0.3))
    run.aim = run.aim.move_toward(want, 0.08)
    run.aim_down = run.aim.distance_to(want) < 0.15

# The scenes about the road's shape start just before the strongest bend, rise or dip of the trip, or an exit.
func _find() -> void:
    var mpm: float = run.scenery.metres_per_mile
    var b = run.bend
    if scene in ["bend_right", "bend_left", "bend_gunner"] or in_bend:
        var want := -1.0 if scene == "bend_left" else 1.0
        var best = null
        for q in b.bends:
            if float(q.r) * want > 0.0 and float(q.from) > 250.0 and (best == null or absf(q.r) < absf(best.r)): best = q
        if best: run.prog = (float(best.from) + (20.0 if in_bend else -30.0)) / mpm
    elif scene in ["crest", "dip"]:
        var most := 0.0
        for i in range(150, b.slope.size() - 500):
            var k: float = (b.slope[i + 40] - b.slope[i - 40]) * (-1.0 if scene == "crest" else 1.0)
            if k > most:
                most = k
                run.prog = maxf(0.0, (i * b.GRAIN - 170.0) / mpm)
    elif scene == "exit" and not run.track.exits.is_empty():
        run.prog = float(run.track.exits[0].at) - 150.0 / mpm

func _z(big: bool, from: String, x: float, z: float) -> void:
    run._spawn(big, from)
    run.zs[-1].x = x
    run.zs[-1].z = z

# Sets the situation up; returns how many frames to film.
func _scene() -> int:
    var x: float = run.car_x
    match scene:
        "look_wreck":      # the road director's burnt car on the shoulder (scripts/run_director.gd)
            for i in range(400):
                var at: Dictionary = run.director._shoulder()
                if not at.is_empty():
                    run.director._wreck(at)
                    break
                run.prog += 10.0 / run.scenery.metres_per_mile
            run.scenery.jump()
            run.signs.jump()
            return 270
        "quiet_on", "quiet_off":      # the same long lull with the road director and without: nothing is due by itself for eleven seconds, then as usual
            run.calm = false
            run.director.C.on = scene == "quiet_on"
            run.director.C.lets_be = 0.0
            run.director.quiet = 0.0
            run.director.rng.seed = 3
            run.spawn_small = 11.0 * float(Game.CFG.small_rate)
            run.spawn_big = 1e9
            run.pickups.timers.gas = 26.0
            return 540
        "cam_close": run.cam_view = 1
        "cam_high": run.cam_view = 2
        "gunner":
            run._swap_seat()
            for i in range(4): _z(i == 2, "R", 12.0 + i, -20.0 - 12.0 * i)
            return 120
        "swap": return 110
        "bend_gunner":
            run._swap_seat()
            for i in range(5): _z(i == 2, "R", 10.0 + i, -50.0 - 14.0 * i)
            return 180
        "bend_right", "bend_left", "crest", "dip", "exit":
            for i in range(5): _z(i == 3, "F", [-5.5, 5.5, -1.85, 1.85, 5.5][i], -70.0 - 22.0 * i)
            return 270
        "z_front":
            for i in range(4): _z(false, "F", x + [0.0, 0.5, -2.5, 3.0][i], -50.0 - 22.0 * i)
            return 120
        "z_left":
            for i in range(3): _z(false, "L", x - 8.0, -35.0 - 14.0 * i)
            return 170
        "z_right":
            for i in range(3): _z(false, "R", x + 9.0, -60.0 - 18.0 * i)
            return 170
        "z_back":
            for i in range(3): _z(false, "B", x - 2.0 + 2.0 * i, 14.0 + 3.0 * i)
            return 200
        "z_big", "z_big_shot":
            _z(true, "F", x, -80.0)
            return 110
        "trailer": return 90
        "nose", "nose_ai":      # the headlight guns: things ahead, and one on the gun side for the gunner
            if scene == "nose_ai": run._swap_seat()
            for i in range(5): _z(i == 2, "F", x + [0.2, -0.6, 0.0, 0.8, -0.3][i], -38.0 - 13.0 * i)
            for i in range(2): _z(true, "R", x + 8.0, -22.0 - 20.0 * i)
            return 170
        "trailer_grab":
            for i in range(3): _z(false, "L", x - 3.0, -14.0 - 5.0 * i)
            return 170
        "bike", "bike_swerve":
            run.raiders.force("bike")
            return 300 if scene == "bike" else 200
        "technical", "technical_wreck":
            run.raiders.force("technical")
            run.raiders.test_hp = 0.15 if scene == "technical_wreck" else 1.0
            return 300
        "technical_gunner", "technical_driver":
            run.raiders.force("technical")
            return 720 if scene == "technical_gunner" else 330
        "smg_pillion", "smg_rider":
            run.raiders.spawn("bike_smg")
            return 480 if scene == "smg_pillion" else 270
        "rammer_driver":
            run.raiders.test_dir = "rear"
            run.raiders.force("rammer")
            return 300
        "bike_pillion", "bike_rider":
            run.raiders.spawn("bike")
            return 540 if scene == "bike_pillion" else 270
        "pack", "pack_bats", "pack_pincer", "pack_leap", "pack_hit_run", "pack_smg", "pack_ahead_caltrops", "pack_ahead_oil", "pack_ahead_bottle":
            # --pack=3 sets how many. "pack" goes through its own plan; the others start the named tactic and stay on it
            var n := maxi(pack, 1)
            var kinds := []
            for i in range(n): kinds.append("bike_smg" if scene == "pack_smg" or (scene in ["pack", "pack_hit_run"] and i % 3 == 1) else "bike")
            run.raiders.test_drop = scene.trim_prefix("pack_ahead_") if scene.begins_with("pack_ahead") else ""
            var p: RaiderPack = run.raiders.spawn_pack(n, {"kinds": kinds})
            return 900 if scene == "pack" else 420
        "bike_side", "bike_rear", "bike_head", "bike_tail": return 170
        "flatbed", "flatbed_men", "flatbed_driver":
            run.raiders.force("flatbed")
            return {"flatbed": 420, "flatbed_men": 660, "flatbed_driver": 330}[scene]
        "shoot", "shoot_hot", "shoot_miss", "shoot_drive":      # you on the gun: zombies on the gun side; --fit=gun:3,ammo:2 for other guns
            if scene != "shoot_drive": run._swap_seat()
            for i in range(9): _z(i % 4 == 3, "R", x + 5.0 + (i % 3) * 1.6, -3.0 - 4.0 * i)
            return 240
        "bodies": return 150      # the most bodies a run can have on the road: raiders and zombies
        "rammer_rear", "rammer_front":
            run.raiders.test_dir = scene.trim_prefix("rammer_")
            run.raiders.test_moves = ["charge"]
            run.raiders.force("rammer")
            return 420
        "rammer_swipe", "rammer_block", "rammer_push", "rammer_swipe_out", "rammer_block_out", "rammer_push_out":      # (_out: the player does the right thing)
            run.raiders.test_dir = "rear"
            run.raiders.test_moves = [scene.split("_")[1]]
            run.raiders.force("rammer")
            return 480
        "rammer_fight":
            run.raiders.test_dir = "rear"
            run.raiders.force("rammer")
            return 1500
        "race", "race_draft":
            run.race.at_miles = run.prog
            run.race.stake = 80.0
            return 330 if scene == "race" else 930
        "hazard":
            var big: bool = Game.CFG.hazards.kinds.has(what)
            lies = run.hazards.put({"d": 0.0, "big": big, "kind": what, "seed": 7919 * die, "look": run.scenery.look_now()}, -off, {"row": range(row, row + int(Game.CFG.hazards.kinds[what].lanes)) if big else [row], "barrel": fuel, "crowd": false})
            return int((off + 60.0) / run.road_v() * 30.0) + 20
        "roadblock", "roadblock_hit", "roadblock_fuel", "roadblock_gun":
            run.roadblock.C = Game.CFG.roadblock.duplicate(true)
            run.roadblock.C.fuel.chance = 0.0 if scene == "roadblock_hit" else 1.0
            if near != 44.0:
                run.roadblock.C.zombies = [0, 0]
                run.shots.brass.layers = 0      # no shells in the air either
            run.roadblock.at_miles = run.prog
            return 300
        "pickups":
            for k in run.pickups.timers: run.pickups.timers[k] = 0.0
            return 230
        "noammo":
            Game.state.ammo = 0.0
            for i in range(3): _z(false, "R", x + 6.0, -50.0 - 18.0 * i)
            return 200
        "lowhealth":
            Game.state.health = Game.max_health() * 0.12
            run.rig.show_damage(run, 0.0)
            return 60
        "start": return 120
        "crowd", "crowd_gun":      # the most zombies a run can put on screen: 8 hanging on, 18 more round the car and up the road
            if OS.get_cmdline_user_args().has("--no-ring"): run.rockets.ring.layers = 0      # (a still without the rockets' yellow ring)
            run.cool = 1e9
            Game.state.health = 1e6
            if scene == "crowd_gun": run._swap_seat()
            for i in range(26):
                _z(i % 4 == 3, "L" if i % 2 == 0 else "R", x + (-1.0 if i % 2 == 0 else 1.0) * (1.15 if i < 8 else 2.4 + (i % 5) * 1.3), -1.6 + (i / 2) * 1.1 if i < 8 else -6.0 - (i - 8) * 3.0)
            return 60
        # the boss. "boss": the whole fight with the test driver at the wheel; the others start the named attack over and over, or jump to that part
        "boss", "boss_road", "boss_exit", "boss_zombies", "boss_bikes", "boss_gunmen", "boss_swing", "boss_mines", "boss_last", "boss_crash", "boss_lost", "boss_busy":
            bot = BossBot.new(run)
            BossBot.skip_to_fight(run, 700.0 if scene in ["boss_road", "boss_exit"] else 150.0)
            bot.fight = scene in ["boss", "boss_last", "boss_crash"]
            return {"boss": 3600, "boss_road": 700, "boss_exit": 620, "boss_last": 700, "boss_crash": 420, "boss_lost": 520}.get(scene, 420)
        "depart": return 240
        "exit_stop", "exit_take", "exit_pass", "exit_low", "exit_gunner":      # the last 14 seconds before a depot: a stop you must make, or Albuquerque on the way to Amarillo
            var r: Dictionary = run.exits.depots[0]
            run.prog = (float(r.from) - 330.0) / run.ramps.mpm
            for s in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: s.jump()
            if scene == "exit_low": Game.state.gas = Game.gallons_for((float(r.at) + 900.0) / run.ramps.mpm - run.prog)
            elif scene == "exit_take": Game.state.gas = Game.tank_gal() * 0.45
            Game.state.health = Game.max_health() * 0.62
            _job("trunk", "", true)
            Game.state.cargo[-1].cond = 80.0
            if scene == "exit_gunner": run._swap_seat()
            return 560 if scene in ["exit_pass", "exit_low"] else 640
        "arrive": run.prog = run.miles - run.mi_per_sec * 5.0
        "wreck": Game.state.health = 4.0
        "gas": Game.state.gas = 0.12
        "busy":
            run.raiders.plan.append({"at": 0.0, "kind": "technical"})
            for i in range(7): _z(i % 3 == 2, ["L", "R", "F"][i % 3], x + [-7.0, 8.0, 0.0][i % 3], -30.0 - 9.0 * i)
            return 240
    if scene in ["arrive", "wreck", "gas"]:
        if scene == "wreck": _z(true, "F", x, -70.0)
        if scene == "gas": return 330
        return 250
    return 90

# What the player does on frame i.
func _hands(i: int) -> void:
    var r = run.raiders.first()
    match scene:
        "bend_right", "bend_left", "crest", "dip", "exit": run.car_tx = 1.85      # held in its lane
        "boss", "boss_road", "boss_exit", "boss_zombies", "boss_bikes", "boss_gunmen", "boss_swing", "boss_mines", "boss_last", "boss_crash", "boss_lost", "boss_busy":
            var b: RunBoss = run.boss
            if scene == "boss_exit" and run.over == "" and run.exits.metre() > float(b.exit.from) + 30.0: run.car_tx = 12.0
            elif not bot.hands(1.0 / 30.0): run.car_tx = 1.85
            if scene == "boss_crash" and b.state == "last" and not b.hauler.driver.is_empty(): b.hauler.driver.hp = minf(b.hauler.driver.hp, 40.0)
            if b.state != "fight": return
            var what: String = scene.trim_prefix("boss_")
            if what in ["zombies", "bikes", "gunmen", "swing"]:
                b.lead_left = [what]
                b.mine_next = 9.0
                b.next = minf(b.next, 0.6)
            elif what == "mines":
                b.next = 9.0
                b.mine_next = minf(b.mine_next, 1.0)
            elif what == "busy":      # everything he has, on a car that only drives
                b.next = minf(b.next, 0.2)
                b.mine_next = minf(b.mine_next, 0.8)
                Game.state.health = Game.max_health()
            elif what in ["last", "crash"] and b.hauler.left() > 0 and b.t > 0.5:
                for k in b.hauler.spots: b.hauler.break_spot(k)
            elif what == "lost" and b.t > 4.0: Game.state.health = minf(Game.state.health, 1.0)

        "wreck":
            if i == 75 and gun: run._hurt(99999.0, "ram_big", 0.0)      # (the AI driver would steer round the big one)
            if how != "" and run.over == "wreck":
                run.wreck.start(how)
                how = ""
        "swerve": run.car_tx = [1.85, -5.0, 5.0, -5.0][mini(i / 22, 3)]
        "brake": run.brake = 1.0 if i > 15 and i < 60 else 0.0
        "push": run.push = 1.0 if i > 30 and i < 90 else 0.0
        "shoulder": run.car_tx = 8.0 if i > 10 else 1.85
        "gunner", "bend_gunner":
            var t = run.guns.pick(40.0)
            run.aim_down = t != null and i > 30
            if t != null and not run.guns.one_side: _turn(t)
            elif t != null: run.aim.x = lerpf(run.aim.x, clampf(atan2(-(t.z + run.carriage.position.x), maxf(0.02, t.x + run.bend.at(t.z).x - run.car_x - 1.12)), -1.3, 1.5), 0.2)
        "exit_take": if not run.exits.next.is_empty() and run.exits.metre() > float(run.exits.next.from) + 50.0: run.car_tx = 12.0      # steers into the lane and stays
        "exit_stop", "exit_pass", "exit_low": if run.over == "" and run.exits.metre() < float(run.exits.depots[0].at) - 101.0: run.car_tx = 1.85
        "swap": if i == 10 or i == 70: run._swap_seat()
        "z_left", "trailer_grab": if i > 90: run.car_tx = clampf(run.car_x + (6.0 if (i / 9) % 2 == 0 else -6.0), -7.4, 7.4)
        "z_back": if i > 140: run.car_tx = clampf(run.car_x + (6.0 if (i / 9) % 2 == 0 else -6.0), -7.4, 7.4)
        "nose": run.fire_held = i > 8 and i < 110
        "z_big_shot": run.fire_held = i > 5
        "trailer": run.car_tx = -5.0 if i > 20 else 1.85
        "bike_swerve": if r and r.st in ["pace", "wind"]: run.car_tx = r.x + r.side
        "technical_gunner", "technical_driver", "bike_pillion", "bike_rider":
            run.cool = 1e9      # nobody else shoots
            Game.state.ammo = maxf(1.0, float(Game.state.ammo))
            if r and r.t > 6.0 and not r.people.any(func(p): return not p.alive) and r.st != "loose":
                for p in r.people:
                    if p.is_driver() == (scene in ["technical_driver", "bike_rider"]): r.person_down(p, "shot"); break
        "pack_bats", "pack_pincer", "pack_leap", "pack_hit_run", "pack_smg", "pack_ahead_caltrops", "pack_ahead_oil", "pack_ahead_bottle":
            if i < fire_from: run.cool = 1e9
            elif run.cool > 1e6: run.cool = 0.0
            Game.state.ammo = maxf(1.0, float(Game.state.ammo))
            var k: String = "harass" if scene in ["pack_bats", "pack_smg"] else ("ahead" if scene.begins_with("pack_ahead") else scene.trim_prefix("pack_"))
            if i == 75 and not run.raiders.packs.is_empty():
                run.raiders.packs[0].begin(k)
                if tapes: tapes.mark("begin")
            if not run.raiders.packs.is_empty(): run.raiders.packs[0].lasts = 99.0
            if scene == "pack_leap" and not run.raiders.boarders.is_empty() and run.raiders.boarders[0].held > 1.5: run.car_tx = clampf(run.car_x + (6.0 if (i / 9) % 2 == 0 else -6.0), -7.4, 7.4)
        "bike_side", "bike_rear", "bike_head", "bike_tail":      # the car runs a bike down: from the side, from behind, head-on, and by braking in front of one
            run.cool = 1e9
            if i == 20:
                var b: RaiderBike = run.raiders.spawn("bike", {"side": -1.0, "quiet": true, "x": run.car_x + {"bike_side": -2.7, "bike_rear": 0.4, "bike_head": 0.3, "bike_tail": 0.2}[scene],
                    "z": {"bike_side": 0.0, "bike_rear": -9.0, "bike_head": -45.0, "bike_tail": 4.6}[scene]})
                b.own = run.road_v()
                b.seen = true
                if scene == "bike_head":
                    b.rig.face(false)
                    b.go_to("oncoming", 9.0)
                elif scene != "bike_side": b.go_to("held", 99.0)
            if not run.raiders.cars.is_empty():
                var b: RaiderBike = run.raiders.cars[0]
                b.pack.next = 99.0
                if scene == "bike_side" and i == 44: b.strike()      # (busy swinging, he does not get out of the way)
                if scene == "bike_side" and i == 50: run.car_tx = run.car_x - 5.0
                if scene == "bike_head": b.x = run.car_x + 0.3
                if b.st == "held":
                    if scene == "bike_rear": b.own = run.road_v() - (8.0 if i > 40 else 0.0)
                    b.z += (run.road_v() - b.own) * run.get_process_delta_time()
                    if i == 50 and scene == "bike_tail": run.brake = 1.0
            elif scene == "bike_tail": run.brake = 0.0
        "flatbed": pass
        "flatbed_men", "flatbed_driver":
            run.cool = 1e9
            Game.state.ammo = maxf(1.0, float(Game.state.ammo))
            if r and r.st != "loose" and r.t > 5.0 + 3.0 * r.downs.size() and r.downs.size() < (2 if scene == "flatbed_men" else 1):
                for p in r.people:
                    if p.alive and p.is_driver() == (scene == "flatbed_driver"): r.person_down(p, "shot"); break
        "pack": if record != "": run.cool = 1e9      # (the crew holds its fire, so the whole pack stays in the clip)
        "smg_pillion", "smg_rider", "rammer_driver":
            run.cool = 1e9
            Game.state.ammo = maxf(1.0, float(Game.state.ammo))
            if r and r.t > 6.0 and r.downs.is_empty() and not r.gone:
                for p in r.people:
                    if p.is_driver() == (scene != "smg_pillion"): r.person_down(p, "shot"); break
        "shoot", "shoot_hot", "shoot_miss", "shoot_drive":
            for z in run.zs:
                if z.st == "walk": z.z = minf(z.z, 6.0)
            var t = run.guns.pick(30.0)
            run.aim_down = i > 40 and (t != null or scene != "shoot")
            if scene == "shoot_hot": run.heat = maxf(run.heat, Game.belt() * 0.75) if i == 41 else run.heat
            if t != null and not run.guns.one_side: _turn(t)
            elif t != null and scene in ["shoot", "shoot_hot"]: run.aim = run.aim.lerp(Vector2(clampf(atan2(-(t.z + run.carriage.position.x), maxf(0.02, t.x + run.bend.at(t.z).x - run.car_x - 1.12)), -1.3, 1.5), -0.02), 0.12)
            if scene == "shoot_miss": run.aim = Vector2(0.3 * sin(i * 0.03), -0.12)
            if scene == "shoot_drive": run.fire_held = i > 20
        "bodies":
            if i % 10 == 5 and i < 60:
                var b = run.raiders.spawn(["bike", "technical"][(i / 10) % 2], {"x": run.car_x + (-3.0 if i % 20 < 10 else 4.0), "z": -2.0, "quiet": true})
                b.settle(0.0, run.road_v())
                b.rig.drive(0.03, 1.0)
                b.wreck()
        "rammer_swipe_out": run.brake = 1.0 if r and r.st in ["go", "hold"] and r.since > 0.2 else 0.0
        "rammer_block_out": if r and r.move == "block" and r.st == "ready" and r.since > 0.4 and r.since < 0.44: run.car_tx = 1.85 if run.car_x < 0.0 else -1.85
        "rammer_push_out": if r and r.move == "push" and r.st == "hold" and r.since > 0.8 and r.since < 0.84: run.car_tx = run.LANES[1] if run.car_x > 0.0 else run.LANES[2]
        "rammer_fight": run._ai_drive()
        "technical_wreck": pass
        "race", "race_draft":
            if i == 60: run.race.accept()
            var race: RunRace = run.race
            run.push = 1.0
            if scene == "race_draft" and race.state == "racing":
                var out: float = race.rx + (3.7 if race.rx < 0.0 else -3.7)
                if race.rz > -4.0: run.car_tx = run.car_x if absf(run.car_x - race.rx) > 2.0 or race.rz > 5.0 else out
                elif (race.draft > 0.95 or absf(run.car_x - race.rx) > 2.0) and race.rz > -12.0 and race.draft > 0.15: run.car_tx = out
                else: run.car_tx = race.rx
        "hazard":
            var lane: float = run.LANES[row]
            match does:
                "pass": run._ai_drive()
                "hit": run.car_tx = lane if lies.is_empty() or lies.parts[0].z < 8.0 else run.car_x
                "scrape":      # beside it first, then into its side
                    run._ai_drive()
                    if not lies.parts.is_empty() and lies.parts[0].z > -4.0 and lies.parts[0].z < 6.0: run.car_tx = lane
                "shoot", "gun":
                    if lies.drums:
                        if does == "shoot": run.car_tx = lies.drums.position.x
                        else:
                            run.car_tx = run.LANES[lies.open[0]]
                            if run.mode != "gun": run._swap_seat()
                            var d: Vector3 = run.bend.point(lies.drums.position + Vector3(0, 0.8, 0)) - Vector3(run.car_x + 1.12, 1.18, 0.0)
                            if not run.guns.one_side: run.aim = run.guns.aim_at(run.bend.point(lies.drums.position + Vector3(0, 0.8, 0)))
                            else: run.aim = Vector2(clampf(atan2(-d.z, d.x), float(run.rig.car.gun.swing[0]), float(run.rig.car.gun.swing[1])), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.25, 0.3))
                        run.fire_held = lies.drums.position.z > -44.0
                    else: run.fire_held = false
        "roadblock_fuel", "roadblock_gun":      # at the drums: from the driver's seat straight at them, or from the gunner's seat from the open lane
            var b: RunRoadblock = run.roadblock
            if b.drums:
                if scene == "roadblock_fuel": run.car_tx = b.drums.position.x
                elif not b.open_lanes.is_empty(): run.car_tx = run.LANES[b.open_lanes[0]]
                if scene == "roadblock_gun":
                    if run.mode != "gun": run._swap_seat()
                    var d: Vector3 = run.bend.point(b.drums.position + Vector3(0, 0.8, 0)) - Vector3(run.car_x + 1.12, 1.18, 0.0)
                    if not run.guns.one_side: run.aim = run.guns.aim_at(run.bend.point(b.drums.position + Vector3(0, 0.8, 0)))
                    else: run.aim = Vector2(clampf(atan2(-d.z, d.x), float(run.rig.car.gun.swing[0]), float(run.rig.car.gun.swing[1])), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.25, 0.3))
                run.fire_held = b.drums != null and b.drums.position.z > -near
            else: run.fire_held = false
        "roadblock": if not run.roadblock.open_lanes.is_empty(): run.car_tx = run.LANES[run.roadblock.open_lanes[0]]
        "roadblock_hit": if not run.roadblock.open_lanes.is_empty(): run.car_tx = run.LANES[(run.roadblock.open_lanes[0] + 2) % 4]
        "pickups": if not run.pickups.items.is_empty() and run.pickups.items[0].node.position.z < 0.0: run.car_tx = run.pickups.items[0].node.position.x
        "boost": if i == 15: run._boost()
        "tearing": if i in [15, 30, 45, 60]: run._hurt(22.0, "ram_big", 0.0)
        "crowd", "crowd_gun":
            for z in run.zs:
                if z.st == "walk": z.k = 0.12      # they keep up, so the crowd stays in the picture
        "busy": if i % 60 < 30 and i > 60: run.car_tx = clampf(run.car_x + (6.0 if (i / 9) % 2 == 0 else -6.0), -7.4, 7.4)
