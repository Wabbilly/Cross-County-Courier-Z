class_name RunShots
extends Node3D
# What a round looks like once it has left the gun: brass on the road, sparks, dust where it misses, the barrel heating up, and what the
# dearer ammo does to the target (through it, setting it alight, a small blast). run_guns.gd calls in here; the numbers are in CFG.shots
# and CFG.slots.ammo. Everything is pooled: shooting makes nothing new.

var run: Node
var C: Dictionary = Game.CFG.shots
var brass: MultiMeshInstance3D
var shells: Array = []          # {p, v, spin, turn, life}
var next_shell := 0
var cloud: MultiMeshInstance3D  # every puff of dust, spark, flame and steam is one of its quads: one draw call for all of them
var hot: MultiMeshInstance3D    # the same for what shines: sparks, flames, a blast. It adds its light to what is behind it
var puffs: Array = []           # {p, v, life, all, size, grow, color, road, hot}
var next_puff := 0
var glow: MeshInstance3D
var steam_t := 0.0
var burning: Array = []         # {z, t}: on fire from incendiary rounds
var sight: RunSight
var rng := RandomNumberGenerator.new()      # its own dice: how a shell falls never changes how a run plays out
var done := {"through": 0, "burn": 0, "splash": 0}      # tests

func setup(r: Node) -> void:
    run = r
    brass = MultiMeshInstance3D.new()
    brass.multimesh = MultiMesh.new()
    brass.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    var m := CylinderMesh.new()
    m.top_radius = 0.011
    m.bottom_radius = 0.013
    m.height = 0.07
    m.radial_segments = 6
    m.rings = 0
    var gold := StandardMaterial3D.new()
    gold.albedo_color = Color("c9963a")
    gold.metallic = 0.6
    gold.roughness = 0.35
    m.material = gold
    brass.multimesh.mesh = m
    brass.multimesh.instance_count = int(C.brass.count)
    brass.multimesh.visible_instance_count = 0
    brass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    brass.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 12, 60))
    brass.visible = false
    add_child(brass)
    cloud = _quads(false)
    hot = _quads(true)
    glow = run.rig.part("FX_BarrelGlow")
    if glow:
        var gm := StandardMaterial3D.new()
        gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        glow.material_override = gm
        glow.visible = false
    sight = RunSight.new()
    run.hud_ctl.add_sibling(sight)
    sight.setup(run)

func _quads(shining: bool) -> MultiMeshInstance3D:
    var n := MultiMeshInstance3D.new()
    n.multimesh = MultiMesh.new()
    n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    n.multimesh.use_colors = true
    var q := QuadMesh.new()
    q.size = Vector2.ONE
    q.material = Fx.puff_material(shining)
    q.material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    q.material.billboard_keep_scale = true
    n.multimesh.mesh = q
    n.multimesh.instance_count = int(C.puffs)
    n.multimesh.visible_instance_count = 0
    n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    n.custom_aabb = AABB(Vector3(-40, -10, -160), Vector3(80, 60, 220))
    n.visible = false
    add_child(n)
    return n

# One puff. p is where the player sees it, v its own speed, road = it is carried off by the road.
func puff(p: Vector3, v: Vector3, size: float, grow: float, life: float, color: Color, road := true, shining := false) -> void:
    var one := {"p": p, "v": v, "size": size, "grow": grow, "life": life, "all": life, "color": color, "road": road, "hot": shining}
    if puffs.size() < int(C.puffs): puffs.append(one)
    else:
        puffs[next_puff] = one
        next_puff = (next_puff + 1) % puffs.size()

func _any(wide: float) -> Vector3: return Vector3(rng.randf_range(-wide, wide), rng.randf_range(0.0, wide), rng.randf_range(-wide, wide))

