class_name Waiting
extends RefCounted
# Loads that wait at a depot (note N58; claude/pickup-concept.md, "A load that does not fit"). You change into a car that has no room for something on board, or whose tank cannot get it there: it stays behind.
#   - It waits where you left it, for free. When you are there it is on the board like any job, first of all, and auto-pick takes it before anything else. Only a car with the right spot free can take it.
#   - Its due date stays what it was, and so does what being late costs. It is there until CFG.shop.gone_after days after that, the whole of the last one. Then the job is gone, and what dropping it would
#     have cost is due (Game.drop_fee).
#   - One you took on at this very depot does not wait. It goes back on the board for free, as it does when you take it off by hand; what it has paid on the way goes back too.
# state.waiting in the save has every one of them, and "waits" on it says in which town. The board of that town holds the same record, so taking it works as for any job (Game.take_job). Picked up and
# taken off again before you leave, it waits on, for free; the mark goes when a run is over (Game.finish_run).

static func C() -> Dictionary: return Game.CFG.shop
static func all() -> Array: return Game.state.waiting
static func at(town: String) -> Array: return all().filter(func(j): return String(j.waits) == town)
static func here(j: Dictionary) -> bool: return String(j.get("waits", "")) == String(Game.state.at)      # it waits at this depot, or did until you picked it up on this visit

static func gone_day(j: Dictionary) -> float: return float(j.due) + float(C().gone_after)      # the last day it is there: "Gone after Day 68"
static func over(j: Dictionary) -> bool: return floorf(float(Game.state.day)) > gone_day(j)      # (days run in halves: that evening it is still there)

# ---------- leaving one behind
# What would become of a load that comes off the car at this depot: "board" = back on it, "waits", or "gone" = it is so late that the job is over at once.
static func fate(j: Dictionary) -> String:
    if here(j): return "waits"
    if String(j.get("from", "")) == String(Game.state.at): return "board"
    return "gone" if over(j) else "waits"

# What that costs now: a load that waits costs nothing until it is given up.
static func costs(j: Dictionary) -> float: return 0.0 if fate(j) == "waits" else Game.drop_fee(j)
static func later(j: Dictionary) -> float: return Game.drop_fee(j, "away")      # and what giving it up costs, wherever you are by then

# Does it. The load is off the car already (MyCars.take). The caller saves.
static func put(j: Dictionary) -> void:
    var S: Dictionary = Game.state
    var how := fate(j)
    S.cash = float(S.cash) - costs(j)
    j.slot = String(j.get("made", j.slot))      # (as it was on the board it came from: another car has other spots)
    match how:
        "board":
            j.erase("paid")
            S.board.append(j)
        "waits":
            j.waits = S.at
            S.waiting.append(j)
            S.board.push_front(j)

static func took(j: Dictionary) -> void:      # it is on board (Game.take_job)
    Game.state.waiting = all().filter(func(w): return int(w.id) != int(j.id))

static func left() -> void: for j in Game.state.cargo: j.erase("waits")      # you have driven off with them: from now on they are loads like any other

# ---------- the board
static func show() -> void:      # a new board (Game.refresh_board): what waits here comes first, the best paid on top
    var mine := at(Game.state.at)
    mine.sort_custom(func(a, b): return Early.owed(a) < Early.owed(b))
    for j in mine: Game.state.board.push_front(j)

# The ones here that this car can take, all of them together: auto-pick loads these before it looks at anything new (AutoPick.picks). The best paid first. want = a rule each has to pass.
static func first(want := func(_j): return true) -> Array:
    var mine: Array = at(Game.state.at).filter(func(j): return Spots.of(j) != "" and want.call(j))
    mine.sort_custom(func(a, b): return Early.owed(a) > Early.owed(b))
    var out := []
    for j in mine: if Depot.with_loads(loaded(out), func(): return Depot.can_take(j)): out.append(j)
    return out

static func loaded(jobs: Array) -> Array: return jobs.map(func(j): return (j as Dictionary).merged({"slot": Spots.of(j)}, true))      # as they would be on board: each in its spot

# ---------- days go by (Game.finish_run): the ones that have waited too long are given up. [{name, town, fee}]
static func days_pass() -> Array:
    var S: Dictionary = Game.state
    var out := []
    for j in all().filter(over):
        var fee := later(j)
        S.cash = float(S.cash) - fee
        out.append({"id": int(j.id), "name": String(j.name), "town": String(j.waits), "fee": fee})
    S.waiting = all().filter(func(j): return not over(j))
    return out

# ---------- a save that has just been read (Game._repaired)
static func mend(data: Dictionary) -> void:
    data.waiting = data.waiting.filter(func(j): return Game._job_ok(j) and Game.towns.has(j.get("waits", "")) and bool(Game.towns[j.waits].depot) and not data.cargo.any(func(c): return int(c.id) == int(j.id)))
    data.board = data.board.filter(func(j): return not j.has("waits"))      # (a copy of its own in the file: the board gets the very one again)

static func because(id: String, j: Dictionary) -> String:      # why there is no place for it in that car: "the convertible has no place for a passenger"
    var car := CarShop.called(id)
    match MyCars.why_out(id, j):
        "no spot": return "the %s has no %s" % [car, "place for a trailer" if Spots.what(j) == "trailer" else ("place for a passenger" if Spots.what(j) == "person" else "place for goods")]
        "too far": return "too far for the %s's tank" % car
        "full": return "the %s is full" % car
    return ""
