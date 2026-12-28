class_name RunRockets
extends Node3D
# The rockets of a run (note N57). One tap throws everything the launcher holds (one tube or two, small or large) straight down the lane. It goes off at the first thing in
# its way: a wreck, a roadblock, fuel, a raider, or a little inside the first zombies, or else at the end of its reach. Everything in the blast goes with it.
# It works from both seats and only you ever fire it: your crew never does. It never hurts your own car, crew or load. In a street race it stays in its tubes.
#
# Who does what: this file fires, flies, and decides what is hit. scripts/run_blast.gd is what it looks like when it goes off, scripts/zombie_crowd.gd (blown) how the dead
# fly, scripts/run_hazards.gd (met, blast) what happens to wrecks, roadblocks and fuel, scripts/rocket_rig.gd the launcher on the car and the rocket itself,
# scripts/run_hud.gd the button. What can be bought: CFG.slots.rocket, .warhead, .rack. The rest of the numbers: CFG.rockets (scripts/rockets_cfg.gd).
# Everything is counted on the straight road of the rules (x across, -z ahead) and nothing is made while the run is on: rockets, flames and the ring are used over and over.

var run: Node
var C: Dictionary = Game.CFG.rockets
var load_t := 0.0          # seconds until it can fire again
var out_t := 0.0           # so long the launcher still kicks
var flights: Array = []    # {hold, body, flames, x, from, to, mid (between the pair), y, y0, z, t, trail, volley, set (it goes off there: a zombie was met)}
var trails: Array = []     # the smoke of each: {tube (from the car's middle), y, pts: [[place, age]], tip, on, t, big, gone}
var fires: Array = []      # burning ground: {x, z, r, t}
var aimed := {}            # what a shot would hit now: {x, z, n (how much is round it), what}; empty = nothing worth it
var look_t := 0.0
var pool: Array = []       # rockets that are not flying
var ribbon: MultiMeshInstance3D
var ring: MeshInstance3D
var rings: Array = []
var smoke: ShaderMaterial
var rng := RandomNumberGenerator.new()      # its own dice: how a flame flickers never changes how a run plays out
var log := {"fired": 0, "blasts": 0, "killed": 0, "big": 0, "wrecks": 0, "dealt": 0.0}      # this run (tests, the playtest tools, the phone test's log)

func setup(r: Node) -> void:
    run = r
    if has(): _make()

# ---------- what the button wants to know
func has() -> bool: return Game.fitted("rocket") > 0
func shots() -> int: return Game.rockets_left()
func locked() -> bool: return run.race.state in ["countdown", "racing"] or run.ramp_drive.doing != ""
func ready_() -> bool: return has() and shots() > 0 and load_t <= 0.0 and run.over == "" and not locked()
func reload_share() -> float: return clampf(load_t / float(Game.part("rocket").reload), 0.0, 1.0)      # what is left of it
func hot() -> bool: return not aimed.is_empty() and ready_()      # something worth a shot is ahead

# ---------- made once, for whoever has a launcher
func _make() -> void:
    if ribbon: return
    smoke = ShaderMaterial.new()
    smoke.shader = load("res://scripts/trail.gdshader")
    smoke.set_shader_parameter("billow", load("res://assets/fx/billow.png"))
    ribbon = MultiMeshInstance3D.new()
    ribbon.multimesh = MultiMesh.new()
    ribbon.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    ribbon.multimesh.use_custom_data = true
    var q := QuadMesh.new()
    q.size = Vector2.ONE
    q.material = smoke
    ribbon.multimesh.mesh = q
    ribbon.multimesh.instance_count = int(C.trail.most)
    ribbon.multimesh.visible_instance_count = 0
    ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ribbon.custom_aabb = AABB(Vector3(-60, -10, -200), Vector3(120, 60, 260))
    ribbon.visible = false
    add_child(ribbon)
    for inner in [0.945, 0.9, 0.84]:      # the further off, the thicker the line, so it stays as thick on the screen
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(48):
            if i % 4 == 3: continue
            var a := TAU * i / 48.0
            var b := TAU * (i + 1) / 48.0
            var p := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
            for c in [[p[0], inner], [p[0], 1.0], [p[1], 1.0], [p[0], inner], [p[1], 1.0], [p[1], inner]]: st.add_vertex(c[0] * c[1])
        rings.append(st.commit())
    ring = MeshInstance3D.new()
    ring.mesh = rings[0]
    var paint := StandardMaterial3D.new()
    paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    paint.cull_mode = BaseMaterial3D.CULL_DISABLED
    paint.no_depth_test = true      # over the wrecks: it says where the shot lands
    paint.render_priority = 5
    paint.albedo_color = Color("ffd23c")
    ring.material_override = paint
    ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    ring.visible = false
    add_child(ring)
    run.bend.hold(ring)
    for i in range(2): pool.append(_rocket())

