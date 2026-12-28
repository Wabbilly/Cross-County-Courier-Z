class_name Fx
extends RefCounted
# Small shared effects: soft smoke and fire made of round puffs. Used by the car, the raiders and thrown bottles.

static var _puff: GradientTexture2D

static func puff_material(glow := false) -> StandardMaterial3D:
    if _puff == null:
        _puff = GradientTexture2D.new()      # a soft round puff, so smoke is not made of squares
        _puff.fill = GradientTexture2D.FILL_RADIAL
        _puff.fill_from = Vector2(0.5, 0.5)
        _puff.fill_to = Vector2(0.5, 0.0)
        _puff.width = 64
        _puff.height = 64
        var soft := Gradient.new()
        soft.set_color(0, Color(1, 1, 1, 1))
        soft.set_color(1, Color(1, 1, 1, 0))
        _puff.gradient = soft
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
    m.vertex_color_use_as_albedo = true
    m.albedo_color = Color.WHITE
    m.albedo_texture = _puff
    if glow:
        m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    return m

# Dark smoke rising from a point of parent, which it rides with (scripts/fx_puffs.gd). size 1 = the car's engine smoke.
static func smoke(parent: Node3D, at: Vector3, size := 1.0, amount := 26) -> FxPuffs:
    var p := FxPuffs.new()
    p.spot = at
    _smoke(p, size, amount)
    # (a billboard drops a particle's size unless it is told to keep it: these swell as they rise)
    p.scale_amount_min = 0.7 * size
    p.scale_amount_max = 1.2 * size
    p.scale_amount_curve = swell(0.4, 1.7)
    (p.mesh as QuadMesh).material.billboard_keep_scale = true
    p.color_ramp.set_offset(1, 0.06)      # seen from the start, so there is no gap between it and where it comes from
    p.color_ramp.set_color(1, Color(0.14, 0.13, 0.12, 0.7))
    p.lifetime = 1.3
    p.initial_velocity_min = 1.6      # it has to clear the car before the wind has it
    p.initial_velocity_max = 2.6
    parent.add_child(p)
    return p

static func swell(from: float, to: float) -> Curve:
    var c := Curve.new()
    c.max_value = maxf(1.0, maxf(from, to))
    c.add_point(Vector2(0, from))
    c.add_point(Vector2(1, to))
    return c

# The same puffs let go at a place: they stay where they were made (dust, tire smoke). All are of one size, 0.6 m. going = false: none until somebody switches it on.
# A puff that is not born yet has no size, and its colour is black. Without billboard_keep_scale its size is thrown away, and then all of those are drawn, one on top of the
# other, where the puffs come from: a hard black disc, half in the road, until each has been born once (F1, Dec 28).
static func cloud(parent: Node, at: Vector3, size := 1.0, amount := 26, going := true) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.local_coords = false
    _smoke(p, size, amount)
    p.scale_amount_min = 1.0
    p.scale_amount_max = 1.0
    p.scale_amount_curve = null
    (p.mesh as QuadMesh).material.billboard_keep_scale = true
    p.emitting = going
    p.position = at
    parent.add_child(p)
    return p

static func _smoke(p: CPUParticles3D, size: float, amount: int) -> void:
    p.amount = amount
    p.lifetime = 1.7
    p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    p.emission_box_extents = Vector3(0.22, 0.02, 0.25) * size
    p.direction = Vector3.UP
    p.spread = 18.0
    p.initial_velocity_min = 0.5
    p.initial_velocity_max = 0.9
    p.gravity = Vector3(0, 0.6, 0)
    p.scale_amount_min = 0.25 * size
    p.scale_amount_max = 0.5 * size
    var grow := Curve.new()
    grow.add_point(Vector2(0, 0.35))
    grow.add_point(Vector2(1, 2.2))
    p.scale_amount_curve = grow
    var fade := Gradient.new()
    fade.set_color(0, Color(0.16, 0.15, 0.14, 0.0))
    fade.add_point(0.15, Color(0.16, 0.15, 0.14, 0.55))
    fade.set_color(fade.get_point_count() - 1, Color(0.2, 0.19, 0.18, 0.0))
    p.color_ramp = fade
    var q := QuadMesh.new()
    q.size = Vector2(0.6, 0.6)
    q.material = puff_material()
    p.mesh = q

