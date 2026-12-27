class_name ZombieCrowd
extends Node3D
# Draws every zombie in a run, moves their bodies and throws them about when they die. The run (scripts/run.gd) decides where each one is
# and what state it is in; this decides what that looks like. Nothing here changes the game.
# - No zombie owns a mesh. There are two bodies (small, big) at four levels of detail, so the whole crowd is at most eight draws plus
#   shadows, however many there are: a pack of a hundred (scripts/run_packs.gd) is no more draws than three. scripts/zombie.gdshader poses and colours each one.
# - Looks are rolled once per run from data/zombies.json (the colours come from the Dev Tool's People tab) and handed out at random.
# - Clips are baked; the dead go to a small pool of ragdolls (scripts/zombie_ragdoll.gd), CFG.zombies.ragdolls at once at most. When a blast takes many at once,
#   and when one is shot down far off with the pool in use, the rest play falls that were recorded from the same ragdolls: poses in the same picture, no physics.

const MAX := 128                # instances per mesh: a whole pack, with room to spare
const LOOKS := 64
const COLS := 18
const LIVE := 1000              # pose rows from here up are ragdolls
const AHEAD := CarRig.ON_CAR | CarRig.ON_NOSE | CarRig.ON_CABIN | CarRig.ON_SHOULDER | CarRig.ON_SEAT      # seen from every camera but not in the driver's mirror

static var kit := {}            # meshes, poses and the JSON, loaded once and kept

var run: Node
var C: Dictionary
var mm := []                    # [body][level] -> MultiMesh
var shade := []                 # [body] -> two MultiMeshes that only cast shadows: from the third level, and from the coarsest for when there are many
var node_of := {}               # MultiMesh -> the node that draws it
var behind := {}                # the MultiMeshes with somebody beside or behind the car this frame: only those are worth drawing in the driver's mirror as well
var mat: ShaderMaterial
var live_img: Image
var live_tex: ImageTexture
var dolls: Array[ZombieRagdoll] = []
var flung: Array = []           # bodies that play a recorded fall: {b, look, f (the fall), t, x, z (where it was let go), k (how far it goes, against the recording), turn}
var road: StaticBody3D          # the physics road: it runs backwards under the bodies, as the real one does
var hull: StaticBody3D          # the car, as boxes
var drops: MultiMesh            # blood
var drop := []
var warm := 3
var rng := RandomNumberGenerator.new()      # its own dice, so how zombies look and fall never changes how a run plays out

static func load_kit() -> Dictionary:
    if kit.is_empty():
        kit = JSON.parse_string(FileAccess.get_file_as_string("res://data/zombies.json"))
        kit.mesh = kit.bodies.map(func(b): return range(4).map(func(l): return load("res://assets/zombies/zombie_%s_%d.res" % [b.name, l])))
        kit.poses = _with_falls(load("res://assets/zombies/poses.res"))
        kit.tex = ImageTexture.create_from_image(kit.poses)
    return kit

# The recorded falls (tools/people_pipeline/bake_falls.gd) go under the moves in the one picture of all poses.
static func _with_falls(moves: Image) -> Image:
    kit.falls = []
    if not FileAccess.file_exists("res://data/zombie_falls.json"): return moves      # (only while they are being recorded)
    var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/zombie_falls.json"))
    var rows: Image = load("res://assets/zombies/falls.res")
    var all := Image.create(moves.get_width(), moves.get_height() + rows.get_height(), false, moves.get_format())
    all.blit_rect(moves, Rect2i(Vector2i.ZERO, moves.get_size()), Vector2i.ZERO)
    all.blit_rect(rows, Rect2i(Vector2i.ZERO, rows.get_size()), Vector2i(0, moves.get_height()))
    kit.fps = float(d.fps)
    for b in d.bodies:
        var by := {"blown": [], "drop": []}
        for f in b.falls: by[f.kind].append({"start": int(f.start) + moves.get_height(), "frames": int(f.frames), "path": PackedVector3Array(f.path.map(func(p): return Vector3(p[0], p[1], p[2])))})
        kit.falls.append(by)
    return all

