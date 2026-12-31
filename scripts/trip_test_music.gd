extends RefCounted
# The trip test's checks of the music and the car's radio (note N64, scripts/music.gd, scripts/run_hud_radio.gd).
#   -- --trip-test --only=music      or one of them:  --only=music_files  _places  _fight  _rest  _radio  _again  _boss  _button  _switch  _held  _yours  _dice  _real
# The pieces go by the frames' time here instead of the sound card's (Music.made_up), so that a minute of music is over in a second; _real plays one for real.

const FRAME := 1.0 / 30.0

var t: Node
var C: Dictionary = Game.CFG.music

func _init(test: Node) -> void: t = test

func run(one := "") -> String:
    var before: Dictionary = Game.state.duplicate(true)
    var was := [Music.made_up, Music.wall]
    for check in ["files", "places", "fight", "rest", "radio", "again", "boss", "button", "switch", "held", "yours", "dice", "real"]:
        if one != "" and one != check: continue
        Music.made_up = check != "real"
        Music.stop()
        Music.kept = {"drive": 0.0, "garage": 0.0}
        Music.station = -1
        Music.shift = {}
        Music.heard = ""
        var error: String = await call("_" + check)
        Music.made_up = was[0]
        Music.wall = was[1]
        Music.shift = {}
        Music.away = false
        _his("")
        Music.yours = false
        Music.back = 0.0
        Music.stop()
        t.get_tree().paused = false
        Game.state = before.duplicate(true)
        t._open_gates()
        if error != "": return "music, %s: %s" % [check, error]
    Game.save_game()
    t.main.go("garage")
    await t._frames(3)
    return ""

func _on() -> String:      # what is meant to be heard now
    var out := []
    for id in Music.decks: if Music.decks[id].goal > 0.0: out.append(id)
    out.sort()
    return "+".join(out)

func _until(what: String, secs: float) -> float:      # how long it takes until this plays, -1 = it never does
    for i in range(int(secs / FRAME)):
        if _on() == what: return i * FRAME
        await t._frames(1)
    return -1.0

func _road() -> Node:      # a run on which nothing happens, with its music going
    Game.state.at = "FLG"      # (no depot on the way: before one it goes quiet, and from Phoenix the third fight could fall into that)
    var r: Node = await t._stage()
    Music.rest.drive = 0.0
    return r

# ----- every file is there, as long as the numbers say, ours, and all of it small enough
func _files() -> String:
    var bytes := 0
    var said := FileAccess.get_file_as_string("res://assets/music/README.md") if FileAccess.file_exists("res://assets/music/README.md") else ""      # (not in an exported game)
    var todo := {}
    for id in C.pieces: todo[Music.path_of(id)] = float(C.pieces[id].secs)
    var names := {}
    for s in C.radio.stations:
        if s.songs.size() < 3 or s.songs.size() > 4: return "station %s has %d songs" % [s.id, s.songs.size()]
        for song in s.songs:
            todo[Music.song_path(song[0])] = float(song[2])
            if names.has(song[0]): return "%s is on two stations" % song[1]
            names[song[0]] = true
    # the whole soundtrack, 19 songs, but for the boss's (Billy, Dec 29): so what the title, the garage and the road have is on it as well
    if names.size() != 18 or names.has("moneyball"): return "%d songs on the radio%s" % [names.size(), ", the boss's too" if names.has("moneyball") else ""]
    for id in C.pieces: if id != "boss" and not names.has(String(C.pieces[id].get("song", ""))): return "the song of the %s is not on the radio" % id
    for path in todo:
        if not ResourceLoader.exists(path): return "there is no %s" % path
        var s: AudioStreamOggVorbis = load(path)
        if absf(s.get_length() - todo[path]) > 0.02: return "%s is %.3f seconds long, the numbers say %.3f" % [path.get_file(), s.get_length(), todo[path]]
        if FileAccess.file_exists(path): bytes += FileAccess.get_file_as_bytes(path).size()
        if said != "" and not said.contains(path.get_file()): return "assets/music/README.md does not say what %s is" % path.get_file()
    for id in C.pieces:
        var P: Dictionary = C.pieces[id]
        if P.has("loop") and (P.loop < 0.0 or P.loop > float(P.secs) * 0.5): return "%s goes back to a strange place" % id
        if P.has("loop") and absf(fposmod((float(P.secs) - float(P.loop)) / float(P.bar) + 0.5, 1.0) - 0.5) > 0.002: return "%s does not go round in whole bars" % id
    if bytes > 20 * 1000000: return "%.1f MB of music" % (bytes / 1e6)
    print("TRIP music files: %d of them, %.1f MB, and all as long as the numbers say" % [todo.size(), bytes / 1e6])
    return ""