# Flames licking up from a point of parent. seconds > 0 makes it burn out by itself (a smashed bottle); 0 keeps it burning (a wreck).
static func fire(parent: Node3D, at: Vector3, size := 1.0, seconds := 0.0) -> FxPuffs:
    var p := FxPuffs.new()
    p.spot = at
    p.lift = 1.5
    p.amount = 18
    p.lifetime = 0.55
    p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    p.emission_box_extents = Vector3(0.25, 0.05, 0.25) * size
    p.direction = Vector3.UP
    p.spread = 14.0
    p.initial_velocity_min = 1.2
    p.initial_velocity_max = 2.4
    p.scale_amount_min = 1.0 * size
    p.scale_amount_max = 1.7 * size
    p.scale_amount_curve = swell(1.0, 0.25)
    var heat := Gradient.new()
    heat.set_color(0, Color(1.0, 0.85, 0.35, 0.9))
    heat.add_point(0.5, Color(1.0, 0.45, 0.1, 0.7))
    heat.set_color(heat.get_point_count() - 1, Color(0.5, 0.1, 0.02, 0.0))
    p.color_ramp = heat
    var q := QuadMesh.new()
    q.size = Vector2(0.6, 0.6)
    q.material = puff_material(true)
    q.material.billboard_keep_scale = true
    p.mesh = q
    parent.add_child(p)
    if seconds > 0.0:
        var end := p.create_tween()      # (it goes with the flames if what is burning is taken away first)
        end.tween_interval(seconds)
        end.tween_callback(p.set.bind("emitting", false))
        end.tween_interval(1.0)
        end.tween_callback(p.queue_free)
    return p

# A burst of sparks off metal, thrown back by the road. v = how fast the road goes by.
static func sparks(parent: Node, at: Vector3, v: float, amount := 30) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.amount = amount
    p.lifetime = 0.45
    p.one_shot = true
    p.explosiveness = 0.75
    p.local_coords = false
    p.direction = Vector3(0, 0.5, 1)
    p.spread = 50.0
    p.initial_velocity_min = 3.0
    p.initial_velocity_max = 5.0 + v * 0.45
    p.gravity = Vector3(0, -14.0, 0)
    p.scale_amount_min = 0.5
    p.scale_amount_max = 1.5
    p.particle_flag_align_y = true      # each is a streak along the way it flies
    var fade := Gradient.new()
    fade.set_color(0, Color(1.0, 0.92, 0.65, 1.0))
    fade.add_point(0.6, Color(1.0, 0.6, 0.15, 1.0))
    fade.set_color(fade.get_point_count() - 1, Color(1.0, 0.4, 0.05, 0.0))
    p.color_ramp = fade
    var q := QuadMesh.new()
    q.size = Vector2(0.13, 0.5)
    var m := puff_material(true)
    m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    q.material = m
    p.mesh = q
    p.position = at
    parent.add_child(p)
    p.emitting = true
    p.finished.connect(p.queue_free)
    return p

# Sparks off something that scrapes along the road: switch emitting on and off and move it along. amount = 0..1.5.
static func scrape(parent: Node, amount := 1.0) -> CPUParticles3D:
    var p := sparks(parent, Vector3.ZERO, 20.0, int(26.0 * amount))
    p.finished.disconnect(p.queue_free)
    p.one_shot = false
    p.explosiveness = 0.0
    p.lifetime = 0.35
    p.spread = 28.0
    p.direction = Vector3(0, 0.35, 1)
    p.emitting = false
    return p

# A puff of dust that the road carries back.
static func dust(parent: Node, at: Vector3, v: float, color: Color, amount := 14) -> CPUParticles3D:
    var p := cloud(parent, at, 1.5, maxi(4, amount))
    p.one_shot = true
    p.explosiveness = 0.9
    p.lifetime = 0.8
    p.direction = Vector3(0, 0.25, 1)
    p.spread = 45.0
    p.initial_velocity_min = v * 0.35
    p.initial_velocity_max = v * 0.75
    var fade := Gradient.new()
    fade.set_color(0, Color(color, 0.5))
    fade.set_color(1, Color(color, 0.0))
    p.color_ramp = fade
    p.restart()
    p.finished.connect(p.queue_free)
    return p
