// Everything that stands beside the road (scripts/run_scenery.gd). One picture sheet for all of it: walls, rock, bark, metal and signs in "solid",
// leaves, grass and wire in "leaf" (layers from 100 up). Models come from tools/scenery_pipeline: COLOR = paint and baked corner shade, alpha = how much
// of the instance's tint it takes; UV2.x = layer, UV2.y = variant + 16 if the picture is picked per instance.
// INSTANCE_CUSTOM: x variant shown, y which billboard, z blue * 31 * 2 + lower half of the sheet, w red * 31 * 32 + green * 31.
//LEAF//
shader_type spatial;
#ifdef LEAF
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#else
render_mode world_vertex_coords, specular_disabled;
#endif
#include "res://scripts/road_bend.gdshaderinc"

uniform sampler2DArray solid : filter_linear_mipmap, repeat_enable;
#ifdef LEAF
uniform sampler2DArray leaf : filter_linear_mipmap, repeat_disable;
#endif
uniform float rigid = 0.0;        // 1 = moved onto the bends as one piece (big rocks, towers); 0 = follows them along its length (fences, wires)
uniform float ahead = 420.0;      // this far off it is still folded into the ground
uniform float sway = 0.0;

varying vec3 tone;
varying flat int layer;
varying flat float fine;            // how much thin things are thickened when they get small (grass, twigs, wire; hardly at all for crowns and forest walls)

void vertex() {
    int f = int(UV2.y + 0.5);
    int kind = f % 16;
    layer = int(UV2.x + 0.5);
    vec3 foot = MODEL_MATRIX[3].xyz;
    int zc = int(INSTANCE_CUSTOM.z + 0.5);
    int wc = int(INSTANCE_CUSTOM.w + 0.5);
    if (f >= 16) {
        layer += int(INSTANCE_CUSTOM.y + 0.5);
        if (zc % 2 == 1) UV.y += 0.5;
    }
    fine = layer == 104 || layer == 112 || layer == 119 || layer == 120 || layer == 123 ? 0.3 : (layer >= 107 && layer <= 118 ? 0.16 : (layer >= 121 ? 0.0 : 0.07));
    vec3 tint = vec3(float(wc / 32), float(wc % 32), float(zc / 2)) / 31.0;
    tone = COLOR.rgb * mix(vec3(1.0), tint, COLOR.a) * 2.0;
    float up = smoothstep(ahead, ahead - 45.0, -foot.z);
    if (kind != 0 && kind != int(INSTANCE_CUSTOM.x + 0.5)) VERTEX = foot;
    VERTEX.y = foot.y + (VERTEX.y - foot.y) * up;
    if (sway > 0.0) VERTEX.x += sin(TIME * 1.7 + foot.x * 1.3 + foot.z * 0.0 + VERTEX.y) * sway * max(0.0, VERTEX.y - foot.y) * 0.02;
    vec3 at = mix(VERTEX, foot, rigid);
    vec3 b = road_bend(at.z);
    VERTEX.x += b.x * (1.0 - smoothstep(220.0, 440.0, abs(at.x)));
    VERTEX.y += b.y;
}

void fragment() {
#ifdef LEAF
    vec4 t;
    if (layer >= 100) {
        t = texture(leaf, vec3(UV, float(layer - 100)));
        float far = length(fwidth(UV)) * 512.0;      // thin things stay whole when they get small
        if (t.a * (1.0 + clamp(log2(max(far, 1.0)), 0.0, 4.0) * fine) < 0.45) discard;
    } else {
        t = texture(solid, vec3(UV, float(layer)));
    }
#else
    vec4 t = texture(solid, vec3(UV, float(layer)));
#endif
#ifdef LEAF
    if (!FRONT_FACING) NORMAL = -NORMAL;      // leaves are lit by the way the whole plant bulges, whichever side is seen
#endif
    ALBEDO = clamp(tone * t.rgb, 0.0, 1.0);
    ROUGHNESS = 1.0;
}