# ----- the right piece on every screen, one going over into the next
func _places() -> String:
    t.main.go("title")
    if await _until("title", 3.0) < 0.0: return "the title has %s" % _on()
    # one song from the start screen on: the same player, never begun again, never quieter
    await t._frames(60)
    var song: Music.Deck = Music.decks.title
    for screen in ["garage", "map", "garage"]:
        var at := song.t
        t.main.go(screen)
        for i in range(90):
            await t._frames(1)
            if _on() != "title" or Music.decks.get("title") != song or song.t < at or song.goal < 1.0 or song.gain < 1.0: return "the title's song does not play on in the %s (\"%s\", at %.1f s after %.1f, loudness %.2f)" % [screen, _on(), song.t, at, song.gain]
            at = song.t
        if Music.decks.size() != 1: return "%s sounds beside the title's song in the %s" % [str(Music.decks.keys()), screen]
    var r: Node = await _road()
    var secs := await _until("drive", 6.0)
    if secs < 0.0: return "no driving music (\"%s\")" % _on()
    await t._frames(40)
    if Music.decks.size() != 1: return "%s on the road" % str(Music.decks.keys())
    for i in range(300):
        if Music.decks.drive.t > 9.0: break
        await t._frames(1)
    r.prog = r.miles
    for i in range(1200):
        if r.hud.has("done"): break
        await t._frames(1)
    if not r.hud.has("done"): return "the run did not end"
    if _on() != "": return "%s goes on after the run is over" % _on()
    var bar := float(C.pieces.drive.bar) * int(C.pieces.drive.phrase)
    var next: float = Music.kept.drive
    if next < 8.0 or absf(fposmod(next / bar + 0.5, 1.0) - 0.5) > 0.001: return "the next run goes on at %.2f seconds, which is not the start of a phrase" % next
    if await _until("garage", 6.0) < 0.0: return "nothing plays with the summary (\"%s\")" % _on()
    t.main.go("garage")
    if await _until("garage", 6.0) < 0.0: return "the garage after a run has \"%s\"" % _on()
    await t._frames(60)
    if _on() != "garage" or Music.decks.keys() != ["garage"]: return "%s in the garage after a run" % str(Music.decks.keys())
    var there: float = Music.decks.garage.t
    t.main.go("map")
    await t._frames(5)
    if _on() != "garage" or Music.decks.garage.t < there or Music.decks.garage.t > there + 1.0: return "the garage's piece does not play on while the map is up"
    r = await _road()
    if await _until("drive", 6.0) < 0.0 or absf(Music.decks.drive.t - next) > 0.3: return "the next run does not go on where the last one stopped"
    print("TRIP music places: the title's song on through garage and map, road, summary, garage; driving starts after %.1f s, the next run went on at %.1f s of it" % [secs, next])
    return ""

