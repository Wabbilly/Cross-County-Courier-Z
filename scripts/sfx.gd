extends Node
# Sound. Autoloaded as "Sfx". What every sound is, how loud and how important it is lives in Game.SOUND and Game.SOUND_MIX;
# the recordings are in assets/audio (sources and licences: assets/audio/CREDITS.md, made by tools/audio).
#
#   Sfx.play("mg_t1")                        one shot. Several recordings of a sound (mg_t1_1, mg_t1_2 ...) take turns by chance.
#   Sfx.play("crash", 0.1, 0.2, 1.0, where)  where = a Vector3 in the run: it comes from that side and fades with distance.
#   Sfx.loop("bike3", "bike_engine", level, pitch, where)      start or change a loop. Call it every frame, or once and leave it.
#   Sfx.stop("bike3")                        fade a loop out. Sfx.stop_loops() ends them all.
#   Sfx.cabin(0.8)                           0 = outside, 1 = behind glass: everything in the world is muffled, the menus are not.
#
# A sound with no file is silent and never an error. Sound has its own dice, so it never changes how a run plays out.

const DIRS := ["res://assets/audio/", "res://assets/sfx/"]
# until every recording is in: the old made-up sound that stands in for a new name
const STAND_IN := {"engine_t1": "engine", "engine_t2": "engine", "engine_t3": "engine", "engine_t4": "engine", "mg_t1": "mg", "mg_t2": "mg", "mg_t3": "mg", "mg_t4": "mg",
    "raider_mg": "mg", "glass_crack": "glass", "glass_shatter": "glass", "bottle_burst": "glass", "skid": "screech", "bat_hit": "hit", "big_hit": "hit", "big_groan": "groan",
    "zombie_attack": "groan", "bike_rev": "horn", "rammer_roar": "horn", "panel_tear": "crash", "ram_metal": "crash", "bike_crash": "crash", "buy": "cash", "fit": "grab", "load": "grab"}
const OLD := {"glass": "glass_shatter", "screech": "skid"}      # names from before the recordings; "engine" and "mg" follow what is fitted

var files := {}            # id -> Array of AudioStream
var last_pick := {}        # id -> index played last, so the same take never comes twice in a row
var last_played := {}      # id -> when, so a burst of the same sound does not pile up
var shots := []            # one-shot voices: {flat, near, p, id, pri, t, live}
var loops := {}            # key -> {id, want, level, pitch, pitch_now, at, p, stopping, until}
var loop_players := []     # {p, key}
var rng := RandomNumberGenerator.new()      # its own dice, so sound never changes how a run plays out
var duck := 0.0            # seconds left of holding the engines down under a warning
var cabin_want := 0.0
var cabin_now := 0.0
var muffle: AudioEffectLowPassFilter
var world_bus := 0
var held := false          # the tree is paused: the road goes quiet, the menu still clicks
var missing := {}          # ids asked for that have no file (read by the trip test)
var waiting := []           # sounds due in a moment (soon())
var peak_voices := 0       # most voices ever running at once (read by the trip test)

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var M: Dictionary = Game.SOUND_MIX
    world_bus = AudioServer.bus_count
    AudioServer.add_bus(world_bus)
    AudioServer.set_bus_name(world_bus, "World")
    AudioServer.set_bus_send(world_bus, "Master")
    muffle = AudioEffectLowPassFilter.new()
    muffle.cutoff_hz = 20000.0
    muffle.resonance = 0.5
    AudioServer.add_bus_effect(world_bus, muffle)
    AudioServer.set_bus_effect_enabled(world_bus, 0, false)
    var lim := AudioEffectHardLimiter.new()      # a busy fight is held under the ceiling instead of crackling
    lim.ceiling_db = float(M.ceiling)
    AudioServer.add_bus_effect(0, lim)
    for i in range(int(M.voices)):
        shots.append({"flat": _player(false), "near": _player(true), "p": null, "id": "", "pri": 0, "t": 0.0})
    for i in range(int(M.loops)):
        loop_players.append({"flat": _player(false), "near": _player(true), "p": null, "key": ""})

