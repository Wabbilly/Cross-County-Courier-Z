extends Node
# Only in the test app (note N42): a few lines about every run Billy drives himself, to tune the road director by: how long the quiet stretches were, what hit
# the car, where and why the run ended. They go to one file, user://perf/log-runs.txt, which "Put Courier Z on my iPhone" fetches into the folder Phone logs with
# the other logs. The game itself writes none of this down: scripts/run_director.gd only says what happens, and nobody listens but this and the tests.
# Not of the test ride, which nobody drives. Numbers: phone_cfg.gd.

const CFG := preload("res://phone_test/phone_cfg.gd")

var phone: Node
var run: Node                  # the run being written about
var note := {}

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
    if run != null and not is_instance_valid(run):
        run = null
        if not note.is_empty(): _write("left before the end")
    var now: Node = phone.main.current if is_instance_valid(phone.main.current) else null
    if run == null and phone.ride == null and now != null and phone.main.screen == "run" and now.get("director") != null and now.over == "": _begin(now)
    if run == null or note.is_empty() or phone.ride != null: return
    if run.over == "":
        if not run.get_tree().paused:
            note.secs += dt
            if run.mode == "gun": note.gun += dt
        if run.packs.busy() and not run.get_tree().paused:      # how the phone does while a pack of zombies is out (note N57)
            note.pack.n += 1
            note.pack.secs += dt
            note.pack.worst = maxf(note.pack.worst, dt * 1000.0)
            if dt * 1000.0 > 1000.0 / CFG.GOAL_FPS + CFG.SLACK_MS: note.pack.late += 1
        note.mile = run.driven()
        note.health = float(Game.state.health)
        note.kills = run.kills
        return
    if run.over == "wreck": note.health = 0.0
    _write({"arrive": "arrived in %s" % Game.towns[run.exits.taken.get("town", run.run.to)].name, "wreck": "wrecked", "gas": "out of gas", "quit": "called off", "turn": "turned back from a boss"}.get(run.over, run.over))

func _begin(r: Node) -> void:
    run = r
    note = {"when": Time.get_datetime_string_from_system(false, true), "from": Game.state.at, "to": r.run.to, "miles": r.miles_left(r.miles), "secs": 0.0, "gun": 0.0, "mile": 0.0, "kills": 0, "health": float(Game.state.health),
        "health0": float(Game.state.health), "ammo0": float(Game.state.ammo), "tier": Game.danger_tier(r.run, 0.0), "parts": roundi(Game.upgrade_share() * 100.0), "armor": roundi(Game.armor_share() * 100.0), "pack": {"n": 0, "secs": 0.0, "worst": 0.0, "late": 0}, "quiet": [], "hurt": {}, "last": "", "came": []}
    var d: RunDirector = r.director
    d.quiet_ended.connect(func(secs: float, came: String): if secs >= CFG.QUIET_FROM: note.quiet.append([secs, maxf(0.0, note.secs - secs), came]))
    d.was_hit.connect(func(source: String, lost: float):
        note.hurt[source] = float(note.hurt.get(source, 0.0)) + lost
        note.last = source)
    d.stepped_in.connect(func(what: String, _secs: float): note.came.append("%s at %d s" % [what, int(note.secs)]))
    d.breather_began.connect(func(_lost: float): note.came.append("breather at %d s" % int(note.secs)))

func _near() -> String:      # the last town on the way that was passed
    var out: String = note.from
    if is_instance_valid(run):
        for t in run.track.towns: if float(t.at) <= run.prog: out = t.town
    return Game.towns[out].name

func _rockets() -> String:
    if not is_instance_valid(run): return "not known"
    if not run.rockets.has(): return "no launcher"
    var out := "%d fired, %d zombies" % [run.rockets.log.fired, run.rockets.log.killed]
    if run.packs.met.packs == 0: return out + ", no pack met"
    return out + ", %d packs met with %d in them, picture level %d. While one was out: %.0f frames a second, the longest %.0f ms, %d of %d late" % [run.packs.met.packs, run.packs.met.zombies, Quality.level,
        note.pack.n / maxf(0.01, note.pack.secs), note.pack.worst, note.pack.late, note.pack.n]

func _write(how: String) -> void:
    var q: Array = note.quiet
    var longest := 0.0
    for x in q: longest = maxf(longest, x[0])
    var by: Array = note.hurt.keys()
    by.sort_custom(func(a, b): return float(note.hurt[a]) > float(note.hurt[b]))
    var lines := ["%s  %s to %s, build %s" % [note.when, Game.towns[note.from].name, Game.towns[note.to].name, phone.build],
        "  ended: %s after %d of %d miles, %d s, last town %s%s" % [how, int(note.mile), int(note.miles), int(note.secs), _near(), ", last hit: %s" % note.last if how == "wrecked" else ""],
        "  car: %d%% of all parts, %d%% of the armor, danger %d, health %d to %d, %d rounds used, %d kills, %d%% of the time on the gun" % [note.parts, note.armor, note.tier, int(note.health0), int(note.health),
            int(note.ammo0 - float(Game.state.ammo) + (float(run.taken.ammo) if is_instance_valid(run) else 0.0)), note.kills, roundi(100.0 * note.gun / maxf(1.0, note.secs))],
        "  quiet: %s" % ("nothing of %d s or more" % int(CFG.QUIET_FROM) if q.is_empty() else "%d of %d s or more, longest %.1f: %s" % [q.size(), int(CFG.QUIET_FROM), longest, ", ".join(q.map(func(x): return "%.1f at %d s%s" % [x[0], int(x[1]), " (%s)" % x[2] if x[2] != "" else ""]))]),
        "  rockets: %s" % _rockets(),
        "  director: %s" % (", ".join(note.came) if not note.came.is_empty() else "left it alone"),
        "  hit by: %s" % ("nothing" if by.is_empty() else ", ".join(by.map(func(k): return "%s %.1f" % [k, float(note.hurt[k])])))]
    note = {}
    var path := CFG.DIR.path_join(CFG.RUNS_FILE)
    var runs := Array(FileAccess.get_file_as_string(path).split("\n\n", false)) if FileAccess.file_exists(path) else []
    runs.append("\n".join(lines))
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f: f.store_string("\n\n".join(runs.slice(-CFG.RUNS_KEPT)) + "\n\n")
