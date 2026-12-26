extends Logger
# Everything the engine or a script complains about while the test app runs, counted by kind (note N50). The missing ground wrote 64,773 of these in 14 minutes
# and nobody saw them, because nothing on the phone kept them. They come from any thread, so this only counts; phone_test.gd writes them down once a frame.

const WORDS := ["error", "warning", "script error", "shader error"]

var lock := Mutex.new()
var kinds := {}                # what was said -> {"n", "type", "where"}
var errors := 0
var warnings := 0
var fresh: Array = []          # kinds nobody has written down yet

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
    lock.lock()
    var what := "%s (%s:%d, %s)" % [rationale if rationale != "" else code, file.get_file(), line, function]
    if not kinds.has(what):
        kinds[what] = {"n": 0, "type": WORDS[clampi(type, 0, 3)], "where": ""}
        fresh.append(what)
    kinds[what].n += 1
    if type == ERROR_TYPE_WARNING: warnings += 1
    else: errors += 1
    lock.unlock()

func count() -> int: return errors + warnings

func new_ones(where: String) -> Array:      # called by the game's own thread, which knows where the player is
    if fresh.is_empty(): return []
    lock.lock()
    var out := fresh
    fresh = []
    for k in out: kinds[k].where = where
    lock.unlock()
    return out

func told() -> String:      # the lot, the most frequent first
    lock.lock()
    var all := kinds.keys()
    all.sort_custom(func(a, b): return kinds[a].n > kinds[b].n)
    var out := "the engine and the scripts complained %d times: %d errors, %d warnings\n" % [errors + warnings, errors, warnings]
    for k in all: out += "  %d times, %s, first at %s: %s\n" % [kinds[k].n, kinds[k].type, kinds[k].where, k]
    lock.unlock()
    return out
