extends Node
# What a phone shows, taken on a computer (note N50). Started by phone_view.sh, once with the phone's limits switched on and once without: the same moments both
# times. It takes the pictures, measures how much of each is ground, and films a stretch of road picture by picture to see whether its surface runs evenly.
#   --out=/tmp/x  --only=rockies,garage  --list

const Pictures := preload("res://phone_test/pictures.gd")

# road "A:B@mile". view: chase, close, high, bumper, driver, gunner, seat. play: empty or full (zombies all round, a technical, bodies on the road).
# lies: a wreck in the road ahead (CFG.hazards.kinds). kit: launcher, warhead and rack on the car. pack: zombies across the road so many metres ahead when it starts, and
# tows: a trailer of that kind with that on it. fire: a rocket into them right away, and so many frames more until the picture (note N57). skid: on the brakes, and so many frames of it. ground: at least so much of the picture has to be ground. even: film it as well
# In every one of them smoke and dust are looked at as well: they must not put a black shape into the picture (F1, Dec 28).
const SPOTS := [
    {"id": "redrock", "road": "FLG:GAL@95", "view": "chase", "ground": 0.05},      # with an exit ramp
    {"id": "redrock_gun", "road": "FLG:GAL@95", "view": "gunner", "ground": 0.05},
    {"id": "mesas", "road": "FLG:ABQ@143", "view": "chase", "ground": 0.05},      # red ones, a quarter of the way into the haze: they shone white until Dec 29
    {"id": "rockies", "road": "GJT:DEN@120", "view": "chase", "ground": 0.05},
    {"id": "rockies_high", "road": "GJT:DEN@120", "view": "high", "ground": 0.05},
    {"id": "swamp", "road": "HOU:MSY@200", "view": "chase", "ground": 0.05},
    {"id": "swamp_gun", "road": "HOU:MSY@200", "view": "gunner", "ground": 0.05},
    {"id": "plains", "road": "DEN:SLN@300", "view": "chase", "ground": 0.05},
    {"id": "skid", "road": "DEN:SLN@300", "view": "chase", "skid": 14, "ground": 0.04},      # the first smoke off the tires
    {"id": "plains_bumper", "road": "DEN:SLN@300", "view": "bumper", "ground": 0.008},
    {"id": "desert_driver", "road": "PHX:TUS@70", "view": "driver", "ground": 0.01},
    {"id": "rain_close", "road": "PDX:SEA@90", "view": "close", "ground": 0.03, "air": {"rain": 1.0}},
    {"id": "city", "road": "CHI:TOL@5", "view": "chase", "ground": 0.02},
    {"id": "pine_barrens", "road": "PHL:ACY@33", "view": "chase", "ground": 0.03},      # southern New Jersey, look by look
    {"id": "back_bay", "road": "NYC:ACY@98", "view": "chase", "ground": 0.03},
    {"id": "boardwalk", "road": "ACY:PHL@1.5", "view": "chase", "ground": 0.02},
    {"id": "fight", "road": "HOU:MSY@55", "view": "chase", "play": "full", "ground": 0.03},
    {"id": "fight_gun", "road": "HOU:MSY@55", "view": "gunner", "play": "full", "ground": 0.03},
    {"id": "buggy", "road": "GJT:DEN@120", "view": "chase", "raider": "buggy", "ground": 0.03},      # the raider truck's other three bodies, beside the car and shooting
    {"id": "van", "road": "GJT:DEN@120", "view": "chase", "raider": "van", "ground": 0.03},
    {"id": "boat", "road": "GJT:DEN@120", "view": "chase", "raider": "boat", "ground": 0.03},
    {"id": "wreck", "road": "DEN:SLN@200", "view": "chase", "lies": "heli", "ground": 0.02},      # what lies in the road, with its smoke and the fuel in front
    {"id": "pack", "road": "GJT:DEN@120", "view": "chase", "kit": [2, 1, 1], "pack": 62.0, "ground": 0.02},      # with the ring where a rocket would land, and the button
    {"id": "blast", "road": "DEN:SLN@200", "view": "chase", "kit": [4, 3, 3], "pack": 66.0, "fire": 30, "ground": 0.01},      # both trails, and the largest there is going up
    {"id": "towing", "road": "FLG:GAL@95", "view": "chase", "tows": "Box:Live gators", "ground": 0.03},      # a trailer, with its own pictures
    {"id": "even", "road": "FLG:GAL@85", "view": "chase", "ground": 0.05, "even": true},      # (here the car is past metre 1,024 of the road's 1,600)
    {"id": "garage", "screen": "garage"},
    {"id": "map", "screen": "map"},
    {"id": "title", "screen": "title"},
    {"id": "cars", "screen": "garage", "shop": 0},      # another car on show, on the page Cars (note N58)
    {"id": "arrival", "screen": "garage", "shop": 85},      # and a new one on its way in, so many frames after the door began to move
]
const VIEWS := {"chase": 0, "close": 1, "high": 2, "bumper": 3, "driver": 4}

