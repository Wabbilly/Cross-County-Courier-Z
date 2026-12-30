// The land on both sides of the road (scripts/run_land.gd): one grid whose corners are read from small pictures that are rewritten a row at a time as the
// car drives, so hills, cuts, banks, rivers and the other half of the highway cost one draw call.
shader_type spatial;
render_mode specular_disabled, cull_back;
#include "res://scripts/road_bend.gdshaderinc"
#include "res://scripts/haze.gdshaderinc"

uniform sampler2D shape : filter_nearest, repeat_disable;       // x across, y up, how much of the other roadway is here, water 0..1
uniform sampler2D paint : filter_nearest, repeat_disable;       // colour; alpha unused
uniform sampler2D kinds : filter_nearest, repeat_disable;       // shares of sand, grass, rock, litter
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tarmac : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int first = 0;             // the picture's row that is nearest behind the car
uniform int rows = 110;            // rows of the grid
uniform int tall = 113;            // rows of the pictures: the next few are written before the grid moves on
uniform float z0 = 0.0;            // where that row stands
uniform float s0 = 0.0;            // and its metre along the road, round and round at 1600
uniform float row = 8.0;
uniform float relief = 4.0;
uniform vec4 twin = vec4(-30.0, 6.6, 0.0, 0.0);      // the other roadway: its middle, half its width
uniform vec3 twin_tone = vec3(0.35);
uniform vec3 sky_tone = vec3(0.5);

varying vec3 tone;
varying vec4 kind;
varying vec3 road;                 // metres across, along, up
varying vec2 extra;                // the other roadway, water

vec3 place(int c, int r) {
    vec4 s = texelFetch(shape, ivec2(c, (r + first) % tall), 0);
    return vec3(s.x, s.y, z0 - float(r) * row);
}

void vertex() {
    int c = int(VERTEX.x + 0.5);
    int r = int(VERTEX.z + 0.5);
    ivec2 at = ivec2(c, (r + first) % tall);
    vec4 s = texelFetch(shape, at, 0);
    vec3 p = vec3(s.x, s.y, z0 - float(r) * row);
    vec3 dx = place(min(c + 1, int(UV.x)), r) - place(max(c - 1, 0), r);
    vec3 dz = place(c, max(r - 1, 0)) - place(c, min(r + 1, rows - 1));
    vec3 n = normalize(cross(dz, dx));
    vec3 b = road_bend(p.z);
    road = vec3(p.x, s0 + float(r) * row, p.y);
    p.x += b.x * (1.0 - smoothstep(220.0, 440.0, abs(p.x)));      // the outer edge of the land stays put, so it never slides into view
    p.y += b.y;
    VERTEX = p;
    NORMAL = normalize(n + vec3(0.0, 0.0, b.z * relief * n.y));
    tone = texelFetch(paint, at, 0).rgb * 2.0;
    kind = texelFetch(kinds, at, 0);
    extra = s.zw;
    misty = haze(haze_at(length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD)), tone * 0.5);
}

float band(float x, float at, float half_w, float soft) { return 1.0 - smoothstep(half_w - soft, half_w + soft, abs(x - at)); }

void fragment() {
    vec2 at = vec2(road.x + road.z * 1.25, road.y);
    vec4 n1 = texture(detail, at / 3.2);
    vec4 n2 = texture(detail, at.yx / 16.0 + vec2(0.37, 0.11));
    vec4 k = kind / max(0.01, kind.x + kind.y + kind.z + kind.w);
    float g = dot(n1, k) * 2.0;
    float g2 = dot(n2, k) * 2.0;
    vec3 c = tone * 0.5 * mix(g, 1.0, 0.1) * (0.35 + 0.65 * g2);
    float rough = 1.0;
    if (extra.x > 0.02) {      // the other half of the highway
        float edge = twin.y + 0.25 + (n1.x - 0.5) * 0.7;
        float on = extra.x * band(road.x, twin.x, edge, 0.06);
        if (on > 0.01) {
            vec4 a = texture(tarmac, vec2(road.x, road.y) / 8.0);
            vec4 a2 = texture(tarmac, vec2(road.y, road.x) / 40.0);
            vec3 t = twin_tone * (0.72 + 0.56 * a.r) * (0.8 + 0.4 * a2.b) * (1.0 - 0.45 * a.g * step(0.45, a2.b));
            float soft = max(0.03, fwidth(road.x));
            float worn = smoothstep(0.25, 0.6, a.a);
            float lane = max(band(road.x, twin.x - 2.15, 0.07, soft), band(road.x, twin.x + 2.15, 0.07, soft)) * step(mod(road.y, 12.1212), 3.2);
            float sides = band(road.x, twin.x - twin.y + 0.4, 0.08, soft);
            t = mix(t, vec3(0.72, 0.71, 0.67), max(lane, sides) * worn * 0.8);
            t = mix(t, vec3(0.70, 0.52, 0.18), band(road.x, twin.x + twin.y - 0.4, 0.08, soft) * worn * 0.8);
            float dust = smoothstep(0.55, 0.95, a2.b + abs(road.x - twin.x) / twin.y * 0.35);
            c = mix(c, mix(t, c, dust * 0.7), on);
        }
    }
    if (extra.y > 0.02) {      // open water: the sky in it, broken by ripples
        vec4 w1 = texture(detail, vec2(road.x, road.y) / 9.0 + vec2(TIME * 0.02, TIME * 0.013));
        vec4 w2 = texture(detail, vec2(road.y, road.x) / 23.0 - vec2(TIME * 0.011, 0.0));
        float r2 = (w1.y + w2.y - 1.0);
        float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
        vec3 w = mix(tone * 0.5, sky_tone, clamp(0.12 + 0.6 * f + r2 * 0.9, 0.0, 1.0));
        c = mix(c, w, smoothstep(0.35, 0.65, extra.y));
    }
    ALBEDO = clamp(c, 0.0, 1.0);      // (this renderer works in the colours as seen; no conversion)
    ROUGHNESS = rough;
    FOG = misty;
}