# ----- driving into a fight and back: on the bar line, both ways
func _fight() -> String:
    var r: Node = await _road()
    if await _until("drive", 6.0) < 0.0: return "no driving music"
    var P: Dictionary = C.pieces.drive
    var F: Dictionary = C.pieces.fight
    var waits := []
    for round_ in range(3):
        await t._frames(50 + round_ * 17)
        r.raiders.force("bike")
        for i in range(90):
            if r.raiders.busy(): break
            await t._frames(1)
        if not r.raiders.busy(): return "no raider came (round %d, %s to %s, mile %.0f of %.0f, over \"%s\", paused %s, health %.0f, still planned %d, race %s, roadblock %s, pack %s, wreck %s, leaving %s)" % [round_ + 1, Game.state.at, r.run.to, r.prog, r.miles,
            r.over, t.get_tree().paused, Game.state.health, r.raiders.plan.size(), r.race.busy(), r.roadblock.active(), r.packs.busy(), r.hazards.in_way(), r.ramp_drive.doing]
        var secs := 0.0
        while not Music.decks.has("fight") and secs < 4.0:
            secs += FRAME
            await t._frames(1)
        if not Music.decks.has("fight"): return "raiders are here and the music does not change"
        if secs > float(P.bar) + 0.1: return "the fight's music came after %.1f seconds" % secs
        waits.append(secs)
        var d: Music.Deck = Music.decks.get("drive")
        var f: Music.Deck = Music.decks.fight
        if d == null: return "the driving music stops dead"
        var off := fposmod((d.t - f.t + float(F.pick_up)) / float(P.bar) + 0.5, 1.0) - 0.5
        if absf(off) * float(P.bar) > 0.002: return "the fight comes in %.3f seconds beside the beat" % (off * float(P.bar))
        if d.goal > 0.0 or d.wait <= 0.0: return "the driving music does not wait for the bar line before it goes"
        await t._frames(int(ceil((float(F.pick_up) + float(C.road.beat)) / FRAME)) + 3)
        if Music.decks.keys() != ["fight"]: return "%s in the fight" % str(Music.decks.keys())
        await t._frames(60)
        for c in r.raiders.cars.duplicate(): c.leave("")
        for i in range(400):
            if not r.raiders.busy(): break
            await t._frames(1)
        if r.raiders.busy(): return "the raiders do not leave"
        secs = 0.0
        while _on() != "drive" and secs < 8.0:
            secs += FRAME
            await t._frames(1)
        if _on() != "drive": return "it never calms down (\"%s\")" % _on()
        if secs < float(C.road.hold) - 0.1 or secs > float(C.road.hold) + float(F.bar) + 0.2: return "it calms down %.1f seconds after the fight" % secs
        d = Music.decks.drive
        f = Music.decks.fight
        off = fposmod((f.t - float(F.pick_up) - d.t) / float(F.bar) + 0.5, 1.0) - 0.5
        if absf(off) * float(F.bar) > 0.002: return "the driving music comes back %.3f seconds beside the beat" % (off * float(F.bar))
        await t._frames(50)
        if Music.decks.keys() != ["drive"]: return "%s after the fight" % str(Music.decks.keys())
    # the other things that count as one, and what does not
    r.roadblock.state = "live"
    if not Music.fight_on(): return "a roadblock is not a fight"
    r.roadblock.state = "idle"
    r.race.state = "offer"
    if Music.fight_on(): return "it starts while the roadster only asks"
    r.race.state = "racing"
    if not Music.fight_on(): return "a race is not a fight"
    r.race.state = "idle"
    print("TRIP music fight: over on the bar line three times and back, after %s s" % ", ".join(waits.map(func(w): return "%.1f" % w)))
    return ""

# ----- the driving music ends, rests and comes back; a fight that starts in the quiet has its music at once
func _rest() -> String:
    var r: Node = await _road()
    if await _until("drive", 6.0) < 0.0: return "no driving music"
    Music.decks.drive.t = float(C.pieces.drive.secs) - 0.5
    await t._frames(30)
    if _on() != "": return "it does not rest after its end"
    var left: float = Music.rest.drive
    if left < 30.0 or left > 60.0: return "a rest of %.0f seconds" % left
    r.raiders.force("bike")
    var secs := await _until("fight", 4.0)
    if secs < 0.0 or absf(Music.decks.fight.t) > 0.2 + secs: return "a fight in the quiet has no music"
    for c in r.raiders.cars.duplicate(): c.leave("")
    if await _until("drive", 25.0) < 0.0: return "nothing after that fight"
    Music.decks.drive.t = float(C.pieces.drive.secs) - 0.2
    await t._frames(12)
    Music.rest.drive = 1.0
    if await _until("drive", 2.5) < 0.0 or Music.decks.drive.t > 0.3: return "it does not start again after its rest"
    print("TRIP music rest: %.0f seconds of quiet road after the song, and a fight breaks it" % left)
    return ""