var main: Node
var out := "/tmp/phone_view"
var only: Array = []
var seen := {}

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--out="): out = a.trim_prefix("--out=")
        if a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(",", false))
    if OS.get_cmdline_user_args().has("--list"):
        print("VIEWS ", " ".join(SPOTS.map(func(s): return s.id)))
        return get_tree().quit()
    DirAccess.make_dir_recursive_absolute(out)
    main = load("res://scripts/main.gd").new()
    add_child(main)
    _go.call_deferred()

func _go() -> void:
    for s in SPOTS:
        if not only.is_empty() and not only.has(s.id): continue
        await _spot(s)
    var f := FileAccess.open(out + "/views.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(seen, " "))
    f.close()
    print("VIEW done, %d pictures" % seen.size())
    get_tree().quit()

func _spot(s: Dictionary) -> void:
    print("VIEW ", s.id)
    seed(7)
    Game.new_game(String(s.get("road", "FLG:")).get_slice(":", 0))
    Game.state.gates = Game.regions.guarded()
    Game.gates_changed()
    var run: Node = null
    if s.has("screen"): main.go(s.screen)
    else: run = _road(s)
    if s.has("shop"):
        StandIns.lend()
        TryShop.buy_cheapest(50)
        Game.state.cash = 99999.0
        CarShop.look()
        CarShop.buy("convertible")
        GarageCars.open(main.current, "convertible")
        if int(s.shop) > 0: CarArrival.begin(main.current, "convertible")
    RenderingServer.render_loop_enabled = false      # (nobody sees these, and they cost most of the time)
    if s.has("fire"):
        run.rockets.fire()
        await _frames(int(s.fire))
    await _frames(int(s.shop) if int(s.get("shop", 0)) > 0 else 300 if s.has("raider") else 45 if s.has("screen") or s.get("play", "") == "full" else 30)
    if run and s.get("play", "") != "full": run.prog = float(String(s.road).get_slice("@", 1))
    if s.has("skid"):
        run.speed = Game.top_speed()
        run.brake = 1.0
        await _frames(int(s.skid))
    RenderingServer.render_loop_enabled = true
    await _frames(4)
    if run: run.hud_ctl.visible = s.get("play", "") == "full" or s.has("pack")
    get_tree().paused = true      # the same moment for the picture and for the measuring
    var img := await Pictures.now(get_viewport())
    get_tree().paused = false
    img.save_png("%s/%s.png" % [out, s.id])
    var got := {"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "tris": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
    if main.current.get("range_glow"): got.strokes = main.current.range_glow.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)      # (the glow on the map is painted once, while it opens)
    if run:
        got.ground = await Pictures.ground(get_viewport(), run)
        got.wants = float(s.ground) * (0.6 if s.view in ["gunner", "seat"] and not run.guns.one_side else 1.0)      # (a gunner in the open looks down on his own car)
        got.coal = await _coal(run)
        got.glow = await _glow(run)
        if s.get("even", false): got.even = await _even(run)
    seen[s.id] = got

func _road(s: Dictionary) -> Node:
    var ends: PackedStringArray = String(s.road).get_slice("@", 0).split(":")
    Game.state.gas = Game.tank_gal()
    Game.state.ammo = Game.ammo_max()
    Game.pending_run = Game.route(ends[0], ends[1])
    if s.has("kit"):
        for q in [["rocket", 0], ["warhead", 1], ["rack", 2]]:
            Game.state.owned[q[0]] = range(int(s.kit[q[1]]) + 1)
            Game.state.fit[q[0]] = int(s.kit[q[1]])
        Game.state.rockets = Game.rack()
    if s.has("tows"):
        Game.state.cargo = [{"id": 900, "name": String(s.tows).get_slice(":", 1), "slot": "trailer", "trailer": String(s.tows).get_slice(":", 0), "person": "", "special": "", "long": false, "fragile": false, "from": ends[0], "dest": ends[1], "miles": 300.0, "pay": 100.0, "due": 99.0, "cond": 100.0}]
    main.go("run")
    var run: Node = main.current
    run.crowd.rng.seed = 7      # (its dice are thrown anew for every run: here the zombies look the same both times)
    run.crowd.mat.set_shader_parameter("looks", run.crowd._roll_looks())
    run.calm = s.get("play", "") != "full"
    run.race.at_miles = -1.0
    run.roadblock.at_miles = -1.0
    run.packs.at_miles = -1.0
    run.raiders.plan.clear()
    run.hazards.clear()
    for k in run.pickups.timers: run.pickups.timers[k] = 1e9
    run.speed = Game.top_speed()
    run.prog = float(String(s.road).get_slice("@", 1))
    if s.has("air"):
        for l in run.scenery.weather.has: run.scenery.weather.has[l] = s.air
    for part in [run.scenery, run.signs, run.ramps, run.depots, run.exits]: part.jump()
    if s.view in ["gunner", "seat"]:
        run._swap_seat()
        run.gun_view = 1 if s.view == "seat" else 0
    else: run.cam_view = int(VIEWS[s.view])
    if s.has("pack"):
        for x in [run.packs, run.rockets, run.blast]: x.rng.seed = 7
        run.packs.form(float(s.pack))
    if s.has("lies"): run.hazards.put({"d": 0.0, "big": true, "kind": s.lies, "seed": 7919, "look": run.scenery.look_now()}, -42.0, {"row": [0, 1], "barrel": true, "crowd": false})
    if s.has("raider"):
        run.raiders.test_body = s.raider
        run.raiders.force("technical")
    if s.get("play", "") == "full":
        run.raiders.test_body = "technical"      # (the same one in both pictures)
        run.raiders.force("technical")
        for i in range(14):
            run._spawn(i % 5 == 4, "L" if i % 2 == 0 else "R")
            run.zs[-1].z = -8.0 - 6.0 * i
            run.zs[-1].k = 0.2 + 0.02 * i
        for i in range(3):      # and bodies on the road
            run._spawn(false, "F", 0.0, 0.0)
            run.zs[-1].x = run.car_x
            run.zs[-1].z = -9.0 - 7.0 * i
    return run

# How much of the picture the haze makes brighter than the things there are and than the haze itself is, 0 to 1 (scripts/haze.gdshaderinc). The same moment three times: without any, as it is, and
# with nothing else.
const BRIGHTER := 20      # by so much (of 255) in one of its colours
func _glow(run: Node) -> float:
    var env: Environment = run.scenery.env
    var was := Haze.air.duplicate()
    var ends := env.fog_depth_end
    get_tree().paused = true
    var three := []
    for far in [1e9, 0.0, 0.01]:
        if far > 0.0:
            env.fog_depth_end = far
            Haze.pass_on(was.merged({"fog_ends": Vector3(far, was.fog_ends.y, 0.0 if far > 1.0 else 1e4)}, true))
        else:
            env.fog_depth_end = ends
            Haze.pass_on(was)
        await get_tree().process_frame
        three.append((await Pictures.now(get_viewport())).get_data())
    env.fog_depth_end = ends
    Haze.pass_on(was)
    get_tree().paused = false
    var n := 0
    for i in range(0, three[1].size(), 3):
        for c in range(i, i + 3):
            if three[1][c] - maxi(three[0][c], three[2][c]) > BRIGHTER:
                n += 1
                break
    return float(n) / (three[1].size() / 3)

# How much of the picture is black only because of smoke, dust and fire, 0 to 1: the same moment with them and without. The darkest smoke in the game is a dark grey.
func _coal(run: Node) -> float:
    var puffs := run.find_children("*", "CPUParticles3D", true, false).filter(func(p): return p.visible)
    get_tree().paused = true
    await get_tree().process_frame
    var with: PackedByteArray = (await Pictures.now(get_viewport())).get_data()
    for p in puffs: p.visible = false
    await get_tree().process_frame
    var without: PackedByteArray = (await Pictures.now(get_viewport())).get_data()
    for p in puffs: p.visible = true
    get_tree().paused = false
    var n := 0
    for i in range(0, with.size(), 3):
        if with[i] + with[i + 1] + with[i + 2] < 36 and without[i] + without[i + 1] + without[i + 2] > 90: n += 1
    return n * 3.0 / with.size()

# How evenly the road runs under the car: how much the bottom of the picture changes from each picture to the next. Returns the biggest jump between two
# changes that follow each other (1 = the same every time). At 60 a second a metre that comes in whole steps gives 3 or 4.
func _even(run: Node) -> float:
    var last := PackedByteArray()
    var steps := []
    for k in range(10):
        var img := await Pictures.now(get_viewport())
        img = img.get_region(Rect2i(0, int(img.get_height() * 0.74), img.get_width(), int(img.get_height() * 0.25)))
        img.convert(Image.FORMAT_L8)
        var data := img.get_data()
        if k > 0:
            var sum := 0
            for i in range(0, data.size(), 7): sum += absi(data[i] - last[i])
            steps.append(float(sum))
        last = data
    var most := 1.0
    for i in range(1, steps.size()): most = maxf(most, maxf(steps[i], steps[i - 1]) / maxf(1.0, minf(steps[i], steps[i - 1])))
    return most

func _frames(n: int) -> void:
    for i in range(n): await get_tree().process_frame