func setup(r: Node) -> void:
    run = r
    C = Game.CFG.zombies
    rng.randomize()
    load_kit()
    mat = ShaderMaterial.new()
    mat.shader = load("res://scripts/zombie.gdshader")
    mat.set_shader_parameter("poses", kit.tex)
    mat.set_shader_parameter("lift", float(C.lift))
    mat.set_shader_parameter("bend_map", RunBend.texture())
    mat.set_shader_parameter("looks", _roll_looks())
    live_img = Image.create(33, int(C.ragdolls), false, RunBend.FORMAT)
    live_tex = ImageTexture.create_from_image(live_img)
    mat.set_shader_parameter("live", live_tex)
    for b in range(2):
        mm.append([])
        for l in range(4): mm[b].append(_multi(kit.mesh[b][l], false))
        shade.append([_multi(kit.mesh[b][2], true), _multi(kit.mesh[b][3], true)])
    _physics()
    _blood()

func _multi(mesh: Mesh, shadow: bool) -> MultiMesh:
    var m := MultiMesh.new()
    m.transform_format = MultiMesh.TRANSFORM_3D
    m.use_colors = true          # (the Compatibility renderer paints the mesh black if it has custom data and no colours)
    m.use_custom_data = true
    m.mesh = mesh
    m.instance_count = MAX
    for i in range(MAX): m.set_instance_color(i, Color.WHITE)
    m.visible_instance_count = 0
    var n := MultiMeshInstance3D.new()
    n.multimesh = m
    n.material_override = mat
    n.custom_aabb = AABB(Vector3(-60, -5, -220), Vector3(120, 20, 300))
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.visible = false
    add_child(n)
    node_of[m] = n
    return m

# ---------- looks: the same rules as zLook() in the Dev Tool's people.html
func _roll_looks() -> ImageTexture:
    var p: Dictionary = kit.palette
    var of := func(a): return Color(String(a[rng.randi() % a.size()])).srgb_to_linear()
    var img := Image.create(COLS, LOOKS, false, RunBend.FORMAT)
    for y in range(LOOKS):
        var big := y % 2 == 1      # odd rows are cut for the big body
        var skin: Color = of.call(p.skin)
        var shirt: Color = of.call(p.shirt) if rng.randf() > float(C.odds.shirtless) else skin
        var pants: Color = of.call(p.pants)
        var boot: Color = of.call(p.boot)
        var shorts: bool = rng.randf() < float(C.odds.shorts)
        var zone := {"skin": skin, "shirt": shirt, "pants": pants, "hair": of.call(p.hair), "boot": boot, "cap": of.call(p.cap), "belly": skin, "footR": boot if big else skin,
            "sleeveL": skin if rng.randf() < float(C.odds.torn_sleeve) else shirt, "sleeveR": skin if rng.randf() < float(C.odds.torn_sleeve) else shirt, "shinL": skin if shorts else pants, "shinR": skin if shorts else pants}
        for k in ["eye", "wound", "bone", "socket"]: zone[k] = Color(String(p.fixed[k])).srgb_to_linear()
        for i in range(kit.zones.size()): img.set_pixel(i, y, zone[kit.zones[i]])
        var show := 1
        var h := rng.randf()
        var kinds: Dictionary = C.odds.hair
        for k in kinds:
            h -= float(kinds[k])
            if h < 0.0:
                if k in kit.pieces: show |= 1 << kit.pieces.find(k)
                break
        var stump := 0.0
        for side in ["ForeL", "ForeR"]:
            if stump == 0.0 and rng.randf() < float(C.odds.stump):
                stump = 1.0 if side == "ForeL" else -1.0
            else: show |= 1 << kit.pieces.find(side)
        var wounds := 0
        for i in range(kit.wounds.size()):
            if rng.randf() < float(C.odds.wound): wounds |= 1 << i
        var el: Array = kit.bodies[1 if big else 0].joints[("elL" if stump > 0.0 else "elR")]
        img.set_pixel(16, y, Color(show, wounds, float(el[0]) if stump != 0.0 else 0.0, float(el[1])))
        img.set_pixel(17, y, Color(String(p.fixed.blood)).srgb_to_linear())
    return ImageTexture.create_from_image(img)