# ----- the radio: five stations, each a tap further, then off
func _radio() -> String:
    var now := [1000.0]
    Music.wall = func(): return now[0]
    var r: Node = await _road()
    if await _until("drive", 6.0) < 0.0: return "no driving music"
    var heard := []
    var n := Music.stations()
    if n != 5: return "%d stations" % n
    for i in range(n):
        r.hud.msg.clear()
        r.hud_ctl.tap("radio")
        if Music.station != i: return "tap %d is station %d" % [i + 1, Music.station]
        var song: Array = Music.on_now(i)
        if r.hud.msg.text != song[0][1]: return "it says \"%s\" and plays %s" % [r.hud.msg.text, song[0][1]]
        if RunMsg.look("RADIO: " + String(song[0][1])).icon != "note": return "%s has the wrong sign" % song[0][1]
        await t._frames(8)
        if _on() == "radio" and Music.decks.radio.gain > 0.5: return "the station is there before the dial has turned"
        var secs := await _until("radio", 2.0)
        if secs < 0.0: return "station %d stays silent (\"%s\")" % [i, _on()]
        if Music.on_air != song[0][0] or absf(Music.decks.radio.t - float(song[1])) > 0.2: return "%s at %.1f, it should be %s at %.1f" % [Music.on_air, Music.decks.radio.t, song[0][0], song[1]]
        if String(Game.state.settings.radio) != String(C.radio.stations[i].id): return "the station is not in the save"
        heard.append(song[0][1])
        await t._frames(20)
        if Music.decks.size() != 1: return "%s with the radio on" % str(Music.decks.keys())
    # wherever one tunes in there is enough left of the song, and a station goes on while nobody listens. All of them come round
    var seen := {}
    for i in range(n):
        var round_ := 0.0
        for s in C.radio.stations[i].songs: round_ += float(s[2]) + float(C.radio.gap)
        var was := ["", 0.0]
        var inside := 0
        for k in range(200):
            now[0] = 1000.0 + round_ * k / 200.0
            var song: Array = Music.on_now(i)
            seen[song[0][1]] = true
            if float(song[1]) < 0.0 or float(song[0][2]) - float(song[1]) < float(C.radio.least) - 0.01: return "tuning in at %.1f of %s" % [song[1], song[0][1]]
            if was[0] == song[0][1] and was[1] > 0.0 and absf(float(song[1]) - was[1] - round_ / 200.0) > 0.01: return "%s stands still while nobody listens" % song[0][1]
            if float(song[1]) > 0.0: inside += 1
            was = [song[0][1], float(song[1])]
        if inside < 160: return "station %d nearly always starts a song at its beginning" % i
    if seen.size() != 18: return "only %d songs are ever on" % seen.size()
    # a song ends: the next one of the same station, from its beginning, until all of them were on
    var ours: Array = C.radio.stations[Music.station].songs.map(func(s): return s[0])
    var played := [Music.on_air]
    for i in range(ours.size()):
        Music.decks.radio.t = Music.decks.radio.secs - 0.2
        await t._frames(12)
        if await _until("radio", 2.0) < 0.0 or Music.decks.radio.t > 0.5: return "nothing comes after %s" % played.back()
        played.append(Music.on_air)
    if played.back() != played[0] or not ours.all(func(s): return played.has(s)): return "one after the other the station plays %s" % ", ".join(played)
    # a fight does not cut in
    r.raiders.force("bike")
    for i in range(120):
        await t._frames(1)
        if _on() != "radio": return "a fight cuts in on the radio (\"%s\")" % _on()
    for c in r.raiders.cars.duplicate(): c.leave("")
    # the next run starts with it, the garage has its own
    t.main.go("garage")
    if await _until("garage", 4.0) < 0.0: return "the garage has \"%s\"" % _on()
    r = await _road()
    if await _until("radio", 2.0) < 0.0: return "the next run starts without the radio"
    r.hud.msg.clear()
    r.hud_ctl.tap("radio")
    if Music.station != -1 or r.hud.msg.text != "RADIO OFF": return "the sixth tap does not switch it off (\"%s\")" % r.hud.msg.text
    if await _until("drive", 6.0) < 0.0: return "nothing plays after the radio is off"
    print("TRIP music radio: %s, then off; %d songs come round, a fight does not cut in, the next run starts with it" % [", ".join(heard), seen.size()])
    return ""

# ----- a station does not come in with the song the game itself is playing: the tap would seem to do nothing
func _clock_for(i: int, file: String, into: float) -> float:      # what the clock has to say for a station to be this far into this song
    var at := into
    for s in C.radio.stations[i].songs:
        if s[0] == file: break
        at += float(s[2]) + float(C.radio.gap)
    return at - i * 47.0 - float(Music.shift.get(i, 0.0))

func _station_of(file: String) -> int:
    for i in range(Music.stations()): if C.radio.stations[i].songs.any(func(s): return s[0] == file): return i
    return -1

