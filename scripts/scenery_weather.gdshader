// Rain, snow, blown dust and drifting mist (scripts/run_weather.gd): one mesh of loose squares, one draw call, nothing at all while the air is clear.
// They live in a box that travels with the camera: whatever leaves it on one side comes in on the other.
// UV2.x = what a square is: 0 drop or flake, 1 dust, 2 mist. UV2.y = its rank: the stronger the weather, the more ranks are out. COLOR = where in the box.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
#include "res://scripts/road_bend.gdshaderinc"

uniform float rain = 0.0;
uniform float snow = 0.0;
uniform float dust = 0.0;
uniform float mist = 0.0;
uniform float gone = 0.0;          // metres driven, round and round
uniform float speed = 30.0;        // metres a second
uniform vec3 drop_tone = vec3(0.8, 0.85, 0.9);
uniform vec3 dust_tone = vec3(0.8, 0.7, 0.55);
uniform vec3 mist_tone = vec3(0.8, 0.85, 0.85);

varying float there;
varying flat float kind;

void vertex() {
    kind = UV2.x;
    float cold = snow > rain ? 1.0 : 0.0;
    float much = kind < 0.5 ? max(rain, snow) : (kind < 1.5 ? dust : mist);
    vec3 cam = CAMERA_POSITION_WORLD;
    vec3 box = kind < 0.5 ? vec3(22.0, 11.0, 34.0) : (kind < 1.5 ? vec3(44.0, 2.2, 70.0) : vec3(110.0, 3.0, 150.0));
    vec3 blow = kind < 0.5 ? (cold > 0.5 ? vec3(1.6, -2.6, 0.0) : vec3(0.8, -15.0, 0.0)) : (kind < 1.5 ? vec3(9.0, 0.0, 0.0) : vec3(0.5, 0.0, 0.0));
    vec3 mid = vec3(cam.x, kind < 0.5 ? cam.y + 1.0 : box.y * 0.5 + 0.1, cam.z - box.z * 0.5 + 1.0);      // all of it ahead
    vec3 p = COLOR.rgb * box * 3.0 + blow * TIME + vec3(0.0, 0.0, gone);
    if (kind < 0.5 && cold > 0.5) p.x += sin(TIME * 2.0 + COLOR.r * 40.0) * 0.4;
    p = mod(p - mid + box * 0.5, box) - box * 0.5 + mid;
    float out_ = step(UV2.y, much);
    vec2 c = UV - 0.5;
    vec3 side = vec3(1.0, 0.0, 0.0);
    vec3 up = vec3(0.0, 1.0, 0.0);
    if (kind < 0.5) {
        if (cold > 0.5) {
            p += (side * c.x + up * c.y) * (0.05 + 0.0035 * length(p - cam)) * (0.7 + COLOR.g);
        } else {      // a streak along the way it falls past a moving car
            vec3 way = blow + vec3(0.0, 0.0, speed);
            vec3 across = normalize(cross(way, p - cam));
            p += way * 0.022 * c.y + across * c.x * (0.014 + 0.0022 * length(p - cam));
        }
        there = out_ * smoothstep(0.8, 3.5, length(p - cam)) * (1.0 - smoothstep(20.0, 32.0, length(p - cam)));
    } else if (kind < 1.5) {
        side = normalize(vec3(cam.z - p.z, 0.0, p.x - cam.x) + vec3(0.001, 0.0, 0.0));      // it faces you: seen from the gun it lay lengthwise, and a bank or a wreck cut it off along a straight line
        p += side * c.x * (5.0 + 4.0 * COLOR.g) + up * c.y * (0.5 + 0.7 * COLOR.b);
        there = out_ * smoothstep(5.0, 12.0, length(p - cam)) * (1.0 - smoothstep(50.0, 68.0, length(p - cam)));
    } else {
        p.x += sign(p.x) * 15.0;      // beside the road, never over it
        p += side * c.x * (26.0 + 14.0 * COLOR.g) + up * c.y * 3.4;
        there = out_ * smoothstep(24.0, 44.0, length(p - cam)) * (1.0 - smoothstep(110.0, 146.0, length(p - cam)));
    }
    vec3 b = road_bend(p.z);
    p.xy += b.xy;
    VERTEX = p;
}

void fragment() {
    vec2 c = abs(UV - 0.5) * 2.0;
    float soft = kind < 0.5 && snow <= rain ? (1.0 - smoothstep(0.5, 1.0, max(c.x, c.y * c.y))) : pow(clamp(1.0 - dot(c, c), 0.0, 1.0), 1.5);
    ALBEDO = kind < 0.5 ? drop_tone : (kind < 1.5 ? dust_tone : mist_tone);
    ALPHA = soft * there * (kind < 0.5 ? (snow > rain ? 0.9 : 0.42) : (kind < 1.5 ? 0.55 : 0.5));
}