# ---------- one zombie
func add(z: Dictionary) -> void:
    z.b = 1 if z.big else 0
    z.look = (rng.randi_range(0, LOOKS / 2 - 1)) * 2 + z.b
    z.ph = rng.randf()
    z.yaw = 0.0
    z.lx = z.x
    z.lz = z.z
    z.row = 0.0
    z.row2 = 0.0
    z.mix = 0.0
    z.clip = ""
    z.from_row = 0.0
    z.fade = 0.0
    z.hit_t = 0.0
    z.hang = 0.0
    z.xf = Transform3D(Basis.IDENTITY, Vector3(z.x, 0.0, z.z))

# A round that does not kill it: it snaps back and bleeds.
func hit(z: Dictionary) -> void:
    if z.has("veh"): return
    if z.hit_t <= 0.0 or not z.big: z.hit_t = float(_clip(z, "hit").seconds) * 0.8
    splat(z.xf.origin + Vector3(0, 1.75 if z.big else 1.35, 0), 5, Vector3(0, 1.2, 0))

# It dies: the body goes over to the physics with the speed it had plus what killed it. how = ram, shot, shake or drop.
func fall(z: Dictionary, how: String, side := 0.0) -> void:
    var v: float = run.road_v()
    var big: bool = z.big
    var k := 0.75 if big else 1.0
    var vel := Vector3(0.0, 0.0, float(z.get("rel", v)))
    var spin := Vector3.ZERO
    var push := Vector3.ZERO
    var up := float(C.throw_up)
    var on := float(C.throw_on)
    match how:
        "ram":
            var s: float = side if absf(side) > 0.25 else (-0.4 if rng.randf() < 0.5 else 0.4)
            var over := not big and absf(side) < 0.7 and rng.randf() < float(C.over_roof)
            vel = Vector3(signf(s) * rng.randf_range(1.0, 2.5), rng.randf_range(8.6, 10.0) * up, rng.randf_range(12.0, 16.0) * on) if over else Vector3(signf(s) * rng.randf_range(7.0, 11.0) * k * on, rng.randf_range(3.2, 5.6) * k * up, rng.randf_range(-7.0, 1.0) * on)
            vel *= clampf(run.speed, 0.35, 1.2)
            spin = Vector3(rng.randf_range(3.0, 8.0), rng.randf_range(-5.0, 5.0), -signf(s) * rng.randf_range(1.0, 5.0)) * k
            splat(Vector3(z.x, 1.1, z.z), 16, vel * 0.6)
        "shot":
            push = Vector3(signf(z.x - run.car_x) * 2.4, 1.2, -1.0 if z.z < 0.0 else 1.0) * k
            splat(Vector3(z.x, 1.8 if big else 1.4, z.z), 12, push)
            if bodies() >= int(C.ragdolls) and run.cam.global_position.distance_to(z.xf.origin) > float(C.flung.from):      # far off and no ragdoll free: rather than have a body vanish from the road
                fling(z, "drop", atan2(-push.z, push.x), 1.0)
                return
        "shake":
            vel = Vector3(side * (rng.randf_range(4.0, 6.0) * k + maxf(0.0, run.car_vx * side)), rng.randf_range(1.2, 2.6) * k * up, rng.randf_range(3.0, 7.0) * on)
            spin = Vector3(rng.randf_range(1.0, 4.0), rng.randf_range(-3.0, 3.0), -side * 4.0)
    var doll := _doll(z.b)
    if doll == null: return
    doll.go(z.xf, kit.poses, int(z.row), vel, spin, push, z.look, rng)