func _again() -> String:
    var now := [0.0]
    Music.wall = func(): return now[0]
    var i := _station_of("dust_devil")
    var list: Array = C.radio.stations[i].songs.map(func(s): return s[0])
    var next: String = list[(list.find("dust_devil") + 1) % list.size()]
    for how in ["driving", "a fight", "its last seconds before"]:      # (the last: the song before it is nearly over, so the station would come in with Dust Devil)
        Music.shift = {}
        Music.station = -1
        var r: Node = await _road()
        if await _until("drive", 6.0) < 0.0: return "no driving music"
        await t._frames(30)
        if how == "a fight":
            r.raiders.force("bike")
            if await _until("fight", 8.0) < 0.0: return "no music for a fight"
            await t._frames(40)
        now[0] = _clock_for(i, "dust_devil", 60.0 if how != "its last seconds before" else -8.0)
        if Music.on_now(i)[0][0] != "dust_devil": return "the check is wrong about what is on when"
        r.hud.msg.clear()
        Music.station = i - 1      # (the next tap is this station)
        r.hud_ctl.tap("radio")
        if r.hud.msg.text != String(Music.on_now(i)[0][1]) or r.hud.msg.text == "DUST DEVIL": return "%s: Dust Devil is on, and the radio comes in with %s" % [how, r.hud.msg.text]
        if await _until("radio", 2.0) < 0.0 or Music.on_air != next or Music.decks.radio.t > 0.5: return "%s: after the song it leaves out it plays %s from %.1f" % [how, Music.on_air, Music.decks.radio.t if Music.decks.has("radio") else -1.0]
        now[0] += 50.0
        if Music.on_now(i)[0][0] != next or absf(float(Music.on_now(i)[1]) - 50.0) > 0.5: return "a station that has left out a song does not go on from there"
    # once the radio has played something else, Dust Devil may come: nothing is left out for good
    for k in range(Music.stations() - i): Music.next_station()
    if Music.station != -1: return "that should have switched it off"
    now[0] = _clock_for(i, "dust_devil", 60.0)
    Music.station = i - 1
    Music.next_station()
    if await _until("radio", 2.0) < 0.0 or Music.on_air != "dust_devil": return "Dust Devil never comes on the radio (%s)" % Music.on_air
    # the garage's song at the start of a run with the radio on
    i = _station_of("october")
    Music.station = i
    t.main.go("garage")
    if await _until("garage", 4.0) < 0.0: return "the garage has \"%s\"" % _on()
    await t._frames(60)
    now[0] = _clock_for(i, "october", 60.0)
    if Music.on_now(i)[0][0] != "october": return "the check is wrong about what is on when"
    await _road()
    if await _until("radio", 3.0) < 0.0 or Music.on_air == "october": return "out of the garage, and the radio goes on with the garage's song"
    print("TRIP music again: a station never comes in with the song that is on already, and none is left out for good")
    return ""

# ----- a boss is the only one who does: silence, then his piece, so that its beat comes in with the fight
func _boss() -> String:
    var r: Node = await _road()
    var now := [5000.0]
    Music.wall = func(): return now[0]
    Game.pending_run = BossBot.stage(Game.regions.guarded()[0])
    t.main.go("run")
    await t._frames(3)
    r = t.main.current
    r.calm = true
    r.hud_ctl.tap("radio")
    BossBot.skip_to_fight(r, 700.0)
    if await _until("radio", 3.0) < 0.0: return "no radio on the way to him"
    var came := -1.0
    var began := -1.0
    var secs := 0.0
    while secs < 60.0 and (r.boss.state != "fight"):
        Game.state.health = Game.max_health()
        if came < 0.0 and r.boss.hauler: came = secs
        if began < 0.0 and Music.decks.has("boss"): began = secs
        if came >= 0.0 and secs > came + 0.5 and _on() == "radio": return "the radio plays on when he turns up"
        secs += FRAME
        await t._frames(1)
    if r.boss.state != "fight": return "no fight"
    if _on() != "boss": return "the fight has \"%s\"" % _on()
    var lead := secs - began
    if absf(lead - float(C.pieces.boss.before)) > 0.6: return "his beat comes in %.1f seconds beside the start of the fight" % (lead - float(C.pieces.boss.before))
    r.boss.driver_dead()
    for i in range(900):
        if r.boss.state != "crash": break
        if _on() != "boss": return "his piece stops before he is down"
        await t._frames(1)
    if r.boss.state != "won": return "he does not go down"
    await t._frames(4)
    if _on() == "boss": return "his piece goes on after he is beaten"
    if await _until("radio", 6.0) < 0.0: return "the radio does not come back after him"
    print("TRIP music boss: he is there %.1f s before the fight, his piece starts %.1f s before it, the radio comes back after" % [secs - came, lead])
    return ""

