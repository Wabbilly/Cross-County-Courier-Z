class_name DrawGarage
extends SubViewport
# The depot's garage, drawn once for nobody while the title is up, so that it opens without a stop (P5, batch B14, Dec 28). scripts/draw_ahead.gd has it and says when.
# Why: on Billy's iPhone the longest picture of the first minutes after an install was the garage opening for the first time, 749 ms, and before it another 240 to read its files (log of
# Dec 26, 6:40 PM). Later on it takes 190. It has lamps of its own, so whatever stands in it needs a shader of its own, about 25 of them.
# How: the real room (scripts/garage_room.gd) with the car you drive as it stands, the two leads and a trailer, which is made of stuff of its own (scripts/trailer.gdshader), on a picture 64
# pixels wide. First everything is out of sight. Then, one in a picture (a few while the intro's logo stands still), comes whatever brings a kind of surface that was not there yet. After
# that all of it goes again, but for one material of each kind: with the last of a kind Godot throws its shader away.
# The files stay read until the garage has opened. Nobody keeps a list: a new lamp, wall or part in there is looked up like the rest.

static var kept := {}             # kind of surface -> its material, for the whole session

var files: Array = []             # paths, then what was read
var reading := false
var room: GarageRoom
var rig: CarRig
var towed: Node3D
var todo: Array = []              # [part, the layers it is seen in], each brings a kind that was not there yet
var out: Array = []               # what is in sight for this picture
var parts: Array = []             # all that stands in there: [part, its kinds of surface, the layers it is seen in]
var turned := false               # the car has had its turn in the other paint as well
var done := false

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
        add_child(rig)
        rig.set_process(false)
        for id in ["Crew_Driver", "Crew_Gunner", "Crew_Driver_Arms", "Crew_Gunner_Arms"]: if rig.part(id): rig.part(id).visible = false      # (parked: scripts/garage.gd)
        return true
    if towed == null:      # (what is on it does not matter, they are all of one kind)
        towed = RunTrailer.parked({"id": 0, "trailer": "Flatbed", "name": "Lumber"})
        towed.position.z = float(rig.car.size.ball)
        add_child(towed)
        return true
    if todo.is_empty() and out.is_empty():
        room.place("jobs", Game.look())
        var lens := Camera3D.new()      # sees all of it
        lens.environment = room.env
        lens.fov = 80.0
        add_child(lens)
        lens.look_at_from_position(Vector3(0, 3, 13), Vector3(0, 1.5, 0))
        lens.current = true
        parts = _find(self, [])
        _order(parts)
        msaa_3d = Viewport.MSAA_2X if smooth else Viewport.MSAA_DISABLED
    for n in out: n.layers = 0
    out.clear()
    if todo.is_empty() and not turned:      # then the car once more, matte if it shines and shiny if it is matte: the switch is in there (note N54)
        turned = true
        CarPaint.turn(rig)
        _order(parts.filter(func(p): return rig.is_ancestor_of(p[0])).map(func(p): return [p[0], _kinds(p[0]), p[2]]), parts)
    if todo.is_empty():
        _through()
        return true
    for i in range(mini(many, todo.size())):
        out.append(todo[0][0])
        out[-1].layers = todo.pop_front()[1]
    render_target_update_mode = SubViewport.UPDATE_ONCE
    return true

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
    for p in all: if room.walls.values().has(p[0]) and not todo.any(func(t): return t[0] == p[0]): todo.append([p[0], p[2]])      # (a lamp reaches one wall and not the other, and that makes two kinds of it)

func _kinds(n: GeometryInstance3D) -> Dictionary:
    var kinds := {}
    if n is Label3D: kinds["words %d" % n.font_size] = null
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
    for n in [room, rig, towed]: if n: n.queue_free()
