class_name RunScenery
extends Node3D
# The world a run drives through: sky, fog, sun, the land (scripts/run_land.gd) and everything standing beside the road.
# Each stretch of the trip has a "look" (red rock, Mojave, bayou, rust belt ...). Which stretch has which look comes from Game.trip_track(); what a look is made
# of, every colour, prop and density, is the table Game.CFG.scenery (scripts/scenery_cfg.gd). Nothing about how a region looks is decided in this file.
#
# What stands beside the road comes from five lists, so that a long run does not repeat:
#   base       small things everywhere in that look (bushes, rocks, grass), scattered by density
#   sets       a look has several prop sets; every few hundred metres the next one is drawn (never the same twice running)
#   rows       things at a fixed spacing: fences, power poles with their wires, guardrails, bridge rails
#   sites      one big thing at a time (a motel, a wreck, a water tower): the land is levelled for it and nothing else is put there
#   landmarks  the real places along a road, from data/world.json, each at its own mile
#
# How it stays cheap on a phone:
#   - every model is one mesh drawn through one MultiMesh (one draw call per model in view, however many stand there), no shadows but one soft dark patch under
#     each thing (all patches are one more draw call);
#   - all models share one picture sheet and a few materials; a model can hold several variants and one is shown per instance (scripts/scenery_prop.gdshader);
#   - nothing is moved one by one: the roadside hangs under one node that slides past, and a prop is written once, when the road ahead is built;
#   - heavy models have a simple far version ("thin" in data/scenery_models.json); the two melt into one another ("swap").
#
# How the far country holds together (note N44):
#   - the haze is complete where the land ends, and the sky at the horizon has its colour, so nothing is ever seen to begin or end ("haze_end");
#   - the sky tips and turns with the road (Environment.sky_rotation), so the painted mountains stand on the end of the land on every rise and in every bend;
#   - whatever is big stands on the lowest bit of ground under it, as that ground is drawn, and has a skirt that reaches further down (_seat, "skirt").

const ROAD_HALF := 7.4          # half the width of the asphalt, the same as in run.gd
const CLOSE := 14.0             # metres from the road's middle: what stands further out is in nobody's way (close)
const ROWS_BEFORE := 30         # rows of the land before the first metre of the trip (close)

var run: Node
var S: Dictionary = Game.CFG.scenery
var track := {}
var rng := RandomNumberGenerator.new()
var metres_per_mile := 15.0
var land: RunLand
var near: Node3D                # everything beside the road hangs here
var layers := []                # [{ahead, to}]  how far ahead each kind of thing is built, and how far it has been
var pools := {}                 # model -> {mm, node, until, top, cap, live_to, ...}
var spots := []                 # the sites and landmarks of the trip, in driving order: {d, x, side, shape, ...}
var spot_next := 0
var big := []                   # the big single things that can reach into the row that is being laid
var near_spots := []            # those round the place where it builds, and where that was (_near)
var near_at := INF
var parked := []                # what lies about on the last stretch and must not stand in one another: wrecked cars, rocks, billboards (_apart). Each as _mark() makes it
var strung := []                # and what stands there in a row, a fence, a wall, lamps, poles: none of those lies in it
var houses := []                # and its buildings, the same way: no tree grows in one, and none stands in another (S.buildings)
var close := {}                 # for each side of the road (-1, 1) and every row of the land: how near to the road's middle something solid comes (room_beside)
var sets := []                  # [{from, to, look, set}] which prop set stands where
var shade: Dictionary
var env: Environment
var sky: ShaderMaterial
var sun: DirectionalLight3D
var sky_key := ""
var crowded := 0                # how often something that was still ahead of the car had to give its place to something new. It vanishes in plain sight then, so this stays 0 (S.places)
var note = null                 # an array here gets everything that is put down (tools/scenery_pipeline/flights.gd writes the Dev Tool's roads with it)
var building := 0               # which layer is being built
var too_steep := 0              # pieces of the walls of trees that were left out (tests)
var sun_at := Vector3.INF
var air_key := []             # what the light and the haze were last worked out for
var hour := {}                  # the time of day of this trip (CFG.scenery.hours)
var hour_tone := Color.WHITE
var planned := false
var weather: RunWeather

static var _index := {}         # data/scenery_models.json
static var _mats := {}
static var _meshes := {}

static func models() -> Dictionary:
    if _index.is_empty(): _index = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenery_models.json"))
    return _index

static func mesh(id: String) -> Mesh:
    if not _meshes.has(id):
        _meshes[id] = load("res://assets/scenery/models/%s.res" % id)
    return _meshes[id]

# far: a tall thing seen from far off, with a haze of its own. swap: 0 = it has no far version, 1 = the full model, 2 = its far version. skirt: metres its lowest corners reach further down.
static func material(leaf: bool, rigid: bool, ahead: float, rise := 45.0, swap := 0, skirt := 0.0, low := 0.0, drape := false, far := false) -> ShaderMaterial:
    var key := "%s %s %s %s %s %s %s %s %s" % [leaf, rigid, ahead, rise, swap, skirt, low if skirt > 0.0 else 0.0, drape, far]
    if not _mats.has(key):
        var kind := "shader %s %s" % [leaf, far]
        if not _mats.has(kind):
            var sh := Shader.new()
            var code: String = load("res://scripts/scenery_prop.gdshader").code
            sh.code = code.replace("//LEAF//", "#define LEAF") if leaf else (code.replace("//LEAF//", "#define FAR") if far else code)
            _mats[kind] = sh
        var m := ShaderMaterial.new()
        m.shader = _mats[kind]
        m.set_shader_parameter("bend_map", RunBend.texture())
        m.set_shader_parameter("solid", RunLand.pic("solid"))
        if leaf: m.set_shader_parameter("leaf", RunLand.pic("leaf"))
        m.set_shader_parameter("rigid", 1.0 if rigid else 0.0)
        m.set_shader_parameter("ahead", ahead)
        m.set_shader_parameter("rise", rise)
        m.set_shader_parameter("skirt", Vector2(skirt, low))
        var melt: Array = Game.CFG.scenery.swap
        if leaf: m.set_shader_parameter("swap", Vector3(float(melt[0]), float(melt[1]), swap))
        if leaf: m.set_shader_parameter("drape", 1.0 if drape else 0.0)
        if far:
            m.set_shader_parameter("gone", Vector2(ahead - float(Game.CFG.scenery.dissolve[0]), ahead - float(Game.CFG.scenery.dissolve[1])))
            m.set_shader_parameter("clear", float(Game.CFG.scenery.clear))
        _mats[key] = Haze.add(m)
    return _mats[key]

func setup(r: Node) -> void:
    run = r
    track = run.track
    metres_per_mile = Game.trip_mpm(run.run)
    rng.seed = hash("%s>%s#%d" % [run.run.stops[0], run.run.to, int(Game.state.runs)])
    var dice := rng.randf()
    for h in S.hours:
        hour = h
        dice -= float(h.often)
        if dice <= 0.0: break
    hour_tone = Color(String(hour.tone))
    _build_sky()
    sky.set_shader_parameter("drift", rng.randf())      # every trip has its own clouds
    land = RunLand.new()
    add_child(land)
    land.setup(run, self)
    near = Node3D.new()
    add_child(near)
    for a in [S.see_ahead_verge, S.see_ahead_near, S.see_ahead]: layers.append({"ahead": float(a), "to": 0.0})
    weather = RunWeather.new()
    add_child(weather)
    weather.setup(run, self)

# ---------- which look is where
# The look at a mile of the trip: [look, the look it is turning into, how far along that change (0..1)].
func mix_at(mile: float) -> Array:
    var spans: Array = track.looks
    var width := float(track.blend)
    var m := clampf(mile, 0.0, float(track.miles))
    for i in range(spans.size()):
        var s: Dictionary = spans[i]
        if m > float(s.to) and i < spans.size() - 1:
            continue
        if i + 1 < spans.size() and m > float(s.to) - width / 2.0:
            return [s.look, spans[i + 1].look, smoothstep(0.0, 1.0, (m - (float(s.to) - width / 2.0)) / width)]
        if i > 0 and m < float(s.from) + width / 2.0:
            return [spans[i - 1].look, s.look, smoothstep(0.0, 1.0, (m - (float(s.from) - width / 2.0)) / width)]
        return [s.look, s.look, 0.0]
    return [String(S.fallback), String(S.fallback), 0.0]

func look_of(mile: float) -> String:      # the look that has the upper hand at a mile
    var m := mix_at(mile)
    return String(m[1]) if float(m[2]) >= 0.5 else String(m[0])

func look_now() -> String:
    return look_of(run.prog)

func _look(id: String) -> Dictionary:
    return S.looks[id]

func _blend(m: Array, key: String, other := "") -> Color:
    var a := _look(m[0])
    var b := _look(m[1])
    return Color(String(a.get(key, a.get(other, "808080")))).lerp(Color(String(b.get(key, b.get(other, "808080")))), float(m[2]))