func _player(placed: bool) -> Node:
    if not placed:
        var p := AudioStreamPlayer.new()
        add_child(p)
        return p
    var q := AudioStreamPlayer3D.new()      # only used for left and right: how loud it is with distance is worked out here
    q.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
    q.attenuation_filter_cutoff_hz = 20500.0
    q.max_db = 6.0
    q.panning_strength = float(Game.SOUND_MIX.pan)
    add_child(q)
    return q

# ---------- which file
func real_name(id: String) -> String:      # what a name stands for now
    match id:
        "engine": return "engine_t%d" % (Game.fitted("engine") + 1)
        "mg": return "mg_t%d" % (Game.fitted("gun") + 1)
    return OLD.get(id, id)

func takes(id: String) -> Array:      # every recording of a sound, loaded the first time it is asked for
    if files.has(id):
        return files[id]
    var out := []
    for dir in DIRS:
        for ext in [".ogg", ".wav"]:
            if ResourceLoader.exists(dir + id + ext):
                out.append(load(dir + id + ext))
        for n in range(1, 10):
            var found := false
            for ext in [".ogg", ".wav"]:
                for sep in ["_", ""]:
                    if ResourceLoader.exists(dir + id + sep + str(n) + ext):
                        out.append(load(dir + id + sep + str(n) + ext))
                        found = true
            if not found: break
        if not out.is_empty(): break      # (a recording replaces the old made-up sound of the same name)
    if out.is_empty() and STAND_IN.has(id):
        out = takes(STAND_IN[id]).map(func(s): return s.duplicate())
    if is_loop(id):
        for s in out:
            if s is AudioStreamOggVorbis: s.loop = true
            elif s is AudioStreamWAV:
                s.loop_mode = AudioStreamWAV.LOOP_FORWARD
                s.loop_end = int(s.get_length() * s.mix_rate)
    if out.is_empty(): missing[id] = true
    files[id] = out
    return out

func is_loop(id: String) -> bool:
    return id in Game.SOUND_MIX.looped

func on() -> bool:
    return bool(Game.state.get("settings", {}).get("sound", true))

func _db(id: String) -> float:
    return float(Game.SOUND.get(id, Game.SOUND_MIX.unknown))

func _pri(id: String) -> int:
    return int(Game.SOUND_MIX.priority.get(id, 4))

# How much quieter something is from where the camera stands.
func _away(at: Variant) -> float:
    if not at is Vector3: return 0.0
    var cam := get_viewport().get_camera_3d()
    var d: float = (at as Vector3).distance_to(cam.global_position) if cam else (at as Vector3).length()
    var M: Dictionary = Game.SOUND_MIX
    if d > float(M.far): return -80.0
    return -float(M.falloff) * log(maxf(d, float(M.near)) / float(M.near)) / log(2.0)

# ---------- one shots
# vary = random pitch spread (0.1 = plus or minus 10%); gap = shortest time between two plays of this sound;
# at = where in the run it happens (leave it out for a sound with no place); db = louder or softer than usual.
func play(id: String, vary := 0.06, gap := 0.0, pitch := 1.0, at: Variant = null, db := 0.0) -> void:
    if not on(): return
    id = real_name(id)
    if is_loop(id):      # a loop asked for as a one-shot: it sounds for a moment and fades
        loop("once_" + id, id, 1.0, pitch, at)
        loops["once_" + id].until = _now() + float(Game.SOUND_MIX.once)
        return
    var now := _now()
    if gap > 0.0 and now - float(last_played.get(id, -99.0)) < gap: return
    var all := takes(id)
    if all.is_empty(): return
    var lost := _away(at)
    if lost <= -60.0: return
    last_played[id] = now
    var v = _free_voice(id)
    if v == null: return
    var n := rng.randi() % all.size()
    if all.size() > 1 and n == int(last_pick.get(id, -1)): n = (n + 1) % all.size()
    last_pick[id] = n
    var p: Node = v.near if at is Vector3 else v.flat
    _halt(v)
    v.p = p
    v.id = id
    v.pri = _pri(id)
    v.t = now
    p.bus = "Master" if id in Game.SOUND_MIX.menu else "World"
    p.stream = all[n]
    p.volume_db = _db(id) + lost + db + rng.randf_range(-1.0, 1.0) * float(Game.SOUND_MIX.vary_db)
    p.pitch_scale = maxf(0.05, pitch * rng.randf_range(1.0 - vary, 1.0 + vary))
    if at is Vector3: p.global_position = at
    p.stream_paused = false
    p.play()
    if id in Game.SOUND_MIX.warnings: duck = float(Game.SOUND_MIX.duck_hold)
    peak_voices = maxi(peak_voices, voices_now())

