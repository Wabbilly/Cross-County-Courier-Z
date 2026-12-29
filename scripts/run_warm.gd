class_name RunWarm
extends Node
# Gets everything a run can show ready while the first run of a session loads, so nothing has to be prepared the moment it is first seen.
# Why: a phone's graphics chip compiles each kind of material the first time it is drawn. On Billy's iPhone 16 Pro Max (Dec 19) the first shot,
# the first smoke, the first bike each stopped the picture for 0.1 to 0.4 seconds; driving itself ran at 60.
# How: it looks through the run and through one of every raider, takes one of each kind of surface (material, vertex layout, single or many at once),
# draws all of them for a few frames as specks in front of the camera behind a cover, and then keeps one of each material for good: Godot throws
# a shader away when its last material goes, and would compile it again at the next puff of smoke.
# Numbers: CFG.warm. On later runs only kinds not seen before are drawn.
# Since Dec 28 the title's drive draws nothing here any more: scripts/draw_ahead.gd has it all drawn on a stage of its own, in a run's own light. This one still sees to what is missing
# when a run starts.

static var kept := {}           # kind of surface -> its material, for the whole session
static var kinds := {}          # the kinds of material among them
static var switches: Array = []      # the on and off settings of a standard material
static var letters := {}        # kind of words in the road -> the letters painted so far
static var models: Array = []   # the raiders' files stay loaded
static var cars := {}           # the cars whose doors' dents are worked out
static var driven := false      # a run was driven in this session
static var told := {"kinds": 0, "ms": 0}      # tests and the phone test's log

var run: Node
var stage: Node3D
var cover: CanvasLayer
var left := 0
var since := 0                # when it was through with this run's own things, ms
var dash := false              # the dash is drawn under the cover too: on the on-ramp nobody sees it at first (scripts/run_ramp_drive.gd)
var listing: Array = []        # tests: only write down what is missing, draw nothing
var dry := false
var names := {}                 # material -> its kind, while looking

static func start(r: Node) -> void:
    var w := RunWarm.new()
    w.run = r
    r.add_child(w)

# Tests: the kinds of surface in this run that were not got ready, with the node that has them.
static func missing(r: Node) -> Array:
    var w := RunWarm.new()
    w.run = r
    w.dry = true
    w._look(r)
    var out := w.listing
    w.free()
    return out

# The same a few nodes at a time, so that looking does not cost a frame of its own (the test ride). todo is the list to work off: start it with [run].
static func missing_in(r: Node, todo: Array, most: int) -> Array:
    var w := RunWarm.new()
    w.run = r
    w.dry = true
    for i in range(most):
        if todo.is_empty(): break
        var n = todo.pop_back()
        if not is_instance_valid(n) or n is RunWarm: continue
        w._surfaces(n)
        todo.append_array(n.get_children())
    var out := w.listing
    w.free()
    return out

func _ready() -> void:
    var t0 := Time.get_ticks_msec()
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 1000
    stage = Node3D.new()
    add_child(stage)
    _later()
    var fresh := models.is_empty()      # (the first run)
    if fresh:      # the phone's buzzer also takes a moment to wake, so not at the first hit: milliseconds and strength, too little to feel
        Buzz.go(int(Game.CFG.warm.buzz[0]), float(Game.CFG.warm.buzz[1]))
        for path in paths(): models.append(load(path))      # (as a rule already read: scripts/read_ahead.gd)
    if run.get("rig") and not cars.has(run.rig.car.id):      # (the first run in this car)
        cars[run.rig.car.id] = true
        run.rig.ready_doors()      # (the "car-touchups" chat, note N48: the doors' dents)
    if not DrawAhead.takes(self, run, fresh):
        var ahead: bool = not driven and DrawAhead.at_work and bool(Game.CFG.warm.draw.on)      # (the first one that is driven, and it was all looked up while the title was up)
        if not ahead: _look(run)
        if fresh:
            var away := others()
            for m in models: if m is PackedScene: away.add_child(m.instantiate())
            _look(away)
            away.free()
        if ahead:      # what was made for this run alone, the dash, and the driver's mirror once
            dash = true
            for n in DrawAhead.own(run): stage.add_child(n)
            if run.cams.cabin.eye_in: run.cams.cabin.eye_in.render_target_update_mode = SubViewport.UPDATE_ONCE
        driven = true
    told.kinds = kept.size()
    told.ms = Time.get_ticks_msec() - t0
    if stage.get_child_count() == 0: return queue_free()
    left = int(Game.CFG.warm.frames)
    cover = CanvasLayer.new()
    cover.layer = 100
    var dark := ColorRect.new()
    dark.color = Color(Game.CFG.warm.cover)
    dark.set_anchors_preset(Control.PRESET_FULL_RECT)
    cover.add_child(dark)
    add_child(cover)

