// Everything long or plentiful that lies on or beside the road (asphalt, lines, ground, trees, posts): plain paint that follows the bends
// and hills. scripts/run_bend.gd makes the see-through and unlit versions out of this one.
shader_type spatial;
render_mode world_vertex_coords;
#include "res://scripts/road_bend.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.95;
uniform float sideways = 1.0;      // 0 = only up and down (the far layer: the run turns that as a whole)
uniform float relief = 0.0;        // how strongly slopes catch the light

uniform float grain = 0.0;         // 1 = surfaces like the road's own (the ramps)
uniform sampler2D tarmac : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float along = 0.0;         // the car's metre along the road, round and round at 1600 (RunBend.along)
varying vec2 at;

void vertex() {
    vec3 b = road_bend(VERTEX.z);
    at = vec2(VERTEX.x, along - VERTEX.z);
    VERTEX.x += b.x * sideways * (1.0 - smoothstep(220.0, 440.0, abs(VERTEX.x)));      // the outer edge of the land stays put, so it never slides into view
    VERTEX.y += b.y;
    NORMAL = normalize(NORMAL + vec3(0.0, 0.0, b.z * relief * NORMAL.y));
}

void fragment() {
    ALBEDO = albedo.rgb * COLOR.rgb;
    if (grain > 0.0) ALBEDO *= (0.45 + 1.1 * texture(tarmac, at / 4.0).r) * (0.78 + 0.44 * texture(tarmac, at.yx / 32.0 + vec2(0.2, 0.4)).b);
    ROUGHNESS = roughness;
}