# ---------- what run_guns.gd calls
# A round left the main gun. from = its muzzle, as the player sees it.
func fired(dir: Vector3) -> void:
    sight.kick()
    var out: Array = run.rig.car.gun.brass
    var thrown := Vector3(rng.randf_range(0.6, 1.4), rng.randf_range(1.2, 2.0), rng.randf_range(0.5, 2.5))
    if not run.guns.one_side: thrown = dir.cross(Vector3.UP).normalized() * thrown.x + Vector3(0.0, thrown.y, thrown.z * 0.5)      # (a gun that turns all the way round throws them out to its own right, wherever that is)
    var from: Vector3 = run.rig.transform * Vector3(float(out[0]), float(out[1]), (-run.carriage.position.x if run.carriage else 0.0) + float(out[2]))
    if run.guns.ring: from = run.rig.crew.pitch.global_transform * Vector3(float(out[0]), float(out[1]), float(out[2]))
    elif run.guns.partner: from = run.guns.partner.brass()
    var s := {"p": from, "turn": Basis.IDENTITY,
        "v": thrown - dir * 0.6,
        "spin": Vector3(rng.randf_range(-20, 20), rng.randf_range(-20, 20), rng.randf_range(-20, 20)), "life": 1.2}
    if shells.size() < int(C.brass.count): shells.append(s)
    else:
        shells[next_shell] = s
        next_shell = (next_shell + 1) % shells.size()

# Where a round ended. at = on the bent road, as the player sees it. hit = the entry of run.zs it struck, or null for the road.
func landed(at: Vector3, hit) -> void:
    if hit == null:
        if at.y > 0.6: return      # it went over the horizon
        for i in range(4): puff(at + _any(0.12) + Vector3(0, 0.15, 0), _any(1.6) + Vector3(0, 1.6, 0), 0.3, 1.9, rng.randf_range(0.35, 0.6), Color(0.86, 0.79, 0.67, 0.6))
    elif hit.has("veh"):      # (a zombie bleeds: zombie_crowd.gd)
        for i in range(5): puff(at + _any(0.08), _any(5.0), 0.07, -0.05, rng.randf_range(0.12, 0.28), Color(1.0, 0.82, 0.4, 1.0), false, true)
        puff(at, Vector3(0, 0.4, 0), 0.25, 0.8, 0.12, Color(1.0, 0.9, 0.6, 0.8), false, true)

# Damage by a round, with what the ammo does on top. dir = which way it was going, on the straight road.
func strike(z: Dictionary, dmg: float, from: Vector3) -> void:
    var a: Dictionary = Game.part("ammo")
    var at := Vector3(z.x, float(z.get("y", 1.0)), z.z)
    var was: bool = z.st == "dead"
    run._damage(z, dmg)
    if run.mode == "gun": sight.hit(z.st == "dead" and not was)
    if int(a.get("through", 0)) > 0:      # it goes on into whoever stands right behind him
        var dir := (at - from).normalized()
        var left := int(a.through)
        for o in run.zs.duplicate():
            if left <= 0: break
            if o == z or o.st in ["dead", "crew"] or o.has("board"): continue
            var v := Vector3(o.x, 1.0, o.z) - at
            var along := v.dot(dir)
            if along > 0.2 and along < float(C.through.reach) and (v - dir * along).length() < float(o.r) + float(C.through.wide):
                left -= 1
                done.through += 1
                run._damage(o, dmg * float(C.through.keep))
    if float(a.get("burn", 0.0)) > 0.0 and z.st != "dead" and not z.has("veh"):
        var old := burning.filter(func(b): return b.z == z)
        if old.is_empty(): burning.append({"z": z, "t": float(C.burn.secs), "dps": dmg * float(a.burn)})
        else: old[0].t = float(C.burn.secs)
    if float(a.get("splash", 0.0)) > 0.0:
        for o in run.zs.duplicate():
            if o == z or o.st in ["dead", "crew"] or o.has("veh"): continue
            if Vector2(o.x - at.x, o.z - at.z).length() < float(C.splash.radius) + float(o.r):
                done.splash += 1
                run._damage(o, dmg * float(a.splash))
        if rng.randf() < float(C.splash.shown):
            var b: Vector3 = run.bend.point(at)
            for i in range(5): puff(b + _any(0.25), _any(2.0), 0.35, 2.0, rng.randf_range(0.18, 0.35), Color(1.0, rng.randf_range(0.45, 0.75), 0.15, 0.85), true, true)
            puff(b, Vector3(0, 1.0, 0), 0.5, 2.2, 0.6, Color(0.2, 0.19, 0.18, 0.5))