func _process(_dt: float) -> void:
    if run.cam: stage.global_transform = run.cam.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, 0, -4.0))
    left -= 1
    if left <= 0 and not (dash and _more()): return queue_free()
    if dash: run.hud_ctl.modulate.a = 1.0      # (whoever hides it does so again in every frame)

# He was faster than scripts/draw_ahead.gd: a few more of its things in every picture, for a moment longer behind the cover (CFG.warm.draw.at_run).
func _more() -> bool:
    if since == 0: since = Time.get_ticks_msec()
    if Time.get_ticks_msec() - since > float(Game.CFG.warm.draw.at_run[0]) * 1000.0: return false
    for n in stage.get_children(): n.queue_free()
    var few := DrawAhead.next_few(int(Game.CFG.warm.draw.at_run[1]))
    for n in few: stage.add_child(n)
    return not few.is_empty()

# What a run makes for itself the first time something happens. Made now instead, on every run, so it is there when it is needed.
# The blood on the windscreen (P2, Dec 22): only made when something was run over while the Driver camera was on and the glass was whole, so a test
# ride met it once and then not again.
func _later() -> void:
    var cabin: RunCabin = run.cams.cabin
    if cabin.mirror and cabin.blood == null:
        cabin._blood()
        cabin.blood.visible = false
    for r in run.ramps.list:      # the blockades of this trip's closed exits: read now, not when one comes into view
        var shut := RunBlocks.mark(r)
        if shut.has("kind"): RunBlocks.mesh(shut.kind)
    Sfx.get_all()

# The files of everyone and everything that only comes into a run later.
static func paths() -> Array:
    var out := []
    for kind in EnemyRig.rig_data():
        if typeof(EnemyRig.rig_data()[kind]) == TYPE_DICTIONARY and EnemyRig.rig_data()[kind].has("file"): out.append("res://assets/enemies/%s" % String(EnemyRig.rig_data()[kind].file))
    return (out + Game.CFG.warm.files).filter(func(p): return ResourceLoader.exists(p))