# ----- the button: small, right above the camera's, against the right edge, for a thumb, from every seat and view
func _button() -> String:
    var r: Node = await _road()
    var h: RunHud = r.hud_ctl
    for wide in [Vector2(390, 844), Vector2(390, 694), Vector2(520, 693)]:
        h.set_anchors_preset(Control.PRESET_TOP_LEFT)
        h.size = wide
        var b := h.radio.rect()
        var eye := h._c_eye()
        if b.size.x >= 50.0 or b.size.y >= 50.0: return "it is not smaller than the camera button"
        if absf(b.end.x - wide.x) > 0.01: return "it does not touch the right edge of the screen"
        if b.end.y > eye.y - 25.0 or b.end.y < eye.y - 25.0 - 16.0: return "it is not right above the camera button"
        var touch := h.radio.touch()
        if touch.size.x < 44.0 or touch.size.y < 44.0 or not touch.encloses(b): return "too small for a thumb"
        for p in [b.get_center(), touch.position + Vector2(1, 1), Vector2(wide.x - 1.0, touch.position.y + 1.0)]: if h.widget_at(p) != "radio": return "a tap at %s is \"%s\"" % [p, h.widget_at(p)]
        for q in [[eye, "eye"], [eye + Vector2(0, -28), "eye"], [h._c_wheel(), "wheel"], [h._c_wheel() + Vector2(74, 0), "wheel"], [h._c_fire(), "fire"], [h._c_swap(), "swap"]]: if h.widget_at(q[0]) != q[1]: return "it is in the way of \"%s\" (%s)" % [q[1], h.widget_at(q[0])]
    h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    await t._frames(2)
    # real fingers, from both seats and every view, while another one steers or fires
    var xf: Transform2D = t.get_viewport().get_final_transform()
    var taps := 0
    for seat in ["drive", "gun"]:
        if r.mode != seat: r._swap_seat()
        await t._frames(40)
        for v in range(Game.cams().size() if seat == "drive" else 2):
            var was := Music.station
            t._touch(0, xf * (h._c_wheel() if seat == "drive" else h._c_fire()), true)
            t._touch(1, xf * h.radio.rect().get_center(), true)
            await t._frames(2)
            if not h.down.get("radio", false): return "a finger on it does not press it (%s, view %d)" % [seat, v]
            if Music.station != was: return "it changes before the finger lifts"
            t._touch(1, xf * h.radio.rect().get_center(), false)
            await t._frames(2)
            if Music.station != (was + 1 if was < 4 else -1): return "a tap does nothing (%s, view %d)" % [seat, v]
            if not h.touches.has(0): return "the other finger lost its hold"
            t._touch(0, xf * h._c_wheel(), false)
            taps += 1
            r.next_view()
            await t._frames(2)
    # a finger that slides off it changes nothing
    var held := Music.station
    h.press("radio", true)
    h.press("radio", false, false)
    if Music.station != held: return "a finger that slides off it still changes the station"
    # what it shows: a picture for every station and for off, each worked out once
    for i in range(-1, 5):
        Music.station = i
        h.queue_redraw()
        await t._frames(2)
    if h.radio.kept.size() < 6 or h.radio.kept.size() > 14: return "%d pictures of it" % h.radio.kept.size()
    print("TRIP music button: %d by %d, against the edge, %d taps with a second finger down from both seats and every view" % [int(h.radio.rect().size.x), int(h.radio.rect().size.y), taps])
    return ""

# ----- the Music switch, the save, and saves from before there was music
func _switch() -> String:
    var r: Node = await _road()
    if await _until("drive", 6.0) < 0.0: return "no driving music"
    r._pause()
    await t._frames(2)
    var b: Array = t._all_buttons(r.paused_layer, []).filter(func(x): return x.accessibility_name.begins_with("Music"))
    if b.size() != 1: return "%d Music switches in the pause menu" % b.size()
    b[0].pressed.emit()
    await t._frames(2)
    if Music.on() or not Music.decks.is_empty(): return "switched off, and %s goes on" % str(Music.decks.keys())
    r._resume()
    await t._frames(20)
    if not Music.decks.is_empty(): return "it comes back by itself"
    if r.hud_ctl.radio.there() or r.hud_ctl.widget_at(r.hud_ctl.radio.rect().get_center()) == "radio": return "without music the radio is still there"
    if not Sfx.on(): return "the Music switch took the sound with it"
    t.main.go("garage")
    await t._frames(30)
    if not Music.decks.is_empty(): return "the garage has music with the switch off"
    Music.set_on(true)
    if await _until("garage", 3.0) < 0.0: return "switched on again and nothing comes"
    Music.station = 3
    Game.save_game()
    var file: String = Game.SAVE_PATH
    var good := FileAccess.get_file_as_string(file)
    if not Game.load_game() or Music.station != 3 or not Music.on(): return "the save forgets the radio or the switch"
    for sound in [true, false]:      # a save from before: no music, no radio
        var old: Dictionary = JSON.parse_string(good)
        for key in ["music", "radio"]: old.settings.erase(key)
        old.settings.sound = sound
        var f := FileAccess.open(file, FileAccess.WRITE)
        f.store_string(JSON.stringify(old))
        f.close()
        if not Game.load_game(): return "an older save does not load"
        if Music.on() != sound: return "an older save with the sound %s has the music %s" % ["on" if sound else "off", "on" if Music.on() else "off"]
        if Music.station != -1: return "an older save starts with the radio on"
    Game.state.settings.radio = "no such station"
    if Music.station != -1: return "a station that is gone does not count as off"
    Game.state.settings.sound = true
    Game.state.settings.music = true
    print("TRIP music switch: off is off everywhere, the radio's button goes with it, older saves have music if they have sound")
    return ""

