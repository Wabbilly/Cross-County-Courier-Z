class_name DrawGarage
extends SubViewport
# The depot's garage, drawn once for nobody while the title is up, so that it opens without a stop (P5, batch B14, Dec 28). scripts/draw_ahead.gd has it and says when.
# Why: on Billy's iPhone the longest picture of the first minutes after an install was the garage opening for the first time, 749 ms, and before it another 240 to read its files (log of
# Dec 26, 6:40 PM). Later on it takes 190. It has lamps of its own, so whatever stands in it needs a shader of its own, about 25 of them.
# How: the real room (scripts/garage_room.gd) with the car you drive as it stands, the two leads and a trailer, which is made of stuff of its own (scripts/trailer.gdshader), on a picture 64
# pixels wide. First everything is out of sight. Then, one in a picture (a few while the intro's logo stands still), comes whatever brings a kind of surface that was not there yet. After
# that all of it goes again, but for one material of each kind: with the last of a kind Godot throws its shader away.
# At last, when a run's own surfaces are through (more): what is not in sight on this car now. What he can bolt on, and what a hard run leaves, for the page about that run: cracks, holes,
# scrapes, smoke, the bay under a lost hood. Until Dec 29 that page made 27 shaders new (20 of them because of the launcher's lamp, see scripts/rocket_rig.gd).
# The files stay read until the garage has opened. Nobody keeps a list: a new lamp, wall or part in there is looked up like the rest.
# With "of" it is another car's turn, one he can look at in the shop (scripts/garage_cars.gd): that one alone in the same light, and only what is new on it. Until Dec 29 the first look at the pickup after
# an install stopped the picture for ten kinds of surface, 50 to 230 ms each on an iPhone in Low Power Mode, and that at the convertible for four.

static var kept := {}             # kind of surface -> its material, for the whole session

var of := ""                      # the car it is for, "" = the one you drive, with all that stands around it
var known: Array = []             # the kinds that were there before it, as in "parts"
var files: Array = []             # paths, then what was read
var reading := false
var room: GarageRoom
var rig: CarRig
var towed: Node3D
var todo: Array = []              # [part, the layers it is seen in], each brings a kind that was not there yet
var out: Array = []               # what is in sight for this picture
var parts: Array = []             # all that stands in there: [part, its kinds of surface, the layers it is seen in]
var turned := false               # the car has had its turn in the other paint as well
var done := false                 # the garage as it opens is through
var hidden: Array = []            # for the last part: what else is on the car, as in "parts",
var made: Array = []              # and what is made for it
var to_dent: Array = []
var picked := false
var over := false                 # that is through as well

static func paths() -> Array:
    var list := [GarageRoom.ROOM, "res://assets/garage/depot_light.png", "res://assets/garage/grime.webp", "res://assets/garage/scuff.webp",
        "res://assets/cargo/rig_color.webp", "res://assets/cargo/rig_shape.webp"] + GarageRoom.PEOPLE.values()
    for side in GarageRoom.WALLS: list.append("res://assets/garage/depot_%s.webp" % side)
    return list.filter(func(p): return ResourceLoader.exists(p))

func _ready() -> void:
    size = Vector2i.ONE * int(Game.CFG.warm.draw.size)
    own_world_3d = true
    render_target_update_mode = SubViewport.UPDATE_DISABLED
    positional_shadow_atlas_size = get_tree().root.positional_shadow_atlas_size      # (one of the lamps throws a shadow)
    for q in range(4): set_positional_shadow_atlas_quadrant_subdiv(q, get_tree().root.get_positional_shadow_atlas_quadrant_subdiv(q))
    files = paths()
    for p in files: ResourceLoader.load_threaded_request(p)      # in threads of their own