# A blast took all of these: they are thrown out from its middle, the nearest to it hardest. A few that are close to the camera are real ragdolls, as far as any are
# free; the others play recorded falls. at = on the straight road, r = how far it reached.
func blown(who: Array, at: Vector3, r: float) -> void:
    if who.is_empty(): return
    var F: Dictionary = C.flung
    var eye: Vector3 = run.cam.global_position
    var by := who.map(func(z): return [eye.distance_squared_to(z.xf.origin), z])
    by.sort_custom(func(a, b): return a[0] < b[0])
    var real: int = mini(int(F.real), int(C.ragdolls) - bodies())
    var drops := maxi(2, int(F.blood) / by.size())
    for i in range(by.size()):
        var z: Dictionary = by[i][1]
        var out := Vector2(z.x - at.x, z.z - at.z)
        var hard := lerpf(float(F.hard[0]), float(F.hard[1]), clampf(out.length() / r, 0.0, 1.0)) * rng.randf_range(0.85, 1.15)
        out = Vector2.from_angle(rng.randf() * TAU) if out.length() < 0.2 else out.normalized()
        if i * drops < int(F.blood): splat(Vector3(z.x, 1.2, z.z), drops, Vector3(out.x * 4.0, 3.0, out.y * 4.0) * hard)
        if real <= 0 or by[i][0] > float(F.near) * float(F.near):
            fling(z, "blown", atan2(-out.y, out.x), hard)
            continue
        real -= 1
        var k := (0.75 if z.big else 1.0) * hard
        var spin := Vector3(out.y, 0.0, -out.x) * rng.randf_range(3.0, 9.0) + Vector3(0, rng.randf_range(-4.0, 4.0), 0)
        var doll := _doll(z.b)
        if doll: doll.go(z.xf, kit.poses, int(z.row), Vector3(out.x * rng.randf_range(6.0, 9.0) * k, rng.randf_range(6.5, 10.0) * k, out.y * rng.randf_range(6.0, 9.0) * k + run.road_v()), spin * k, Vector3.ZERO, z.look, rng)

# One body on a recorded fall. toward = the way it goes, turned round the road's up from +x; k = how far, against the recording.
func fling(z: Dictionary, kind: String, toward: float, k: float) -> void:
    if kit.falls.is_empty(): return
    if flung.size() >= MAX: flung.pop_front()
    var all: Array = kit.falls[z.b][kind]
    flung.append({"b": z.b, "look": z.look, "f": all[rng.randi() % all.size()], "t": 0.0, "x": float(z.x), "z": float(z.z), "k": k, "turn": Basis(Vector3.UP, toward)})

# One cap for every body on the road, zombies and raiders together: at the cap the one that has been there longest goes.
func make_room() -> void:
    var lying: Array = dolls.filter(func(d): return d.on) + run.raiders.dolls.filter(func(d): return d.on)
    if lying.size() < int(C.ragdolls): return
    lying.sort_custom(func(a, b): return a.age > b.age)
    lying[0].stop()

func bodies() -> int:
    return dolls.filter(func(d): return d.on).size() + run.raiders.dolls.filter(func(d): return d.on).size()

# A free ragdoll of this body, or the oldest one when all are in use.
func _doll(body: int) -> ZombieRagdoll:
    make_room()
    var mine := dolls.filter(func(d): return d.body == body)
    for d in mine:
        if not d.on: return d
    if dolls.size() < int(C.ragdolls):
        var d := ZombieRagdoll.new()
        add_child(d)
        d.build(kit.bodies[body], body, C)
        dolls.append(d)
        return d
    mine.sort_custom(func(a, b): return a.age > b.age)
    if mine.is_empty():      # every one built so far is the other size: retire one of those
        for i in range(dolls.size()):
            if not dolls[i].on or i == dolls.size() - 1:
                dolls[i].queue_free()
                dolls.remove_at(i)
                return _doll(body)
    return mine[0]

