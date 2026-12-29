// Gloss paint, for any car (note N54). Everything that is painted wears it: CarWear.painted(rig), the stripes and the liveries' panels.
// Why a shader of its own: in this renderer a smooth surface mirrors the sky picture of the scene, and that is 64 pixels of pale haze on the road and a dark ceiling in the garage.
// Neither has what makes paint look wet: a bright band low in the sky for the hood and the roof, and dark ground for the sides. So the paint brings its own surroundings, a few
// colours and heights (scripts/car_paint.gd), and hands them to the engine as RADIANCE. No picture is needed for it, no extra draw call, and nothing a phone could draw differently.
// NEAR: the garage and the screens after a run, with the dirt that only they show (scripts/car_wear.gd). The road never pays for it.
uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;      // the car's own paint picture: chips, streaks, and the dust low on the body
uniform float striped = 0.0;                 // 1 where the colours of stripes are in the corners of the mesh
uniform float deep = 0.8;                    // paint under a clear coat is darker ...
uniform float deep_pale = 0.8;               // ... a pale colour by this much: the garage's lamps burn white paint out, and then no shine can be seen on it
uniform float rich = 1.15;                   // ... and stronger in colour than the same paint without (a yellow only a little: it would turn orange)
uniform float rough = 0.24;                  // how broad the highlights of the lamps and the sun are
uniform float coat = 0.5;                    // how much it mirrors looking straight at it (0.5 = real lacquer)
uniform float veil = 0.0;                    // how much of the colour the shine takes away on a panel seen at a flat angle (a pale hood, not a pale blue one)
uniform float sides = 1.0;                   // how much of what it mirrors is left on panels that stand upright: flat ones are all one piece of sky, which lies on them like a film
uniform float graze = 1.0;                   // how much of what it mirrors is left looking along it: less keeps the hood blue from the driver's seat
uniform float tint = 0.0;                    // how far what it mirrors takes on the paint's own colour, unless that is a blue: white light on red paint is pink, and on yellow paint cream
uniform sampler2D dust_map : filter_linear, repeat_enable, hint_default_black;      // how much dust lies at each height of the panel, read off the paint's own picture (CarPaint.dust_of)
uniform float uneven = 0.05;                 // how far its edge wavers
uniform vec3 dust : source_color = vec3(0.45, 0.36, 0.28);
uniform float dusty = 0.0;                   // how far the dust on the body is dust on top of the paint, dull and with a colour of its own, not only darker paint
uniform float filth = 0.0;                   // 0 on a whole car, 1 on one that is badly worn: takes the shine away

uniform vec3 sky_high : source_color = vec3(0.3, 0.45, 0.7);
uniform vec3 sky_low : source_color = vec3(0.9, 0.9, 0.92);
uniform vec3 land : source_color = vec3(0.35, 0.3, 0.25);
uniform vec3 under : source_color = vec3(0.05, 0.05, 0.05);
uniform vec4 bands = vec4(0.05, 0.55, 0.35, 1.0);                   // how soft the horizon is, how high the bright band reaches, how far down the land does, how bright all of it is
uniform vec4 line : source_color = vec4(1.0, 0.97, 0.92, 0.0);      // a brighter line right over the horizon (a = how bright): what runs along the shoulders
uniform float line_high = 0.07;
uniform vec4 streak : source_color = vec4(1.0, 0.97, 0.92, 0.0);    // light from one way, low to half way up (a = how bright): what lies along the trunk lid, the roof and the hood
uniform vec2 streak_way = vec2(0.0, -1.0);
uniform float streak_slim = 30.0;

// what stands on this panel and is mirrored in it: the engine in the hood. A box in the panel's own space, no more (a = 0: nothing)
uniform vec3 block_from = vec3(0.0);
uniform vec3 block_to = vec3(0.0);
uniform vec4 block : source_color = vec4(0.5, 0.5, 0.52, 0.0);
varying vec3 at;
varying float upright;

#ifdef NEAR
uniform sampler2D grime : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grime_mask : filter_nearest;      // one grey point, how much there is (CarWear.soil)
uniform float grime_size = 0.75;
varying vec3 side;
#endif

void vertex() {
    at = VERTEX;
    upright = abs(NORMAL.z);      // (a car's own z goes across it)
#ifdef NEAR
    side = pow(abs(NORMAL), vec3(1.0));
    side /= dot(side, vec3(1.0));
#endif
}