func _blend_num(m: Array, key: String, d := 0.0) -> float:
    return lerpf(float(_look(m[0]).get(key, d)), float(_look(m[1]).get(key, d)), float(m[2]))

# ---------- sky, fog and sun
func _build_sky() -> void:
    env = new_air()
    sky = env.sky.sky_material
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    sun = new_sun()
    add_child(sun)

# The air and the sun of a run, without the colours of the place. The graphics chip has another version of every shader for other light, so whoever draws a run's
# things somewhere else to have them ready takes these (scripts/draw_ahead.gd). No second light like the sun into a run: that alone makes every shader another one.
static func new_air() -> Environment:
    var S: Dictionary = Game.CFG.scenery
    var air := Environment.new()
    air.background_mode = Environment.BG_SKY
    var paint := ShaderMaterial.new()
    paint.shader = preload("res://scripts/scenery_sky.gdshader")
    paint.set_shader_parameter("clouds", RunLand.pic("clouds"))
    paint.set_shader_parameter("far_land", RunLand.pic("far"))
    var s := Sky.new()
    s.sky_material = paint
    s.radiance_size = Sky.RADIANCE_SIZE_64      # small: the sky is repainted while the look changes
    s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
    air.sky = s
    air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    air.tonemap_white = float(S.white)
    air.tonemap_exposure = float(S.exposure)
    air.fog_enabled = true
    air.fog_mode = Environment.FOG_MODE_DEPTH
    air.fog_density = 1.0
    air.fog_depth_begin = 0.0
    air.fog_sky_affect = 0.0
    return air

static func new_sun() -> DirectionalLight3D:
    var S: Dictionary = Game.CFG.scenery
    var l := DirectionalLight3D.new()
    l.shadow_enabled = true
    l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL      # one picture of all that throws a shadow: see _reach
    l.directional_shadow_fade_start = float(S.sun_shadow.fade)
    l.shadow_bias = float(S.sun_shadow.off)
    l.directional_shadow_max_distance = float(S.sun_shadow.behind[0])
    l.shadow_normal_bias = float(S.sun_shadow.behind[1])
    return l

func _process(_dt: float) -> void: _reach()

# How far from the lens the sun's shadows go: the shorter, the finer. Until Dec 26 it was 60 metres in two halves, the near one 6 metres deep. Every camera behind the car
# stands further off than that, so the car was drawn into both and got its shadow from the coarse one, and a phone, which keeps the picture at half a computer's size, gave
# it teeth like a saw. (The two halves must not come back for some cameras only: a phone would stop and compile everything again at the first change.)
func _reach() -> void:
    if run.cam == null or run.rig == null or not run.rig.is_inside_tree(): return
    var inside: bool = run.cam.global_position.distance_to(run.rig.global_position) < float(S.sun_shadow.near)
    var how: Array = S.sun_shadow.inside if inside else S.sun_shadow.behind
    if is_equal_approx(sun.directional_shadow_max_distance, float(how[0])): return
    sun.directional_shadow_max_distance = float(how[0])
    sun.shadow_normal_bias = float(how[1])

func _air() -> void:
    var m := mix_at(run.prog)
    var wet := weather.amount("rain")
    var key_now := [m, wet]
    if key_now != air_key:      # most of a road lies in one look: there the light and the haze stay as they are
        air_key = key_now
        _light(m, wet)
    sun.rotation.y = float(S.sun_angle[1]) + run.bend.heading
    env.sky_rotation = tilt(run.bend.heading, horizon())      # (turning it is free; every change inside it is work for the phone)
    var to_sun := Basis.from_euler(Vector3(sun.rotation.x, float(S.sun_angle[1]), 0.0)).z
    if to_sun.distance_squared_to(sun_at) > 0.0001:
        sun_at = to_sun
        sky.set_shader_parameter("to_sun", to_sun)
    var steps := maxf(1.0, float(S.sky_steps))      # the rest of the sky changes in a few steps, not every frame
    var stepped := [m[0], m[1], roundf(float(m[2]) * steps) / steps]
    var key := "%s>%s:%.3f" % stepped
    if key == sky_key: return
    sky_key = key
    var far: Array = Game.SCENERY_LAYERS.far
    var cl: Array = Game.SCENERY_LAYERS.clouds
    var a := _look(m[0])
    var b := _look(m[1])
    var pair := func(k: String, d): return [a.get(k, d), b.get(k, d)]
    sky.set_shader_parameter("top", _blend(stepped, "sky_top"))
    sky.set_shader_parameter("middle", _blend(stepped, "sky_middle", "sky_top").lerp(hour_tone, float(hour.warm) * 0.4))
    sky.set_shader_parameter("low", _blend(stepped, "sky_horizon").lerp(hour_tone, float(hour.warm)))
    sky.set_shader_parameter("under", _blend(stepped, "ground"))
    sky.set_shader_parameter("air", _blend(stepped, "fog").lerp(hour_tone, float(hour.warm) * 0.4))
    sky.set_shader_parameter("fog_ends", haze_of(_blend_num(stepped, "fog_density")))
    sky.set_shader_parameter("glow", _blend(stepped, "sun"))
    sky.set_shader_parameter("glow_size", _blend_num(stepped, "glow", 0.3))
    sky.set_shader_parameter("cloud_light", _blend(stepped, "cloud_light", "sun").lerp(hour_tone, float(hour.warm)))
    sky.set_shader_parameter("cloud_dark", _blend(stepped, "cloud_dark", "sky_horizon"))
    var c: Array = pair.call("clouds", ["scattered", 0.6])
    var f: Array = pair.call("horizon", ["none", 0.0, "ffffff"])
    sky.set_shader_parameter("pick", Vector4(cl.find(c[0][0]), cl.find(c[1][0]), far.find(f[0][0]), far.find(f[1][0])))
    sky.set_shader_parameter("cover", Vector2(c[0][1], c[1][1]))
    sky.set_shader_parameter("near_haze", Vector2(f[0][1], f[1][1]))
    for i in range(2):
        var t := Color(String(f[i][2] if f[i].size() > 2 else "ffffff"))
        sky.set_shader_parameter(["tint_a", "tint_b"][i], Vector3(t.r, t.g, t.b))
    sky.set_shader_parameter("turn", float(stepped[2]))
    land.dress(stepped, _blend(stepped, "sky_horizon").lerp(_blend(stepped, "sky_top"), 0.35))

func _light(m: Array, wet: float) -> void:
    env.fog_light_color = _blend(m, "fog").lerp(hour_tone, float(hour.warm) * 0.4)
    var density := _blend_num(m, "fog_density") * (1.0 + wet * float(S.air.haze))
    var haze := haze_of(density)
    env.fog_depth_end = haze.x
    env.fog_depth_curve = haze.y
    env.ambient_light_color = _blend(m, "shade", "sky_top")
    env.ambient_light_energy = _blend_num(m, "ambient")
    Haze.tell(env.fog_light_color, env.ambient_light_color, env.ambient_light_energy, Vector3(haze.x, haze.y, density))
    sun.rotation.x = -_blend_num(m, "sun_high", -float(S.sun_angle[0])) * float(hour.sun)
    sun.light_color = _blend(m, "sun").lerp(hour_tone, float(hour.warm) * 0.6)
    sun.light_energy = _blend_num(m, "sun_energy") * (1.0 - wet * float(S.air.dims))
    land.rain(wet * float(S.air.wets))

# The haze: from nothing at the camera to all of it a little before the land ends. A look's fog_density says how thick it is on the way there: at "haze_at" metres
# it is what that density gives in plain fog. Returns [where it is complete, the bend of the curve].
func haze_of(density: float) -> Vector2:
    var to := float(S.see_ahead) - float(S.haze_end)
    var at := float(S.haze_at)
    return Vector2(to, clampf(log(1.0 - exp(-density * at)) / log(smoothstep(0.0, to, at)), 0.3, 3.0))

func haze_share(dist: float) -> float: return pow(smoothstep(env.fog_depth_begin, env.fog_depth_end, dist), env.fog_depth_curve)

# Where the painted country stands, as a slope up or down from straight ahead: level with the road where the laid land ends. (Not with the real horizon: on a long
# way down that lies up to five degrees higher than the end of the land, and the mountains would hang over a band of haze.)
func horizon() -> float: return run.bend.at(-float(S.see_ahead)).y / float(S.see_ahead)

# How the sky is turned over a road that points this way, with its horizon that far up.
static func tilt(heading: float, up: float) -> Vector3:
    return (Basis(Vector3.UP, -heading) * Basis(Vector3.RIGHT, -atan(up))).inverse().get_euler()      # (the engine turns the sky, this turns the way you look)

