class_name SaveLoad
extends RefCounted
# Save the load (note N43): after a wreck, one ad keeps everything that was on board. The rule only; the button belongs on the wreck screen (scripts/run_summary.gd).
#   - The wreck stays a wreck: the tow, its fee, half a day and the damage have been settled by Game.finish_run before this is ever offered.
#   - The car goes back to the last depot it passed, the same as out of gas, and not to the closest one: a tow never moves a load forward.
#   - The load arrives banged up: at most CFG.store.save_load.cond percent, without the 25% a depot gives on a normal arrival, so Game.cond_share still makes
#     the wreck cost something. A load that was worse stays as it was. What had hit zero before the wreck is gone and is not in here.
#   - Once per wreck, all of it for one ad. Nothing is saved ahead of time: closing the game on the wreck screen leaves the load lost.

# What there is to save after this run: [{id, name, pay, ...}], [] when there is nothing.
static func loads(sum: Dictionary) -> Array:
    if sum.get("kind", "") != "wreck" or sum.get("saved", false): return []
    return sum.get("aboard", []).filter(func(j): return float(j.cond) > 0.0)

# Is there a button? Only with something to save, the store on and an ad ready.
static func offered(sum: Dictionary) -> bool: return not loads(sum).is_empty() and Store.can_reward()

static func town(sum: Dictionary) -> String: return String(sum.get("passed", sum.get("at", "")))      # where it is all towed to

static func pay(sum: Dictionary) -> float:      # what the loads would have paid in full
    var out := 0.0
    for j in loads(sum): out += float(j.pay)
    return out

# The ad was watched to the end. True when the loads are back on board.
static func take(sum: Dictionary) -> bool:
    var back := loads(sum)
    if back.is_empty(): return false
    var S: Dictionary = Game.state
    var moved: bool = S.at != town(sum)
    S.at = town(sum)
    for j in back: j.cond = minf(float(j.cond), float(Game.CFG.store.save_load.cond))
    S.cargo = back
    sum.saved = true
    sum.lost = sum.lost.filter(func(l): return l.why != "lost in the wreck")
    sum.at = S.at
    var run: Dictionary = Game.pending_run      # the rest of the trip stays planned, as after an empty tank
    var end := String(run.get("final", run.get("to", "")))
    S.trip = "" if end == "" or end == S.at or (Game.plan_trip(end).kind == "far" and Game.held_by(end) == "") else end
    sum.trip = S.trip
    if moved: Game.refresh_board()      # another depot has other jobs
    Game.save_game()
    return true
