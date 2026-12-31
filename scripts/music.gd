extends Node
# Music. Autoloaded as "Music" (note N64). Nobody starts a song by name: it works out for itself what belongs where the player is.
#   the title   Theme, and it plays on through the garage and the map until the first run starts (Billy, Dec 30: one song from the start screen on).
#   the garage and the map after a run   October.
#   the road    Dust Devil without its voices. It comes and goes: a rest after every time through, and the next run goes on where the last one stopped.
#   a fight     (raiders, a pack, a roadblock, a street race) the same song hard, changed over on the bar line, and back when it has been quiet for a moment.
#   a boss      Moneyball, from the moment he shows up. It is the only thing that cuts in on the radio.
#   the radio   the button above the camera's: five stations of three or four songs, all there are but the boss's. A station plays instead of the driving and the fight music
#               until it is switched off.
# Quieter under a warning; silent under an ad, in the pause menu of a run, and while the app is not in front. And silent, the radio too, while the player listens to music of
# his own on his phone (Billy, Dec 29): only the iPhone app can tell, a few lines built into it say so (tools/ios/your_music.cpp).
# main.gd says which screen is up (at()); everything about a run is only read. Numbers: CFG.music (scripts/music_cfg.gd). A piece without a file is silence, never an
# error, and it has dice of its own, so it never changes how a run plays out.

signal changed      # the switch or the station

var C: Dictionary = Game.CFG.music
var where := ""                # the screen that is up: "title", "garage", "map", "run", "" (a tool without a main)
var it: Node                   # that screen
var decks := {}                # piece -> Deck. More than one only while one goes over into another
var lead := ""                 # the piece that is meant to be heard now, "" = quiet
var songs := {}                # path -> AudioStream, or null when there is none
var fetching := {}             # path -> true: being read in a thread
var kept := {"drive": 0.0, "garage": 0.0}      # where these go on the next time
var rest := {"drive": 0.0, "garage": 0.0}      # seconds of quiet left until these come round again
var hot := 0.0                 # above 0: a fight is on, or was a moment ago
var carry := false             # the title's song plays on in the garage and on the map
var up := 0.0                  # seconds this screen has been up (a run: since the car is on the road)
var tuning := 0.0              # seconds until the radio's song may come in
var on_air := ""               # the radio's song
var heard := ""                # the song the game itself has just played (Dust Devil on the road, October in the garage), until the radio has played one
var shift := {}                # station -> seconds: how far its own clock is from the real one, since it left out a song (_something_else)
var away := false              # the app is not in front
var back := 0.0                # above 0: it has only just come back to the front
var yours := false             # the player's own music plays, so ours does not
var yours_left := 0.0          # seconds until ours comes back once his has stopped
var held := false              # everything stands still
var ducked := 0.0
var rng := RandomNumberGenerator.new()
var made_up := false           # the tests: the pieces go by the frames' time instead of the sound card's, and make no sound
var wall := Callable()         # the tests: what time it is for the stations

class Deck extends RefCounted:
    var p: AudioStreamPlayer
    var piece := ""
    var t := 0.0               # where it is, seconds into its file
    var secs := 0.0            # how long that is
    var loop := -1.0
    var gain := 0.0            # 0 to 1, going to goal in fade seconds after wait
    var goal := 1.0
    var fade := 0.0
    var wait := 0.0
    var done := false          # it has come to its end
    func go(to: float, in_secs: float, after := 0.0) -> void:
        goal = to
        fade = in_secs
        wait = after

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    rng.randomize()
    for id in ["title", "garage"]: fetch(path_of(id))      # the first two, while the studio's intro is up

func _notification(what: int) -> void:
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: away = true
    elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
        away = false
        if OS.has_environment(YOURS): back = float(C.yours.back)      # (he may have started his music out there: first wait for the answer)

# ---------- the switch
func on() -> bool: return bool(Game.state.get("settings", {}).get("music", true))