# ---------- laying the trip out, once (the ramps have to be known first)
func _plan() -> void:
    planned = true
    var length: float = run.miles * metres_per_mile
    for side in [-1, 1]:
        close[side] = PackedFloat32Array()
        close[side].resize(int((length + float(S.see_ahead)) / float(S.row)) + ROWS_BEFORE * 2)
        close[side].fill(INF)
    land.pads.append_array(run.ramps.yards())      # the depots stand on level land
    _plan_marks(length)
    land.plan(rng, length)
    _plan_overpasses(length)
    # prop sets, one after the other, following the looks
    var d := -float(S.see_behind) * 2.0
    var last := ""
    while d < length + float(S.see_ahead):
        var look := look_of(clampf(d, 0.0, length) / metres_per_mile)
        var of: Dictionary = _look(look).get("sets", {})
        var names := of.keys().filter(func(n): return "%s %s" % [look, n] != last or of.size() == 1)
        var pick := String(names[rng.randi() % names.size()]) if not names.is_empty() else ""
        last = "%s %s" % [look, pick]
        var long := rng.randf_range(float(S.set_long[0]), float(S.set_long[1]))
        sets.append({"from": d, "to": d + long, "look": look, "set": pick})
        d += long
    _plan_towns(length)
    _plan_sites(length)
    spots.sort_custom(func(a, b): return float(a.d) < float(b.d))
    _build_pools()

# The real places along the way: CFG.scenery.marks says what each kind looks like.
func _plan_marks(length: float) -> void:
    for k in track.landmarks:
        var what: Dictionary = S.marks.get(String(k.kind), {})
        if what.is_empty(): continue
        var d := clampf(float(k.at) * metres_per_mile, 0.0, length)
        if what.has("river"): land.river(d, what.river, String(k.name), length)
        if what.has("raised"): land.raise(d, float(what.raised.long), String(k.name), length)
        var side := -1.0 if String(k.get("side", "right")) == "left" else 1.0
        var parts: Array = what.get("parts", [])
        if parts.is_empty(): continue
        for shift in [0.0, 30.0, -30.0, 60.0, -60.0, 95.0, -95.0, 135.0, -135.0, 180.0, -180.0, 240.0, -240.0]:      # a ramp may be in the way: a little further on, then
            if d + shift < 30.0 or d + shift > length - 20.0: continue
            if not _spot(parts[0], d + shift + float(parts[0].get("along", 0.0)), side * float(parts[0].get("side", 1.0)), true, String(k.name)): continue
            for i in range(1, parts.size()): _spot(parts[i], d + shift + float(parts[i].get("along", 0.0)), side * float(parts[i].get("side", 1.0)), true, String(k.name))
            break

# Roads that cross over the highway, on earth banks of their own. Not where a sign hangs or a ramp leaves.
func _plan_overpasses(length: float) -> void:
    var sg := RunSigns.new()
    sg.run = run
    sg.track = track
    sg.metres_per_mile = metres_per_mile
    var hang := sg.plan(run.run, track).map(func(s): return float(s.at) * metres_per_mile)
    sg.free()
    var row := float(S.row)
    var d := rng.randf_range(160.0, 520.0)
    while d < length - 130.0:
        var gap: Array = _look(look_of(d / metres_per_mile)).get("land", {}).get("overpass", S.overpass)
        if gap.is_empty():
            d += 200.0
            continue
        for n in range(12):      # the next place with room for it
            var at := roundf((d + n * 24.0) / row) * row
            if at > length - 130.0 or hang.any(func(h): return h > at - 26.0 and h < at + 34.0) or land.busy(at - 30.0, at + 30.0) or land._ramped(at - 34.0, at + 34.0) or land.walled(at - 46.0, at + 46.0): continue
            if float(land._at(at).sea) > 0.0: continue
            if not _spot({"shape": "overpass", "across": true, "clear": 12.0, "no_pad": true}, at, 1.0): continue
            land.over.append({"at": at})
            break
        d += rng.randf_range(float(gap[0]), float(gap[1]))

# Every depot without a big city round it gets its small town, and every exit a thing or two, so a place is seen before it is reached.
func _plan_towns(length: float) -> void:
    var T: Dictionary = S.towns
    var places := []      # [metre, what, how many]
    for t in track.towns:
        if float(Game.towns[t.town].get("metro", 0.0)) > 0.0: continue
        var d := minf(float(t.at) * metres_per_mile, length)
        var look := look_of(clampf(d - 60.0, 0.0, length) / metres_per_mile)
        var kind := "other"
        for k in T.kinds:
            if T.kinds[k].has(look): kind = k
        places.append([d, T[kind], T[kind].size(), T.along])
    for e in track.exits: places.append([float(e.at) * metres_per_mile, T.exit, int(T.exit_things), [-110.0, 110.0]])
    for p in places:
        var from := rng.randi() % int(p[1].size()) if int(p[2]) < p[1].size() else 0
        for i in range(int(p[2])):
            var c := {"shape": String(p[1][(from + i) % p[1].size()]), "x": [1.0, 12.0], "clear": 3.0, "turn": 6}
            var first := -1.0 if i % 2 == 1 else 1.0
            for n in range(10):      # somewhere in that stretch, on either side, wherever there is room
                var at: float = float(p[0]) + rng.randf_range(float(p[3][0]), float(p[3][1]))
                if at < 40.0 or at > length + 30.0: continue
                if _spot(c, at, first if n % 2 == 0 else -first): break

func set_at(d: float) -> Dictionary:
    for s in sets:
        if d < float(s.to): return s
    return sets[-1]

func _plan_sites(length: float) -> void:
    var d := 90.0 + rng.randf_range(0.0, 120.0)
    var last := ""
    while d < length - 60.0:
        var s := set_at(d)
        var L := _look(s.look)
        var choice: Array = L.get("sites", []) + (L.get("sets", {}).get(s.set, {}).get("sites", []) if s.set != "" else []) + S.sites
        var tier := 1.0 + (float(Game.danger_tier(run.run, d / metres_per_mile)) - 1.0) * float(S.tier_wreckage)      # rougher country, more wreckage
        var sum := 0.0
        for c in choice: sum += float(c.get("often", 1.0)) * (tier if bool(c.get("wreck", false)) else 1.0)
        var dice := rng.randf() * sum
        for c in choice:
            dice -= float(c.get("often", 1.0)) * (tier if bool(c.get("wreck", false)) else 1.0)
            if dice <= 0.0:
                if String(c.shape) != last or choice.size() < 3:
                    var side: float = float(c.side) if c.has("side") else (1.0 if rng.randf() < 0.6 else -1.0)
                    if not _spot(c, d, side) and not c.has("side"): _spot(c, d, -side)
                    last = String(c.shape)
                break
        var gap: Array = L.get("site_gap", S.site_gap)
        d += rng.randf_range(float(gap[0]), float(gap[1])) / lerpf(1.0, tier, 0.5)

# One big thing at its place, if there is room: on level ground of its own, clear of ramps, water and the other big things. sure = a landmark: it may push others out.
func _spot(c: Dictionary, d: float, side: float, sure := false, called := "") -> bool:
    var size := rng.randf_range(float(c.size[0]), float(c.size[1])) if c.has("size") else 1.0
    var box := _bounds(String(c.shape))
    var deep: float = (box[1].x - box[0].x) / 2.0 * size      # away from the road, and along it
    var long: float = (box[1].z - box[0].z) / 2.0 * size
    var off: float = (box[0].x + box[1].x) / 2.0 * size      # many models begin at their front: how far behind that their middle is
    if bool(c.get("any_turn", false)):
        deep = maxf(deep, long) + absf(off)
        long = deep
        off = 0.0
    var x := 0.0
    var across := bool(c.get("across", false))
    if not across:
        var L: Dictionary = _look(look_of(clampf(d, 0.0, run.miles * metres_per_mile) / metres_per_mile)).get("land", {})
        var edge := RunLand.TWIN_OUT + 1.5 if side < 0.0 and float(L.get("twin", 0.0)) > 0.2 else RunLand.FLAT + 1.0
        if bool(c.get("verge", false)): x = side * (rng.randf_range(float(c.x[0]), float(c.x[1])))      # right by the road (wrecks)
        else:
            var out := rng.randf_range(float(c.x[0]), float(c.x[1])) if c.has("x") else rng.randf_range(0.0, 8.0)
            x = side * (edge + out - box[0].x * size) if not c.has("middle") else side * maxf(float(c.middle), edge + deep)
    var mid: float = x + (off if x >= 0.0 else -off)
    var clear: float = long + float(c.get("clear", 6.0))
    if land.busy(d - long, d + long) and not bool(c.get("on_water", false)): return false
    for q in spots:
        var apart := absf(float(q.d) - d)
        if apart >= clear + float(q.long) and apart >= long + RunLand.BANK: continue
        if called != "" and q.name == called: continue      # parts of one landmark may touch
        if (q.across and across) or signf(float(q.x)) == signf(x) or across or q.across:
            if q.across and not across and absf(mid) + deep > float(S.overpass_out[0]) and absf(float(q.d) - d) < long + RunLand.BANK: return false      # not on the bank of a road that crosses, however far out
            if absf(float(q.d) - d) < clear + float(q.long) and (across == bool(q.across) or absf(x) < 45.0) and (across or q.across or absf(absf(float(q.mid)) - absf(mid)) < deep + float(q.deep) + 4.0): return false
    var taken := false
    for i in range(-2, 3):
        if across:
            if run.ramps.takes(d + i * long / 2.0, 12.0, 10.0): taken = true
        elif x > 0.0:
            var n := maxi(2, int(ceil(deep / 4.0)))      # (every 8 m at least: a ramp must not slip through between two of them)
            for k in range(n + 1): taken = taken or run.ramps.takes(d + i * long / 2.0, mid + deep * (k * 2.0 / n - 1.0), 4.0)
    if taken: return false
    var face := bool(c.get("face", true))
    var yaw := (0.0 if x >= 0.0 else PI) if face else 0.0
    if c.has("turn"): yaw += deg_to_rad(rng.randf_range(-float(c.turn), float(c.turn)))
    if bool(c.get("any_turn", false)): yaw = rng.randf() * TAU
    var stand := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size)
    if bool(c.get("verge", false)):
        var keep := _off_road(String(c.shape), stand, x)
        if keep != x:
            mid += keep - x
            x = keep
            for i in range(-2, 3): if run.ramps.takes(d + i * long / 2.0, mid, 4.0): return false
    var tints: Array = c.get("tint", ["ffffff"])
    spots.append({"d": d, "x": x, "out": PackedVector2Array() if across else _outline(String(c.shape), stand, x, d), "mid": mid, "across": across, "long": clear, "deep": deep, "shape": String(c.shape), "size": size, "yaw": yaw, "tint": String(tints[rng.randi() % tints.size()]), "name": called, "art": int(c.get("art", -1)), "lift": float(c.get("lift", 0.0)), "mark": sure})
    if not across: _comes_close(spots[-1].out)
    if not bool(c.get("verge", false)) and not across and not bool(c.get("no_pad", false)): land.pads.append({"d": d, "x": mid, "rd": long + 2.0, "rx": deep + 2.0})
    return true