# The next thing to do, with so many parts in one picture. False = there was nothing to do in this one.
func step(smooth: bool, many := 1) -> bool:
    if done: return false
    if not reading:
        if files.any(func(p): return ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): return false
        files = files.map(func(p): return ResourceLoader.load_threaded_get(p))
        reading = true
        return true
    if room == null:
        room = GarageRoom.new()
        add_child(room)
        room.set_town(String(Game.towns[Game.state.at].name))
        return true
    if rig == null:
        rig = CarRig.new()
        rig.close_up = true
        if of == "": add_child(rig)
        else:
            rig.car = Cars.of(of)
            MyCars.as_if(of, GarageCars.things(of), func(): add_child(rig))
            for n in CarArrival.heads(rig.car): rig.add_child(n)      # and what there is to see only when it rolls in, once he has bought it
            for n in CarArrival.yard(): add_child(n)
        rig.set_process(false)
        for id in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]: if rig.part(id): rig.part(id).visible = false      # (parked: scripts/garage.gd)
        return true
    if towed == null and of == "":      # (what is on it does not matter, they are all of one kind)
        towed = RunTrailer.parked({"id": 0, "trailer": "Flatbed", "name": "Lumber"})
        towed.position.z = float(rig.car.size.ball)
        add_child(towed)
        return true
    if todo.is_empty() and out.is_empty():
        if of == "": room.place("jobs", Game.look())
        else:
            GarageFloor.under(room, rig.car)
            known = [[null, kept.duplicate()]]
        var lens := Camera3D.new()      # sees all of it
        lens.environment = room.env
        lens.fov = 80.0
        add_child(lens)
        lens.look_at_from_position(Vector3(0, 3, 13), Vector3(0, 1.5, 0))
        lens.current = true
        parts = _find(self, [])
        _order(parts, known)
        msaa_3d = Viewport.MSAA_2X if smooth else Viewport.MSAA_DISABLED
    for n in out: n.layers = 0
    out.clear()
    if todo.is_empty() and not turned:      # then the car once more, matte if it shines and shiny if it is matte: the switch is in there (note N54)
        turned = true
        CarPaint.turn(rig)
        _order(parts.filter(func(p): return rig.is_ancestor_of(p[0])).map(func(p): return [p[0], _kinds(p[0]), p[2]]), known + parts)
    if todo.is_empty():
        _through()
        return true
    for i in range(mini(many, todo.size())):
        out.append(todo[0][0])
        out[-1].layers = todo.pop_front()[1]
    render_target_update_mode = SubViewport.UPDATE_ONCE
    return true

# The last part, one thing in a picture as well: whatever else this car can show in here. False = there was nothing to do.
func more(smooth: bool) -> bool:
    if over or not done: return false
    for n in out: n.layers = 0
    out.clear()
    msaa_3d = Viewport.MSAA_2X if smooth else Viewport.MSAA_DISABLED
    if hidden.is_empty(): _hidden()
    elif not to_dent.is_empty(): _dent(to_dent.pop_front())
    elif not picked: _pick()
    elif todo.is_empty(): over = true
    else:
        out.append(todo[0][0])
        out[0].layers = todo.pop_front()[1]
        render_target_update_mode = SubViewport.UPDATE_ONCE
    return true

# Every part of the car that is out of sight now: what he can bolt on, cracks, bullet holes, what is under the hood. And what is only made for a beaten car: a scrape, smoke, pushed-in panels.
# (The crew is not in here, nobody sits in a parked car.)
func _hidden() -> void:
    CarPaint.turn(rig)      # (back in the paint he has)
    for n in rig.find_children("*", "MeshInstance3D", true, false):
        if n.mesh and n.skin == null and not n.is_visible_in_tree(): hidden.append([n, _kinds(n), n.layers])
    rig._smoke(true)
    var bolted := MeshInstance3D.new()      # a launcher or what a region sells
    bolted.mesh = RocketRig.rocket(false, 0)
    bolted.material_override = CarExtras.paint()
    rig.add_child(bolted)
    made = [_scrape(), rig.smoke, bolted]
    to_dent = DrawAhead.panels(rig, {})      # (one of each kind)

func _dent(panel: MeshInstance3D) -> void:      # one that was hit is made anew, and its corners are packed in another way then
    var n: MeshInstance3D = _copy(panel)
    n.mesh = rig._dented(panel.mesh, [])
    made.append(n)

func _pick() -> void:
    picked = true
    for n in made: hidden.append([n, _kinds(n), 1])
    _order(hidden, parts)
    for t in todo: if not made.has(t[0]) or t[0] == rig.smoke: t[0] = _copy(t[0])
    for n in made: n.layers = 0