func set_on(v: bool) -> void:
    Game.state.settings.music = v
    Game.save_game()
    if not v: stop()
    changed.emit()

func stop() -> void:      # all of it, now
    for id in decks.keys(): _drop(id)
    lead = ""
    on_air = ""

# ---------- his own music
const YOURS := "CCZ_YOUR_MUSIC"      # "1" while another app plays music, "0" while none does, not there where nobody can tell (a Mac, for one)

func may() -> bool: return on() and not yours      # may there be music at all now

func _listen(dt: float) -> void:
    dt = minf(dt, 0.1)      # (the first frame after the app was away is as long as it was)
    back = maxf(0.0, back - dt)
    if OS.get_environment(YOURS) == "1":
        if not yours:
            if where == "run": _keep_road()
            if held or back > 0.0: stop()
            else: _quiet_but("", float(C.yours.out))
            lead = ""
            on_air = ""
        yours = true
        yours_left = float(C.yours.wait)
    elif yours:      # not at once: between two of his songs it is quiet as well
        yours_left -= dt
        yours = yours_left > 0.0

# ---------- the radio
func stations() -> int: return C.radio.stations.size()
var station: int:              # which one is on, -1 = off
    get:
        var id := String(Game.state.get("settings", {}).get("radio", ""))
        for i in range(stations()): if C.radio.stations[i].id == id: return i
        return -1
    set(v): Game.state.settings.radio = "" if v < 0 or v >= stations() else String(C.radio.stations[v].id)

func next_station() -> String:      # what a tap on its button does. Returns the song that is on there, "" = off
    station += 1
    if station < 0: Sfx.play("radio_off")
    else: Sfx.play("radio_tune")
    _something_else(station)
    on_air = ""
    tuning = float(C.radio.first)
    if decks.has("radio"): decks.radio.go(0.0, float(C.radio.out))
    changed.emit()      # (it goes into the save with the next one, as the camera does: no writing in the middle of a run)
    return "" if station < 0 else String(on_now(station)[0][1])

func _clock() -> float: return wall.call() if wall.is_valid() else Time.get_unix_time_from_system()

# What a station plays at this moment: [the song (its file, its name, its seconds), how far into it]. They all go round by the clock, whether anybody listens or not.
func on_now(i: int) -> Array:
    var list: Array = C.radio.stations[i].songs
    var gap := float(C.radio.gap)
    var round_ := 0.0
    for s in list: round_ += float(s[2]) + gap
    var t := fposmod(_clock() + i * 47.0 + float(shift.get(i, 0.0)), round_)
    for k in range(list.size()):
        var long := float(list[k][2])
        if t < long - float(C.radio.least): return [list[k], t]
        if t < long + gap: return [list[(k + 1) % list.size()], 0.0]
        t -= long + gap
    return [list[0], 0.0]

# A station does not come in with the song that is on already, or a tap would seem to do nothing. It is at the start of its next one then, and goes on from there.
func _something_else(i: int) -> void:
    if i < 0 or heard == "" or String(on_now(i)[0][0]) != heard: return
    var to := 0.0
    for s in C.radio.stations[i].songs:
        to += float(s[2]) + float(C.radio.gap)
        if String(s[0]) == heard: break
    shift[i] = to - float(C.radio.first) - _clock() - i * 47.0      # (the dial turns first)

func _after(file: String) -> Array:      # the song after this one on the same station
    for s in C.radio.stations:
        for k in range(s.songs.size()): if s.songs[k][0] == file: return s.songs[(k + 1) % s.songs.size()]
    return []

# ---------- files, read in threads: none of this may cost a frame in a run
func path_of(piece: String) -> String: return String(C.dir) + String(C.pieces[piece].file)
func song_path(file: String) -> String: return String(C.dir) + String(C.radio.dir) + file + ".ogg"

