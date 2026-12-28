class_name Spots
extends RefCounted
# The cargo spots of the car you drive (note N58). Its file lists them ("spots"), and whatever shows, fills or counts them goes through that list.
# A load is a trailer, goods or a person, and a spot says which of these it takes. A job on a board carries the spot it was made for in its "slot" (KINDS: what the first car has, and what a
# mile pays goes by it); of() says which spot of this car it would ride in. Once it is on board, its slot is the id of the spot it is in.
# A spot's id is also its colour and its icon on tags, on the car and on the map (UI.SLOT, UI.icon). What it is called there is up to the car: a "seat" can be the back seat or the front seat.

const KINDS := ["trailer", "trunk", "seat"]

static func all() -> Array: return Game.car().spots
static func ids() -> Array: return all().map(func(s): return s.id)

static func title(id: String) -> String:      # "Back seat"
    for s in all(): if s.id == id: return s.name
    return id.capitalize()

static func what(j: Dictionary) -> String:      # what kind of load it is
    if j.get("slot", "") == "trailer" or String(j.get("trailer", "")) != "": return "trailer"
    return "goods" if String(j.get("person", "")) == "" else "person"

# The spot of a car (the one you drive) that this load rides in: the one it was made for if there is one, else the first that takes its kind. "" = this car has no room for such a load.
static func of(j: Dictionary, spots := all()) -> String:
    var kind := what(j)
    for s in spots: if s.id == j.get("slot", "") and s.takes.has(kind): return s.id
    for s in spots: if s.takes.has(kind): return s.id
    return ""

static func room(j: Dictionary) -> bool:      # ... and there is nothing in it yet
    var id := of(j)
    return id != "" and Game.slot_job(id) == null

# The jobs of this board that the car has a spot for. (The others stay on it: after a change of cars they may fit.)
static func board() -> Array: return Game.state.board.filter(func(j): return of(j) != "")

# What there is to carry that was made for this spot (Game.CARGO) and fits this car.
static func goods(kind: String) -> Array: return Game.CARGO[kind].filter(func(c): return of((c as Dictionary).merged({"slot": kind})) != "")

# Which way a passenger with a gun shoots.
static func shoots() -> String: return "left" if float(Game.car().crew.armed.window[2]) < 0.0 else "right"

# A save's loads, sorted into the spots of its car. What there is no room for (it was saved in a car this build does not have) waits at this depot, or goes back on its board.
static func settle() -> void:
    var full := {}
    for j in Game.state.cargo.duplicate():
        var id := of(j)
        if id == "" or full.has(id):
            Game.state.cargo.erase(j)
            if Waiting.fate(j) == "gone": Game.state.board.append(j)      # (nobody pays for something he was not told about)
            else: Waiting.put(j)
            continue
        j.slot = id
        full[id] = true

static func known(id: String) -> bool: return KINDS.has(id) or Cars.ids().any(func(c): return Cars.of(c).spots.any(func(s): return s.id == id))