# What is not in the run yet: the effects and other things that are made when something happens. Whoever asks frees it.
func others() -> Node3D:
    var away := Node3D.new()      # (never in the tree: nothing on it starts to live)
    Fx.smoke(away, Vector3.ZERO)
    Fx.fire(away, Vector3.ZERO)
    Fx.scrape(away)
    for glow in [false, true]: run._box(away, Vector3.ONE, Vector3.ZERO, Color.WHITE, glow)
    for id in Game.CFG.warm.props: away.add_child(RoadProp.make(id))
    var words := ""      # over what lies on the road: a font's letters are painted one by one the first time they are asked for
    for kind in RunPickups.LOOK: words += String(RunPickups.LOOK[kind].label)
    away.add_child(RunPickups.word(words))
    var bare := SurfaceTool.new()      # a shape that has nothing but corners, like the ring where a mine will lie
    bare.begin(Mesh.PRIMITIVE_TRIANGLES)
    for q in [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK]: bare.add_vertex(q)
    var lit := StandardMaterial3D.new()      # the red patches under what lies on the road
    lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    var shape := RunShapes.build([["box", [0, 0, 0], [1, 1, 1], "ffffff"]])
    var flare: StandardMaterial3D = lit.duplicate()      # a gun's light on the road
    flare.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    var leaves: String = RunScenery.models().keys().filter(func(id): return bool(RunScenery.models()[id].get("leaf", false)))[0]
    var post := SurfaceTool.new()      # one of the posts whose lamps show the way off
    post.begin(Mesh.PRIMITIVE_TRIANGLES)
    RunBlocks._bar(post, Vector3.ZERO, Vector3.UP, 0.1, Color.WHITE)
    for pair in [[RunBend.strip(1.0, 8.0), RunBend.paint(Color(1, 0, 0, 0.5), true, true), true], [RunBend.strip(1.0, 8.0), RunBend.paint(Color.RED)], [RunBend.strip(1.0, 8.0), RunBend.paint(Color.RED, false, true)],
            [shape, RunBend.paint(Color.RED)], [shape, RunBend.paint(Color.RED, false, true)], [post.commit(), RunBlocks.lamp_material()], [run.ramps.bit(), RunRamps.paint()],      # the depot at the end, the lamps before it and the way off to it
            [RunScenery.mesh(leaves), RunScenery.material(true, false, 0.0)], [RunScenery.mesh("towers"), RunScenery.material(false, false, 0.0, 45.0, 0, 0.0, 0.0, false, true)], [RunBlocks.mesh(RunBlocks.index().keys()[0]), RunBlocks.material(false, Color.WHITE)], [RunBlocks.mesh(RunBlocks.index().keys()[0]), RunBlocks.material(true, Color.WHITE)],
            [shape, CarWear.scuff()], [shape, CarWear.dirty(run.rig.mats[CarRig.PAINT_MATS.filter(func(id): return run.rig.mats.has(id))[0]])],      # the scrapes and the dirt on the car on the screen after a run (note N46)
            [shape, RunSigns.thin()], [shape, RunExits.glow()], [shape, RunShapes.material()], [QuadMesh.new(), lit], [PlaneMesh.new(), flare], [bare.commit(), lit]] + CarPaint.close_by(run.rig).map(func(m): return [shape, m]):      # (and its paint there)
        var n := MeshInstance3D.new()
        n.mesh = pair[0]
        n.material_override = pair[1]
        if pair.size() < 3: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        away.add_child(n)
    return away

func _look(n: Node) -> void:
    if n is RunWarm: return
    _surfaces(n)
    for c in n.get_children(): _look(c)

func _surfaces(n: Node) -> void:
    if n is MeshInstance3D and n.mesh:
        for i in range(n.mesh.get_surface_count()):
            var m: Material = n.material_override if n.material_override else n.get_surface_override_material(i)
            _add(m if m else n.mesh.surface_get_material(i), n.mesh, i, n, 0)
    elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
        for i in range(n.multimesh.mesh.get_surface_count()):
            _add(n.material_override if n.material_override else n.multimesh.mesh.surface_get_material(i), n.multimesh.mesh, i, n, 1 + int(n.multimesh.use_colors) * 2 + int(n.multimesh.use_custom_data) * 4)
    elif n is CPUParticles3D and n.mesh:
        _add(n.material_override if n.material_override else n.mesh.surface_get_material(0), n.mesh, 0, n, 7)
    elif n is Label3D: _letters(n)

# Two materials with the same switches share one shader, whatever their colours and pictures.
static func _kind(m: Material) -> String:
    if m is ShaderMaterial: return str(m.shader.get_rid().get_id()) if m.shader else ""
    if not m is BaseMaterial3D: return ""
    if switches.is_empty():
        for q in m.get_property_list():
            if q.type in [TYPE_BOOL, TYPE_INT] and q.usage & PROPERTY_USAGE_STORAGE and q.name != "render_priority": switches.append(q.name)
    var bits := []
    for q in switches: bits.append(int(m.get(q)))
    return m.get_class() + str(bits)