# What a solid model takes up on the ground when it stands there: its corners as (metres across, metres of the road). Nothing for green things.
func _outline(shape: String, stand: Basis, x: float, d: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    for q in models().get(shape, {}).get("out", []):
        var w := stand * Vector3(float(q[0]), 0.0, float(q[1]))
        out.append(Vector2(x + w.x, d - w.z))
    return out

# However it is turned, nothing solid reaches onto the road: what lies there can be hit (scripts/run_hazards.gd), and you would drive right through this. Returns the x it stands at then.
func _off_road(shape: String, stand: Basis, x: float) -> float:
    var side := signf(x)
    var near := INF
    for q in _outline(shape, stand, x, 0.0): near = minf(near, q.x * side)
    if near == INF: return x
    return x + side * maxf(0.0, float(S.off_road[0 if float(models()[shape].hi[1]) < 0.6 else 1]) - near)

# How far out the land beside the road is free between these two metres, on its left (-1) or right (1): up to the first rail, lamp or wreck. INF: nothing near. The raiders ask before they drive there.
func room_beside(side: float, from: float, to: float) -> float:
    var rows: PackedFloat32Array = close.get(-1 if side < 0.0 else 1, PackedFloat32Array())
    var near := INF
    for i in range(maxi(0, _row_of(from)), mini(rows.size() - 1, _row_of(to)) + 1): near = minf(near, rows[i])
    return near

func _row_of(d: float) -> int: return int(floor(d / float(S.row))) + ROWS_BEFORE

func _comes_close(here: PackedVector2Array) -> void:      # writes that down for something solid with this outline
    if here.is_empty(): return
    var side := -1 if here[0].x < 0.0 else 1
    var near := INF
    var from := INF
    var to := -INF
    for q in here:
        near = minf(near, q.x * side)
        from = minf(from, q.y)
        to = maxf(to, q.y)
    if near > CLOSE: return
    for i in range(maxi(0, _row_of(from)), mini(close[side].size() - 1, _row_of(to)) + 1): close[side][i] = minf(close[side][i], near)

# Two wrecked cars do not stand in one another, nor in a rock, a billboard or something big (S.apart)
func _apart(here: PackedVector2Array, d: float) -> bool:
    if _inside(parked, here, d) or _inside(strung, here, d) or _in_big(here): return false
    parked.append(_mark(here, d))
    return true

static func _mark(here: PackedVector2Array, d: float) -> Array:      # [metre of the road, outline, its middle, how far it reaches from there]
    var mid := Vector2.ZERO
    for q in here: mid += q / here.size()
    var far := 0.0
    for q in here: far = maxf(far, mid.distance_squared_to(q))
    return [d, here, mid, sqrt(far)]

# Does it reach into one of these, with more than such a share of the smaller of the two?
static func _inside(list: Array, here: PackedVector2Array, d: float, share := 0.0) -> bool:
    if list.is_empty(): return false
    var me := _mark(here, d)
    for q in list:
        var room: float = float(q[3]) + float(me[3])
        if absf(q[2].y - me[2].y) > room or q[2].distance_squared_to(me[2]) > room * room: continue
        for bit in Geometry2D.intersect_polygons(q[1], here): if share == 0.0 or _size(bit) > share * minf(_size(here), _size(q[1])): return true
    return false

static func _size(of: PackedVector2Array) -> float:      # in square metres
    var twice := 0.0
    for i in range(of.size()): twice += of[i - 1].cross(of[i])
    return absf(twice) / 2.0

func _build_on(here: PackedVector2Array, d: float) -> bool:      # is there room for this building? Then it is on the list
    if _in_big(here) or _inside(houses, here, d, 0.1): return false
    houses.append(_mark(here, d))
    return true

func _in_big(here: PackedVector2Array) -> bool:      # does it reach into one of the big single things
    return big.any(func(q): return not Geometry2D.intersect_polygons(q.out, here).is_empty())

func _under(x: float, d: float) -> bool:      # is this place under a road that crosses, or what else goes over ours
    return _near(d).any(func(q): return bool(q.across) and absf(float(q.d) - d) < minf(float(q.long), 9.0) and absf(x) < float(q.deep) + 2.0)

func _in_house(x: float, d: float) -> bool:      # is this place inside a building
    var at := Vector2(x, d)
    for q in houses: if absf(q[2].y - d) < float(q[3]) and Geometry2D.is_point_in_polygon(at, q[1]): return true
    return false

func _bounds(id: String) -> Array:
    if models().has(id): return [Vector3(models()[id].lo[0], models()[id].lo[1], models()[id].lo[2]), Vector3(models()[id].hi[0], models()[id].hi[1], models()[id].hi[2])]
    var b := mesh(id).get_aabb()
    return [b.position, b.end]

# The big single things round a metre of the road (90 m, or as far as they reach and 60 m), so that not all of the road's are gone through for every bush.
func _near(d: float) -> Array:
    if absf(d - near_at) > 60.0:
        near_at = d
        near_spots = spots.filter(func(q): return absf(float(q.d) - d) < maxf(float(q.long) + 60.0, 90.0) + 60.0)
    return near_spots

func _clear(x: float, d: float, room: float) -> bool:      # no big thing stands here
    for q in _near(d):
        if absf(float(q.d) - d) > 90.0: continue
        if bool(q.across): continue
        if absf(float(q.d) - d) < float(q.long) - 2.0 + room and absf(float(q.mid) - x) < float(q.deep) + 2.0 + room: return false
    return true

# ---------- the pools: one MultiMesh per model this trip can meet
func _props_of(look: String, of_set: String) -> Array:
    var L := _look(look)
    return L.get("base", []) + (L.get("sets", {}).get(of_set, {}).get("props", []) if of_set != "" else []) + S.everywhere

func _rows_of(look: String, of_set: String) -> Array:
    var L := _look(look)
    return L.get("rows", []) + (L.get("sets", {}).get(of_set, {}).get("rows", []) if of_set != "" else [])

func _layer_of(p: Dictionary) -> int: return 0 if bool(p.get("verge", false)) else (2 if bool(p.get("far", false)) else 1)

func _need(most: Dictionary, shape: String, n: float, layer: int) -> void:
    if not most.has(shape): most[shape] = [0.0, layer]
    most[shape][0] = maxf(float(most[shape][0]), n)
    most[shape][1] = maxi(int(most[shape][1]), layer)

func _build_pools() -> void:
    var most := {}
    var seen := {}
    for s in sets + track.looks.map(func(q): return {"look": q.look, "set": ""}):      # (a stretch so short that no set begins on it has what always stands in its country all the same)
        var key := "%s %s" % [s.look, s.set]
        if seen.has(key): continue
        seen[key] = true
        var here := {}      # shape: [how many of it stand there on average, how far that swings (squared), its layer, how many there can be at most]
        for p in _props_of(s.look, s.set):
            var li := _layer_of(p)
            var was: Array = here.get(p.shape, [0.0, 0.0, li, 0.0])
            var rows := (float(layers[li].ahead) + float(S.see_behind)) / float(S.row)
            var want := float(p.n) * float(S.row) / 100.0 * (1.0 + 3.0 * float(S.tier_wreckage) if bool(p.get("wreck", false)) else 1.0)      # (as _build_cell rolls them, at the worst danger)
            var few := float(p.clump[0]) if p.has("clump") else 1.0
            var many := float(p.clump[1]) if p.has("clump") else 1.0
            var each := (few + many) / 2.0
            var all := want * rows * each
            var thicket := 2.0 if p.has("thick") else 1.0
            var share := want - floorf(want)
            var swing := rows * (share * (1.0 - share) * each * each + want * (pow(many - few + 1.0, 2.0) - 1.0) / 12.0) + (pow(all * 0.4, 2.0) if p.has("thick") else 0.0)
            here[p.shape] = [float(was[0]) + all, float(was[1]) + swing, maxi(li, int(was[2])), float(was[3]) + ceilf(want * thicket) * rows * many]
        for p in _rows_of(s.look, s.set):
            var li := _layer_of(p)
            var was: Array = here.get(p.shape, [0.0, 0.0, li, 0.0])
            var all := (float(layers[li].ahead) + float(S.see_behind)) / float(p.every) * (2.0 if not p.has("side") else 1.0) + 2.0
            here[p.shape] = [float(was[0]) + all, was[1], li, float(was[3]) + all]
        for shape in here:
            var h: Array = here[shape]
            _need(most, shape, maxf(float(h[0]) * 1.25, minf(float(h[3]), float(h[0]) + float(S.places) * sqrt(float(h[1])))) + 4.0, int(h[2]))
    var single := {}      # the big single things of a kind, down the road, and then the most of them that are in view at once
    for q in spots: single[q.shape] = single.get(q.shape, []) + [q]
    for shape in single:
        var them: Array = single[shape]
        var view: float = float(layers[2].ahead) + float(S.keep_behind) + float(S.row) * 2.0 + them.reduce(func(most_, q): return maxf(most_, float(q.long)), 0.0)
        var first := 0
        var together := 0
        for i in range(them.size()):
            while float(them[first].d) < float(them[i].d) - view: first += 1
            together = maxi(together, i - first + 1)
        _need(most, shape, float(together) + float(most.get(shape, [0.0])[0]), 2)
    if not land.rivers.is_empty() or not land.raised.is_empty():
        var longest := 60.0      # metres of bridge that can be in view at once
        for r in land.rivers: longest += (float(r.half) + 24.0) * 2.0
        for r in land.raised: longest += float(r.to) - float(r.from) + 60.0
        longest = minf(longest, float(layers[2].ahead) + float(S.see_behind) + 60.0)
        var pieces := {}
        for p in S.bridge:
            if bool(p.get("only", false)) and not land.rivers.any(func(r): return String(r.over) == String(p.shape)): continue
            pieces[p.shape] = float(pieces.get(p.shape, 2.0)) + (longest / float(p.every) * (2.0 if bool(p.get("halves", false)) else 1.0) if float(p.every) > 0.0 else 2.0)
        for shape in pieces: _need(most, shape, float(pieces[shape]), 2)
    for shape in most: _pool(shape, int(ceil(float(most[shape][0]))), int(most[shape][1]))
    var q := PlaneMesh.new()      # the soft dark patches under things
    q.size = Vector2(2, 2)
    shade = _multi(q, int(S.shades), null)
    var sm := ShaderMaterial.new()
    sm.shader = preload("res://scripts/scenery_shade.gdshader")
    sm.set_shader_parameter("bend_map", RunBend.texture())
    sm.set_shader_parameter("dark", float(S.shade_dark))
    sm.set_shader_parameter("dark_boxy", float(S.shade_boxy_dark))
    shade.node.material_override = sm
    shade.node.layers = NOT_MIRROR

func _multi(of: Mesh, cap: int, mat: Material) -> Dictionary:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true      # (always white: without it the phone renderer reads black)
    mm.use_custom_data = true
    mm.mesh = of
    mm.instance_count = cap
    for i in range(cap):
        mm.set_instance_transform(i, HIDDEN)
        mm.set_instance_color(i, Color.WHITE)
        mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
    var length := float(Game.CFG.world_speed) * Game.trip_seconds(run.run) + float(S.see_ahead) * 2.0      # the longest a run's road can get
    mm.custom_aabb = AABB(Vector3(-500, -200, -length), Vector3(1000, 600, length + 200.0))
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.material_override = mat
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mmi.visible = false
    near.add_child(mmi)
    mm.visible_instance_count = 0
    var until := PackedFloat32Array()      # per place: how far down the road the thing standing in it is
    until.resize(cap)
    until.fill(-INF)
    return {"mm": mm, "node": mmi, "until": until, "top": 0, "cap": cap, "live_to": -INF}

# A free place in a pool: the first whose thing is well behind the car. So what is in view sits at the front, and only that much is drawn.
func _slot(p: Dictionary, d: float) -> int:
    var u: PackedFloat32Array = p.until
    var gone := float(run.prog) * metres_per_mile - float(S.keep_behind)
    var k := 0
    var first := 0
    while k < u.size() and u[k] >= gone:
        if u[k] < u[first]: first = k
        k += 1
    if k == u.size():      # all taken: the one furthest back gives way
        k = first
        if u[first] > float(run.prog) * metres_per_mile: crowded += 1
    p.until[k] = d
    if k >= int(p.top):
        p.top = k + 1
        p.mm.visible_instance_count = k + 1
    return k

func _trim(p: Dictionary, gone: float) -> void:
    var top := int(p.top)
    while top > 0 and p.until[top - 1] < gone: top -= 1
    if top == int(p.top): return
    p.top = top
    p.mm.visible_instance_count = top

const NOT_MIRROR := CarRig.ON_CAR | CarRig.ON_NOSE | CarRig.ON_CABIN      # every view of the road sees these, the driver's mirror (layer 1) does not, so they are not drawn twice
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)