# ---------- every frame, after the run has moved everything
func tick(dt: float, v: float) -> void:
    var eye: Vector3 = run.cam.global_position
    var n := [[0, 0, 0, 0], [0, 0, 0, 0]]
    var ns := [0, 0]
    var many: int = run.zs.size() + flung.size()
    var middle := lerpf(float(C.lod[1]), float(C.many.lod), smoothstep(float(C.many.from), float(C.many.full), float(many)))      # in a big pack each gets by with less
    var dark: int = 1 if many > int(C.many.from) else 0      # and so do their shadows
    for z in run.zs:
        if z.has("veh") or z.st == "dead": continue
        _move(z, dt, v)
        var d: float = eye.distance_to(z.xf.origin)
        var l := 0 if d < float(C.lod[0]) else (1 if d < middle else (2 if d < float(C.lod[2]) else 3))
        if d < 5.0 or run.cam.is_position_in_frustum(run.bend.point(z.xf * Vector3(0, 1.0, 0))): _put(mm[z.b][l], n[z.b], l, z.xf, Color(z.row, z.row2, z.mix, z.look))
        if d < float(C.shadow_far): _put(shade[z.b][dark], ns, z.b, z.xf, Color(z.row, z.row2, z.mix, z.look))
    if not flung.is_empty(): _fall_on(dt, v, eye, middle, n, ns, dark)
    var i := 0
    for doll in dolls:
        if doll.on and doll.tick(dt, v, run.car_x):
            var from := Transform3D(Basis.IDENTITY, doll.write(live_img, i))
            var l := 0 if eye.distance_to(doll.middle()) < float(C.lod[0]) else 1
            var who := Color(LIVE + i, LIVE + i, 0.0, doll.look)
            _put(mm[doll.body][l], n[doll.body], l, from, who)
            _put(shade[doll.body][dark], ns, doll.body, from, who)
        i += 1
    if not dolls.is_empty(): live_tex.update(live_img)
    for b in range(2):
        for l in range(4):
            _show(mm[b][l], n[b][l])
            var on: int = 1 if behind.has(mm[b][l]) else AHEAD
            if node_of[mm[b][l]].layers != on: node_of[mm[b][l]].layers = on
        for k in range(2): _show(shade[b][k], ns[b] if k == dark else 0)
    behind.clear()
    road.constant_linear_velocity = Vector3(0, 0, v)
    hull.position.x = run.car_x
    hull.rotation.y = run.rig.rotation.y
    _tick_blood(dt, v)
    warm -= 1

# The recorded falls: where the hips were and the pose of that moment, between two pictures of the recording, and the road carries them off. A body lies there until it is
# out of sight, or sinks away after a while if the car stands still.
func _fall_on(dt: float, v: float, eye: Vector3, middle: float, n: Array, ns: Array, dark: int) -> void:
    var gone := false
    for q in flung:
        q.t += dt
        q.z += v * dt
        var f: Dictionary = q.f
        var at: float = q.t * float(kit.fps)
        var last: int = f.frames - 1
        var a := mini(int(at), last)
        var b := mini(a + 1, last)
        var mix := at - a if a < last else 0.0
        var p: Vector3 = f.path[a].lerp(f.path[b], mix)
        var low := maxf(0.0, q.t - float(C.flung.lies)) * 0.4
        var turn: Basis = q.turn
        var spot := Vector3(q.x, p.y - low, q.z) + turn * Vector3(p.x * q.k, 0.0, p.z * q.k)
        if spot.z > float(C.gone_behind) or low > 0.6:
            q.t = INF
            gone = true
            continue
        var xf := Transform3D(turn, spot)
        var who := Color(f.start + a, f.start + b, mix, q.look)
        var d := eye.distance_to(spot)
        var l := 1 if d < middle else (2 if d < float(C.lod[2]) else 3)
        if d < 5.0 or run.cam.is_position_in_frustum(run.bend.point(spot)): _put(mm[q.b][l], n[q.b], l, xf, who)
        if d < float(C.shadow_far): _put(shade[q.b][dark], ns, q.b, xf, who)
    if gone: flung = flung.filter(func(q): return q.t < INF)