func _rocket() -> Dictionary:
    var hold := Node3D.new()
    var body := MeshInstance3D.new()
    body.mesh = RocketRig.rocket(bool(Game.part("rocket").big), Game.fitted("warhead"))
    body.material_override = CarExtras.paint()
    body.rotation.y = PI / 2.0
    hold.add_child(body)
    var flames := []      # the fire behind it: two soft lights that go with it, so it is as bright at 30 as at 120 frames a second
    for f in [[1.0, Color(1.0, 0.5, 0.12, 0.9)], [0.52, Color(1.0, 0.92, 0.7, 1.0)]]:
        var n := MeshInstance3D.new()
        var s := QuadMesh.new()
        s.size = Vector2.ONE * float(f[0])
        n.mesh = s
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
        m.billboard_keep_scale = true
        m.disable_fog = true
        m.albedo_texture = Fx.puff_material().albedo_texture
        m.albedo_color = f[1]
        n.material_override = m
        n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        n.position.z = 0.6
        hold.add_child(n)
        flames.append(n)
    hold.visible = false
    add_child(hold)
    run.bend.hold(hold)
    return {"hold": hold, "body": body, "flames": flames}

# ---------- what a shot would meet
func _half() -> float: return float(Game.part("rocket").apart) * 0.5      # how far either side of the middle the two of a pair fly, once they have spread

# What stands between the two of a pair is in their way as much as what is in front of either: a lone raider dead ahead is never missed on both sides.
func _look() -> void:
    aimed = {}
    var first := -float(C.reach)
    var what := ""
    var half := _half()
    for off in ([0.0] if half == 0.0 else [-half, 0.0, half]):
        var x: float = run.car_x + off
        var hit: Dictionary = run.hazards.met(Vector3(x, 0.7, -float(C.arm)), Vector3(x, 0.7, first), float(C.thick))
        if not hit.is_empty() and (what == "" or hit.at.z > first):
            first = hit.at.z
            what = "wreck"
    for z in run.zs:
        if not _solid(z) or z.z > -float(C.arm) or z.z <= first or absf(z.x - run.car_x) >= half + float(z.r) + 0.9: continue
        first = z.z
        what = "raider" if z.has("veh") else "zombie"
    if what == "": return
    var r := Game.blast()
    if what == "zombie": first -= r * float(C.into)
    var n := 0
    var wide: float = r + half
    for z in run.zs:
        if _solid(z) and absf(z.z - first) < r and absf(z.x - run.car_x) < wide: n += 5 if z.has("veh") else (3 if z.big else 1)
    if what == "zombie" and n < int(C.worth): return
    aimed = {"x": run.car_x, "z": first, "n": n, "what": what}

# Somebody or something in run.zs that a rocket can run into. (Not who hangs on the car, not the men on a raider: their vehicle stands for them. Fuel: run.hazards.met.)
func _solid(z: Dictionary) -> bool: return not (z.st in ["dead", "grab", "grabT"] or z.has("drums") or z.get("who") != null)