func _scrape() -> MeshInstance3D:      # what CarWear.panel() lays over a panel that was hit
    var marked := CarWear.panel(BoxMesh.new(), [{"c": Vector3(0, 0.5, 0), "d": Vector3.DOWN, "r": 0.2, "h": 0.0}], "hood")
    var last := marked.get_surface_count() - 1
    var n := MeshInstance3D.new()
    n.mesh = ArrayMesh.new()
    n.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, marked.surface_get_arrays(last))
    n.mesh.surface_set_material(0, marked.surface_get_material(last))
    rig.add_child(n)
    return n

func _copy(of: GeometryInstance3D) -> GeometryInstance3D:      # out of sight, until its turn comes
    var n: GeometryInstance3D
    if of is CPUParticles3D:
        n = MultiMeshInstance3D.new()
        n.multimesh = MultiMesh.new()
        n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
        n.multimesh.use_colors = true
        n.multimesh.use_custom_data = true
        n.multimesh.mesh = of.mesh
        n.multimesh.instance_count = 1
        n.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
        n.multimesh.set_instance_color(0, Color.WHITE)
    else:
        n = MeshInstance3D.new()
        n.mesh = of.mesh
        for i in range(of.mesh.get_surface_count()): n.set_surface_override_material(i, of.get_surface_override_material(i))
    n.material_override = of.material_override
    n.cast_shadow = of.cast_shadow
    n.layers = 0
    rig.add_child(n)
    return n

func _find(n: Node, all: Array) -> Array:      # everything in sight as the garage opens: [part, its kinds of surface, the layers it is seen in]
    if n is Node3D and not n.visible: return all
    if n is GeometryInstance3D:
        all.append([n, _kinds(n), n.layers])
        n.layers = 0
    for c in n.get_children(): _find(c, all)
    return all

# Which of them, and in what order: always the one that brings the fewest new kinds, which is nearly always one. (The body alone has six surfaces. When its turn comes, others have shown most of them.)
func _order(all: Array, had := []) -> void:
    var seen := {}
    for p in had: seen.merge(p[1])
    while true:
        var best := []
        var fewest := 1000
        for p in all:
            var news := 0
            for k in p[1]: if not seen.has(k): news += 1
            if news == 0 or news >= fewest: continue
            fewest = news
            best = p
            if news == 1: break
        if best.is_empty(): break
        for k in best[1]: seen[k] = true
        todo.append([best[0], best[2]])
    if of == "": for p in all: if room.walls.values().has(p[0]) and not todo.any(func(t): return t[0] == p[0]): todo.append([p[0], p[2]])      # (a lamp reaches one wall and not the other, and that makes two kinds of it)

func _kinds(n: GeometryInstance3D) -> Dictionary:
    var kinds := {}
    if n is Label3D: kinds["words %d" % n.font_size] = null
    elif n is CPUParticles3D and n.mesh:
        var k := RunWarm.kind_of(n.material_override if n.material_override else n.mesh.surface_get_material(0), n.mesh, 0, 7, n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
        if k != "": kinds[k] = n.material_override if n.material_override else n.mesh.surface_get_material(0)
    elif n is MeshInstance3D and n.mesh:
        for i in range(n.mesh.get_surface_count()):
            var own: Material = n.get_surface_override_material(i)
            var m: Material = n.material_override if n.material_override else (own if own else n.mesh.surface_get_material(i))
            var k := RunWarm.kind_of(m, n.mesh, i, 0, n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
            if k != "": kinds[k + (" bent" if n.skin else "")] = m      # (whoever hangs on a skeleton is bent by the chip first)
    for k in kinds: if kinds[k]: kept[k] = kinds[k]
    return kinds

func _exit_tree() -> void:      # he was faster: what the threads have read is asked for, or Godot would hold on to it for good. (The garage itself has waited for it already)
    if not reading: for p in files: ResourceLoader.load_threaded_get(p)

func _through() -> void:
    done = true
    over = of != ""
    if towed: towed.queue_free()