func _pool(shape: String, cap: int, layer: int) -> void:
    var info: Dictionary = models().get(shape, {})
    var thins: bool = info.has("thin") and float(layers[layer].ahead) > float(S.thin_from)
    var near_by := (float(S.swap[1]) + float(S.see_behind) + 40.0) / (float(layers[layer].ahead) + float(S.see_behind))      # only the ones close by need the full model
    var box := _bounds(shape)
    var ahead := float(layers[layer].ahead)
    var rise := float(S.rise[layer])
    var skirt := 0.0      # rock, towers and big buildings reach into the ground
    if box[1].y > float(S.skirt.from) and not bool(info.get("leaf", false)) and not S.skirt.never.has(shape): skirt = minf(float(S.skirt.most), box[1].y * float(S.skirt.share))
    var p := _multi(mesh(shape), int(ceil(cap * near_by * 1.5)) + 4 if thins else cap, material(bool(info.get("leaf", false)), bool(info.get("rigid", false)), ahead, rise, 1 if thins else 0, skirt, box[0].y + float(S.uneven.get(shape, 0.0)), S.drape.has(shape), layer == 2 and box[1].y > float(S.skirt.from) and not bool(info.get("leaf", false))))
    p.drape = S.drape.has(shape)
    if p.drape:
        land.lay_under(p.node.material_override)
        p.edges = _lower_edges(shape)
    p.skirt = skirt
    p.shape = shape
    p.info = info
    p.box = box
    p.variants = int(info.get("variants", 1))
    p.foot = Vector2(p.box[1].x - p.box[0].x, p.box[1].z - p.box[0].z) / 2.0
    if p.box[1].y < float(S.mirror_from): p.node.layers = NOT_MIRROR
    if thins:      # far off, a simpler one takes its place
        var t: Dictionary = models().get(info.thin, {})
        p.thin = _multi(mesh(String(info.thin)), cap, material(bool(t.get("leaf", false)), bool(t.get("rigid", false)), ahead, rise, 2))
        p.thin.node.layers = NOT_MIRROR      # (always well ahead of the car)
        p.wait = []      # those still far off, and those of which both are drawn while they change over
        p.melt = []
    pools[shape] = p

# ---------- putting one thing down
static func pack(tint: Color, variant: int, art: int) -> Color:      # see the top of scripts/scenery_prop.gdshader
    return Color(variant, floorf(art / 2.0), floorf(tint.b * 31.0 + 0.5) * 2.0 + (art % 2), floorf(tint.r * 31.0 + 0.5) * 32.0 + floorf(tint.g * 31.0 + 0.5))

