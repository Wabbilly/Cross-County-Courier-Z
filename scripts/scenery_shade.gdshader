// The soft dark patch under everything beside the road.
shader_type spatial;
render_mode world_vertex_coords, unshaded, depth_draw_never, shadows_disabled;
#include "res://scripts/road_bend.gdshaderinc"
uniform float dark = 0.4;
varying float there;
void vertex() {
    vec3 b = road_bend(VERTEX.z);
    VERTEX.x += b.x * (1.0 - smoothstep(220.0, 440.0, abs(VERTEX.x)));
    VERTEX.y += b.y;
    there = smoothstep(210.0, 150.0, -VERTEX.z);
}
void fragment() {
    float r = length(UV * 2.0 - 1.0);
    ALBEDO = vec3(0.0);
    ALPHA = dark * (1.0 - smoothstep(0.25, 1.0, r)) * there;
}