# ----- it stands still in the pause menu, under an ad and while the app is not in front, and is quieter under a warning
func _held() -> String:
    var r: Node = await _road()
    if await _until("drive", 6.0) < 0.0: return "no driving music"
    for how in ["pause", "ad", "away"]:
        match how:
            "pause": r._pause()
            "ad": Store.showing = true
            "away": Music._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
        var at: float = Music.decks.drive.t
        await t._frames(30)
        var moved: float = Music.decks.drive.t - at
        match how:
            "pause": r._resume()
            "ad": Store.showing = false
            "away": Music._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
        if moved > FRAME * 1.5: return "it plays on (%s)" % how
        if t.get_tree().paused: r._resume()      # (losing the focus pauses the run as well)
        at = Music.decks.drive.t
        await t._frames(10)
        if Music.decks.drive.t <= at: return "it does not go on after that (%s)" % how
    Sfx.duck = 0.9
    await t._frames(10)
    if Music.ducked < 0.9: return "it is as loud as ever under a warning"
    await t._frames(60)
    if Music.ducked > 0.1: return "it stays quiet after a warning"
    print("TRIP music held: still in the pause menu, under an ad and away from the app; quieter under a warning")
    return ""

# ----- the player's own music on his phone (Billy, Dec 29): ours and the radio go quiet by themselves, and come back when his has stopped
func _his(says: String) -> void:      # what the iPhone's part would say: "1", "0", "" = nobody can tell
    if says == "": OS.unset_environment(Music.YOURS)
    else: OS.set_environment(Music.YOURS, says)