func _put(shape: String, at: Transform3D, tint: Color, variant: int, art: int, d: float, patch := true) -> void:
    if note != null: note.append([shape, building, at, tint, variant, art, d])
    var p: Dictionary = pools[shape]
    var data := pack(tint, variant, art)
    if p.has("thin"):
        var k := _slot(p.thin, d)
        p.thin.mm.set_instance_transform(k, at)
        p.thin.mm.set_instance_custom_data(k, data)
        var n: int = p.wait.size()      # in the order they are met: the near and the far layer both add to it
        while n > 0 and float(p.wait[n - 1][0]) > d: n -= 1
        p.wait.insert(n, [d, k, at, data])
        p.thin.live_to = maxf(float(p.thin.live_to), d)
    else:
        var i := _slot(p, d)
        p.live_to = maxf(float(p.live_to), d)
        p.mm.set_instance_transform(i, at)
        p.mm.set_instance_custom_data(i, data)
    var r: Vector2 = p.foot * at.basis.get_scale().x
    if patch and maxf(r.x, r.y) > 0.45 and minf(r.x, r.y) < 14.0:
        var k := _slot(shade, d)
        shade.live_to = maxf(float(shade.live_to), d)
        shade.mm.set_instance_custom_data(k, Color(1.0 if S.shade_boxy.has(shape) else 0.0, 0, 0, 0))
        var mid := at * Vector3((p.box[0].x + p.box[1].x) / 2.0, 0, (p.box[0].z + p.box[1].z) / 2.0)
        var b := at.basis.orthonormalized()
        if not land.bridge(-mid.z): mid.y = land.drawn(mid.x, -mid.z)      # on the ground that is seen: the thing itself may be let into it (_seat), and its patch lay under the grass
        if absf(mid.x) > RunLand.FLAT and not land.bridge(-mid.z):      # it lies on the slope that is there
            b = _slope(mid.x, -mid.z, maxf(1.0, minf(r.x, r.y))) * Basis(Vector3.UP, atan2(-b.x.z, b.x.x))
        var tall := minf(6.0, (p.box[1].y) * 0.25)
        shade.mm.set_instance_transform(k, Transform3D(Basis(b.x * (r.x * 1.25 + 0.35), b.y, b.z * (r.y * 1.25 + 0.35)), mid + Vector3(-0.25 * tall, 0.05, -0.2 * tall)))

func _tint(list: Array) -> Color:
    var c := Color(String(list[rng.randi() % list.size()]))
    var j := 1.0 + rng.randf_range(-1.0, 1.0) * float(S.tint_jitter)
    return Color(minf(1.0, c.r * j), minf(1.0, c.g * j), minf(1.0, c.b * j))

func _scatter(p: Dictionary, d: float, look: Dictionary) -> void:
    var side: float = float(p.side) if p.has("side") else (-1.0 if rng.randf() < 0.5 else 1.0)
    var t := rng.randf()
    var x := side * lerpf(float(p.x[0]), float(p.x[1]), t * t if float(p.x[1]) > 60.0 else t)      # (more of them near the road)
    var n := rng.randi_range(int(p.clump[0]), int(p.clump[1])) if p.has("clump") else 1
    for i in range(n):
        var dd := d + (rng.randf_range(-1.0, 1.0) * float(p.clump[2]) if n > 1 else 0.0)
        var xx := x + (rng.randf_range(-1.0, 1.0) * float(p.clump[2]) if n > 1 else 0.0)
        if absf(xx) < float(p.x[0]) or signf(xx) != side: xx = side * (float(p.x[0]) + rng.randf())
        for tries in range(4 if S.buildings.has(p.shape) else 1):      # (a building that finds no room looks for another place close by, or the skyline would get thinner)
            if _one(p, xx, dd, look): break
            xx = side * lerpf(float(p.x[0]), float(p.x[1]), rng.randf())
            dd = d + rng.randf_range(-16.0, 16.0)

func _one(p: Dictionary, x: float, d: float, look: Dictionary) -> bool:      # false: it does not stand here
    var twin := float(look.get("land", {}).get("twin", 0.0)) > 0.2
    if twin and x < -19.5 and x > -RunLand.TWIN_OUT and not bool(p.get("on_road", false)): return false      # the other roadway is here
    if run.ramps.takes(d, x): return false      # keep the ramps clear (scripts/run_ramps.gd)
    var half: float = pools[p.shape].foot.length() * float(p.size[1])
    if x > 0.0 and half > float(S.seat[0]) and [-half, half].any(func(m): return run.ramps.takes(d + m, x - half) or run.ramps.takes(d + m, x) or run.ramps.takes(d + m, x + half)): return false
    if not _clear(x, d, 0.5) or (absf(x) > RunLand.FLAT and _in_house(x, d)): return false
    if not bool(p.get("in_water", false)) and land.wet(x, d): return false
    if land.bridge(d) and (absf(x) < 24.0 or not bool(p.get("in_water", false))): return false
    var size := rng.randf_range(float(p.size[0]), float(p.size[1]))
    var yaw := deg_to_rad(rng.randf_range(-float(p.turn), float(p.turn))) if p.has("turn") else rng.randf() * TAU
    if bool(p.get("face", false)): yaw = (0.0 if x > 0.0 else PI) + (deg_to_rad(rng.randf_range(-float(p.turn), float(p.turn))) if p.has("turn") else 0.0)      # its front (the model's -x side) looks at the road
    var stand := Basis(Vector3.UP, yaw)
    if p.has("lean"): stand = Basis(Vector3.BACK, rng.randf_range(-float(p.lean), float(p.lean))) * Basis(Vector3.RIGHT, rng.randf_range(-float(p.lean), float(p.lean))) * stand
    elif absf(x) > RunLand.FLAT and bool(p.get("lie", false)): stand = _slope(x, d) * stand
    stand = stand * Basis.from_scale(Vector3(size, size * rng.randf_range(0.88, 1.12), size))
    var keep := _off_road(p.shape, stand, x)
    if keep != x:
        x = keep
        if run.ramps.takes(d, x): return false
    if pools[p.shape].box[1].y * size > 4.0 and _under(x, d): return false      # (a tree would grow through the deck)
    var round_it := _outline(p.shape, stand, x, d)
    if not round_it.is_empty():
        if S.buildings.has(p.shape):
            if not _build_on(round_it, d): return false
        elif _inside(houses, round_it, d, 0.1): return false
        if S.apart.has(p.shape) and ([-10.0, -5.0, 5.0, 10.0].any(func(m): return land.bridge(d + m)) or not _apart(round_it, d)): return false      # (a bridge's deck begins a little before it does)
        if pools[p.shape].box[1].y > 0.6: _comes_close(round_it)
    var pool: Dictionary = pools[p.shape]
    var y := _seat(pool, stand, x, d)
    if y < land.height(x, d) - float(S.bury) * pool.box[1].y * size: return false      # too steep here to build on
    if bool(p.get("in_water", false)) and land.wet(x, d): y -= float(p.get("sink", 0.2))
    var arts: Array = look.boards if look.has("boards") and p.has("art") else p.get("art", [0])      # each region has billboards of its own
    var art := int(arts[rng.randi() % arts.size()])
    _put(p.shape, Transform3D(stand, Vector3(x, y - float(p.get("sink", 0.0)) * size, -d)), _tint(p.tint), 1 + rng.randi() % int(pool.variants), art, d, not bool(p.get("no_shade", false)))
    return true

# The height something is put at: that of the ground in its middle, but never so high that the lowest ground under it is out of reach of its foot.
func _seat(pool: Dictionary, stand: Basis, x: float, d: float) -> float:
    var y: float = land.height(x, d)
    var size := stand.get_scale()
    if maxf(pool.foot.x * size.x, pool.foot.y * size.z) < float(S.seat[0]): return y
    var box: Array = pool.box
    var front: bool = S.low.has(pool.shape)
    var low := y
    if stand.y.normalized().y > 0.9999:      # it stands upright: all of the ground under it
        var c := PackedVector2Array()
        var back: float = minf(box[1].x, box[0].x + float(S.seat[1]) * 2.0) if front else box[1].x
        for q in [Vector2(box[0].x, box[0].z), Vector2(back, box[0].z), Vector2(back, box[1].z), Vector2(box[0].x, box[1].z)]:
            var w := stand * Vector3(q.x, 0.0, q.y)
            c.append(Vector2(x + w.x, d - w.z))
        low = minf(low, land.lowest(c))
    else:
        var nx := clampi(int(ceil(pool.foot.x * 2.0 * size.x / float(S.seat[1]))), 1, 12)
        var nz := clampi(int(ceil(pool.foot.y * 2.0 * size.z / float(S.seat[1]))), 1, 30)
        for i in range(nx + 1):
            for k in range(nz + 1):
                var c := stand * Vector3(lerpf(box[0].x, box[1].x, float(i) / nx), 0.0, lerpf(box[0].z, box[1].z, float(k) / nz))
                low = minf(low, land.height(x + c.x, d - c.z) - c.y)
    if front: return low + float(S.low[pool.shape])
    return minf(y, low + float(pool.skirt) + maxf(0.0, -float(box[0].y) - float(S.uneven.get(pool.shape, 0.0))) * size.y - 0.1)