func _show(m: MultiMesh, count: int) -> void:
    if count == 0 and warm > 0:      # the first frames draw one of everything under the road, so the shader is ready before the first zombie is
        m.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, -4.0, -12.0)))
        count = 1
    m.visible_instance_count = count
    node_of[m].visible = count > 0      # (the renderer draws an empty one all the same)

func _put(m: MultiMesh, count: Array, i: int, xf: Transform3D, data: Color) -> void:
    if count[i] >= MAX: return
    m.set_instance_transform(count[i], xf)
    m.set_instance_custom_data(count[i], data)
    count[i] += 1
    if xf.origin.z > -2.0: behind[m] = true

func _clip(z: Dictionary, name: String) -> Dictionary:
    return kit.bodies[z.b].clips[name]

# Which clip, how fast, which way it faces. Feet match the ground: how fast it really runs over the road sets the pace of its legs.
func _move(z: Dictionary, dt: float, v: float) -> void:
    var vx: float = (z.x - z.lx) / maxf(dt, 0.001)
    var rel: float = (z.z - z.lz) / maxf(dt, 0.001)
    z.lx = z.x
    z.lz = z.z
    z.rel = clampf(rel, -40.0, 60.0)
    var want := "shamble"
    var rate := 1.0
    var face: float = z.yaw
    var up := 0.0
    var lean := 0.0
    var roll := 0.0
    if z.st == "wait":
        want = "idle"
        face = float(z.get("away", 0.0)) if z.z < -float(Game.CFG.packs.notice) else 0.0      # (some of a pack have not seen the car yet)
    elif z.st == "grab" or z.st == "grabT":
        want = "hang"
        z.hang = minf(1.0, z.hang + dt * 5.0)
        face = -z.side * PI / 2.0
        var h: Dictionary = C.hang
        var loose: float = 1.0 - clampf(z.grip / float((Game.CFG.big if z.big else Game.CFG.small).grip), 0.0, 1.0)
        lean = float(h.trail) * clampf(v / 25.0, 0.25, 1.1) + 0.08 * sin(z.ph * TAU)
        roll = clampf(run.car_vx * z.side * -0.03, -0.1, 0.6) + loose * 0.35      # swerving swings it away from the car
        up = float(h.big_up if z.big else h.up)
    else:
        var ground := Vector2(clampf(vx, -8.0, 8.0), rel - v)      # over the road, not past the car
        var g := ground.length()
        var near: bool = absf(z.z) < 9.0 and absf(z.x - run.car_x) < 4.5
        if g > 0.6: face = atan2(ground.x, ground.y)
        if near and z.from != "F": face = lerp_angle(face, atan2(run.car_x - z.x, -z.z * 0.35), 0.6)
        var pace := float(C.pace.big if z.big else C.pace.small)
        if g > pace: want = "reach" if near else "run"
        elif near and z.from == "F": want = "reach"
        rate = clampf(g / pace, 0.75, 1.6) if want != "shamble" else clampf(g / (pace * 0.45), 0.6, 1.8)
    z.yaw = lerp_angle(z.yaw, face, minf(1.0, dt * 9.0))
    if z.hit_t > 0.0 and z.st == "walk":
        z.hit_t -= dt
        var ch := _clip(z, "hit")
        want = "hit"
        z.ph = clampf(1.0 - z.hit_t / float(ch.seconds), 0.0, 0.999)
        rate = 0.0
    if want != z.clip:      # a short blend from wherever the body was
        z.from_row = z.row
        z.fade = 1.0 if z.clip != "" else 0.0
        z.clip = want
    var c := _clip(z, want)
    z.ph = fposmod(z.ph + dt * rate / float(c.seconds), 1.0)
    var f: float = z.ph * float(c.frames)
    var a := int(f) % int(c.frames)
    z.row = float(int(c.start) + a)
    if z.fade > 0.0:
        z.fade = maxf(0.0, z.fade - dt / float(C.blend))
        z.row2 = z.from_row
        z.mix = z.fade
    else:
        z.row2 = float(int(c.start) + (a + 1) % int(c.frames))
        z.mix = f - floorf(f)
    var basis := Basis(Vector3.UP, z.yaw)
    if z.hang > 0.0 and want == "hang":
        var hold := Vector3(0.0, float(C.hang.hold), 0.0)      # it swings about its hands
        basis = Basis(Vector3.RIGHT, -lean * z.hang) * Basis(Vector3.BACK, -z.side * roll) * basis
        var at := Vector3(z.x, 0.0, z.z)
        if z.st == "grab":      # it swings round with the car
            at = run.rig.transform * Vector3(z.x - run.car_x, 0.0, z.z)
            basis = Basis(Vector3.UP, run.rig.rotation.y) * basis
        elif run.trailer: basis = Basis(Vector3.UP, run.trailer.rotation.y) * basis
        z.xf = Transform3D(basis, at + Vector3(0, up * z.hang, 0) + hold - basis * hold)
    else:
        z.xf = Transform3D(basis, Vector3(z.x, 0.0, z.z))