vec3 mirrored(vec3 r) {
    vec3 up = mix(sky_low, sky_high, smoothstep(0.0, bands.y, r.y));
    vec3 down = mix(land, under, smoothstep(0.0, bands.z, -r.y));
    vec3 c = mix(down, up, smoothstep(-bands.x, bands.x, r.y));
    c += line.rgb * line.a * smoothstep(0.0, line_high, r.y) * (1.0 - smoothstep(line_high, line_high * 2.2, r.y));
    c += streak.rgb * streak.a * pow(max(dot(normalize(r.xz + vec2(0.0001)), streak_way), 0.0), streak_slim) * smoothstep(0.05, 0.4, r.y) * (1.0 - smoothstep(0.5, 0.9, r.y));
    return c * bands.w;
}

void fragment() {
    vec3 m = texture(map, UV).rgb;
    vec3 c = color.rgb * mix(vec3(1.0), COLOR.rgb, striped);
    float pale = dot(c, vec3(0.299, 0.587, 0.114));
    float yellow = clamp((min(c.r, c.g) - c.b) / max(max(c.r, c.g), 0.001), 0.0, 1.0);
    c = max(mix(vec3(pale), c, mix(mix(rich, 1.0, 0.8 * yellow), 1.0, filth)), vec3(0.0)) * mix(mix(deep, deep_pale, smoothstep(0.25, 0.7, pale)), 1.0, filth) * m;      // (under dirt the colour is what it is on the matte car)
    float most = max(max(c.r, c.g), max(c.b, 0.001));
    float warm = tint * clamp((max(c.r, c.g) - c.b) / most, 0.0, 1.0);      // nothing on every blue, grey, black and white
    vec3 own = mix(vec3(1.0), c / most, warm);
    float d = texture(dust_map, vec2(0.5, UV.y + uneven * (0.5 + 0.5 * sin(UV.x * 31.0 + 1.3) * sin(UV.x * 83.0)))).r * dusty;
    c = mix(c, dust, d);
#ifdef NEAR
    vec3 q = at * grime_size * vec3(1.0, -1.0, 1.0);
    vec4 g = texture(grime, q.xy) * side.z + texture(grime, q.xz) * side.y + texture(grime, q.zy * vec2(-1.0, 1.0)) * side.x;
    float lies = g.a * texture(grime_mask, vec2(0.5)).r;
    c = mix(c, g.rgb, lies);
    d = max(d, min(1.0, lies * 1.6));
#endif
    float shine = (1.0 - d) * (1.0 - 0.75 * filth);
    vec3 base = c;
    ROUGHNESS = mix(0.85, rough + 0.25 * filth, 1.0 - d);
    SPECULAR = mix(0.2, coat, shine) * mix(1.0, sides, smoothstep(0.75, 0.97, upright));
    METALLIC = 0.0;
    vec3 n = NORMAL;
    float facing = dot(n, VIEW);
    ALBEDO = base * (1.0 - veil * (1.0 - warm) * (1.0 - 0.6 * smoothstep(0.25, 0.7, pale)) * shine * pow(1.0 - clamp(facing, 0.0, 1.0), 2.0));
    if (facing < 0.02) n = normalize(n + VIEW * (0.02 - facing));      // (at the very edge of a panel its normal can point away from the eye: that gave a row of bright dots)
    vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
    vec3 seen = mirrored(r);
    // where a thin bevel turns over within a pixel or two, one pixel would mirror the sky and the next the road: a row of dots that flickers as the car moves. There it shows the middle of both
    seen = mix(seen, mix(land, sky_low, 0.35) * bands.w * 0.7, smoothstep(0.2, 0.8, length(fwidth(NORMAL))));
    if (block.a > 0.0) {
        vec3 way = (vec4(r, 0.0) * MODEL_MATRIX).xyz;      // (the other way round: into the panel's space)
        vec3 a = (block_from - at) / way;
        vec3 b = (block_to - at) / way;
        vec3 lo = min(a, b);
        vec3 hi = max(a, b);
        float in_ = max(max(max(lo.x, lo.y), lo.z), 0.0);
        float out_ = min(min(hi.x, hi.y), hi.z);
        float rib = 0.75 + 0.25 * sin((at.x + way.x * in_) * 95.0);
        seen = mix(seen, block.rgb * rib, smoothstep(0.0, 0.07, out_ - in_) * block.a * exp(-in_ * 0.9));
    }
    RADIANCE = vec4(seen * own * mix(graze, 1.0, smoothstep(0.0, 0.4, facing)) * mix(0.12, 1.0, shine), 1.0);
}
