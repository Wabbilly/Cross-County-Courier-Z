extends Node
# Swaps between the screens: garage (home), map, run, and the title when the game opens.

var current: Node
var screen := ""
var intro: StudioIntro      # the studio's intro, while it is up
var opening := {}      # what the next screen should open on: {"tab": "service"} for the garage, {"town": "AMA"} for the map

func _ready() -> void:
    CarRig.model_of(Game.car())      # the car you drive is read with the game, not when the first screen asks for it
    var want := "title" if get_tree().current_scene == self else "garage"      # (the playtest tools make a main of their own and go where they like)
    for a in OS.get_cmdline_user_args():       # a test switch goes straight in
        if ["--screen", "--trip-test", "--shot", "--phone-test", "--dump-parts", "--check-world", "--road"].any(func(s): return a.begins_with(s)): want = "garage"
    for a in OS.get_cmdline_user_args():       # testing hook:  -- --screen=map --shot=/tmp/x.png
        if a.begins_with("--screen="):
            want = a.trim_prefix("--screen=")
    for a in OS.get_cmdline_user_args():       # writes the parts catalogue as JSON, for the Dev Tool's copy:  -- --dump-parts=/tmp/parts.json
        if a.begins_with("--dump-parts="):
            var f := FileAccess.open(a.trim_prefix("--dump-parts="), FileAccess.WRITE)
            f.store_string(JSON.stringify({"start_cash": Game.CFG.start_cash, "mpg": Game.CFG.mpg, "groups": Game.groups(), "slots": Game.CFG.slots, "stances": _stances(), "region_goods": Game.region_goods(),
                "finish": {"standard": Game.CFG.finish, "list": Game.CFG.finishes, "sides": Cars.ids().reduce(func(d, id): return d.merged({id: Cars.of(id).parts.get("sides", 1.0)}), {})}}))      # (how the paint shines, note N54)
            f.close()
            get_tree().quit()
            return
    for a in OS.get_cmdline_user_args():       # checks the sign and scenery data in data/world.json:  -- --check-world
        if a == "--check-world":
            var problems: Array = Game.world_problems()
            for line in problems:
                print("WORLD ", line)
            print("WORLD CHECK %s: %d roads, %d towns" % ["PASS" if problems.is_empty() else "FAIL (%d problems)" % problems.size(), Game.roads.size(), Game.towns.size()])
            get_tree().quit(0 if problems.is_empty() else 1)
            return
    for a in OS.get_cmdline_user_args():       # start a run on a chosen road or trip:  -- --screen=run --road=FLG:GAL   (town codes from data/world.json)
        if a.begins_with("--road="):
            var ends := a.trim_prefix("--road=").split(":")
            if ends.size() == 2 and Game.towns.has(ends[0]) and Game.towns.has(ends[1]):
                Game.state.at = ends[0]
                Game.pending_run = Game.route(ends[0], ends[1])
                Game.state.gas = Game.tank_gal()
    var ahead := ReadAhead.new()
    add_child(ahead)      # what the first run needs is read while the menus are up (scripts/read_ahead.gd)
    add_child(Quality.new())      # a slower phone gets a less fine 3D picture, by itself (scripts/quality.gd)
    add_child(OneTap.new())      # two quick taps at the same place are one (scripts/one_tap.gd)
    if want == "title": add_child(DrawAhead.new())      # and everything it shows is drawn once beforehand, while nobody waits (scripts/draw_ahead.gd)
    if want == "title": add_child(WasAway.new())      # an iPhone does not say that the player has been in another app, so it is worked out here (scripts/was_away.gd)
    if want == "title": add_child(StayAwake.new())      # and one that was put down in the menus goes dark after a while (scripts/stay_awake.gd)
    if (OS.has_feature("phonetest") or OS.get_cmdline_user_args().has("--phone-test")) and ResourceLoader.exists("res://phone_test/phone_test.gd"):
        add_child(load("res://phone_test/phone_test.gd").new())      # frame-rate readout and test ride: only in the test app on the phone, see docs/ios-release.md
    if want == "title" and wants_intro(OS.get_cmdline_user_args()): _open_with_intro(ahead)
    go(want)
    if OS.get_cmdline_user_args().has("--trip-test"):      # scripted full trip, see scripts/trip_test.gd
        add_child(load("res://scripts/trip_test.gd").new())
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--shot="):
            _shot(a.trim_prefix("--shot="))

# The studio's intro over the title, once per start of the app (note N53, studio_intro/). While its cuts play, only files are read, in threads of their
# own; the title is built when its logo stands still, and tells it when it is ready (scripts/title.gd).
static func wants_intro(switches: PackedStringArray) -> bool: return switches.is_empty() or switches.has("--intro")      # never with a test switch, but for its own

func _open_with_intro(ahead: ReadAhead, up := StudioIntro.new()) -> void:      # (the trip test brings its own)
    intro = up
    intro.sound = Sfx.on() and OS.get_environment(Music.YOURS) != "1"      # (nor over the player's own music)
    if ahead: ahead.set_process(false)
    Store.in_run = true      # no consent form and no tracking question over it: the store holds them back as it does in a run
    intro.gone.connect(func():
        if ahead: ahead.set_process(true)
        if has_node("PhoneTest"): get_node("PhoneTest").note("# " + up.told())      # (only in the test app: what the opening cost on this phone)
        Store.in_run = false
        if Store.ads: Store.ads.free_now())      # one that came meanwhile shows now
    add_child(intro)
    for path in Game.CFG.title.early + RunWarm.paths(): ReadAhead.in_a_thread(path)

func _stances() -> Array:      # with how the first car stands in each: that is the one the Dev Tool's garage shows
    var out := []
    for i in range(Game.CFG.stances.size()):
        var s: Dictionary = Game.CFG.stances[i]
        var how: Array = Cars.of(Cars.FIRST).parts.stand[i]
        out.append({"name": s.name, "radius": how[0], "width": how[1], "body": how[2]}.merged(s))
    return out

func go(to: String, open := {}) -> void:
    opening = open
    if current:
        current.queue_free()
    screen = to
    if to == "run" and Game.pending_run.is_empty():
        Game.pending_run = Game.route(Game.state.at, "ABQ")
    match to:
        "map": current = load("res://scripts/map_screen.gd").new()
        "run": current = load("res://scripts/run.gd").new()
        "title":
            current = TitleScreen.new()
            current.intro = intro if is_instance_valid(intro) else null
        _: current = load("res://scripts/garage.gd").new()
    add_child(current)
    Music.at(to, current)      # it finds out for itself what to play there (scripts/music.gd)

func _shot(path: String) -> void:
    var frames := 40
    var after := 30
    for a in OS.get_cmdline_user_args():
        if a.begins_with("--frames="):
            frames = int(a.trim_prefix("--frames="))
        if a.begins_with("--after="):
            after = int(a.trim_prefix("--after="))
    for i in range(frames):
        await get_tree().process_frame
    if current.has_method("test_hook") and screen != "title":
        current.test_hook()
        for i in range(after):
            await get_tree().process_frame
    await RenderingServer.frame_post_draw
    if OS.get_cmdline_user_args().has("--stats"):      # what the renderer drew this frame
        print("STATS screen=%s draw_calls=%d triangles=%d objects=%d" % [screen,
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
            RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
        if current.get("scenery") != null:      # the roadside's share: prop shapes drawn (one draw call each) and their triangles
            print("STATS scenery look=%s %s signs_standing=%d" % [current.scenery.look_now(), str(current.scenery.stats()), current.signs.standing.size()])
    get_viewport().get_texture().get_image().save_png(path)
    get_tree().quit()