# ---------- what the ragdolls land on
func _physics() -> void:
    road = StaticBody3D.new()
    var rs := CollisionShape3D.new()
    rs.shape = WorldBoundaryShape3D.new()
    road.add_child(rs)
    road.physics_material_override = PhysicsMaterial.new()
    road.physics_material_override.friction = float(C.grip)
    road.physics_material_override.bounce = float(C.bounce)
    add_child(road)
    hull = StaticBody3D.new()
    var boxes := [[Vector3(1.9, 0.62, 5.2), Vector3(0, 0.66, 0)], [Vector3(1.5, 0.4, 2.0), Vector3(0, 1.17, 0.35)]]
    if run.trailer: boxes.append([Vector3(2.1, 1.7, 5.2), Vector3(0, 1.4, 6.6)])
    for b in boxes:
        var s := CollisionShape3D.new()
        var box := BoxShape3D.new()
        box.size = b[0]
        s.shape = box
        s.position = b[1]
        hull.add_child(s)
    hull.physics_material_override = PhysicsMaterial.new()
    hull.physics_material_override.friction = 0.05
    add_child(hull)

# ---------- blood: one draw for every drop in the air
func _blood() -> void:
    drops = MultiMesh.new()
    drops.transform_format = MultiMesh.TRANSFORM_3D
    var b := BoxMesh.new()
    b.size = Vector3(0.032, 0.032, 0.032)
    drops.mesh = b
    drops.instance_count = int(C.blood)
    drops.visible_instance_count = 0
    var n := MultiMeshInstance3D.new()
    n.multimesh = drops
    n.material_override = RunBend.paint(Color(String(kit.palette.fixed.blood)).darkened(0.35))
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.custom_aabb = AABB(Vector3(-60, -5, -220), Vector3(120, 20, 300))
    add_child(n)
    node_of[drops] = n

func splat(at: Vector3, count: int, vel: Vector3) -> void:
    for i in range(count):
        if drop.size() >= int(C.blood): drop.pop_front()
        drop.append([at, vel * rng.randf_range(0.5, 1.0) + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(0.0, 2.6), rng.randf_range(-1.6, 1.6)), rng.randf_range(0.5, 1.5)])

func _tick_blood(dt: float, v: float) -> void:
    for d in drop:
        d[1].y -= 9.8 * dt
        if d[0].y <= 0.03: d[1] = Vector3(0, 0, v)      # on the road it goes where the road goes
        else: d[1].z = move_toward(d[1].z, v, 30.0 * dt)
        d[0] += d[1] * dt
        d[0].y = maxf(0.02, d[0].y)
    drop = drop.filter(func(d): return d[0].z < 18.0)
    for i in range(drop.size()):
        var flat: bool = drop[i][0].y <= 0.03
        drops.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(2.4, 0.15, 2.4) * drop[i][2] if flat else Vector3.ONE * drop[i][2]), drop[i][0]))
    _show(drops, drop.size())
