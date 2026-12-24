extends Node
# Pictures of the car in the depot garage, one per state of its damage and view, so before and after can be laid side by side (note N46):
#   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 800x1000x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 390x844 \
#       res://tools/playtest/garage_damage.tscn -- --out=/tmp/garage --states=new,hurt,bad --views=jobs,service
# Writes <out>/<state>[_<fit>]_<view>.png and prints draw calls and triangles of each.
#   --states=   new, hurt (light wear, dents, a crack), bad (heavy wear, parts gone, smoke), wreck (towed in), partial (half of that paid for), full (all of it),
#               or your own the way parts.tscn takes them: dmg.hood:2+glass.ws:1+health:0.3
#   --views=    jobs, custom, service, trailer (with one on the hitch), gun, engine, extras, trunk, seat (open and empty), trunk/load, seat/item, seat/helpless, seat/armed (with that in it),
#               or a page of a group: armor/plate, gun/headgun, wheels/tank ...
#   --fit=      front:4+engine:3 , several with commas: every state is taken with each. Extras: x.horns
#   --towing=   with a trailer on the hitch as well: Flatbed, Box or Tanker
#   --noui      only the room      --film=repair   every frame of a full repair on the first state and view
#   --film=open     every frame of what the view opens swinging open and shut again (trunk, seat)

var main: Node
var out := "/tmp/garage"
var states := ["new", "hurt", "bad", "wreck", "partial", "full"]
var views := ["service"]
var fits := [""]
var film := ""
var towing := ""

func _ready() -> void:
    for a in OS.get_cmdline_user_args():
        var v := a.get_slice("=", 1)
        if a.begins_with("--out="): out = v
        if a.begins_with("--states="): states = Array(v.split(","))
        if a.begins_with("--views="): views = Array(v.split(","))
        if a.begins_with("--fit="): fits = Array(v.split(","))
        if a.begins_with("--film="): film = v
        if a.begins_with("--towing="): towing = v
    DirAccess.make_dir_recursive_absolute(out)
    main = load("res://scripts/main.gd").new()
    add_child(main)
    _go.call_deferred()

static func put(state: String, fit: String) -> void:      # the car in one state, everything on it and paid for
    seed(108)
    Game.new_game("ABQ")
    Game.state.cash = 2000.0
    for bit in fit.split("+", false):
        var what := bit.get_slice(":", 0)
        if what.begins_with("x."): Game.state.extras_on.append(what.trim_prefix("x."))
        else: Game.state.fit[what] = int(bit.get_slice(":", 1))
    Game.state.health = Game.max_health()
    var most := Game.max_health()
    match state:
        "new": pass
        "hurt":
            Game.state.health = most * 0.62
            Game.state.dmg = {"bumpF": 0.7, "hood": 0.5, "dFL": 0.6, "fenL": 0.45}
            Game.state.glass = {"ws": 0.6}
        "bad":
            Game.state.health = most * 0.22
            Game.state.dmg = {"bumpF": 1.0, "hood": 1.0, "fenL": 1.0, "dFL": 1.0, "dRL": 0.7, "dFR": 1.0, "dRR": 0.6, "qL": 0.6, "qR": 1.0, "lid": 1.0, "bumpR": 0.6, "roof": 0.7}
            Game.state.glass = {"ws": 1.0, "dw": 0.7, "gw": 1.0, "rw": 0.6}
            Game.state.holed = true
        "wreck", "partial", "full":
            Game.state.health = roundf(most * float(Game.CFG.wreck_health))
            Game.wreck_damage()
            if state != "wreck":
                Game.state.cash = ceilf(most - float(Game.state.health)) * Game.repair_price() * (0.5 if state == "partial" else 1.0)
                Game.repair()
                Game.state.cash = 2000.0
        _:
            for bit in state.split("+", false):
                var what := bit.get_slice(":", 0)
                var n := float(bit.get_slice(":", 1))
                if what.begins_with("glass."): Game.state.glass[what.trim_prefix("glass.")] = 1.0 if n > 1.0 else 0.7
                elif what.begins_with("dmg."): Game.state.dmg[what.trim_prefix("dmg.")] = 1.0 if n > 1.0 else 0.6
                elif what == "health": Game.state.health = most * n
                elif what == "holed": Game.state.holed = true

func _go() -> void:
    for state in states:
        for fit in fits:
            for v in views:
                put(state, fit)
                await _open(v)
                if film != "":
                    if film == "open": await _film_open(v.get_slice("/", 0))
                    else: await _film()
                    return
                await _frames(75)      # (long enough for the smoke to stand)
                await _take(("%s_%s_%s" % [state, fit, v] if fit != "" else "%s_%s" % [state, v]).replace(":", "").replace("/", "-"))
    get_tree().quit()

func _open(v: String) -> void:
    var g := v.get_slice("/", 0)
    if g == "trailer":
        for turn in range(60):      # (until this depot has one to tow)
            if Game.slot_job("trailer") != null: break
            seed(turn)
            Game.refresh_board()
            for j in Game.board_for("trailer"):
                if Game.take_job(int(j.id)): break
    var spot := g in ["trailer", "trunk", "seat"]
    if towing != "": _load("trailer", towing)
    if spot and v.contains("/"): _load(g, v.get_slice("/", 1))
    main.go("garage", {"tab": g if g in ["jobs", "custom", "service"] else ("jobs" if spot else "custom")})
    await _frames(3)
    var home: Node = main.current
    if v.contains("/") and not spot:
        home.sub[g] = v.get_slice("/", 1)
        home.trying = false
    if film == "open": return
    if not g in ["jobs", "custom", "service"]: home._pick(g)
    if v.contains("/") and not spot:
        home.trying = false
        home.refresh()
    if OS.get_cmdline_user_args().has("--noui"): home.layer.visible = false
    home._place_camera(1.0)

# Puts something in the trunk or on the back seat: trunk/load, seat/item, seat/helpless, seat/armed.
func _load(slot: String, what: String) -> void:
    var kind := "" if what in ["load", "item"] else what
    for turn in range(400):
        seed(turn)
        Game.refresh_board()
        for j in Game.board_for(slot):
            if (j.trailer if slot == "trailer" else j.person) == kind and Game.take_job(int(j.id)): return

func _film() -> void:      # a full repair, frame by frame
    await _frames(60)
    var home: Node = main.current
    for i in range(6): await _take("film_%03d" % i, false)
    Depot.fill("health")
    home.refresh()
    for i in range(6, 60): await _take("film_%03d" % i, false)
    get_tree().quit()

func _film_open(spot: String) -> void:
    await _frames(60)
    for i in range(100):
        if i in [4, 60]: main.current._pick(spot)
        await _take("film_%03d" % i, false)
    get_tree().quit()

func _frames(n: int) -> void:
    for i in range(n): await get_tree().process_frame

func _take(id: String, say := true) -> void:
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, id])
    if say: print("GARAGE %s draw_calls=%d triangles=%d" % [id, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
