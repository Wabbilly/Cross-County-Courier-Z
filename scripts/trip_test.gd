extends Node
# Scripted full trip, for testing without a screen:  godot --headless --fixed-fps 30 --path . -- --trip-test
# It plays the way a person would: presses the real buttons in the garage, picks the drop on the map,
# drives the run with a simple bot (dodge what is ahead, swerve when grabbed) and checks the payout.
# Prints TRIP TEST PASS or TRIP TEST FAIL and quits. tools/trip_test.sh wraps it and scans the log for errors.

var main: Node
var swerve_t := 0.0
var swerve_dir := 1.0

func _ready() -> void:
    main = get_parent()
    seed(20261213)
    Game.new_game(Game.start_town)
    _go.call_deferred()

func _frames(n: int) -> void:
    for i in range(n):
        await get_tree().process_frame

func _buttons(root: Node, out: Array) -> void:
    if root is Button and root.is_visible_in_tree() and not root.disabled:
        out.append(root)
    for c in root.get_children():
        _buttons(c, out)

func _press(text: String) -> bool:
    var all := []
    _buttons(main.current, all)
    for b in all:
        if b.text.contains(text):
            b.pressed.emit()
            return true
    return false

func _fail(why: String) -> void:
    print("TRIP TEST FAIL: ", why)
    get_tree().quit(1)

func _go() -> void:
    await _frames(5)
    if main.screen != "garage":
        return _fail("did not start in the garage")
    # ----- garage: load the first job on offer, in whichever storage spot it needs
    var job: Dictionary = Game.state.board[0]
    for j in Game.state.board:              # the shortest haul keeps the test quick
        if float(j.miles) < float(job.miles):
            job = j
    main.current._pick(job.slot)
    await _frames(3)
    var cash0: float = Game.state.cash
    var loaded := false
    var all := []
    _buttons(main.current, all)
    for b in all:
        if b.text == "Load" and not loaded:
            b.pressed.emit()
            loaded = true
    await _frames(3)
    if not loaded or Game.state.cargo.is_empty():
        return _fail("could not load a job from the garage sheet")
    job = Game.state.cargo[0]
    print("TRIP loaded %s (%s) for %s, %d mi, pays %d" % [job.name, job.slot, Game.towns[job.dest].name, int(job.miles), int(job.pay)])
    main.current._pick("")
    await _frames(3)
    if not _press("Map"):
        return _fail("no map button in the garage")
    await _frames(5)
    if main.screen != "map":
        return _fail("map did not open")
    # ----- map: pick the drop, drive
    if not _press(Game.towns[job.dest].name):
        return _fail("the drop is not listed on the map")
    await _frames(5)
    if not _press("Drive to"):
        return _fail("no drive button for the drop")
    await _frames(5)
    if main.screen != "run":
        return _fail("the run did not start")
    # ----- run: drive until the summary shows
    var run: Node = main.current
    var guard := 0
    while not run.hud.has("done"):
        _bot(run, 1.0 / 30.0)
        await get_tree().process_frame
        guard += 1
        if guard > 30 * 600:
            return _fail("the run never ended")
    await _frames(5)
    var sum: Dictionary = Game.last_summary
    print("TRIP run ended: %s after %d of %d mi, kills %d, health %d, delivered %d, lost %d" % [sum.kind, int(sum.driven), int(sum.miles), int(sum.kills),
        int(Game.state.health), sum.delivered.size(), sum.lost.size()])
    if not _press("Continue"):
        return _fail("no continue button on the summary")
    await _frames(5)
    if main.screen != "garage":
        return _fail("did not return to the garage")
    if sum.kind != "arrive":
        return _fail("the bot did not make it (%s); the flow still completed" % sum.kind)
    if Game.state.at != job.dest:
        return _fail("the car is not parked at the destination")
    if sum.delivered.is_empty() and sum.lost.is_empty():
        return _fail("the job was neither delivered nor lost")
    print("TRIP cash %d -> %d" % [int(cash0), int(Game.state.cash)])
    print("TRIP TEST PASS")
    get_tree().quit(0)

# A stand-in for the player's thumb: hold a safe lane, swerve hard while anything is hanging on.
func _bot(run: Node, dt: float) -> void:
    if run.over != "" or run.mode != "drive":
        return
    var grabbed := false
    for z in run.zs:
        if z.st == "grab":
            grabbed = true
    if grabbed:
        swerve_t -= dt
        if swerve_t <= 0.0:
            swerve_t = 0.28
            swerve_dir = -swerve_dir
        run.car_tx = clampf(run.car_x + swerve_dir * 6.0, -run.ROAD_HALF, run.ROAD_HALF)
    else:
        run._ai_drive()