func _now() -> float:
    return Time.get_ticks_msec() / 1000.0

func _busy(v: Dictionary) -> bool:
    return v.p != null and v.p.playing

func _halt(v: Dictionary) -> void:
    if v.p != null and v.p.playing: v.p.stop()
    v.p = null

# A voice for this sound: a free one; its own oldest if it already has its share; or the least important one running.
# null = everything running matters more.
func _free_voice(id: String) -> Variant:
    var mine := []
    var free = null
    var least = null
    for v in shots:
        if not _busy(v):
            if free == null: free = v
            continue
        if v.id == id: mine.append(v)
        if least == null or int(v.pri) < int(least.pri) or (int(v.pri) == int(least.pri) and float(v.t) < float(least.t)): least = v
    if mine.size() >= int(Game.SOUND_MIX.at_once.get(id, Game.SOUND_MIX.at_once.any)):
        mine.sort_custom(func(a, b): return float(a.t) < float(b.t))
        return mine[0]
    if free != null: return free
    return least if int(least.pri) <= _pri(id) else null

func voices_now() -> int:
    var n := 0
    for v in shots:
        if _busy(v): n += 1
    for l in loop_players:
        if l.key != "": n += 1
    return n

func groan() -> void:
    play("groan", 0.12, 0.9)

# ---------- loops
# level 0..1 is how hard it is going, pitch its speed. Both slide to the new value, so nothing steps or clicks.
func loop(key: String, id: String, level := 1.0, pitch := 1.0, at: Variant = null) -> void:
    id = real_name(id)
    var l: Dictionary = loops.get(key, {})
    if l.is_empty() or l.id != id:
        if not l.is_empty(): _let_go(key)      # the same key with another sound: the old one makes room
        l = {"id": id, "level": 0.0, "pitch_now": pitch, "until": -1.0}
        loops[key] = l
    l.want = clampf(level, 0.0, 1.5)
    l.pitch = maxf(0.05, pitch)
    l.at = at
    l.stopping = false
    l.until = -1.0

func stop(key: String) -> void:
    if loops.has(key):
        loops[key].want = 0.0
        loops[key].stopping = true

func stop_loops(at_once := false) -> void:
    for key in loops.keys():
        if at_once: _let_go(key); loops.erase(key)
        else: stop(key)

func has_loop(key: String) -> bool:
    return loops.has(key) and not loops[key].stopping

func _let_go(key: String) -> void:
    for s in loop_players:
        if s.key == key:
            s.p.stop()
            s.p = null
            s.key = ""

