class_name RunExits
extends Node3D
# Driving past depots (note N17). A run goes on past every depot on its way; at each one there is a lane on the gun side, and steering into it
# takes the exit. This file knows which depot is next, lets the car into its lane, decides whether the exit is taken, works out whether the gas
# lasts, and rolls the road events stretch by stretch. What the player sees of it: the card (scripts/run_exit_card.gd), the mark on the gas
# gauge (scripts/run_hud.gd) and LOW FUEL flashing over the depot's signs. Numbers: CFG.exits. The ramps themselves: scripts/run_ramps.gd.
#
# Three kinds of depot (kind()):
#   "stop"  the run ends there: a drop, or the end of the trip. Its exit is the way: nobody can miss it, the car steers in by itself.
#   "fuel"  the plan fills up there. It can be skipped, with a hard warning when the gas does not last to the next one.
#   "pass"  any other depot: in if you like, on if you like.

var run: Node
var C: Dictionary = Game.CFG.exits
var ramps: RunRamps
var depots := []                 # the trip's depot exits in driving order (ramps of kind "off")
var parts := []                  # Game.stretches() of this trip
var at_part := 0                 # the stretch the car is in
var next := {}                   # the exit ahead, {} past the last one
var tag := "good"                # the gas against what is left, at the depot ahead: "good" to the end of the run, "tight" to the next depot, "low" not even that
var told := {}                   # depots whose warning has been said
var pull := INF                  # where it is steering itself to
var taken := {}                  # the exit the car has taken
var card: RunExitCard
var boards := []                 # [sign, its LOW FUEL board]
var blink := 0.0

func setup(r: Node) -> void:
    run = r
    ramps = run.ramps
    parts = Game.stretches(run.run)
    depots = ramps.list.filter(func(x): return x.kind == "off" and x.depot)
    _ahead()
    card = RunExitCard.new()
    run.hud_ctl.get_parent().add_child(card)
    card.setup(self)

# ---------- what is ahead
func metre() -> float: return float(run.prog) * ramps.mpm

func _ahead() -> void:
    next = {}
    for r in depots:
        if float(r.at) > metre():
            next = r
            return

func jump() -> void:      # a test moved the car down the road
    at_part = 0
    while at_part < parts.size() - 1 and run.prog >= float(parts[at_part].to): at_part += 1
    _ahead()

func kind(r: Dictionary) -> String:
    if bool(r.last) or r.town == run.run.to: return "stop"
    return "fuel" if run.run.get("fuel", []).has(r.town) else "pass"

func depot_mile(r: Dictionary) -> float: return (float(r.at) + float(Game.CFG.ramps.depot_before)) / ramps.mpm

# Miles of road left before the next depot's lane opens: what an event has to fit into.
func road_left() -> float:
    if next.is_empty(): return maxf(0.0, run.miles - run.prog)
    return maxf(0.0, float(next.from) / ramps.mpm - run.prog)

# The miles the gas has to last from here: to the depot ahead, to the one after it, and to the end of the run.
func needs() -> Dictionary:
    if next.is_empty(): return {"next": run.miles_left(run.miles), "after": 0.0, "end": run.miles_left(run.miles)}
    var here := depot_mile(next)
    var after: float = run.miles
    for r in depots:
        if float(r.at) > float(next.at):
            after = depot_mile(r)
            break
    return {"next": run.miles_left(here), "after": run.miles_left(after), "end": run.miles_left(run.miles)}

func gas_tag() -> String:
    var n := needs()
    var reach := Game.range_miles()
    if next.is_empty() or kind(next) == "stop": return "good" if reach >= n.next else "low"
    if reach >= n.end * float(C.spare): return "good"
    return "tight" if reach >= n.after * float(C.spare) else "low"

# Will the car run dry before the next depot? (the gauge flashes, and the run says so)
func short() -> bool: return Game.range_miles() < float(needs().next)

# Where the next depot sits on the gas gauge: the share of a full tank it takes to get there.
func gauge_mark() -> float: return clampf(Game.gallons_for(float(needs().next)) / Game.tank_gal(), 0.0, 1.0)

func near() -> bool:      # close enough to show what the depot has
    return not next.is_empty() and run.over == "" and metre() > float(next.from) - float(C.info_from)

# No new zombies or raiders this close to an exit, so what happens there is the player's choice.
func quiet() -> bool:
    if next.is_empty(): return run.prog > run.miles - 1.0
    return metre() > float(next.at) - float(C.quiet_from) or _just_passed()

# A raider still on the car turns back when the depot's guns come into sight: right before a stop, or as the car leaves by any exit.
func breaks_off() -> bool: return run.over == "" and not next.is_empty() and kind(next) == "stop" and metre() > float(next.at) - float(C.quiet_from)

func _just_passed() -> bool:
    for r in depots:
        if metre() >= float(r.at) and metre() < float(r.at) + float(C.quiet_after): return true
    return false

