// The whole crowd is drawn with this: each instance picks its pose (a row of a picture that holds every clip, or a ragdoll's row) and
// its look (a row of colours). scripts/zombie_crowd.gd fills the rows in; tools/people_pipeline/bake_zombies.gd made the mesh.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://scripts/road_bend.gdshaderinc"

uniform sampler2D poses : filter_nearest, repeat_disable;      // 3 pixels per bone, a row per frame
uniform sampler2D live : filter_nearest, repeat_disable;       // the same for ragdolls, rewritten every frame; rows from 1000 up mean this one
uniform sampler2D looks : filter_nearest, repeat_disable;      // a pixel per zone (linear colour), then: pieces shown, wounds shown, stump side, blood colour

uniform float lift = 1.0;         // how much brighter than the palette, so they stand out from the road

varying vec3 tone;

mat4 bone(int row, int b) {
    vec4 x, y, z;
    if (row >= 1000) {
        x = texelFetch(live, ivec2(b * 3, row - 1000), 0);
        y = texelFetch(live, ivec2(b * 3 + 1, row - 1000), 0);
        z = texelFetch(live, ivec2(b * 3 + 2, row - 1000), 0);
    } else {
        x = texelFetch(poses, ivec2(b * 3, row), 0);
        y = texelFetch(poses, ivec2(b * 3 + 1, row), 0);
        z = texelFetch(poses, ivec2(b * 3 + 2, row), 0);
    }
    return mat4(vec4(x.x, y.x, z.x, 0.0), vec4(x.y, y.y, z.y, 0.0), vec4(x.z, y.z, z.z, 0.0), vec4(x.w, y.w, z.w, 1.0));
}

void vertex() {
    int a = int(INSTANCE_CUSTOM.x + 0.5);
    int b = int(INSTANCE_CUSTOM.y + 0.5);
    int look = int(INSTANCE_CUSTOM.w + 0.5);
    int b0 = int(CUSTOM0.x + 0.5);
    int b1 = int(CUSTOM0.y + 0.5);
    mat4 m = bone(a, b0) * (1.0 - CUSTOM0.z) + bone(a, b1) * CUSTOM0.z;
    if (INSTANCE_CUSTOM.z > 0.001) {
        m = m * (1.0 - INSTANCE_CUSTOM.z) + (bone(b, b0) * (1.0 - CUSTOM0.z) + bone(b, b1) * CUSTOM0.z) * INSTANCE_CUSTOM.z;
    }
    vec4 bits = texelFetch(looks, ivec2(16, look), 0);
    int piece = int(UV.x + 0.5);
    int wound = int(UV.y + 0.5);
    vec3 at = VERTEX;
    VERTEX = (m * vec4(at, 1.0)).xyz;
    NORMAL = normalize(mat3(m) * NORMAL);
    vec3 road = road_bend((MODEL_MATRIX * vec4(VERTEX, 1.0)).z);
    VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(road.xy, 0.0);      // onto the bends and hills
    if (((int(bits.x + 0.5) >> piece) & 1) == 0) VERTEX = vec3(0.0);      // a piece this one does not have: folded away to nothing
    vec3 zone = texelFetch(looks, ivec2(int(CUSTOM0.w + 0.5), look), 0).rgb;
    tone = lift * zone * pow(COLOR.rgb * 2.0, vec3(2.2));
    vec3 blood = texelFetch(looks, ivec2(17, look), 0).rgb;
    float wet = ((int(bits.y + 0.5) >> wound) & 1) == 1 ? COLOR.a : 0.0;
    if (bits.z != 0.0) wet = max(wet, 1.0 - smoothstep(0.06, 0.13, distance(at.xy, vec2(bits.z, bits.w))));      // the end of a missing forearm
    tone = mix(min(tone, vec3(0.9)), blood * (0.6 + 0.6 * COLOR.g), clamp(wet, 0.0, 1.0));
}

void fragment() {
    ALBEDO = tone;
    ROUGHNESS = 0.95;
}