# ---------- firing
func fire() -> bool:
    if run.over != "" or run.ramp_drive.doing != "": return false
    if not has():      # the empty socket explains itself
        Sfx.play("error", 0.0, 0.3)
        run._say("NO ROCKETS FITTED", 1.4)
        run.hud.hints.tell("launcher")
        return false
    if locked():
        Sfx.play("error", 0.0, 0.3)
        run._say("NO ROCKETS IN A RACE", 1.4)
        return false
    if shots() <= 0:
        Sfx.play("error", 0.0, 0.3)
        run._say("NO ROCKETS LEFT", 1.4)
        return false
    if load_t > 0.0:
        Sfx.play("empty", 0.05, 0.25)
        return false
    _make()
    var p: Dictionary = Game.part("rocket")
    Game.state.rockets = shots() - 1
    load_t = float(p.reload)
    out_t = 0.9
    log.fired += 1
    var rig: RocketRig = run.rig.get_meta("rockets") if run.rig.has_meta("rockets") else null
    if rig: rig.out = true
    var volley := {"left": int(p.tubes)}
    var at: Array = RocketRig.mouths(Game.car(), Game.look())      # where each tube ends: how far aside, how high, how far ahead
    for i in range(int(p.tubes)):
        var m: Vector3 = at[i]
        var f: Dictionary = pool.pop_back() if not pool.is_empty() else _rocket()
        f.body.mesh = RocketRig.rocket(bool(p.big), Game.fitted("warhead"))
        f.body.scale = Vector3.ONE
        f.hold.position = Vector3(run.car_x + m.x, m.y, m.z)
        f.hold.visible = true
        var tr := {"tube": m.x, "y": m.y, "z": m.z, "pts": [], "tip": f.hold.position, "gone": 0.0, "on": true, "t": 0.0, "big": bool(p.big)}
        trails.append(tr)
        f.merge({"x": run.car_x + m.x, "from": run.car_x + m.x, "to": run.car_x + (i * 2 - 1) * _half(), "mid": run.car_x, "y0": m.y, "y": m.y, "z": m.z, "t": 0.0, "trail": tr, "volley": volley}, true)
        f.erase("set")
        flights.append(f)
        # the tube spits: a flash, and smoke that stays in front of the bumper
        var out: Vector3 = run.bend.point(Vector3(run.car_x + m.x, m.y, m.z - 0.25))
        run.shots.puff(out, Vector3(0, 0, -6), 0.6 if p.big else 0.42, 3.4, 0.09, Color(1.0, 0.75, 0.4, 0.9), false, true)
        for k in range(3): run.shots.puff(out, Vector3(m.x * 6.0 + rng.randf_range(-0.6, 0.6), rng.randf_range(0.1, 0.7), rng.randf_range(-7.0, -3.0)), 0.3, 1.9, rng.randf_range(0.22, 0.34), Color(0.82, 0.8, 0.76, 0.5), false)
    run.feel.shake(float(Game.CFG.feel.knock.rocket_big if p.big else Game.CFG.feel.knock.rocket))      # (and a buzz in the hand: scripts/car_feel.gd)
    Sfx.play("rocket_launch", 0.05, 0.0, 0.86 if p.big else 1.0)
    return true

# ---------- every frame, after everything it may hit has moved
func tick(dt: float, v: float) -> void:
    if load_t > 0.0:
        var was := load_t
        var deep: float = 0.85 if Game.part("rocket").big else 1.0
        load_t = maxf(0.0, load_t - dt)
        if was > 0.5 and load_t <= 0.5 and shots() > 0 and run.over == "": Sfx.play("rocket_load", 0.04, 0.0, deep)      # the next one goes in, and is in when the button lights
    if out_t > 0.0:
        out_t -= dt
        if out_t <= 0.0 and run.rig.has_meta("rockets"): run.rig.get_meta("rockets").out = false
    if ribbon == null:
        if not has(): return      # (no launcher on this car)
        _make()
    look_t -= dt
    if look_t <= 0.0:
        look_t = 0.05
        if has() and run.over == "": _look()
        else: aimed = {}
    elif not aimed.is_empty():      # between two looks it only moves along
        aimed.x = run.car_x
        aimed.z += v * dt
    ring.visible = hot() and run.mode == "drive"
    if ring.visible:
        var r := Game.blast()
        ring.mesh = rings[0 if aimed.z > -26.0 else (1 if aimed.z > -44.0 else 2)]
        ring.position = Vector3(aimed.x, 0.07, aimed.z)
        ring.scale = Vector3(r + float(Game.part("rocket").apart) * 0.5, 1, r)
    _drift(dt, v)
    for f in flights: _fly(f, dt, v)
    flights = flights.filter(func(f): return f.hold.visible)
    for g in fires:
        g.t -= dt
        g.z += v * dt
        if rng.randf() < dt * 26.0:
            var spot := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(g.r)
            if g.z + spot.y < -5.0: run.blast.flame(Vector3(g.x + spot.x, 0.0, g.z + spot.y))
        for z in run.zs.duplicate():
            if z.st in ["walk", "wait"] and not z.has("veh") and Vector2(z.x - g.x, z.z - g.z).length() < g.r: run._damage(z, float(C.burn_dps) * dt)
    fires = fires.filter(func(g): return g.t > 0.0 and g.z < 12.0)
    _trails()