func tick(dt: float, v: float) -> void:
    # brass
    var brass_size: float = lerpf(float(C.brass.size), float(run.gunview.now().brass), run.view)      # blown up to be seen from behind the car, small again right beside your eye
    var n := 0
    for s in shells:
        if float(s.life) <= 0.0: continue
        s.life = float(s.life) - dt
        s.v.y -= 12.0 * dt
        s.p += s.v * dt
        if s.p.y < 0.02:      # it bounces, and then the road has it
            s.p.y = 0.02
            s.v = Vector3(s.v.x * 0.5, absf(s.v.y) * 0.35, v * 0.85)
            s.spin *= 0.6
        s.turn = Basis.from_euler(s.spin * dt) * s.turn
        brass.multimesh.set_instance_transform(n, Transform3D(s.turn.orthonormalized().scaled(Vector3.ONE * brass_size), run.bend.point(s.p)))
        n += 1
    brass.multimesh.visible_instance_count = n
    brass.visible = n > 0
    # incendiary rounds keep burning on whoever they hit
    for b in burning:
        b.t = float(b.t) - dt
        if b.z.st == "dead": b.t = 0.0
        else:
            done.burn += 1
            run._damage(b.z, float(b.dps) * dt)
    burning = burning.filter(func(b): return float(b.t) > 0.0)
    for b in burning:
        if rng.randf() < dt * 22.0: puff(run.bend.point(Vector3(b.z.x, rng.randf_range(0.6, 1.5), b.z.z)) + _any(0.25), Vector3(0, 1.8, 0), 0.4, -0.2, 0.35, Color(1.0, rng.randf_range(0.4, 0.75), 0.12, 0.85), b.z.st == "walk", true)
    # the barrel
    if glow:
        var hot: float = 1.0 - 0.35 * (1.0 - run.cool / float(Game.CFG.gun_cooldown)) if run.cool > 0.0 else run.heat / Game.belt()
        var k := smoothstep(float(C.glow_from), 1.0, hot) * (clampf(run.cool * 1.2, 0.0, 1.0) if run.cool > 0.0 else 1.0)
        glow.visible = k > 0.02
        if glow.visible: glow.material_override.albedo_color = Color(1.0, 0.28 + 0.3 * k, 0.05, 0.75 * k)
        steam_t -= dt
        if run.cool > 0.2 and steam_t <= 0.0:
            steam_t = 0.05
            var barrel: Vector3 = glow.global_transform * Vector3(rng.randf_range(-0.2, 0.3), 0.03, 0.0)
            puff(barrel, Vector3(run.car_vx * 0.9, rng.randf_range(0.5, 0.9), v * 0.2), 0.1, 0.4, 0.9, Color(0.95, 0.95, 0.95, 0.42), false)
    # every puff
    var many := [0, 0]
    for p in puffs:
        if float(p.life) <= 0.0: continue
        p.life = float(p.life) - dt
        p.p += (p.v + (Vector3(0, 0, v) if p.road else Vector3.ZERO)) * dt
        p.v *= 1.0 - minf(1.0, dt * 2.5)
        var left := clampf(float(p.life) / float(p.all), 0.0, 1.0)
        var mm := (hot if p.hot else cloud).multimesh
        var k := 1 if p.hot else 0
        mm.set_instance_transform(many[k], Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(0.01, float(p.size) + float(p.grow) * (float(p.all) - float(p.life)))), p.p))
        mm.set_instance_color(many[k], Color(p.color, float(p.color.a) * left))
        many[k] += 1
    for k in range(2):
        var node := hot if k == 1 else cloud
        node.multimesh.visible_instance_count = many[k]
        node.visible = many[k] > 0
