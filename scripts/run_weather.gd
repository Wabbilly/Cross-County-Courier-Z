class_name RunWeather
extends Node3D
# What falls or blows through the air of a region: rain, snow, dust and mist. Which looks have it, how likely and how strong, is "weather" of a look in
# Game.CFG.scenery ([chance that a trip has it, how strong]); it comes and goes along the road. It is there to be seen through: it never dims the road, the
# signs or what walks on it. One draw call while there is any, none when the air is clear (scripts/scenery_weather.gdshader).

const KINDS := ["rain", "snow", "dust", "mist"]
var run: Node
var sc: Node
var W: Dictionary = Game.CFG.scenery.air
var now := {"rain": 0.0, "snow": 0.0, "dust": 0.0, "mist": 0.0}
var has := {}                # look -> {kind: strength} on this trip
var node: MeshInstance3D
var mat: ShaderMaterial

func setup(r: Node, s: Node) -> void:
    run = r
    sc = s
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("weather %s>%s#%d" % [run.run.stops[0], run.run.to, int(Game.state.runs)])
    for span in run.track.looks:
        if has.has(span.look): continue
        has[span.look] = {}
        var w: Dictionary = sc.S.looks[span.look].get("weather", {})
        for k in KINDS:      # (always the same number of throws, so one look's weather does not change another's)
            var dice := rng.randf()
            if w.has(k) and dice < float(w[k][0]): has[span.look][k] = float(w[k][1])
    mat = ShaderMaterial.new()
    mat.shader = preload("res://scripts/scenery_weather.gdshader")
    mat.set_shader_parameter("bend_map", RunBend.texture())
    node = MeshInstance3D.new()
    node.mesh = _squares()
    node.material_override = mat
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.custom_aabb = AABB(Vector3(-200, -50, -400), Vector3(400, 200, 600))
    node.visible = false
    add_child(node)

func _squares() -> ArrayMesh:
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for kind in range(3):
        var n := int([W.drops, W.dust, W.mist][kind])
        for i in range(n):
            var at := Color(rng.randf(), rng.randf(), rng.randf())
            for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
                st.set_color(at)
                st.set_uv(Vector2(c[0], c[1]))
                st.set_uv2(Vector2(kind, (i + 0.5) / n))
                st.add_vertex(Vector3(c[0], c[1], 0))
    return st.commit()

func amount(kind: String) -> float: return float(now[kind])

func tick(_dt: float, m: Array) -> void:
    var any := false
    var d: float = float(run.prog) * sc.metres_per_mile
    for i in range(KINDS.size()):
        var k: String = KINDS[i]
        var v := lerpf(float(has.get(m[0], {}).get(k, 0.0)), float(has.get(m[1], {}).get(k, 0.0)), float(m[2]))
        if v > 0.0: v *= lerpf(float(W.lull), 1.0, smoothstep(0.35, 0.65, sc.noise_at(d / float(W.shower), 60.0 + i * 9.0)))      # it lets up and comes on again
        now[k] = v
        if v > 0.01: any = true
    node.visible = any
    if not any: return
    for k in KINDS: mat.set_shader_parameter(k, now[k])
    mat.set_shader_parameter("gone", fposmod(d, 23100.0))      # (a whole number of every box's length)
    mat.set_shader_parameter("speed", float(run.speed) / Game.top_speed() * float(Game.CFG.world_speed))
    var fog: Color = sc.env.fog_light_color
    mat.set_shader_parameter("drop_tone", _v(fog.lightened(0.45)))
    mat.set_shader_parameter("mist_tone", _v(fog.lightened(0.4)))
    mat.set_shader_parameter("dust_tone", _v(sc.ground_here(m).lerp(fog, 0.5).lightened(0.3)))

func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