func _fly(f: Dictionary, dt: float, v: float) -> void:
    f.t += dt
    var was := Vector3(f.x, f.y, f.z)
    f.z -= (float(C.speed) * minf(1.0, 0.45 + f.t * 2.2) - v) * dt
    f.x = lerpf(f.from, f.to, smoothstep(0.0, 1.0, minf(1.0, f.t / float(C.spread))))      # side by side out of the tubes, then apart
    f.y = f.y0 + 0.5 * minf(1.0, f.t * 2.4)
    if f.has("set"): f.set += v * dt      # (what it met comes on meanwhile)
    f.hold.position = Vector3(f.x, f.y, f.z)
    var grown := smoothstep(0.0, float(C.size[2]), f.t)
    f.body.scale = Vector3.ONE * lerpf(float(C.size[0]), float(C.size[1]), grown)
    for n in f.flames: n.scale = Vector3.ONE * lerpf(0.5, 1.2, grown) * (1.35 if f.trail.big else 1.0) * rng.randf_range(0.88, 1.1)      # (it flickers)
    var tr: Dictionary = f.trail
    tr.tip = Vector3(f.x, f.y, f.z + 0.5)
    if tr.tip.z < (tr.pts[-1][0].z if not tr.pts.is_empty() else tr.z) - float(C.trail.step): tr.pts.append([tr.tip, 0.0])
    var end := _meets(f, was)
    if end < INF: _go_off(f, end)
    elif f.z < -float(C.reach): _go_off(f, f.z)

# Where between two frames it goes off, or INF. At a wreck or a raider it goes off there; at a zombie it goes on a little way first and so does its mate; the two of a
# pair always go off together.
func _meets(f: Dictionary, was: Vector3) -> float:
    var a := minf(was.z, -float(C.live))
    if f.z >= a: return INF
    var best := INF
    var half := absf(f.x - f.mid) if int(Game.part("rocket").tubes) > 1 else 0.0
    for x in ([f.x] if half < float(C.thick) else [f.x, f.mid]):
        var hit: Dictionary = run.hazards.met(Vector3(x, was.y, a), Vector3(x, f.y, f.z), float(C.thick))
        if not hit.is_empty(): best = hit.at.z if best == INF else maxf(best, hit.at.z)
    for z in run.zs:
        if not _solid(z) or z.z < f.z - 0.5 or z.z > a + 1.0 or absf(z.x - (f.mid if half > 0.0 else f.x)) >= half + float(z.r) + 0.9: continue
        if z.has("veh"): best = z.z if best == INF else maxf(best, z.z)
        elif not f.has("set"):
            for o in flights: if absf(o.z - f.z) < 6.0 and not o.has("set"): o["set"] = z.z - Game.blast() * float(C.into)
    if f.has("set") and f.z <= f.set: best = f.set if best == INF else maxf(best, f.set)
    if best < INF:
        for o in flights: if o != f and absf(o.z - f.z) < 6.0: o["set"] = maxf(best, o.set) if o.has("set") else best
    return best

# ---------- it goes off
func _go_off(f: Dictionary, at_z: float) -> void:
    f.trail.pts.append([f.trail.tip, 0.0])
    f.trail.on = false
    f.hold.visible = false
    pool.append(f)
    log.blasts += 1
    var p: Dictionary = Game.part("rocket")
    var w: Dictionary = Game.part("warhead")
    var r := Game.blast()
    var at := Vector3(f.x, 0.0, at_z)
    var two: bool = int(p.tubes) > 1
    var part = null      # of a boss only the part it lands nearest to takes the blast: eight at once would end the fight in two shots
    var near := r
    var dead := []
    for z in run.zs.duplicate():
        if not _solid(z): continue
        var d := Vector2(z.x - at.x, z.z - at.z).length() - (float(z.r) * 0.5 if not z.has("boss") else 0.0)
        if d >= (r if not z.has("boss") else near): continue
        if z.has("boss"):
            near = d
            part = z
            continue
        var amount := Game.rocket_damage() * lerpf(1.0, float(C.edge), clampf(d / r, 0.0, 1.0))
        if z.has("veh") or float(z.hp) > amount:
            run._damage(z, amount)
            if z.has("veh"): log.dealt += amount
        else:
            dead.append(z)
            if z.big: log.big += 1
    if part != null:
        run._damage(part, Game.rocket_damage())
        log.dealt += Game.rocket_damage()
    if w.has("shock") and at.z > -float(C.shock):      # whoever hangs on the car lets go
        for z in run.zs.duplicate(): if z.st in ["grab", "grabT"]: run._kill(z, true, "shake", float(z.get("side", 1.0)))
    log.killed += dead.size()
    run.blown(dead, at, r)
    f.volley.left -= 1
    log.wrecks += run.hazards.blast(at, r if two or bool(p.big) else 1.0, {"line": f.mid, "fuel": r})      # a small one clears the wreck in your way, two or a large one all of them
    if w.has("burn"): fires.append({"x": at.x, "z": at.z, "r": r * float(C.burn_share), "t": float(w.burn)})
    run.blast.boom(at, r, 1.0 if not two else (0.75 if not bool(p.big) else 0.62), {"sparks": 46 if not two else 30})
    var deep: float = 0.85 if p.big else 1.0
    if two and f.volley.left <= 0: Sfx.soon(0.07, "mine_blast", 0.05, 0.0, deep, at)      # (the second of a pair, heard as a second one)
    else: Sfx.play("mine_blast", 0.05, 0.0, deep, at)
    run.feel.shake(clampf(0.9 - absf(at.z) / 90.0, 0.2, 0.75))

