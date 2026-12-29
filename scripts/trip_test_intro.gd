extends RefCounted
# The trip test's check of the studio's intro (note N53; called from scripts/trip_test.gd, alone with --only=intro). Returns "" or what is wrong.
# The intro itself never plays in the trip test: this puts it up by hand, over the title, the way scripts/main.gd does.

var t: Node          # the trip test
func _init(test: Node) -> void: t = test

func run() -> String:
    var had := FileAccess.get_file_as_bytes(StudioIntro.SEEN) if FileAccess.file_exists(StudioIntro.SEEN) else PackedByteArray()
    var why := ""
    for check in [switches, colours, first_time, later, silent, spoiled]:
        why = await check.call()
        if why != "": break
    _forget()
    if not had.is_empty(): FileAccess.open(StudioIntro.SEEN, FileAccess.WRITE).store_buffer(had)
    t.main.intro = null
    t.main.go("garage")
    await t._frames(2)
    if why == "": print("TRIP intro: whole the first time, then a tap skips it, silent with the sound off, the title always comes, one dark colour from the launch on")
    return why

func _forget() -> void:
    if FileAccess.file_exists(StudioIntro.SEEN): DirAccess.remove_absolute(StudioIntro.SEEN)

func switches() -> String:
    var main: Script = t.main.get_script()
    if not main.wants_intro(PackedStringArray()): return "the studio's intro does not play when the game just opens"
    for a in ["--trip-test", "--screen=title", "--store=mock", "--phone-test"]:
        if main.wants_intro(PackedStringArray([a])): return "the studio's intro plays with the switch %s" % a
    if is_instance_valid(t.main.intro): return "the studio's intro is up in the trip test"
    return ""

# The launch image, what the engine paints before the first picture and what the intro opens on are one colour.
func colours() -> String:
    var want := StudioIntro.START.to_html(false)
    var boot: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
    if boot.to_html(false) != want: return "the engine opens on #%s, the intro on #%s" % [boot.to_html(false), want]
    var tex := load("res://assets/app/splash.png") as Texture2D
    if tex:
        var im := tex.get_image()
        if im.is_compressed(): im.decompress()
        for at in [Vector2i(0, 0), im.get_size() / 2, im.get_size() - Vector2i.ONE]:
            if im.get_pixelv(at).to_html(false) != want: return "the launch image is #%s at %s, the intro opens on #%s" % [im.get_pixelv(at).to_html(false), at, want]
    if FileAccess.file_exists("res://export_presets.cfg"):      # (not in a build)
        var c := ConfigFile.new()
        c.load("res://export_presets.cfg")
        for s in c.get_sections():
            if c.has_section_key(s, "storyboard/custom_bg_color") and (c.get_value(s, "storyboard/custom_bg_color") as Color).to_html(false) != want: return "the launch colour of %s is not the intro's" % s
    return ""

func _tap() -> void:
    for down in [true, false]:
        var e := InputEventScreenTouch.new()
        e.pressed = down
        e.position = Vector2(200, 700)
        Input.parse_input_event(e)

# Puts it up over the title and follows it to the end. Taps at that second, if one is given. {"why", "long": seconds of video, "loud": its volume}
func _play(tap := -1.0, sound := true, from := StudioIntro.HERE) -> Dictionary:
    var intro := StudioIntro.new()
    intro.from = from
    var had_sound: bool = Game.state.settings.sound
    Game.state.settings.sound = sound
    t.main._open_with_intro(null, intro)
    Game.state.settings.sound = had_sound
    t.main.go("title")
    var title: TitleScreen = t.main.current
    var got := {"why": "", "long": 0.0, "loud": -100.0}
    var tapped := false
    for i in range(3000):
        await t.get_tree().process_frame
        if not is_instance_valid(intro): break
        if t.main.current != title or t.main.screen != "title":
            got.why = "a tap on the intro reached the title under it"
            return got
        if not Store.in_run:
            got.why = "the store may bring up the consent form over the intro"
            return got
        if not intro.is_still:
            got.long = maxf(got.long, intro.last_at)
            if intro.player: got.loud = maxf(got.loud, intro.player.volume_db)
            if title.ready_ms > 0: got.why = "the title was built while the video still ran"
            if tap >= 0.0 and intro.last_at >= tap and not tapped:
                tapped = true
                _tap()
        elif intro.leaving and title.ready_ms == 0: got.why = "the intro left before the title was ready"
        if got.why != "": return got
    if is_instance_valid(intro): got.why = "the intro never went away"
    elif Store.in_run: got.why = "after the intro the store still holds the consent form back"
    elif title.ready_ms == 0: got.why = "the title never came after the intro"
    elif title.back.visible and title.back.modulate.a > 0.0: got.why = "the sunburst is up after the intro"
    return got

func first_time() -> String:
    _forget()
    var got := await _play(1.0)
    if got.why != "": return got.why
    if got.long < 3.0: return "a tap cut the intro short the first time, at %.1f s" % got.long
    if not StudioIntro.was_seen(): return "the intro was played to the end and not remembered"
    # Start over clears the save, not this
    Game.new_game()
    return "" if StudioIntro.was_seen() else "Start over brings back the intro that cannot be skipped"

func later() -> String:
    var got := await _play(1.0)
    if got.why != "": return got.why
    return "" if got.long < 1.6 else "a tap at 1 s did not skip the intro, it ran %.1f s" % got.long

func silent() -> String:
    var got := await _play(0.5, false)
    if got.why != "": return got.why
    if got.loud > -60.0: return "the intro is heard with the sound switched off (%.0f dB)" % got.loud
    OS.set_environment(Music.YOURS, "1")      # the iPhone app says that his own music is on
    got = await _play(0.5)
    OS.unset_environment(Music.YOURS)
    if got.why != "": return got.why
    return "" if got.loud <= -60.0 else "the intro is heard over the player's own music (%.0f dB)" % got.loud

# No video, and one that is no video
func spoiled() -> String:
    var dir := "user://no_intro/"
    DirAccess.make_dir_absolute(dir)
    for bad in [false, true]:
        if bad:
            var f := FileAccess.open(dir + "intro.ogv", FileAccess.WRITE)
            for i in range(4000): f.store_32(i * 2654435761)
            f.close()
        var got := await _play(-1.0, true, dir)
        if got.why != "": return "with %s video: %s" % ["a broken" if bad else "no", got.why]
    DirAccess.remove_absolute(dir + "intro.ogv")
    DirAccess.remove_absolute(dir)
    return ""
