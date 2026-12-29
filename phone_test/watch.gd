extends RefCounted
# What happened in a frame, for the phone test's log (P1, Dec 22): when a frame takes too long, the log says what was started, made, read or shown in it.
# It only looks from outside, once a frame, and compares with the frame before. Nothing in the game knows about it.
# look() runs after every script of the frame is done, told() at the start of the next one, when it is known how long the frame took.

const NODES := 4            # fewer new nodes than this are not worth a word
const PICTURES_KB := 64      # the same for what went to the graphics chip

var main: Node
var was := {}
var said: Array = []        # this frame's
var steps: Array = []       # what the ride itself did (its buttons, hits and effects)
var sounds := 0
var asked := 0
var nodes := 0
var things := 0
var video := 0.0
var had := 0                # letters, a second ago at most

func start(m: Node) -> void:
    main = m
    if Sfx.heard == null: Sfx.heard = []
    sounds = Sfx.files.size()
    asked = Buzz.asked
    nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
    things = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
    video = _video()

func stop() -> void: Sfx.heard = null

# So many letters Godot has had to make while the app runs, in all fonts. For each new one it sends a whole page to the graphics chip again, up to 2 MB: until Dec 29 that was most of what still
# stuttered. The menus and the dash have ready ones since (tools/fonts/letters.gd), which do not count. So a long frame says how many have come since the second before it. (Too much work to look in every frame.)
static var ready := {}      # font -> how many it came with
static func letters() -> int:
    var n := 0
    for f in UI._fonts.values() + [ThemeDB.fallback_font]:
        var has := 0
        for r in f.get_rids(): for i in TextServerManager.get_primary_interface().font_get_size_cache_info(r):
            if i.size_px != Vector2i(ThemeDB.fallback_font_size, 0) or i.has("viewport_oversampling"): has += int(i.glyphs)      # (every label is measured in that one for a moment, and never drawn so)
        if not ready.has(f): ready[f] = has if f != ThemeDB.fallback_font else 0
        n += has - int(ready[f])
    return n

static func _video() -> float: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1024.0

func step(what: String) -> void: steps.append(what)

func look() -> void:
    said = steps
    steps = []
    var now := _state()
    for k in now:
        if was.has(k) and was[k] != now[k]: said.append("%s %s>%s" % [k, was[k], now[k]] if not now[k] is bool else "%s %s" % [k, "on" if now[k] else "off"])
    was = now
    if Sfx.files.size() > sounds: said.append("read from storage: %s" % ", ".join(Sfx.files.keys().slice(sounds)))
    sounds = Sfx.files.size()
    if Sfx.heard is Array:
        for h in Sfx.heard: said.append("sound %s" % h[1])
        Sfx.heard.clear()
    if Buzz.asked > asked: said.append("buzz")
    asked = Buzz.asked
    for ms in Buzz.took: said.append("buzz sent off in %.0f ms, beside the game" % ms)
    Buzz.took.clear()
    var n := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
    if absi(n - nodes) >= NODES: said.append("%+d nodes" % (n - nodes))
    nodes = n
    n = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
    if n - things >= NODES: said.append("%+d resources" % (n - things))
    things = n

func told() -> String:
    var v := _video()
    if absf(v - video) >= PICTURES_KB: said.append("%+d KB of pictures and meshes" % int(v - video))
    video = v
    return ", ".join(said) if not said.is_empty() else "nothing new"

# What the game is doing, in a handful of words. A change in one of them is news.
func _state() -> Dictionary:
    var out := {"screen": main.screen}
    var r = main.current
    if main.screen != "run" or not is_instance_valid(r) or r.get("crowd") == null or not r.is_inside_tree(): return out
    out.seat = r.mode
    out.camera = String(Game.cams()[r.cam_view].name)
    out.boost = r.boost_t > 0.0
    out.over = r.over
    out.look = r.scenery.look_now()
    out["signs to come"] = r.signs.queue.size()
    out["ramps to come"] = r.ramps.queue.size()
    out["depots to come"] = r.depots.queue.size()
    out.roadblock = r.roadblock.state
    out.race = str(r.race.state)
    out.raiders = r.raiders.cars.size()
    out.pickups = r.pickups.items.size()
    out.zombies = r.zs.filter(func(z): return not z.has("veh")).size()
    out.boss = r.boss.state + (" " + r.boss.act if r.boss.act != "" else "")
    out.words = String(r.hud.msg.text).left(24)
    return out
