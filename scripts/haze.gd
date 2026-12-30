class_name Haze
# Who goes into the haze by the sums of scripts/haze.gdshaderinc: the land, the road, its ramps, the blockades and all that stands beside it. The air of the moment goes to every one of these
# materials (RunScenery._light). Whatever else is in a run (cars, zombies, signs) has the engine's haze, which is the same up close.

const SEEN := 0.42      # as in the shader

static var stuff: Array[WeakRef] = []             # (weak: the land's own go with their run)
static var air := {}                              # what they were told last

static func add(m: ShaderMaterial) -> ShaderMaterial:
    stuff.append(weakref(m))
    for k in air: m.set_shader_parameter(k, air[k])
    return m

# color: the haze's own. under: the light of the sky, energy: how strong. ends: where it is complete, its curve, how thick plain air is.
static func tell(color: Color, under: Color, energy: float, ends: Vector3) -> void:
    var u := under.srgb_to_linear() * energy
    pass_on({"haze_air": seen(color.srgb_to_linear()), "haze_sky": seen(u), "haze_under": Vector3(u.r, u.g, u.b), "fog_ends": ends})

static func pass_on(now: Dictionary) -> void:
    air = now
    stuff = stuff.filter(func(w): return w.get_ref() != null)
    for w in stuff:
        var m: ShaderMaterial = w.get_ref()
        for k in air: m.set_shader_parameter(k, air[k])

static func seen(c: Color) -> Vector3: return Vector3(pow(c.r, SEEN), pow(c.g, SEEN), pow(c.b, SEEN))