func fetch(path: String) -> void:
    if songs.has(path) or fetching.has(path): return
    if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path) != OK: songs[path] = null
    else: fetching[path] = true

func ready_(path: String) -> bool:
    if songs.has(path): return true
    if not fetching.has(path): fetch(path)
    if songs.has(path): return true
    match ResourceLoader.load_threaded_get_status(path):
        ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
        ResourceLoader.THREAD_LOAD_LOADED: songs[path] = ResourceLoader.load_threaded_get(path)
        _: songs[path] = null
    fetching.erase(path)
    return true

func _forget_songs(but: String) -> void:      # of the radio only the song that is on stays in memory
    var its := String(C.dir) + String(C.radio.dir)
    for path in songs.keys(): if path.begins_with(its) and path != but: songs.erase(path)
    for path in fetching.keys():      # (tapped past before it was read)
        if path.begins_with(its) and path != but and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            ResourceLoader.load_threaded_get(path)
            fetching.erase(path)

# ---------- decks
func _start(piece: String, path: String, secs: float, from: float, loop := -1.0) -> Deck:
    if decks.has(piece): _drop(piece)
    var d := Deck.new()
    d.piece = piece
    d.secs = secs
    d.loop = loop
    d.t = from
    var s = songs.get(path)
    if s is AudioStreamOggVorbis and not made_up:
        s.loop = loop >= 0.0
        s.loop_offset = maxf(0.0, loop)
        d.p = AudioStreamPlayer.new()
        d.p.stream = s
        d.p.volume_db = float(C.far)
        add_child(d.p)
        d.p.play(from)
    decks[piece] = d
    return d

func _drop(piece: String) -> void:
    var d: Deck = decks.get(piece)
    if d == null: return
    decks.erase(piece)
    if d.p:
        d.p.stop()
        d.p.queue_free()

func _held() -> bool: return away or back > 0.0 or Store.showing or (where == "run" and get_tree().paused)

func _run_decks(dt: float) -> void:
    ducked = move_toward(ducked, 1.0 if Sfx.duck > 0.0 else 0.0, dt * float(C.duck_in if Sfx.duck > 0.0 else C.duck_out))
    for id in decks.keys():
        var d: Deck = decks[id]
        d.wait -= dt
        if d.wait <= 0.0: d.gain = d.goal if d.fade <= 0.0 else move_toward(d.gain, d.goal, dt / d.fade)
        if d.p:
            var now := d.p.get_playback_position()
            if d.p.playing: d.t = now
            else: d.done = true
            d.p.volume_db = maxf(float(C.far), float(C.radio.db if id == "radio" else C.pieces[id].db) + linear_to_db(maxf(0.0005, d.gain)) - float(C.duck_db) * ducked)
        else:      # (no file, or a test: it goes by the frames' time)
            d.t += dt
            if d.t >= d.secs:
                if d.loop >= 0.0: d.t = d.loop + fmod(d.t - d.secs, d.secs - d.loop)
                else: d.done = true
        if C.pieces.has(id) and d.goal > 0.0 and d.gain > 0.3: heard = String(C.pieces[id].get("song", ""))
        if d.done or (d.gain <= 0.0 and d.goal <= 0.0): _drop(id)

# ---------- what is on
func at(screen: String, node: Node) -> void:      # main.gd has put up another screen
    if where == "run" and screen != "run": _keep_road()
    if screen in ["title", "run"]: carry = false
    elif where == "title": carry = _title_on()
    where = screen
    it = node
    up = 0.0
    hot = 0.0
    if screen in ["map", "run"]:
        for id in ["drive", "fight"]: fetch(path_of(id))
    if screen == "run":
        for id in decks: decks[id].go(0.0, float(C.pieces[id].out) if C.pieces.has(id) else 0.5)
        lead = ""
        rest = {"drive": 0.0, "garage": 0.0}
        if station >= 0:
            _something_else(station)
            fetch(song_path(on_now(station)[0][0]))

