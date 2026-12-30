// The blockades on closed exits (scripts/run_blocks.gd). The same corners as scripts/road_prop.gdshader (COLOR = paint and baked corner shade,
// alpha = how much of the tint it takes, UV2.x = which picture, from 100 up in the cut-out sheet), but it follows the bends and hills like the
// ramp it stands on.
//LEAF//
shader_type spatial;
#ifdef LEAF
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#else
render_mode world_vertex_coords, specular_disabled;
#endif
#include "res://scripts/road_bend.gdshaderinc"
#include "res://scripts/haze.gdshaderinc"

uniform sampler2DArray solid : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef LEAF
uniform sampler2DArray leaf : filter_linear_mipmap, repeat_enable;
#endif
uniform vec3 tint = vec3(1.0);

varying vec3 tone;
varying flat int layer;

void vertex() {
    layer = int(UV2.x + 0.5);
    tone = COLOR.rgb * mix(vec3(1.0), tint, COLOR.a) * 2.0;
    vec3 b = road_bend(VERTEX.z);
    VERTEX.x += b.x;
    VERTEX.y += b.y;
    misty = haze(haze_at(length(VERTEX - CAMERA_POSITION_WORLD)), tone * 0.5);
}

void fragment() {
    vec3 t;
#ifdef LEAF
    if (layer >= 100) {
        vec4 q = texture(leaf, vec3(UV, float(layer - 100)));
        float far = length(fwidth(UV)) * 512.0;      // thin wire stays whole when it gets small
        if (q.a * (1.0 + clamp(log2(max(far, 1.0)), 0.0, 4.0) * 0.3) < 0.45) discard;
        t = q.rgb;
    } else {
        t = texture(solid, vec3(UV, float(layer))).rgb;
    }
    if (!FRONT_FACING) NORMAL = -NORMAL;
#else
    t = texture(solid, vec3(UV, float(layer))).rgb;
#endif
    ALBEDO = clamp(tone * t, 0.0, 1.0);
    ROUGHNESS = 1.0;
    FOG = misty;
}
