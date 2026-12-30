class_name DrawAhead
extends Node
# Draws everything a run can show once, for real, before the first run of a session, so that nothing in it is new to the graphics chip (P5, batch B14, Dec 28).
# Why: the chip gets a thing ready when it is drawn for the first time. A mesh or a picture is little work. A shader is a lot, 20 to 130 ms on an iPhone 16 Pro Max, once
# after every install, and there is one for each kind of surface in each kind of light and each kind of picture it is drawn into. Until Dec 28 the title's drive got them ready
# (scripts/run_warm.gd), but it had a second sun, a lamp on the car, and with that every shader is another one: not one of its 77 was ever used by a run.
# How: a stage of its own that nobody sees, 64 pixels wide, with a run's own air and sun (RunScenery.new_air, new_sun) and the same kinds of picture: the main one, the
# shadows, and the driver's mirror where that is not like the main one. Things stand on it for one picture each, tiny, right before its camera.
# What: the map's flat surfaces, all three at once (_flat). The garage in its own light, because it opens next (scripts/draw_garage.gd). Then for a run: first one of each kind of surface, then every single mesh with its pictures, at last the
# simpler versions a mesh has for further off. In between, when no kind of surface is missing for a run any more: what he can bolt on in the garage, and a beaten car in its light, for the page
# after the run. Nobody keeps a list, they are looked up:
#   - everything that hangs in the title's drive, which is a real run with the car you drive, down to the parts that are hidden (dents, flashes, the cockpit)
#   - what a run only makes when it needs it (RunWarm.others)
#   - every raider, whole, damaged and wrecked, and whatever can stand beside a road or lie on it, in the whole country
# When: while nobody waits, and only where nothing on the screen moves, so that nobody can see that a picture takes long (Billy's phone, Dec 29: the title and the garage stuttered for 20 seconds
# after an install, one kind of surface takes 50 to 230 ms there in Low Power Mode). As long as the intro's logo stands still it may take as long as the title's own first picture did
# (CFG.warm.draw.logo). In the title the car stands still until the garage is through, which opens next (holds(), scripts/title_drive.gd): after an install for two or three seconds, else for a few
# pictures. Then it gets going, and from there on nothing is drawn. The rest comes in the garage and on the map, whenever nothing moves there and no finger is on the screen: one thing after another,
# a new kind of surface through the main picture, the shadow and the mirror's separately, because a finger that comes meanwhile has to wait for it. A run that starts before all this is through draws
# the kinds that are missing while it loads. CFG.warm.draw.on = false switches it off.
# And the cars he has not got: as soon as he is on Customize, where their files are read, they have their turn in the garage's light, before he taps the tile that shows them (_next_car).
# How many shaders, pictures and meshes a first run shows that were never drawn before: tools/playtest/first_run/first_run.sh counts them.

const SMALL := 0.001               # what stands on the stage is this much smaller than life, and so many metres before the lens
const AWAY := 4.0

static var at_work: DrawAhead      # the one there is (scripts/main.gd), or null
static var seen := {}              # what was put on the list: a mesh with its materials, one or many of it -> true. For the whole session
static var diary = null            # tests: an array here gets everything that is put on the list, as [mesh, material over it, materials on its surfaces]
static var map_: GDScript          # the map's script, once it is read
static var told := {"things": 0, "pictures": 0, "ms": 0}      # tests, and the phone test's log: what was drawn, in how many pictures, and how much later those came

var C: Dictionary = Game.CFG.warm.draw
var main: Node
var stage: SubViewport
var glass: SubViewport             # the mirror's kind of picture, when the main one is of another
var on_stage: Array = []           # what stands there for this picture
var flat: SubViewport              # the map's, there for one picture only
var flat_done := false
var first: Array = []              # things with a kind of surface that nobody has drawn yet, what a run shows first at the front
var rest: Array = []               # all the others
var soon: Array = []               # what has to be read or made before it can be looked at, as things to call, one at a time: with kinds of surface of its own (raiders) ...
var more: Array = []               # ... and without, after all the others
var simple: Array = []             # meshes that Godot has made simpler versions of: those come last
var coming := {}                   # the kinds of surface in "first"
var way := 0                       # which kinds of picture the front one of "first" has been through (_one)
var many := 1                      # so many of the others in one picture, for now
var quiet := 0.0                   # seconds until it goes on
var hurry_to := 0                  # until then (ticks, µs) the logo stands still and nobody minds a long picture. -2 = as soon as the title's own first picture is drawn
var last := 0
var worked := false                # the picture before this one had something of ours to do
var usual := 0.0                   # how long a picture takes without that, ms
var held := 0.0                    # how long the title's car has stood still for the garage, seconds
var car := ""                      # whose parts are in
var garage: DrawGarage             # the garage's surfaces, in its own light, while the title is up
var shop: DrawGarage               # and those of a car he can look at in there
var looked := {}                   # the cars that are through with that, or have stood in there for him to see