func _slope(x: float, d: float, by := 1.0) -> Basis:
    var dx := (land.height(x + by, d) - land.height(x - by, d)) / (2.0 * by)
    var dz := (land.height(x, d + by) - land.height(x, d - by)) / (2.0 * by)
    var up := Vector3(-dx, 1.0, dz).normalized()
    return Basis(Quaternion(Vector3.UP, up)) if up.y < 0.9999 else Basis.IDENTITY

# Things at a fixed spacing. They follow the land along their length, so a fence runs up and down with it.
func _row(p: Dictionary, k: int, look: Dictionary, share: float, entered: bool) -> void:
    var d := k * float(p.every) + float(p.get("shift", 0.0))
    var here := RandomNumberGenerator.new()
    here.seed = hash("%s %d" % [p.shape, k])
    if share < 1.0:      # where one country goes over into the next. If both have such a row, each piece comes from one of them, never from both or neither
        var roll := here.randf()
        if (1.0 - roll if entered else roll) > share: return
    for side in ([float(p.side)] if p.has("side") else [-1.0, 1.0]):
        if here.randf() < float(p.get("gaps", 0.0)): continue
        if p.has("stretch") and noise_at(d / float(p.stretch), hash(p.shape) % 97 + side * 3.0) < float(p.get("share", 0.5)): continue      # comes and goes
        var x: float = side * float(p.x)
        if side < 0.0 and float(look.get("land", {}).get("twin", 0.0)) > 0.2 and p.has("x_twin"): x = side * float(p.x_twin)
        var half := float(p.every) / 2.0
        if run.ramps.takes(d - half, x, 1.0) or run.ramps.takes(d, x, 1.0) or run.ramps.takes(d + half, x, 1.0): continue
        var wide: float = pools[p.shape].foot.x
        if x > 0.0 and wide > float(S.seat[0]) and range(-4, 5).any(func(k): return run.ramps.takes(d + half * k / 4.0, x + pools[p.shape].box[0].x, 3.0) or run.ramps.takes(d + half * k / 4.0, x + pools[p.shape].box[1].x, 3.0)): continue
        if (bool(pools[p.shape].drape) or p.shape in ["houses", "rowhouses"]) and land.over.any(func(o): return absf(d - float(o.at)) < half + RunLand.BANK + 2.0): continue      # not over the bank of a road that crosses
        if land.bridge(d) or land.bridge(d - half) or land.bridge(d + half) or land.wet(x, d): continue
        if not _clear(x, d, 1.0): continue
        if S.level_rows.has(p.shape) and absf(land.height(x, d) - RunLand.LEVEL) > 1.4: continue
        _run_piece(p, x, d, side, here)

func _run_piece(p: Dictionary, x: float, d: float, side: float, here: RandomNumberGenerator) -> void:
    var pool: Dictionary = pools[p.shape]
    var half := float(p.every) / 2.0
    if bool(pool.drape):      # the shader lays it over the ground (scripts/scenery_prop.gdshader)
        var turn := Basis.IDENTITY if side > 0.0 or bool(p.get("same_way", false)) else Basis(Vector3.UP, PI)
        var paint: Array = p.get("tint", ["ffffff"])
        var deep := _dip(pool, turn, x, d)
        if deep < 0.0:
            too_steep += 1
            return
        return _put(p.shape, Transform3D(turn, Vector3(x, -deep, -d)), Color(String(paint[here.randi() % paint.size()])), 1 + here.randi() % int(pool.variants), 0, d, false)
    var post: float = half if pool.box[0].z > -0.2 * pool.box[1].z else 0.0      # poles stand at one end of their piece, the wires hang from there to the one before: the ground counts at the two poles
    var y0 := land.height(x, d - half - post) if absf(x) > 9.0 else 0.0
    var y1 := land.height(x, d + half - post) if absf(x) > 9.0 else 0.0
    var wide: float = pool.foot.x
    if wide > float(S.seat[0]) and post > 0.0:
        for q in [[-wide, -wide / 2.0], [-wide, wide / 2.0], [wide, -wide / 2.0], [wide, wide / 2.0]]:      # a pylon has four feet
            y0 = minf(y0, land.height(x + q[0], d - half - post + q[1]))
            y1 = minf(y1, land.height(x + q[0], d + q[1]))
    elif wide > float(S.seat[0]) and absf(x) > RunLand.FLAT:      # a row of houses is wide too: down to the lowest ground under it
        var reach := maxf(0.0, -float(pool.box[0].y)) + float(pool.skirt) - 0.1
        var way := 1.0 if side > 0.0 or bool(p.get("same_way", false)) else -1.0
        var front: float = x + way * pool.box[0].x
        var back: float = x + way * pool.box[1].x
        var under := func(k: float) -> float: return minf(minf(land.height(front, d + half * k), land.height(back, d + half * k)), land.height(x, d + half * k)) + reach
        y0 = minf(y0, under.call(-1.0))
        y1 = minf(y1, under.call(1.0))
        var dip := 0.0
        for k in range(-7, 8): dip = minf(dip, float(under.call(k / 8.0)) - lerpf(y0, y1, k / 16.0 + 0.5))
        y0 += dip
        y1 += dip
    var along := Vector3(0, (y0 - y1) / float(p.every), 1.0)
    var b := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), along)
    if side < 0.0: b = b * Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)) if not bool(p.get("same_way", false)) else b
    if p.has("lean"): b = b * Basis(Vector3.BACK, here.randf_range(-float(p.lean), float(p.lean)))
    var round_it := _outline(p.shape, b, x, d)
    if S.buildings.has(p.shape):
        if not _build_on(round_it, d): return
    elif not round_it.is_empty() and not S.railway.has(p.shape):      # a rail, a wall, a fence, a lamp: none where a building or something big stands, and a wreck that reaches into it has broken through
        if _in_big(round_it) or _inside(houses, round_it, d, 0.1) or _inside(parked, round_it, d): return
    if not round_it.is_empty() and not S.buildings.has(p.shape): strung.append(_mark(round_it, d))
    _comes_close(round_it)
    var tints: Array = p.get("tint", ["ffffff"])
    _put(p.shape, Transform3D(b, Vector3(x, (y0 + y1) / 2.0 + (y1 - y0) * post / float(p.every) + float(p.get("lift", 0.0)), -d)), Color(String(tints[here.randi() % tints.size()])), 1 + here.randi() % int(pool.variants), 0, d, false)

func noise_at(a: float, b: float) -> float: return land.noise.get_noise_2d(a, b) * 0.5 + 0.5

# Bridges: deck, rails, legs and what stands over them, piece by piece, wherever there is no ground beside the road.
func _bridge_row(d0: float, d1: float) -> void:
    for r in land.rivers:
        if String(r.over) != "" and float(r.at) >= d0 and float(r.at) < d1 and float(_piece(r.over).every) <= 0.0: _part(String(r.over), 0.0, float(r.at), 1.0, 1.0, Color(String(r.tint)))      # an arch, or a pair of towers: one for the whole river
    for p in S.bridge:
        var every := float(p.every)
        if every <= 0.0: continue
        for k in range(int(ceil(d0 / every)), int(ceil(d1 / every))):
            var d := k * every
            if not land.bridge(d - every / 2.0) and not land.bridge(d + every / 2.0): continue
            var tint := Color.WHITE
            if bool(p.get("only", false)):
                var ok := false
                for r in land.rivers:
                    if String(r.over) == String(p.shape) and absf(d - float(r.at)) < float(r.half) + 6.0:
                        ok = true
                        tint = Color(String(r.tint))
                if not ok: continue
            if bool(p.get("beside", false)) and float(land._at(d).twin) < 0.2: continue
            var x := RunLand.TWIN if bool(p.get("beside", false)) else 0.0
            for side in ([1.0, -1.0] if bool(p.get("halves", false)) else [1.0]): _part(String(p.shape), x, d, side, float(p.get("wide", 1.0)), tint)

# How far a wall of trees goes into the ground. Its corners lie on it, up to 13 m apart: where the ground dips between two of them it goes in deeper. -1 = there is no
# laying it here: the ground under it is too steep, and the picture of the trees would be torn into slabs.
func _dip(pool: Dictionary, turn: Basis, x: float, d: float) -> float:
    var most := 0.0
    for e in pool.edges:
        var a: Vector3 = turn * e[0]
        var b: Vector3 = turn * e[1]
        var under := land.along(x + a.x, d - a.z, x + b.x, d - b.z)
        var y0 := under[0].y
        var y1 := under[-1].y
        if absf(y1 - y0) > float(S.drape_steep) * Vector2(b.x - a.x, b.z - a.z).length(): return -1.0
        for p in under: most = maxf(most, lerpf(y0, y1, p.x) - p.y)
    var deep: float = most + 0.3 + pool.box[0].y      # (the model itself reaches box[0].y under the ground)
    return -1.0 if deep > float(S.drape_down[1]) else maxf(deep, float(S.drape_down[0]))

