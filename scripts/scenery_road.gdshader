// The road's own surface (scripts/run_land.gd): grain that streams past, wheel tracks, oil down the middle of each lane, cracks, tar, worn lines and what the
// wind has blown over its edges. Everything comes from one picture of four greys: grain, cracks, stains, paint wear.
shader_type spatial;
render_mode world_vertex_coords, specular_disabled;
#include "res://scripts/road_bend.gdshaderinc"
#include "res://scripts/haze.gdshaderinc"

uniform sampler2D tarmac : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tone = vec3(0.33);            // these follow the country (CFG.scenery, "road" of each look)
uniform vec3 dust = vec3(0.45, 0.4, 0.3);
uniform float dusty = 0.4;
uniform float cracked = 0.5;
uniform float slabs = 0.0;                 // 1 = poured concrete with joints
uniform float wet = 0.0;
uniform float fresh = 0.75;                // how much of the paint is left
uniform vec3 sky_tone = vec3(0.5);
uniform vec4 lines = vec4(7.05, 3.7, 12.0, 3.2);      // edge line, lane line, dash every, dash length
uniform vec3 yellow = vec3(0.83, 0.62, 0.17);
uniform vec3 white = vec3(0.87, 0.86, 0.82);
uniform float relief = 4.0;

uniform float along = 0.0;                 // the car's metre along the road, round and round at 1600 (RunBend.along)

varying vec2 at;

void vertex() {
    vec3 b = road_bend(VERTEX.z);
    at = vec2(VERTEX.x, along - VERTEX.z);
    VERTEX.x += b.x;
    VERTEX.y += b.y;
    NORMAL = normalize(NORMAL + vec3(0.0, 0.0, b.z * relief * NORMAL.y));
    misty = haze(haze_at(length(VERTEX - CAMERA_POSITION_WORLD)), tone);
}

float band(float x, float half_w, float soft) { return 1.0 - smoothstep(half_w - soft, half_w + soft, abs(x)); }

void fragment() {
    vec4 a = texture(tarmac, at / 4.0);
    vec4 b = texture(tarmac, at.yx / 32.0 + vec2(0.2, 0.4));
    vec4 c = texture(tarmac, vec2(at.x / 16.0 + 0.35, at.y / 32.0));
    float lane = mod(at.x + lines.y * 2.0, lines.y) - lines.y * 0.5;      // metres from the middle of its lane
    float tracks = band(abs(lane) - 0.85, 0.42, 0.34);
    float oil = band(lane, 0.28, 0.3) * (0.4 + 0.9 * b.b);
    vec3 t = tone * (0.45 + 1.1 * a.r) * (0.78 + 0.44 * b.b);
    t *= 1.0 - 0.13 * tracks - 0.2 * oil;
    float split = max(c.g, texture(tarmac, at / vec2(8.0, 16.0) + 0.5).g * 0.5 * step(0.62, b.b)) * smoothstep(1.0 - cracked, 1.25 - cracked, c.b + 0.25);
    t *= 1.0 - 0.34 * split;
    if (slabs > 0.01) {
        float soft = max(0.02, fwidth(at.y));
        float j = max(band(mod(at.y, 5.0) - 2.5, 0.025, soft), band(lane + (lane > 0.0 ? -lines.y * 0.5 : lines.y * 0.5), 0.03, 0.02));
        t *= 1.0 - 0.5 * slabs * j;
        t *= 1.0 + slabs * 0.16 * (fract(sin(floor(at.y / 5.0) * 12.9898 + floor((at.x + 7.4) / lines.y) * 78.233) * 43758.5) - 0.5);
    }
    float sx = max(0.02, fwidth(at.x));
    float worn = smoothstep(0.95 - fresh, 1.25 - fresh, a.a * 0.6 + b.a * 0.4 + 0.12) * (1.0 - 0.75 * split);
    float dash = step(mod(at.y, lines.z), lines.w) * max(max(band(at.x, 0.08, sx), band(at.x - lines.y, 0.08, sx)), band(at.x + lines.y, 0.08, sx));
    t = mix(t, white * (0.7 + 0.5 * a.r), max(dash, band(at.x - lines.x, 0.09, sx)) * worn);
    t = mix(t, yellow * (0.7 + 0.5 * a.r), band(at.x + lines.x, 0.09, sx) * worn);
    float blown = smoothstep(0.55, 1.0, b.b * 0.8 + c.b * 0.35 + smoothstep(4.5, 7.4, abs(at.x)) * 0.5 - (1.0 - dusty) * 0.75) * (0.55 + 0.45 * a.r);
    t = mix(t, dust, blown * 0.75);
    if (wet > 0.01) {
        float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
        float pool = smoothstep(0.5, 0.75, b.b + tracks * 0.12);
        t = mix(t * (1.0 - 0.35 * wet), sky_tone, wet * (0.12 + 0.6 * f) * (0.35 + 0.65 * pool));
    }
    ALBEDO = clamp(t, 0.0, 1.0);
    ROUGHNESS = 1.0;
    FOG = misty;
}
