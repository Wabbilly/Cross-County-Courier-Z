// The sky of a run: a gradient, the sun's glow, clouds, and the far country along the horizon (mountains, mesas, a skyline), painted round the whole circle so
// it turns as the road turns and tips as the road climbs (Environment.sky_rotation, set by scripts/run_scenery.gd). Two looks at a time, mixed while one changes into the other. Nothing here costs a draw call beyond the sky itself.
shader_type sky;

uniform vec3 top : source_color = vec3(0.2, 0.4, 0.7);
uniform vec3 middle : source_color = vec3(0.4, 0.55, 0.75);
uniform vec3 low : source_color = vec3(0.75, 0.7, 0.6);            // the haze at the horizon, the same as the fog
uniform vec3 under : source_color = vec3(0.4, 0.35, 0.25);
uniform vec3 glow : source_color = vec3(1.0, 0.9, 0.7);
uniform float glow_size = 0.35;
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_dark : source_color = vec3(0.55, 0.58, 0.62);
uniform sampler2DArray clouds : filter_linear, repeat_enable;
uniform sampler2DArray far_land : filter_linear, repeat_enable;
uniform vec4 pick = vec4(0.0);            // clouds a, clouds b, far land a, far land b
uniform vec2 cover = vec2(0.6, 0.6);
uniform vec2 near_haze = vec2(0.0);       // how much the far land sinks into the haze
uniform vec3 tint_a = vec3(1.0);
uniform vec3 tint_b = vec3(1.0);
uniform float turn = 0.0;                 // the two looks mixed, 0..1
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);      // (given, not read from the lamp: a sky that reads lamps is painted anew whenever one turns)
uniform vec3 air : source_color = vec3(0.7, 0.68, 0.62);      // the colour of the haze, what the land has turned into where it ends
uniform vec2 fog_ends = vec2(690.0, 1.5);   // where the haze is complete, and its curve: the same as the fog's
uniform float drift = 0.0;                // how far round the clouds are turned (0..1)

vec4 land(vec3 uv, vec3 tint, float haze) {
    vec4 l = textureLod(far_land, uv, 0.0);
    return vec4(l.rgb * tint, l.a * (1.0 - haze));
}

void sky() {
    vec3 e = EYEDIR;
    float h = e.y;
    vec3 c = mix(middle, top, smoothstep(0.12, 0.75, h));
    c = mix(low, c, smoothstep(0.0, 0.30, h));
    float s = max(0.0, dot(normalize(e * vec3(1.0, 0.8, 1.0)), normalize(to_sun * vec3(1.0, 0.8, 1.0))));
    c += glow * (pow(s, 90.0) * 0.55 + pow(s, 7.0) * glow_size * 0.5);
    float az = atan(e.x, -e.z) / TAU + 0.5;
    if (h > 0.0) {
        float up = asin(clamp(h, 0.0, 1.0)) / (PI * 0.5);
        vec3 u = vec3(az + drift, 1.0 - up, 0.0);
        vec2 k = mix(textureLod(clouds, vec3(u.xy, pick.x), 0.0).rg * vec2(1.0, cover.x), textureLod(clouds, vec3(u.xy, pick.y), 0.0).rg * vec2(1.0, cover.y), turn);
        vec3 cl = mix(cloud_dark, cloud_light, k.x) + glow * pow(s, 5.0) * 0.15;
        c = mix(c, mix(cl, low, 1.0 - smoothstep(0.0, 0.22, h)), clamp(k.y, 0.0, 1.0) * smoothstep(0.015, 0.12, h));
    }
    c = mix(air, c, smoothstep(0.0, 0.07, h));      // at the horizon the sky has the colour of the haze, so there is no line where the land ends
    if (h < 0.0) {      // below it plain country goes on for ever, and into the haze like the real one (seen where the land is not laid: far down a dip, and behind the car)
        float gone = pow(smoothstep(0.0, fog_ends.x, 25.0 / max(-h, 0.0001)), fog_ends.y);      // (as if seen from 25 m up: the road often lies above it)
        c = mix(under, air, gone);
    }
    float el = degrees(asin(clamp(h, -1.0, 1.0)));
    if (el < 11.2 && el > -1.5) {      // the far land: a strip from -1.5 to +11.3 degrees, twice round the circle. Its foot melts into the haze
        float v = 1.0 - (el + 1.5) / 12.8;
        vec4 a = land(vec3(az * 2.0, v, pick.z), tint_a, near_haze.x);
        vec4 b = land(vec3(az * 2.0, v, pick.w), tint_b, near_haze.y);
        float foot = smoothstep(-1.2, 1.0, el);
        c = mix(c, a.rgb, a.a * foot * (1.0 - smoothstep(0.35, 0.65, turn)));
        c = mix(c, b.rgb, b.a * foot * smoothstep(0.35, 0.65, turn));
    }
    COLOR = c;
}