func _process(dt: float) -> void:
    _listen(dt)
    if where == "" or not on():
        if not decks.is_empty(): stop()
        return
    var quiet := _held()
    if quiet != held:
        held = quiet
        for d in decks.values(): if d.p: d.p.stream_paused = quiet
    if quiet: return
    _run_decks(dt)
    if yours or not is_instance_valid(it): return
    match where:
        "title": if not is_instance_valid(it.get("intro")): _screen("title", dt)      # (the studio's intro has a sound of its own)
        "garage", "map":
            carry = carry and _title_on()      # (switched off, or his own music came: after that it is October)
            _screen("title" if carry else "garage", dt)
        "run": _road(dt)

func _title_on() -> bool: return decks.has("title") and decks.title.goal > 0.0

# One piece for as long as a screen is up.
func _screen(piece: String, dt: float) -> void:
    var P: Dictionary = C.pieces[piece]
    up += dt
    for id in decks: if id != piece and decks[id].goal > 0.0: decks[id].go(0.0, float(C.pieces[id].out) if C.pieces.has(id) else 0.5)
    if decks.has(piece):
        lead = piece
        if kept.has(piece): kept[piece] = decks[piece].t
        if decks[piece].goal <= 0.0: decks[piece].go(1.0, float(P.in))
        return
    if lead == piece and P.has("rest"):      # it has come to its end
        rest[piece] = rng.randf_range(float(P.rest[0]), float(P.rest[1]))
        kept[piece] = 0.0
        lead = ""
    if rest.has(piece):
        rest[piece] = maxf(0.0, float(rest[piece]) - dt)
        if float(rest[piece]) > 0.0: return
    if not ready_(path_of(piece)): return
    lead = piece
    var from := float(kept.get(piece, 0.0))
    from = floorf(from / float(P.bar)) * float(P.bar) if from < float(P.secs) - 12.0 else 0.0
    _start(piece, path_of(piece), float(P.secs), from, float(P.get("loop", -1.0))).go(1.0, float(P.in) if from > 0.0 else 0.05)

# ---------- a run
func boss_on() -> bool: return it.boss.state in ["fight", "last", "crash"] or (it.boss.state == "ahead" and it.boss.hauler != null)
func fight_on() -> bool: return it.raiders.busy() or it.packs.busy() or it.roadblock.active() or it.race.state in ["countdown", "racing"]

func _keep_road() -> void:      # the next run goes on where this one stopped
    if decks.has("drive") and decks.drive.goal > 0.0: kept.drive = _phrase(decks.drive.t)

# Where the driving music comes back in: the next start of a phrase, or its beginning if hardly anything is left.
func _phrase(t: float) -> float:
    var P: Dictionary = C.pieces.drive
    var n := int(ceil(t / float(P.bar) / float(P.phrase) - 0.05)) * int(P.phrase)
    return 0.0 if n > int(P.bars) - int(C.road.least) else n * float(P.bar)

func _road(dt: float) -> void:
    var over: bool = it.over != ""
    if over or it.hud.has("done"):
        if lead != "" and lead != "garage":
            _keep_road()
            for id in decks: decks[id].go(0.0, float(C.road.ends.get(String(it.over), 0.8)))
            lead = ""
            on_air = ""
            up = 0.0
        if it.hud.has("done"):
            up += dt
            if up > float(C.road.summary): _screen("garage", dt)
        return
    if it.ramp_drive.doing == "": up += dt
    hot = float(C.road.hold) if fight_on() else maxf(0.0, hot - dt)
    tuning = maxf(0.0, tuning - dt)
    if it.boss.state == "ahead": fetch(path_of("boss"))
    if boss_on(): _cut_to_boss()
    elif station >= 0: _radio()
    else: _own(dt)

func _quiet_but(piece: String, secs: float) -> void:
    for id in decks: if id != piece and decks[id].goal > 0.0: decks[id].go(0.0, secs)