# For scripts/draw_ahead.gd: the kind of one surface of a mesh with this material on it ("" = none), one or many of it at once; whether it was drawn; and that it is now.
static func kind_of(m: Material, mesh: Mesh, surface: int, many: int, casts: bool) -> String:
    var kind := _kind(m) if m else ""
    return "" if kind == "" else "%s %d %d %s" % [kind, mesh.surface_get_format(surface) if mesh is ArrayMesh else -1, many, casts]
static func knows(key: String) -> bool: return kept.has(key) or (key.ends_with("false") and kept.has(key.trim_suffix("false") + "true"))      # (what casts a shadow has been drawn both ways)
static func keep(key: String, m: Material) -> void:
    if m: kept[key] = m
    kinds[key.rsplit(" ", true, 3)[0] if m else key] = true

# The letters of words that stand in the 3D picture, all made at once. Left alone, Godot makes one when it comes to it and sends the whole page to the graphics chip again, up to 2 MB for each.
static func spell(l: Label3D, text := "") -> void:
    var f: Font = l.font if l.font else ThemeDB.fallback_font
    if not f is FontFile or f.multichannel_signed_distance_field: return
    if text == "": text = l.text
    for i in range(text.length()):
        f.render_range(0, Vector2i(l.font_size, 0), text.unicode_at(i), text.unicode_at(i))
        if l.outline_size > 0: f.render_range(0, Vector2i(l.font_size, l.outline_size), text.unicode_at(i), text.unicode_at(i))

# Words that stand in the road: their own kind of surface, and a picture of every letter in that size. Returns the kind if something in them is new, "" if not.
static func letters_of(l: Label3D, note: bool) -> String:
    var kind := "Label3D %d %d %d %d %s" % [l.font_size, l.outline_size, l.billboard, l.alpha_cut, l.font.resource_path if l.font else ""]
    var have: Dictionary = letters.get(kind, {})
    var new := false
    for c in l.text:
        if have.has(c) or c == " ": continue
        new = true
        if note: have[c] = true
    if new and note:
        letters[kind] = have
        spell(l)
    return kind if new else ""

func _letters(l: Label3D) -> void:
    var kind := letters_of(l, not dry)
    if kind == "": return
    if dry:
        listing.append(["%s: %s" % [kind, l.text], str(run.get_path_to(l)) if l.is_inside_tree() else String(l.name)])
        return
    kinds[kind] = true
    var speck: Label3D = l.duplicate()
    speck.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
    stage.add_child(speck)

func _add(m: Material, mesh: Mesh, surface: int, from: GeometryInstance3D, many: int) -> void:
    if m == null: return
    var id := m.get_instance_id()
    if not names.has(id): names[id] = _kind(m)
    if names[id] == "": return
    var form: int = mesh.surface_get_format(surface) if mesh is ArrayMesh else -1
    var casts := from.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var key := "%s %d %d %s" % [names[id], form, many, casts]
    if knows(key): return
    if dry:      # (a known material on a new vertex layout is cheap; a new kind of material is what stops the picture)
        if not kinds.has(names[id]): listing.append([names[id], str(run.get_path_to(from)) if from.is_inside_tree() else String(from.name)])
        return
    kept[key] = m
    kinds[names[id]] = true
    var speck: GeometryInstance3D
    if many > 0:
        speck = MultiMeshInstance3D.new()
        var mm := MultiMesh.new()
        mm.transform_format = MultiMesh.TRANSFORM_3D
        mm.use_colors = many & 2 != 0
        mm.use_custom_data = many & 4 != 0
        mm.mesh = mesh
        mm.instance_count = 1
        mm.set_instance_transform(0, Transform3D.IDENTITY)
        speck.multimesh = mm
    else:
        speck = MeshInstance3D.new()
        speck.mesh = mesh
        if from is MeshInstance3D and from.skin: speck.skin = from.skin
    speck.material_override = m
    speck.cast_shadow = from.cast_shadow
    speck.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)      # never left out for being off the screen
    speck.ignore_occlusion_culling = true
    stage.add_child(speck)
