// Everything long or plentiful that lies on or beside the road (asphalt, lines, ground, trees, posts): plain paint that follows the bends
// and hills. scripts/run_bend.gd makes the see-through and unlit versions out of this one.
shader_type spatial;
render_mode world_vertex_coords;
#include "res://scripts/road_bend.gdshaderinc"
#include "res://scripts/haze.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.95;
uniform float sideways = 1.0;      // 0 = only up and down (the far layer: the run turns that as a whole)
uniform float relief = 0.0;        // how strongly slopes catch the light

uniform float grain = 0.0;         // 1 = surfaces like the road's own (the ramps)
uniform sampler2D tarmac : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;      // the land's own grain: a ramp's banks (COLOR.a = 0) are land, not road
uniform float along = 0.0;         // the car's metre along the road, round and round at 1600 (RunBend.along)
varying vec3 at;                   // metres across, along, up
varying vec4 kind;                 // of a bank: its shares of sand, grass, rock and litter, as in scripts/scenery_land.gdshader

void vertex() {
    vec3 b = road_bend(VERTEX.z);
    at = vec3(VERTEX.x, along - VERTEX.z, VERTEX.y);
    kind = vec4(UV, UV2);
    VERTEX.x += b.x * sideways * (1.0 - smoothstep(220.0, 440.0, abs(VERTEX.x)));      // the outer edge of the land stays put, so it never slides into view
    VERTEX.y += b.y;
    NORMAL = normalize(NORMAL + vec3(0.0, 0.0, b.z * relief * NORMAL.y));
    misty = haze(haze_at(length(VERTEX - CAMERA_POSITION_WORLD)), albedo.rgb * COLOR.rgb);
}

void fragment() {
    ALBEDO = albedo.rgb * COLOR.rgb;
    if (grain > 0.0) {
        if (COLOR.a > 0.5) {
            ALBEDO *= (0.45 + 1.1 * texture(tarmac, at.xy / 4.0).r) * (0.78 + 0.44 * texture(tarmac, at.yx / 32.0 + vec2(0.2, 0.4)).b);
        } else {
            vec2 g = vec2(at.x + at.z * 1.25, at.y);
            ALBEDO *= mix(dot(texture(detail, g / 3.2), kind) * 2.0, 1.0, 0.1) * (0.35 + 1.3 * dot(texture(detail, g.yx / 16.0 + vec2(0.37, 0.11)), kind));
            SPECULAR = 0.0;
        }
    }
    ROUGHNESS = roughness;
    FOG = misty;
}
