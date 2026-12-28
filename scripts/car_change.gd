class_name CarChange
extends RefCounted
# Changing into another of your cars (note N58): free, at any depot, as often as you like. The two change places in MyCars.take(), and what is on board moves over by its rules. Here is what goes with it:
#   - what there is no room for waits at this depot, or goes back on the board (scripts/waiting.gd). left() says beforehand what that would be, and the card asks first (scripts/load_card.gd);
#   - what auto-pick loaded on this visit is nobody's choice yet: it goes back and is picked again for the other car, so it is never a reason to ask and never takes a spot from a load you brought;
#   - the board has enough jobs for the car you are in now (scripts/boards.gd).

# What stays behind if you change into that car now, best paid first: [{job, fate (Waiting.fate), out (MyCars.why_out), why (the same in words), cost = what that takes off your cash at once, later = what giving it up will cost}].
static func left(id: String) -> Array:
    var S: Dictionary = Game.state
    var aboard: Array = S.cargo
    S.cargo = aboard.filter(func(j): return not _picked(j))
    var out := MyCars.left_out(id).map(func(j): return {"job": j, "fate": Waiting.fate(j), "out": MyCars.why_out(id, j), "why": Waiting.because(id, j), "cost": Waiting.costs(j), "later": Waiting.later(j)})
    S.cargo = aboard
    out.sort_custom(func(a, b): return Early.owed(a.job) > Early.owed(b.job))
    return out

static func _picked(j: Dictionary) -> bool:      # loaded for him on this visit, and he has let it be
    return AutoPick.on() and AutoPick.picked(j) and Waiting.fate(j) != "gone" and (Waiting.here(j) or String(j.from) == String(Game.state.at))

# Does it. False when that car is not one of yours, or the one you are in.
static func into(id: String) -> bool:
    var S: Dictionary = Game.state
    if id == MyCars.driven() or not S.parked.has(id): return false
    var held: bool = Game.hold_saves      # all of it or none of it: one save when everything has found its place
    Game.hold_saves = true
    var again: bool = AutoPick.on() and bool(S.auto.done)
    var off: Array = S.board.filter(AutoPick.picked).map(func(j): return int(j.id))      # picked for him and back on the board: he took it off himself
    for j in S.cargo.filter(_picked):
        S.cargo.erase(j)
        Waiting.put(j)
    for j in MyCars.take(id): Waiting.put(j)
    Boards.fill(Game.distances(S.at).dist)
    if again: AutoPick.again(off)
    Game.hold_saves = held
    Game.save_game()
    return true