func _ready() -> void:
    main = get_parent()
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 2000      # after everybody else has moved
    at_work = self

func _exit_tree() -> void:
    if at_work == self: at_work = null
    for t in first + rest: if t.has("node") and is_instance_valid(t.node): t.node.free()

# The title's drive is built (scripts/run_warm.gd asks): it is looked at here, and nothing of it has to be got ready there. False = this one has nothing to do with it.
static func takes(warm: RunWarm, run: Node, fresh: bool) -> bool:
    if at_work == null or not bool(at_work.C.on) or at_work.main.screen != "title": return false
    at_work._look_at(warm, run, fresh)
    return true

func _look_at(warm: RunWarm, run: Node, fresh: bool) -> void:
    car = run.rig.car.id
    # what a run shows first, first. What stands in the title's own picture has the right shaders already, so it can wait
    _doors(run.rig)
    for n in _panels(run.rig): _dent(run.rig, n)
    for n in [run.rig, run.feel, run.shots, run.guns, run.crowd, run.pickups, run.roadblock, run.race, run.raiders, run.hazards, run.blast, run.rockets]: if n is Node: _gather(n)
    if fresh:
        var away: Node = warm.others()
        _gather(away)
        away.free()
        for k in EnemyRig.rig_data(): if EnemyRig.rig_data()[k] is Dictionary and EnemyRig.rig_data()[k].has("file"): soon.append(_raider.bind(k))
        for path in Game.CFG.warm.files: soon.append(_file.bind(path))
        for id in C.wrecks:
            for v in range(1, int(C.wrecks[id]) + 1): soon.append(_prop.bind(id, v))
        for id in RoadProp.models().keys() + RoadProp.road().keys():
            for v in range(1, int(RoadProp.info(id).get("variants", 1)) + 1): more.append(_prop.bind(id, v))
        for id in RunScenery.models(): more.append(_beside.bind(id))
        for id in RunBlocks.index(): more.append(_blockade.bind(id))
    _gather(run)
    if fresh:
        garage = DrawGarage.new()
        add_child(garage)
    if is_instance_valid(main.intro) and not main.intro.leaving: hurry_to = -2

# The first run that is driven: what was made for it alone (its land, its signs, its own sheets of sparks), as specks that RunWarm draws behind its cover. Whatever is in sight right away is
# drawn there anyway.
static func own(run: Node) -> Array:
    var d := at_work
    var left := [d.first, d.rest]
    d.first = []
    d.rest = []
    d._gather(run)
    var these := d.first + d.rest
    d.first = left[0]
    d.rest = left[1]
    d.way = 0
    return d._hand_over(these)

# And the next few of what is still on the list. That is nothing, unless somebody tapped through the menus right after installing.
static func next_few(many: int) -> Array:
    var d := at_work
    while not d.soon.is_empty(): d.soon.pop_front().call()      # (whose surfaces are not known yet)
    var these := []
    while these.size() < many and not d.first.is_empty(): these.append(d.first.pop_front())
    return d._hand_over(these)

func _hand_over(these: Array) -> Array:
    var out: Array = these.map(_speck)
    these.map(_drawn)
    for n in out:
        n.transform = Transform3D.IDENTITY      # (RunWarm's own stage is as small and as far away)
        for g in [n] + n.get_children(): if g is VisualInstance3D: g.layers = 0xFFFFF      # (whatever camera it is)
    return out

# Is it still in a hurry, with the logo on the screen? scripts/title.gd waits for this before the logo goes.
static func hurries() -> bool: return at_work != null and at_work.hurry_to != 0

# In the title the car stands still until the garage is ready, for CFG.warm.draw.hold seconds at most.
static func holds() -> bool:
    return at_work != null and at_work.main.screen == "title" and at_work.garage != null and not at_work.garage.done and at_work.held < float(at_work.C.hold)

# The picture that is just over got something ready. Nothing on the screen moved then. (For the phone test: it counts those apart)
static func unseen() -> bool: return at_work != null and at_work.worked