# The edges a wall of trees stands on, two corners each: both within a hand's breadth of its lowest corner.
static var _edges := {}
static func _lower_edges(id: String) -> Array:
    if not _edges.has(id):
        var arrays := mesh(id).surface_get_arrays(0)
        var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
        var low := INF
        for p in v: low = minf(low, p.y)
        var out := []
        for i in range(0, ix.size(), 3):
            for k in range(3):
                var a := v[ix[i + k]]
                var b := v[ix[i + (k + 1) % 3]]
                if maxf(a.y, b.y) < low + 0.1 and a.distance_to(b) > 0.5: out.append([a, b])
        _edges[id] = out
    return _edges[id]

func _piece(shape: String) -> Dictionary:
    for p in S.bridge:
        if p.shape == shape: return p
    return {"every": 8.0}

func _part(shape: String, x: float, d: float, side: float, wide: float, tint: Color) -> void:
    _put(shape, Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis.from_scale(Vector3(wide, 1, 1)), Vector3(x, 0, -d)), tint, 1, 0, d + pools[shape].foot.y, false)

# Builds one cell of roadside (a row's length of one layer) in the look of its own mile. Where the look is changing,
# each prop is drawn from the old look or the new one by the share of the change, so the two thin into one another.
func _build_cell(li: int, d: float) -> void:
    building = li
    var row := float(S.row)
    var m := mix_at((d + row / 2.0) / metres_per_mile)
    var s := set_at(d)
    big = _near(d).filter(func(q): return not q.out.is_empty() and absf(float(q.d) - d) < float(q.long) + 60.0)
    var rough := 1.0 + (float(Game.danger_tier(run.run, maxf(0.0, d) / metres_per_mile)) - 1.0) * float(S.tier_wreckage)
    for which in range(2):      # 0 = the look being left, 1 = the look being entered
        var part := 1.0 - float(m[2]) if which == 0 else float(m[2])
        if part <= 0.0 or (which == 1 and m[0] == m[1]):
            continue
        var look: Dictionary = _look(m[which])
        var of_set := String(s.set) if s.look == m[which] else ""
        for p in _props_of(m[which], of_set):
            if _layer_of(p) != li or not pools.has(p.shape):
                continue
            var want := float(p.n) * row / 100.0 * part * (rough if bool(p.get("wreck", false)) else 1.0)
            if p.has("thick"): want *= 2.0 * smoothstep(0.35, 0.7, noise_at(d / float(p.thick), hash(p.shape) % 89))      # grows in thickets
            var n := int(floor(want)) + (1 if rng.randf() < want - floor(want) else 0)
            for i in range(n):
                _scatter(p, d + rng.randf() * row, look)
        for p in _rows_of(m[which], of_set):
            if _layer_of(p) != li or not pools.has(p.shape): continue
            var every := float(p.every)
            var off := float(p.get("shift", 0.0))
            for k in range(int(ceil((d - off) / every)), int(ceil((d + row - off) / every))): _row(p, k, look, part, which == 1)
    if li == 2:
        if land.decks(d, d + row): _bridge_row(d, d + row)
        while spot_next < spots.size() and float(spots[spot_next].d) < d + row:
            var q: Dictionary = spots[spot_next]
            spot_next += 1
            var stand := Basis(Vector3.UP, float(q.yaw)) * Basis.from_scale(Vector3.ONE * float(q.size))
            var y: float = 0.0 if q.across else _seat(pools[q.shape], stand, float(q.x), float(q.d))
            _put(q.shape, Transform3D(stand, Vector3(float(q.x), y + float(q.lift), -float(q.d))), Color(q.tint), 1 + rng.randi() % int(pools[q.shape].variants), maxi(0, int(q.art)), float(q.d) + float(q.long), not q.across)

# While it builds, the same few places are asked about hundreds of times: is there a ramp, how high is the land, what stands near. Each is worked out once then.
func _remember(on: bool) -> void:
    near_at = INF
    land.remember(on)
    run.ramps.remember(on)

# ---------- every frame
func tick(dt: float) -> void:
    var car := float(run.prog) * metres_per_mile      # how far down the road the car is, metres
    var behind := float(S.see_behind)
    var row := float(S.row)
    _remember(true)
    land.tick(car)
    near.position.z = car
    for li in range(layers.size() - 1, -1, -1):      # (the furthest first: houses stand before the trees between them)
        var layer: Dictionary = layers[li]
        layer.to = maxf(float(layer.to), car - behind)
        while float(layer.to) < car + float(layer.ahead) + row * li / 4.0:      # (each layer at a frame of its own, and the land at another: no frame has to do it all)
            _build_cell(li, float(layer.to))
            layer.to = float(layer.to) + row
    _remember(false)
    for list in [parked, strung, houses]: while not list.is_empty() and float(list[0][0]) < car - 60.0: list.pop_front()
    var gone := car - float(S.keep_behind)
    for shape in pools:      # a shape with nothing left in view is not drawn at all
        var p: Dictionary = pools[shape]
        if p.has("thin"):
            while not p.wait.is_empty() and float(p.wait[0][0]) < car + float(S.swap[1]) + 12.0:      # come near: the full model joins it, and they melt into one another
                var w: Array = p.wait.pop_front()
                var i := _slot(p, float(w[0]))
                p.mm.set_instance_transform(i, w[2])
                p.mm.set_instance_custom_data(i, w[3])
                p.full_to = maxf(float(p.get("full_to", -INF)), float(w[0]))
                p.melt.append(w)
            while not p.melt.is_empty() and float(p.melt[0][0]) < car + float(S.swap[0]) - 1.0:      # done: the far one goes
                var w: Array = p.melt.pop_front()
                if p.thin.until[w[1]] != PackedFloat32Array([w[0]])[0]: continue      # (its place has gone to another one meanwhile)
                p.thin.mm.set_instance_transform(w[1], HIDDEN)
                p.thin.until[w[1]] = -INF
            _trim(p.thin, gone)
            p.node.visible = float(p.get("full_to", -INF)) > gone
            p.thin.node.visible = not p.wait.is_empty() or not p.melt.is_empty()
        else:
            p.node.visible = float(p.live_to) > gone
        _trim(p, gone)
    _trim(shade, gone)
    shade.node.visible = int(shade.top) > 0
    _air()
    weather.tick(dt, mix_at(run.prog))

# Start again from where the car is now (the start of a run, or a test that jumps down the road).
func jump() -> void:
    var car := float(run.prog) * metres_per_mile
    if not planned:
        run.ramps.remember(true)
        _plan()
        run.ramps.remember(false)
    run.bend.tick(car)
    land.jump()
    for p in pools.values() + [shade]:
        for q in ([p, p.thin] if p.has("thin") else [p]):
            for i in range(int(q.cap)): q.mm.set_instance_transform(i, HIDDEN)
            q.live_to = -INF
            q.until.fill(-INF)
            q.top = 0
            q.mm.visible_instance_count = 0
        p.full_to = -INF
        if p.has("wait"):
            p.wait.clear()
            p.melt.clear()
    for layer in layers: layer.to = car - float(S.see_behind)
    spot_next = 0
    for list in [parked, strung, houses]: list.clear()
    while spot_next < spots.size() and float(spots[spot_next].d) + float(spots[spot_next].long) < car - float(S.see_behind): spot_next += 1
    sky_key = ""
    air_key = []
    tick(0.0)

func fog_of(look: String) -> Color:      # the colour of the haze in a look at this trip's hour
    return Color(String(_look(look).fog)).lerp(hour_tone, float(hour.warm) * 0.4)

func ground_here(m: Array) -> Color:
    return _blend(m, "ground")

func ground_at(d: float) -> Color:      # the country's colours at a metre of the road (exit ramps blend into them)
    return _blend(mix_at(d / metres_per_mile), "ground")

func shoulder_at(d: float) -> Color:
    return _blend(mix_at(d / metres_per_mile), "shoulder")

func ground_under_car() -> Color:      # the colour of the country the car is in
    return ground_at(float(run.prog) * metres_per_mile)

func stats() -> Dictionary:      # for tests and tuning: what is built right now
    var out := {"shapes": 0, "in_view": 0, "props": 0, "triangles": 0}
    for shape in pools:
        var p: Dictionary = pools[shape]
        out.shapes += 1
        for q in ([p, p.thin] if p.has("thin") else [p]):
            if not q.node.visible: continue      # only these are drawn: one draw call each
            out.in_view += 1
            out.props += int(q.top)
            out.triangles += int(q.top) * (q.mm.mesh.surface_get_array_index_len(0) / 3 if q.mm.mesh.surface_get_array_index_len(0) > 0 else q.mm.mesh.surface_get_array_len(0) / 3)
    return out
