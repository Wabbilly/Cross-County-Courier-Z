// Lamps, flares and the beacon at an exit that is open, with their posts: one mesh that shines by itself. UV2.x = how far a corner of a glow is
// pushed out from its middle (0 = part of a post), UV = which corner, UV2.y = how it burns: 0 steady, 1 a flare, 2 the beacon.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://scripts/road_bend.gdshaderinc"

varying vec4 tone;
varying float glow;

void vertex() {
    vec3 b = road_bend(VERTEX.z);
    VERTEX.x += b.x;
    VERTEX.y += b.y;
    tone = COLOR;
    glow = UV2.x;
    float burn = 1.0;
    if (UV2.y > 1.5) burn = 0.72 + 0.28 * smoothstep(-0.3, 0.5, sin(TIME * 5.0));
    else if (UV2.y > 0.5) burn = 0.82 + 0.18 * sin(TIME * 23.0 + VERTEX.x * 7.0) * sin(TIME * 13.0);
    if (glow > 0.0) VERTEX += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * glow * burn;      // it always faces the camera
}

void fragment() {
    ALBEDO = tone.rgb;
    float d = length(UV);
    ALPHA = glow <= 0.0 ? 1.0 : (tone.a > 0.95 ? smoothstep(1.0, 0.75, d) : tone.a * pow(max(0.0, 1.0 - d), 1.6));      // the lamp itself, or the glow round it
}