# ---------- the lane
# How far right the car may go. Everywhere the road's edge; beside an open depot lane, the far side of that lane.
func right() -> float:
    var edge: float = maxf(run.ROAD_HALF + 0.6, run.boss.lane_right())
    if next.is_empty() or metre() < float(next.from): return edge
    return maxf(edge, ramps.edges(next, metre()).y - float(C.lane_room))

func on_shoulder() -> bool:
    if run.ramp_drive.doing != "": return false
    if absf(run.car_x) <= run.ROAD_HALF - 0.3: return false
    return run.car_x < 0.0 or right() <= run.ROAD_HALF + 0.6

func lane_middle(r: Dictionary) -> float:
    var e := ramps.edges(r, minf(metre(), float(r.at)))
    return (e.x + e.y) / 2.0

# Does the car steer itself into this exit? Always at a stop; with the AI driving, also where the plan needs the gas.
func steers_in(r: Dictionary) -> bool:
    return kind(r) == "stop" or (run.mode == "gun" and (kind(r) == "fuel" or tag == "low"))

# Every frame, after the player's hands and before the car moves.
func steer() -> void:
    if next.is_empty() or run.over != "": return
    if steers_in(next) and metre() > float(next.at) - float(C.pull_from):
        pull = move_toward(pull, lane_middle(next), float(C.pull_speed) * run.get_process_delta_time()) if pull != INF else run.car_x      # gently: it changes over like a driver would
        run.car_tx = pull
    else: pull = INF
    run.car_tx = minf(run.car_tx, right())

# ---------- every frame, after the car has moved
func tick(dt: float) -> void:
    blink += dt
    if not parts.is_empty() and at_part < parts.size() - 1 and run.prog >= float(parts[at_part].to):
        at_part += 1
        if not run.calm: _roll(at_part)
    if run.over != "": return
    tag = gas_tag()
    if not next.is_empty():
        if near() and not told.has(next.town):
            told[next.town] = true
            _announce()
        if metre() >= float(next.at):
            if steers_in(next) or run.car_x > run.ROAD_HALF + float(C.take_at):
                taken = next
                return
            if tag == "low" and kind(next) != "stop": run._say("TOO LITTLE GAS", 3.0)
            _ahead()
    _signs()

func _announce() -> void:
    if kind(next) == "stop": return
    if tag == "low":
        Sfx.play("beep", 0.0)
        run._say("LOW FUEL · EXIT HERE", 3.0)

# The road events of a stretch are rolled when the car gets to it, each with the chance one run used to have.
func _roll(i: int) -> void:
    var s: Dictionary = parts[i]
    if run.boss.holds(i): return      # that stretch belongs to the boss
    if run.guide.on: return      # (nor on a new player's guided run)
    run.race.roll(float(s.from), float(s.to))
    run.roadblock.roll(float(s.from), float(s.to))
    run.raiders.roll(float(s.from), float(s.to))
    run.packs.roll(float(s.from), float(s.to))
    run.hazards.roll(float(s.from), float(s.to))      # (last: it keeps clear of the others)

# How far into its stretch the car is, 0 to 1: zombies thicken toward its end, and thin out again after a depot.
func share() -> float:
    var s: Dictionary = parts[at_part]
    return clampf((run.prog - float(s.from)) / maxf(1.0, float(s.to) - float(s.from)), 0.0, 1.0)

# ---------- LOW FUEL over the signs of a depot that should not be skipped
func _signs() -> void:
    boards = boards.filter(func(b): return is_instance_valid(b[0]) and is_instance_valid(b[1]))
    var on: bool = tag == "low" and not next.is_empty() and kind(next) != "stop"
    if on:
        for g in run.signs.standing:
            if g.get_meta("depot", "") == next.town and not boards.any(func(b): return b[0] == g):
                var b := _board(float(g.get_meta("x", 8.2)), float(g.get_meta("top", 11.0)))
                g.add_child(b)
                boards.append([g, b])
    for b in boards: b[1].visible = on and not run.signs.thinned.has(b[0]) and fmod(blink, float(C.flash)) < float(C.flash) * 0.6

func _board(x: float, y: float) -> MeshInstance3D:
    var k := SignKit.new(run.signs.font, run.signs.heavy, 3)
    k.face(x, y + 1.0, 8.6, 2.0, "black", "only")
    k.text("LOW FUEL", 1.25, x, y + 1.0, 0.22, "only", 7.8, true)
    var m := MeshInstance3D.new()
    m.mesh = k.done()
    m.material_override = glow()
    m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return m

static var _glow: StandardMaterial3D
static func glow() -> StandardMaterial3D:      # lit signs and lamps: the colour of the vertices, not shaded
    if _glow == null:
        _glow = StandardMaterial3D.new()
        _glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        _glow.vertex_color_use_as_albedo = true
    return _glow
