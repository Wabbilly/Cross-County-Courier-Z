// Everything long or plentiful that lies on or beside the road (asphalt, lines, ground, trees, posts): plain paint that follows the bends
// and hills. scripts/run_bend.gd makes the see-through and unlit versions out of this one.
shader_type spatial;
render_mode world_vertex_coords;
#include "res://scripts/road_bend.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.95;
uniform float sideways = 1.0;      // 0 = only up and down (the far layer: the run turns that as a whole)
uniform float relief = 0.0;        // how strongly slopes catch the light

void vertex() {
    vec3 b = road_bend(VERTEX.z);
    VERTEX.x += b.x * sideways * (1.0 - smoothstep(220.0, 440.0, abs(VERTEX.x)));      // the outer edge of the land stays put, so it never slides into view
    VERTEX.y += b.y;
    NORMAL = normalize(NORMAL + vec3(0.0, 0.0, b.z * relief * NORMAL.y));
}

void fragment() {
    ALBEDO = albedo.rgb * COLOR.rgb;
    ROUGHNESS = roughness;
}