# ---------- what has to be drawn
func _gather(n: Node) -> void:
    if n is RunWarm: return
    if n is MeshInstance3D and n.mesh:
        var worn := []
        for i in range(n.mesh.get_surface_count()): worn.append(n.get_surface_override_material(i))
        _add(n.mesh, n.material_override, worn, 0, n.cast_shadow, n.layers)
    elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
        _add(n.multimesh.mesh, n.material_override, [], 1 + int(n.multimesh.use_colors) * 2 + int(n.multimesh.use_custom_data) * 4, n.cast_shadow, n.layers)
    elif n is CPUParticles3D and n.mesh: _add(n.mesh, n.material_override, [], 7, n.cast_shadow, n.layers)
    elif n is Label3D:
        var kind := RunWarm.letters_of(n, true)
        if kind != "": first.append({"node": n.duplicate(), "kinds": {kind: null}})
    for c in n.get_children(): _gather(c)

func _add(mesh: Mesh, over: Material, worn: Array, copies: int, casts: int, layers := 1) -> void:
    var key := "%d %d %d %d" % [mesh.get_instance_id(), over.get_instance_id() if over else 0, copies, casts]
    for m in worn: if m: key += " %d" % m.get_instance_id()
    if seen.has(key): return
    seen[key] = true
    var kinds := {}
    var fresh := false
    for i in range(mesh.get_surface_count()):
        var m: Material = over if over else (worn[i] if i < worn.size() and worn[i] else mesh.surface_get_material(i))
        var kind := RunWarm.kind_of(m, mesh, i, copies, casts != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
        if kind == "": continue
        kinds[kind] = m
        if RunWarm.knows(kind) or coming.has(kind): continue
        coming[kind] = true
        fresh = true
    if kinds.is_empty(): return
    if diary != null: diary.append([mesh, over, worn])
    var t := {"mesh": mesh, "over": over, "worn": worn, "copies": copies, "casts": casts, "layers": layers, "kinds": kinds}
    (first if fresh else rest).append(t)
    if mesh.resource_path.contains(".glb::") and not seen.has(mesh):
        seen[mesh] = true
        simple.append(t)

# A panel that a hit pushes in is made anew, and its corners are packed in another way then. The doors' dents are worked out beforehand and kept (CarRig.ready_doors).
func _doors(rig: CarRig) -> void:
    for k in CarWear.made: if CarWear.made[k] is Mesh and String(k).begins_with(rig.car.id + " "): _add(CarWear.made[k], null, CarPaint.on(rig, CarWear.made[k]), 0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CarRig.ON_CAR)

# Of the others one of each kind as it would be, without a dent. (Shiny paint lies on the part, not in its mesh: scripts/car_paint.gd)
func _dent(rig: CarRig, n: MeshInstance3D) -> void: _add(rig._dented(n.mesh, []), n.material_override, CarPaint.on(rig, n.mesh), 0, n.cast_shadow, n.layers)

func _panels(rig: CarRig) -> Array: return panels(rig, seen)

static func panels(rig: CarRig, had: Dictionary) -> Array:      # whatever a hit can push in, one of each kind
    var out := []
    var skins: Array = rig.car.zones.keys().map(func(z): return rig._zone_skin(z))      # (on the pickup a bumper is one as well)
    for n in rig.find_children("*", "MeshInstance3D", true, false):
        if n.mesh == null or not (skins.has(n) or String(n.name).ends_with("_Skin") or String(n.name).begins_with("Holes_L") or String(n.name).begins_with("Hood_T")): continue
        var key := "dent"
        for i in range(n.mesh.get_surface_count()): key += " %d" % n.mesh.surface_get_material(i).get_instance_id()
        if had.has(key): continue
        had[key] = true
        out.append(n)
    return out

# What only comes into a run later. Each is read and taken apart in a picture of its own.
func _raider(kind: String) -> void:
    var r := EnemyRig.make(kind)
    if r == null: return
    r.brake(true)
    _gather(r)
    for c in r.def.crew:      # thrown off, he is one mesh that hangs on a skeleton (scripts/raider_doll.gd): the chip bends it by itself, which is one more kind of work
        if not c.has("ragdoll"): continue
        var mesh := RaiderDoll.welded(r, c)
        if mesh.get_surface_count() == 0 or seen.has(mesh): continue
        seen[mesh] = true
        var bones := Skeleton3D.new()
        var binds := Skin.new()
        for i in range(c.ragdoll.size()):
            bones.add_bone(String(c.ragdoll[i].bone))
            binds.add_bind(i, Transform3D.IDENTITY)
        var look := MeshInstance3D.new()
        look.mesh = mesh
        look.skin = binds
        look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        bones.add_child(look)
        look.skeleton = ^".."
        var kinds := {}
        for i in range(mesh.get_surface_count()): kinds[RunWarm.kind_of(mesh.surface_get_material(i), mesh, i, 0, false)] = mesh.surface_get_material(i)
        var fresh := false
        for k in kinds:
            if RunWarm.knows(k) or coming.has(k): continue
            coming[k] = true
            fresh = true
        (first if fresh else rest).append({"node": bones, "kinds": kinds})
    for state in ["damaged", "wrecked"]:
        r.set_state(state)
        _gather(r)
    r.free()

func _file(path: String) -> void:
    var what := load(path)      # (a picture is there as soon as it is read)
    if not what is PackedScene: return
    var n: Node = what.instantiate()
    _gather(n)
    n.free()

func _prop(id: String, variant: int) -> void:      # what lies in the road, or is towed along it
    var n := RoadProp.make(id, variant)
    _gather(n)
    n.free()

func _beside(id: String) -> void:      # what stands beside it, many of a kind at once
    _add(RunScenery.mesh(id), RunScenery.material(bool(RunScenery.models()[id].get("leaf", false)), false, 0.0), [], 7, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

func _blockade(id: String) -> void:
    _add(RunBlocks.mesh(id), RunBlocks.material(bool(RunBlocks.index()[id].leaf), Color.WHITE), [], 0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

func _car() -> void:      # another car than the title's, and then its dents, one thing at a time
    var rig := CarRig.new()
    rig.visible = false
    add_child(rig)
    rig.set_process(false)
    _gather(rig)
    var dents := _panels(rig).map(func(n): return _dent.bind(rig, n))
    for zone in rig.car.zones: if rig.car.zones[zone].get("door", false): for state in [1, 2]: dents.append(rig._dent_door.bind(rig._zone_skin(zone), zone, state))
    more = dents + [_doors.bind(rig), rig.queue_free] + more

# ---------- drawing it
func _input(ev: InputEvent) -> void:
    if ev is InputEventScreenTouch or ev is InputEventScreenDrag or ev is InputEventMouse or ev is InputEventKey: quiet = maxf(quiet, float(C.quiet))

func _process(dt: float) -> void:
    if garage and (garage.over or main.screen == "run" or (main.screen != "title" and not garage.done)):      # (it has been built for real, in this very picture or before)
        garage.queue_free()
        garage = null
    if shop and (shop.over or main.screen != "garage"):
        if shop.over: looked[shop.of] = true
        shop.queue_free()
        shop = null
    var now := Time.get_ticks_usec()
    var ms := (now - last) / 1000.0 if last > 0 else 0.0      # the picture before this one. (Before the first there was none: until Dec 29 all the time since the start counted as one)
    last = now
    if worked: _learn(ms)
    else: usual = ms if usual == 0.0 else lerpf(usual, ms, 0.3)
    _clear()
    worked = false
    if hurry_to < 0:
        hurry_to += 1
        if hurry_to == -1: return
        hurry_to = now + int(minf(float(C.logo[0]), ms / 1000.0 * float(C.logo[1])) * 1e6)      # (ms: the title's own first picture. Short when the phone has kept its shaders, long after an install)
    elif hurry_to > 0 and (now > hurry_to or first.is_empty() or not is_instance_valid(main.intro)): hurry_to = 0
    if main.screen == "title" and not is_instance_valid(main.intro) and main.current is TitleScreen and main.current.ready_ms > 0: held += ms / 1000.0      # (from when the car can be seen)
    if hurry_to == 0 and not (_may(dt) and _still()): return
    worked = true
    if not flat_done: return _flat()
    if garage and garage.step(_smooth(), int(C.at_logo) if hurry_to != 0 else many): return      # that one opens next
    if hurry_to == 0 and shop == null: _next_car()
    if shop and shop.step(_smooth()): return      # (always one kind of surface at a time)
    if hurry_to == 0 and not first.is_empty(): return _one()
    for i in range(int(C.at_logo)): if not first.is_empty(): _put(first.pop_front())
    if on_stage.is_empty() and not soon.is_empty(): return soon.pop_front().call()
    if on_stage.is_empty() and garage and garage.more(_smooth()): return      # nothing of a run is a new kind any more: then what he can bolt on in the garage, and what a hard run leaves
    if on_stage.is_empty():
        while rest.size() < many and not more.is_empty() and Time.get_ticks_usec() - now < int(float(C.read) * 1000.0): more.pop_front().call()      # (small files, a few at once)
        for i in range(many): if not rest.is_empty(): _put(rest.pop_front())
    if on_stage.is_empty() and first.is_empty() and more.is_empty() and not simple.is_empty():
        while on_stage.size() < many and not simple.is_empty(): _put_simple(simple.pop_front())
    if on_stage.is_empty() and first.is_empty() and more.is_empty():
        worked = false
        return _rest()
    _draw()

# May it do something now? Not in a run, not while the intro plays or fades, not with a finger on the screen or just after one.
func _may(dt: float) -> bool:
    if main.screen == "run" or is_instance_valid(main.intro): return false
    if car != "" and car != String(Game.car().id):      # he has changed cars: that one's parts, once it has rolled in
        car = String(Game.car().id)
        more.push_front(_car)
        quiet = maxf(quiet, float(C.new_car))
    if Input.get_mouse_button_mask() != 0: quiet = maxf(quiet, float(C.quiet))      # (a finger that rests on the glass moves nothing and still is there)
    quiet -= dt
    return quiet <= 0.0

# Does nothing on the screen move, so that nobody can tell how long a picture takes? The title as long as its car stands still for us, the garage once its camera has come to rest and no lid swings
# and nothing is bolted on, the map when it is not on its way somewhere.
func _still() -> bool:
    var s: Node = main.current
    if not is_instance_valid(s): return false
    match main.screen:
        "title": return holds()
        "garage": return s.rig.bolting.is_empty() and not s.rig.lids.values().any(func(l): return l.get("going", false)) \
                and absf(s.yaw - s.goal.yaw) + absf(s.pitch - s.goal.pitch) + absf(s.dist - s.goal.dist) + s.focus.distance_to(s.goal.focus) < float(C.still)
        "map": return s.aim.is_empty()
    return false

func _next_car() -> void:
    var g: Node = main.current
    if main.screen != "garage" or g.tab != "custom" or g.arrival != null or not CarShop.up(): return
    looked[g.rig.car.id] = true
    for id in CarShop.all():
        if looked.has(id) or not (CarRig.models.has(id) or ResourceLoader.load_threaded_get_status(Cars.of(id).model) == ResourceLoader.THREAD_LOAD_LOADED): continue
        shop = DrawGarage.new()
        shop.of = id
        add_child(shop)
        return

func _learn(ms: float) -> void:      # nobody sees how long it took, but a finger that comes now has to wait for it
    told.ms += maxf(0.0, ms - usual)
    if hurry_to <= 0: many = maxi(1, many / 2) if ms > float(C.longest) else mini(many * 2, int(C.most))

func _put(t: Dictionary) -> void:
    on_stage.append(_speck(t))
    _drawn(t)

func _news(t: Dictionary) -> int:      # the kinds of surface it has that nobody has drawn yet
    var n := 0
    for k in t.kinds: if not RunWarm.knows(k): n += 1
    return n

func _drawn(t: Dictionary) -> void:
    told.things += 1
    for k in t.kinds:
        coming.erase(k)
        RunWarm.keep(k, t.kinds[k])

# A new kind of surface, with a menu on the screen: each kind of picture gets one of its own, so that none of them comes later than it must. The main one, the shadow, the mirror's.
func _one() -> void:
    if way == 0 and _news(first[0]) > 1:      # a mesh with many surfaces: whatever has only one of them goes first
        for t in rest:
            if _news(t) != 1: continue
            rest.erase(t)
            first.push_front(t)
            break
    var t: Dictionary = first[0]
    var ways := [[GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true, false]]      # (casts a shadow, into the main picture, into the mirror's)
    if t.has("node"): ways = [[GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true, true]]      # (words and dolls: no shadow, and there is only the one of it)
    else:
        if t.casts != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: ways.append([GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, true, false])
        if not _smooth(): ways.append([t.casts, false, true])
    var w: Array = ways[mini(way, ways.size() - 1)]
    var n := _speck(t)
    if n is GeometryInstance3D: n.cast_shadow = w[0]
    on_stage.append(n)
    way += 1
    if way >= ways.size():
        way = 0
        _drawn(first.pop_front())
    _draw(w[1], w[2])

func _speck(t: Dictionary) -> Node3D:
    var n: Node3D
    if t.has("node"): n = t.node
    elif t.copies > 0:
        n = MultiMeshInstance3D.new()
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = t.copies & 2 != 0
        mm.use_custom_data = t.copies & 4 != 0
        mm.mesh = t.mesh
        mm.instance_count = 1
        mm.set_instance_transform(0, Transform3D.IDENTITY)
        if mm.use_colors: mm.set_instance_color(0, Color.WHITE)
        n.multimesh = mm
    else:
        n = MeshInstance3D.new()
        n.mesh = t.mesh
        for i in range(t.worn.size()): if t.worn[i]: n.set_surface_override_material(i, t.worn[i])
    var g: GeometryInstance3D = n if n is GeometryInstance3D else n.get_child(0)
    if not t.has("node"):
        g.material_override = t.over
        g.cast_shadow = t.casts
        g.layers = t.layers
    g.visible = true
    n.visible = true
    g.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)      # never left out for being off the picture, and always the finest version of it
    n.transform = Transform3D(Basis.from_scale(Vector3.ONE * SMALL), Vector3(0, 0, -AWAY))
    return n

# The same mesh as if it stood ever further off, so that each of its simpler versions is taken once: which one that is hangs on how wide a mistake in it would be on the picture.
func _put_simple(t: Dictionary) -> void:
    for k in range(int(C.simple)):
        var n: GeometryInstance3D = _speck(t)
        n.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
        n.lod_bias = AWAY * 1.535 / float(C.size) / SMALL / (0.0015 * pow(1.7, k))      # (Projection.get_lod_multiplier() of the lens; a mistake of 1.5 mm at first)
        on_stage.append(n)

# Is the main picture drawn with smooth edges on this phone (scripts/quality.gd)? The mirror's always is (scripts/run_cabin.gd), so where the main one is not, that is a kind of its own.
func _smooth() -> bool: return bool(Game.CFG.quality.levels[Quality.level].smooth)

func _draw(into_main := true, into_mirror := true) -> void:
    if on_stage.is_empty(): return
    if stage == null: _build()
    for n in on_stage: stage.add_child(n)
    stage.msaa_3d = Viewport.MSAA_2X if _smooth() else Viewport.MSAA_DISABLED
    if into_main: stage.render_target_update_mode = SubViewport.UPDATE_ONCE
    if into_mirror and not _smooth():
        if glass == null: glass = _picture(stage.world_3d)
        glass.render_target_update_mode = SubViewport.UPDATE_ONCE
    told.pictures += 1

func _picture(world: World3D) -> SubViewport:
    var p := SubViewport.new()
    p.size = Vector2i.ONE * int(C.size)
    p.world_3d = world
    p.msaa_3d = Viewport.MSAA_2X
    p.positional_shadow_atlas_size = 0
    p.render_target_update_mode = SubViewport.UPDATE_DISABLED
    add_child(p)
    var lens := Camera3D.new()
    lens.near = 0.08
    lens.cull_mask = 0xFFFFF
    p.add_child(lens)
    lens.current = true
    return p

func _build() -> void:
    var world := World3D.new()
    world.environment = RunScenery.new_air()
    stage = _picture(world)
    stage.add_child(RunScenery.new_sun())

func _clear() -> void:
    for n in on_stage: n.free()
    on_stage.clear()
    if flat: flat.queue_free()
    flat = null

# What the map is made of and no other page: its paper, the marker along the roads in reach, and small pieces that are kept (scripts/hud_pen.gd). Until Dec 29 it was new when it was opened.
func _flat() -> void:
    flat_done = true
    flat = SubViewport.new()
    flat.disable_3d = true
    flat.size = Vector2i.ONE * int(C.size)
    flat.render_target_update_mode = SubViewport.UPDATE_ONCE
    map_ = load("res://scripts/map_screen.gd")      # (whoever has it keeps its shaders)
    for s in [map_.RANGE, map_.PAPER, null]:
        var n := Node2D.new()
        var pen := HudPen.new()
        pen.disc(Vector2(9, 9), 9.0, Color.WHITE)
        var piece := pen.done()
        if s:
            n.material = ShaderMaterial.new()
            n.material.shader = s
            n.draw.connect(func(): n.draw_rect(Rect2(0, 0, 64, 64), Color.WHITE))
        else: n.draw.connect(func(): n.draw_mesh(piece, null))
        flat.add_child(n)
    add_child(flat)

func _rest() -> void:      # everything is through: the stage goes. (It comes back for another car)
    if stage == null: return
    for p in [stage, glass]: if p: p.queue_free()
    stage = null
    glass = null
