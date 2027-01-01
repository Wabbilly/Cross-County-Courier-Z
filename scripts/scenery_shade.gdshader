// The soft dark patch under everything beside the road.
shader_type spatial;
render_mode world_vertex_coords, unshaded, depth_draw_never, shadows_disabled;
#include "res://scripts/road_bend.gdshaderinc"
uniform float dark = 0.4;
uniform float dark_boxy = 0.82;
varying flat float boxy;      // 1: under something with corners (a car, a bus). A round patch fades before it gets to the wheels, and the thing seems to hang in the air
varying float there;
void vertex() {
    boxy = INSTANCE_CUSTOM.x;
    vec3 b = road_bend(VERTEX.z);
    VERTEX.x += b.x * (1.0 - smoothstep(220.0, 440.0, abs(VERTEX.x)));
    VERTEX.y += b.y;
    there = smoothstep(210.0, 150.0, -VERTEX.z);
}
void fragment() {
    vec2 at = abs(UV * 2.0 - 1.0);
    vec2 edge = 1.0 - smoothstep(vec2(0.62), vec2(1.0), at);
    ALBEDO = vec3(0.0);
    ALPHA = mix(dark * (1.0 - smoothstep(0.25, 1.0, length(at))), dark_boxy * edge.x * edge.y, boxy) * there;
}