func _yours() -> String:
    var r: Node
    var waits := []
    for what in ["drive", "fight", "radio"]:
        _his("0")
        Music.kept.drive = 5 * int(C.pieces.drive.phrase) * float(C.pieces.drive.bar)
        r = await _road()
        if what == "radio": r.hud_ctl.tap("radio")
        if what == "fight": r.raiders.force("bike")
        if await _until(what, 9.0) < 0.0: return "his music is off, and ours does not play (%s)" % what
        await t._frames(45)
        var station := Music.station
        var at: Vector2 = r.hud_ctl.radio.rect().get_center()
        var next: float = Music._phrase(Music.decks.drive.t) if what == "drive" else 0.0
        _his("1")
        await t._frames(2)
        if _on() != "": return "his music is on, and %s goes on" % _on()
        await t._frames(int(float(C.yours.out) / FRAME) + 3)
        if not Music.decks.is_empty(): return "%s still sounds under his music" % str(Music.decks.keys())
        if r.hud_ctl.radio.there() or r.hud_ctl.widget_at(at) == "radio": return "the radio's button stands there while his own music plays"
        r.hud_ctl.radio.tap()      # (the key on a keyboard, or a finger that was on it)
        if Music.station != station or not Music.on() or not Sfx.on(): return "his music changes the settings"
        for i in range(90):
            await t._frames(1)
            if not Music.decks.is_empty(): return "%s starts over his music" % str(Music.decks.keys())
        _his("0")      # between two of his songs
        for i in range(60):
            await t._frames(1)
            if not Music.decks.is_empty(): return "it comes back between two of his songs"
        _his("1")
        await t._frames(20)
        _his("0")
        if what == "fight" and not r.raiders.busy(): r.raiders.force("bike")
        var secs := await _until(what, float(C.yours.wait) + 6.0)
        if secs < 0.0: return "his music is over and ours does not come back (%s, \"%s\")" % [what, _on()]
        if secs < float(C.yours.wait) - 0.2: return "it comes back after %.1f seconds" % secs
        if not r.hud_ctl.radio.there() or Music.station != station: return "the radio is not as it was"
        if what == "drive" and absf(Music.decks.drive.t - next) > 0.3: return "the road's song goes on at %.1f seconds, not at %.1f" % [Music.decks.drive.t, next]
        waits.append(secs)
        Music.station = -1
    # it is on from the start: the title, the garage, the map, a run and even a boss stay without music
    _his("1")
    for screen in ["title", "garage", "map"]:
        t.main.go(screen)
        for i in range(45):
            await t._frames(1)
            if Music.decks.values().any(func(d): return d.goal > 0.0): return "the %s has music over his" % screen
    Game.pending_run = BossBot.stage(Game.regions.guarded()[0])
    t.main.go("run")
    await t._frames(3)
    r = t.main.current
    r.calm = true
    BossBot.skip_to_fight(r, 700.0)
    for i in range(1800):
        Game.state.health = Game.max_health()
        await t._frames(1)
        if not Music.decks.is_empty(): return "a boss has music over his"
        if r.boss.state == "fight" and r.boss.fight_secs > 2.0: break
    if r.boss.state != "fight": return "no fight"
    # out of the app, he starts his music there, and back in: not a moment of ours, though the answer takes a little
    _his("0")
    t.main.go("garage")
    if await _until("garage", 9.0) < 0.0: return "the garage stays quiet"
    for his in [true, false]:
        await t._frames(30)
        Music._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
        await t._frames(3)
        var from: float = Music.decks.garage.t
        Music._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
        for i in range(int(float(C.yours.back) / FRAME) - 5):
            if i == 25 and his: _his("1")
            await t._frames(1)
            if Music.decks.has("garage") and Music.decks.garage.t > from + 0.01: return "back in the app and ours sounds before anybody knows about his"
        if his:
            await t._frames(60)
            if not Music.decks.is_empty(): return "back in the app with his music on, and ours plays"
            _his("0")
        if await _until("garage", 9.0) < 0.0: return "back in the app and the garage stays quiet"
        var on_from: float = Music.decks.garage.t
        await t._frames(20)
        if Music.decks.garage.t <= on_from: return "back in the app and ours stands still"
    # a device that cannot tell: nothing of all this
    _his("")
    Music._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
    await t._frames(3)
    Music._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
    await t._frames(4)
    if Music.held: return "without the iPhone's part it waits for an answer nobody gives"
    print("TRIP music yours: quiet under his own, with its button, on every screen, in a fight and with a boss; back %s s after his" % ", ".join(waits.map(func(w): return "%.1f" % w)))
    return ""

# ----- it has dice of its own
func _dice() -> String:
    seed(777)
    var want := randi()
    seed(777)
    for k in range(3):
        Music.at("garage", t.main.current)
        for i in range(5): Music.next_station()
        Music.decks.clear()
        Music.lead = "garage"
        for i in range(8): Music._process(FRAME)
    if randi() != want: return "the music used up the run's dice"
    return ""

# ----- once for real, with the sound card's time: it plays, and goes on after the pause menu
func _real() -> String:
    var r: Node = await _road()
    var from := Time.get_ticks_msec()
    while Time.get_ticks_msec() - from < 8000:
        await t._frames(1)
        if Music.decks.has("drive") and Music.decks.drive.t > 0.25: break
    var d: Music.Deck = Music.decks.get("drive")
    if d == null or d.p == null or not d.p.playing or d.t <= 0.2: return "nothing plays for real"
    if d.p.stream.resource_path != Music.path_of("drive"): return "it plays %s" % d.p.stream.resource_path
    r._pause()
    await t._frames(3)
    if not d.p.stream_paused: return "the pause menu does not stop it"
    r._resume()
    await t._frames(3)
    if d.p.stream_paused or not Music.decks.has("drive"): return "it does not go on after the pause menu"
    Music.next_station()
    from = Time.get_ticks_msec()
    while Time.get_ticks_msec() - from < 8000:
        await t._frames(1)
        if Music.decks.has("radio") and Music.decks.radio.p and Music.decks.radio.p.playing: break
    if not (Music.decks.has("radio") and Music.decks.radio.p and Music.decks.radio.p.playing): return "the radio does not play for real"
    Music.songs[Music.path_of("boss")] = null      # a file that is not there: silence, and it goes on as if there was one
    Music._start("boss", Music.path_of("boss"), 1.0, 0.0).go(1.0, 0.0)
    await t._frames(2)
    if Music.decks.has("boss") and Music.decks.boss.p != null: return "it plays a file that is not there"
    Music.songs.erase(Music.path_of("boss"))
    return ""