func _process(dt: float) -> void:
    var M: Dictionary = Game.SOUND_MIX
    var quiet := get_tree().paused
    if quiet != held:
        held = quiet
        for v in shots:
            if v.p != null and v.p.bus == &"World": v.p.stream_paused = quiet
        for s in loop_players:
            if s.p != null: s.p.stream_paused = quiet
    if held: return
    duck = maxf(0.0, duck - dt)
    while not waiting.is_empty():
        var due = null
        for w in waiting:
            if float(w[0]) <= _now(): due = w
        if due == null: break
        waiting.erase(due)
        play(due[1], due[2], due[3], due[4], due[5], due[6])
    cabin_now = move_toward(cabin_now, cabin_want, dt * float(M.cabin.speed))
    AudioServer.set_bus_effect_enabled(world_bus, 0, cabin_now > 0.01)
    if cabin_now > 0.01: muffle.cutoff_hz = float(M.cabin.open_hz) * pow(float(M.cabin.shut_hz) / float(M.cabin.open_hz), cabin_now)
    AudioServer.set_bus_volume_db(world_bus, float(M.cabin.db) * cabin_now)
    if loops.is_empty(): return
    if not on():
        stop_loops(true)
        return
    var now := _now()
    var ranked := []
    for key in loops.keys():
        var l: Dictionary = loops[key]
        if l.until > 0.0 and now > float(l.until): stop(key)
        l.level = move_toward(float(l.level), float(l.want), dt * (float(M.rise) if float(l.want) > float(l.level) else float(M.fall)))
        l.pitch_now = lerpf(float(l.pitch_now), float(l.pitch), minf(1.0, dt * float(M.glide)))
        if l.stopping and float(l.level) <= 0.001:
            _let_go(key)
            loops.erase(key)
            continue
        l.db = _db(l.id) + _away(l.at) + linear_to_db(maxf(0.0001, float(l.level))) - (float(M.duck_db) * minf(1.0, duck * 4.0) if l.id in M.ducked else 0.0)
        if float(l.level) > 0.004 and float(l.db) > -60.0 and not takes(l.id).is_empty(): ranked.append(key)
    if ranked.size() > loop_players.size():      # more going on than there are voices: the ones you would miss least wait
        ranked.sort_custom(func(a, b): return _pri(loops[a].id) * 12.0 + float(loops[a].db) > _pri(loops[b].id) * 12.0 + float(loops[b].db))
        ranked.resize(loop_players.size())
    for s in loop_players:
        if s.key != "" and not s.key in ranked: _let_go(s.key)
    for key in ranked:
        var l: Dictionary = loops[key]
        var s = null
        var open = null
        for t in loop_players:
            if t.key == key: s = t
            elif t.key == "" and open == null: open = t
        if s == null:
            s = open
            s.key = key
            s.p = s.near if l.at is Vector3 else s.flat
            var all := takes(l.id)
            s.p.bus = "World"
            s.p.stream = all[rng.randi() % all.size()]
            s.p.stream_paused = false
            s.p.volume_db = float(l.db)
            s.p.pitch_scale = float(l.pitch_now)
            if l.at is Vector3: s.p.global_position = l.at
            s.p.play(rng.randf() * s.p.stream.get_length() * 0.9)      # two of the same never start in step
        s.p.volume_db = float(l.db)
        s.p.pitch_scale = maxf(0.05, float(l.pitch_now))
        if l.at is Vector3 and s.p is AudioStreamPlayer3D: s.p.global_position = l.at
    peak_voices = maxi(peak_voices, voices_now())

func cabin(amount: float) -> void:
    cabin_want = clampf(amount, 0.0, 1.0)

# ---------- names kept from before
# The car's engine, for a caller that only knows how hard it works (0..1.3). In a run scripts/run_sound.gd does this in more detail.
func engine(work: float) -> void:
    loop("engine", "engine", 1.0, 0.75 + 0.5 * clampf(work, 0.0, 1.4))

func stop_engine() -> void:      # a run was left or its summary opened: the road stops
    waiting.clear()
    stop_loops()

func set_on(v: bool) -> void:
    Game.state.settings.sound = v
    Game.save_game()
    if not v:
        stop_loops(true)
        for s in shots: _halt(s)

# The same as play(), a moment from now: a body hits the road after it has been thrown, a casing after the shot.
func soon(after: float, id: String, vary := 0.06, gap := 0.0, pitch := 1.0, at: Variant = null, db := 0.0) -> void:
    if waiting.size() < 24: waiting.append([_now() + after, id, vary, gap, pitch, at, db])