# ---------- the smoke behind each
# It hangs over the road, so it comes back towards the car, and gets older.
func _drift(dt: float, v: float) -> void:
    for tr in trails:
        if not tr.on: tr.t += dt
        tr.gone -= v * dt      # (the picture on it stays where it is on the road)
        for q in tr.pts:
            q[0].z += v * dt
            q[1] += dt
        tr.pts = tr.pts.filter(func(q): return q[0].z < tr.z - 0.4)
    trails = trails.filter(func(tr): return tr.on or tr.t < float(C.trail.secs))

# One ribbon for each rocket, from the mouth of its own tube to the rocket: the car drives into it, so the end by the car is always at the tube and nothing comes out
# behind. Every piece between two points is one of the quads of a single mesh, so the smoke of both is one draw call (scripts/trail.gdshader).
func _trails() -> void:
    var mm := ribbon.multimesh
    var n := 0
    if not trails.is_empty():
        var eye: Vector3 = get_viewport().get_camera_3d().global_position
        for tr in trails:
            var mouth := Vector3(run.car_x + tr.tube, tr.y, tr.z)
            var seen := PackedVector3Array([run.bend.point(mouth)])
            var far := PackedFloat32Array([0.0])
            var ages := PackedFloat32Array([tr.pts[0][1] if not tr.pts.is_empty() else 0.0])
            for q in tr.pts + ([[tr.tip, 0.0]] if tr.on else []):
                var p: Vector3 = q[0]
                var off: float = mouth.z - p.z
                if off <= far[-1]: continue
                var near := smoothstep(0.0, 11.0, off)      # by the car it leans in to its tube
                seen.append(run.bend.point(Vector3(lerpf(mouth.x, p.x, near), lerpf(mouth.y, p.y, minf(1.0, near * 2.0)), p.z)))
                far.append(off)
                ages.append(q[1])
            var many := seen.size()
            if many < 2: continue
            var fade: float = 0.9 * (1.0 - smoothstep(0.1, float(C.trail.secs), tr.t))
            var thin := 0.065 if not tr.big else 0.09
            var fat: float = (0.31 if not tr.big else 0.4) * (1.0 + tr.t * 1.3)
            var before := []      # the point before: place, how far it reaches aside, along, how thick
            for i in range(many):
                var side: Vector3 = (seen[mini(i + 1, many - 1)] - seen[maxi(i - 1, 0)]).cross(seen[i] - eye).normalized()
                side *= (thin + fat * minf(1.0, ages[i] * 2.4)) * lerpf(0.5, 1.0, smoothstep(0.0, 11.0, far[i]))
                var now := [seen[i], side, far[i] - tr.gone, fade * (1.0 - smoothstep(0.25, 1.0, ages[i])) * smoothstep(0.0, 0.05, ages[i] + 0.03)]
                if i > 0 and n < mm.instance_count:
                    mm.set_instance_transform(n, Transform3D(Basis(before[0], now[0], before[1]), now[1]))
                    mm.set_instance_custom_data(n, Color(before[2], now[2], before[3], now[3]))
                    n += 1
                before = now
    mm.visible_instance_count = n
    ribbon.visible = n > 0