# He turns up: whatever plays goes, the radio dies in its own noise. Then only the road, until his piece can start so that its beat comes in with the fight.
func _cut_to_boss() -> void:
    var P: Dictionary = C.pieces.boss
    if lead != "boss":
        if lead == "radio": Sfx.play("radio_tune")
        _keep_road()
        _quiet_but("boss", 0.35)
        lead = "boss"
        on_air = ""
    if decks.has("boss") or not ready_(path_of("boss")): return
    var b = it.boss
    if b.state == "ahead":
        var v: float = it.road_v()
        var secs := minf(b.metres_to_fight() / maxf(v, 1.0), (b.hauler.gap() - 34.0) / maxf(v - b.hauler.own, 0.5))
        if secs > float(P.before): return
    _start("boss", path_of("boss"), float(P.secs), 0.0, float(P.loop)).go(1.0, float(P.in))

func _radio() -> void:
    if lead != "radio":
        if lead == "boss": Sfx.play("radio_tune")
        _keep_road()
        _quiet_but("radio", float(C.pieces.boss.out) if lead == "boss" else 0.25)
        lead = "radio"
        on_air = ""
        if up > 0.5: tuning = maxf(tuning, float(C.radio.first))
    if on_air != "" and decks.has("radio"): return
    var now := on_now(station)
    if on_air != "":      # that song is over: the next one on the same station
        now = [_after(on_air), 0.0]
    if now[0].is_empty(): return
    if not ready_(song_path(now[0][0])) or tuning > 0.0: return
    _forget_songs(song_path(now[0][0]))
    _start("radio", song_path(now[0][0]), float(now[0][2]), float(now[1])).go(1.0, float(C.radio.in))
    on_air = String(now[0][0])
    heard = ""

# The game's own music on the road: driving, a fight, and the way from one to the other.
func _own(dt: float) -> void:
    var P: Dictionary = C.pieces.drive
    var F: Dictionary = C.pieces.fight
    if lead in ["radio", "boss"]:      # that is over
        _quiet_but("", float(C.radio.out) if lead == "radio" else float(C.pieces.boss.out))
        lead = ""
        on_air = ""
        rest.drive = 2.5 if hot <= 0.0 else 0.0
    if hot > 0.0:
        if lead == "fight" or not ready_(path_of("fight")): return
        var late := 0.0
        if lead == "drive" and decks.has("drive"):      # the roll begins a beat before the next bar
            var bar := float(P.bar)
            late = fmod(decks.drive.t, bar) - (bar - float(F.pick_up))
            if late < 0.0 or late > 0.12: return
            kept.drive = _phrase(decks.drive.t + float(F.pick_up))
            decks.drive.go(0.0, float(C.road.beat), float(F.pick_up) - late)
        _start("fight", path_of("fight"), float(F.secs), late, float(F.loop)).go(1.0, 0.0)
        lead = "fight"
        return
    if lead == "fight" and decks.has("fight"):
        var bar := float(F.bar)
        var past := fposmod(decks.fight.t - float(F.pick_up), bar)
        if past > 0.12 or not ready_(path_of("drive")): return
        decks.fight.go(0.0, float(C.road.calm[1]))
        _start("drive", path_of("drive"), float(P.secs), float(kept.drive) + past).go(1.0, float(C.road.calm[0]))
        lead = "drive"
        return
    if lead == "drive":
        if decks.has("drive"): return
        lead = ""      # it has come to its end
        kept.drive = 0.0
        rest.drive = rng.randf_range(float(P.rest[0]), float(P.rest[1]))
    rest.drive = maxf(0.0, float(rest.drive) - dt)
    if float(rest.drive) > 0.0 or up < float(C.road.first) or not ready_(path_of("drive")): return
    _start("drive", path_of("drive"), float(P.secs), float(kept.drive)).go(1.0, float(P.in) if float(kept.drive) > 0.0 else 0.05)
    lead = "drive"
