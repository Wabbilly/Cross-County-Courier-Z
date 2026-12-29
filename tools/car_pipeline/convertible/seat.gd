extends Node
# What the driver sees from his seat, in every state of the glass and the car, one picture each. For any car: --drive=<id>. Needs a display (on a server: xvfb-run -a):
#   godot --path . --rendering-driver opengl3 --fixed-fps 30 --resolution 440x952 res://tools/car_pipeline/convertible/seat.tscn -- --drive=convertible --out=/tmp/seat [--only=blood,smashed]
const STATES := [["new", {}], ["cracked", {"ws": 1}], ["smashed", {"ws": 2}], ["worn", {"wear": 1}], ["wreck", {"wear": 2}], ["blood", {"blood": 1}], ["wipe", {"blood": 1, "more": 12}], ["wiped", {"blood": 1, "more": 60}], ["win1", {"win": 1}], ["win2", {"win": 2}], ["win3", {"win": 3}], ["win3_smashed", {"win": 3, "ws": 2}], ["win4", {"win": 4}],
    ["armored", {"all": 1}], ["left", {"turn": -4.5}], ["right", {"turn": 4.5}], ["pistol", {"handgun": 1, "zombie": 1}]]
var run
var out := "/tmp/seat"
var only := []
func go(_t: String) -> void: pass
func _ready() -> void:
    process_priority = -20
    for one in OS.get_cmdline_user_args():
        if one.begins_with("--out="): out = one.trim_prefix("--out=")
        if one.begins_with("--only="): only = Array(one.trim_prefix("--only=").split(","))
    DirAccess.make_dir_recursive_absolute(out)
    _go.call_deferred()

func _go() -> void:
    for s in STATES:
        if only.is_empty() or s[0] in only: await _one(s[0], s[1])
    get_tree().quit()

func _one(id: String, s: Dictionary) -> void:
    seed(5)
    Game.new_game("FLG")
    Game.state.settings.hints = false
    Game.state.cash = 999999.0
    for slot in ["win", "handgun"]: for i in range(1, int(s.get(slot, 0)) + 1): Game.buy_part(slot, i)
    if s.has("all"):
        for slot in Game.slots(): for i in range(1, Game.CFG.slots[slot].parts.size()): Game.buy_part(slot, i)
    if s.has("ws"): Game.state.glass["ws"] = [0.0, 0.8, 1.0][int(s.ws)]
    if s.has("wear"): Game.state.health = Game.max_health() * [1.0, 0.6, 0.15][int(s.wear)]
    Game.state.ammo = Game.ammo_max()
    Game.pending_run = Game.route("FLG", "ABQ")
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
    for i in range(Game.cams().size()): if Game.cams()[i].get("on_car", "") == "cabin": run.cam_view = i
    for i in range(20): await get_tree().process_frame
    run.cams.cabin.rng.seed = 7
    if s.has("zombie"):
        run._spawn(false, "L")
        run.zs[-1].x = run.car_x - 3.2
        run.zs[-1].z = -5.0
    for i in range(14 + int(s.get("more", 0))):
        if s.has("turn"): run.car_tx = float(s.turn)
        if s.has("blood") and i in [0, 8]: run.cams.cabin.splat(true)
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, id], 0.92)
    print("SEAT %s: draw calls %d, glass %d, wear %d" % [id, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Game.glass_state("ws"), Game.wear()])
    run.queue_free()
    await get_tree().process_frame
