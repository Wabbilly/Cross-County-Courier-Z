extends RefCounted
# The first launch check of the test app (P5, batch B14): what does a player meet in the first minutes after installing the game? The app is opened a few times (CFG.FIRST_STARTS),
# and each time it plays those minutes by itself (ride.gd, kind "first"): the intro, the title, the garage, the map, then runs in which everything happens once.
#   fresh   before that start, what Godot and the graphics driver keep of this app is emptied, so it is like the first start after an install
#   way     "now", or "old": as the game was until Dec 28 (CFG.warm.draw.on = false)
# An app cannot open itself again. So it closes itself, and a finger opens it. What is left to do is kept in FILE until the last start is done.

const CFG := preload("res://phone_test/phone_cfg.gd")
const FILE := "user://first.json"
const WAYS := {"now": "as it is now", "old": "as until Dec 28"}
const WAITS := [["title", "Title there after, ms"], ["stood", "Its car stood still for, ms"], ["garage", "Garage there after, ms"], ["run", "First run there after, ms"]]      # the title from the start of the app, the others from the button

static var stand_in := Callable()      # the trip test: called instead of closing the app

# What this start of the app is for: {"todo": [this start, the ones after it], "done": [what the starts before it wrote down]}, or {} = nothing.
static func plan() -> Dictionary:
    if not FileAccess.file_exists(FILE): return {}
    var p = JSON.parse_string(FileAccess.get_file_as_string(FILE))
    if not p is Dictionary or not p.get("todo") is Array or p.todo.is_empty() or not p.get("done") is Array: return {}
    if p.todo[0].get("opened", false):      # it was begun and never finished: somebody closed the app. Then it is an ordinary start again
        DirAccess.remove_absolute(FILE)
        return {}
    p.todo[0].opened = true
    _keep(p)
    return p

static func _keep(p: Dictionary) -> void:
    var f := FileAccess.open(FILE, FileAccess.WRITE)
    if f: f.store_string(JSON.stringify(p))

# From the button: the first start is prepared. Returns what was emptied, for the log.
static func begin(starts: Array) -> String:
    var p := {"todo": starts.duplicate(true), "done": []}
    var out := _ready_for(p.todo[0])
    _keep(p)
    return out

# This start is done (result: what it wrote down), or it was cut off by a call (result {}) and is played again. Returns what was emptied for the next one.
static func next(p: Dictionary, result: Dictionary) -> String:
    var this: Dictionary = p.todo[0]
    this.erase("opened")
    if not result.is_empty():
        p.done.append(result.merged(this))
        p.todo.pop_front()
    if p.todo.is_empty():
        DirAccess.remove_absolute(FILE)
        return ""
    var out := _ready_for(p.todo[0])
    _keep(p)
    return out

static func _ready_for(start: Dictionary) -> String:
    if not start.fresh: return "nothing emptied"
    var got := empty(folders())
    return "emptied %d files, %d KB: %s" % [got.files, got.kb, ", ".join(got.names)]

# Where shaders are kept once they are made. Only folders of this app, and on a computer only Godot's own.
static func folders() -> Array:
    var out := ["user://shader_cache"]
    if OS.has_feature("ios"): out.append_array([OS.get_cache_dir(), OS.get_temp_dir()])      # (this app's Library/Caches and tmp)
    return out

# Everything in these folders goes, and the folders in them. {"files", "kb", "names": the largest first, with their folders}
static func empty(where: Array) -> Dictionary:
    var all := []
    for root in where: _clear(root, "", all)
    all.sort_custom(func(a, b): return a[1] > b[1])
    return {"files": all.size(), "kb": all.reduce(func(sum, q): return sum + q[1], 0) / 1024, "names": all.slice(0, 12).map(func(q): return "%s %d KB" % [q[0], q[1] / 1024])}

static func _clear(root: String, below: String, all: Array) -> void:
    var here := root.path_join(below)
    var dir := DirAccess.open(here)
    if dir == null: return
    dir.include_hidden = true
    for name in dir.get_files():
        var f := FileAccess.open(here.path_join(name), FileAccess.READ)
        var size := f.get_length() if f else 0
        f = null
        if DirAccess.remove_absolute(here.path_join(name)) == OK: all.append([below.path_join(name), size])
    for name in dir.get_directories():
        if dir.is_link(name): continue
        _clear(root, below.path_join(name), all)
        DirAccess.remove_absolute(here.path_join(name))

# The app goes away: at once, so that nothing is written on the way out. (On an iPhone an app may not close itself in the ordinary way; this one is only for testing.)
static func close(tree: SceneTree) -> void:
    if stand_in.is_valid(): stand_in.call()
    elif OS.has_feature("ios"): OS.kill(OS.get_process_id())
    else: tree.quit()

# All the starts side by side: for each scene the longest frame and how many were over CFG.FIRST_MS.
static func table(done: Array) -> String:
    var out := "The first minutes after opening the app: the longest frame in ms, and in brackets how many were over %d ms\n(Getting ready, nothing moves: pictures in which nothing on the screen moved, so nobody sees them. In brackets how many there were)\n%-28s" % [int(CFG.FIRST_MS), ""]
    for d in done: out += " %-17s" % ("emptied before" if d.fresh else "opened again")
    out += "\n%-28s" % ""
    for d in done: out += " %-17s" % WAYS[d.way]
    out += "\n%-28s" % "Low Power Mode"
    for d in done: out += " %-17s" % d.power
    out += "\n"
    for row in rows(done):
        out += "%-28s" % row[0]
        for q in row[1]: out += " %-17s" % ("%d (%d)" % [roundi(q.worst), int(q.over)] if q else "")
        out += "\n"
    for k in WAITS:
        out += "%-28s" % k[1]
        for d in done: out += " %-17s" % str(roundi(d.get(k[0], 0.0)))
        out += "\n"
    return out

# The scenes in the order they were played, each with what every start says about it (null = it did not play that): [[name, [{"worst", "over"}, ...]], ...]
static func rows(done: Array) -> Array:
    var ids := []
    for d in done: for q in d.scenes: if not ids.has(q.id): ids.append(q.id)
    var out := []
    for id in ids:
        var row := [id, []]
        for d in done:
            var got: Array = d.scenes.filter(func(q): return q.id == id)
            row[1].append(got[0] if not got.is_empty() else null)
            if not got.is_empty(): row[0] = got[0].name
        out.append(row)
    return out
