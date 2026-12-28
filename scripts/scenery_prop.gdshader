// Everything that stands beside the road (scripts/run_scenery.gd). One picture sheet for all of it: walls, rock, bark, metal and signs in "solid",
// leaves, grass and wire in "leaf" (layers from 100 up). Models come from tools/scenery_pipeline: COLOR = paint and baked corner shade, alpha = how much
// of the instance's tint it takes; UV2.x = layer, UV2.y = variant + 16 if the picture is picked per instance.
// Three kinds are made of this file by putting a line where //LEAF// stands: LEAF (cut-out pictures), FAR (tall things that are seen from far off) and plain.
// INSTANCE_CUSTOM: x variant shown, y which billboard, z blue * 31 * 2 + lower half of the sheet, w red * 31 * 32 + green * 31.
//LEAF//
shader_type spatial;
#ifdef LEAF
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#else
render_mode world_vertex_coords, specular_disabled;
#endif
#include "res://scripts/road_bend.gdshaderinc"

uniform sampler2DArray solid : filter_linear_mipmap, repeat_enable;
#ifdef LEAF
uniform sampler2DArray leaf : filter_linear_mipmap, repeat_disable;
#endif
uniform float rigid = 0.0;        // 1 = moved onto the bends as one piece (big rocks, towers); 0 = follows them along its length (fences, wires)
uniform float ahead = 420.0;      // this far off it is still folded into the ground
uniform float rise = 45.0;        // and it takes this many metres to come up
uniform vec2 skirt = vec2(0.0);   // metres its lowest corners reach further down, and how high those corners are in the model
#ifdef LEAF
uniform vec3 swap = vec3(106.0, 134.0, 0.0);      // where the full model (z = 1) and the simple one (z = 2) change over
varying flat float share;         // how much of the simple one is seen
uniform float drape = 0.0;        // 1 = every corner lies on the ground under it (walls of trees): read from the land's own picture, see scripts/scenery_land.gdshader
uniform sampler2D shape : filter_nearest, repeat_disable;
uniform float cols[31];           // how far out the columns of the land are, the same on both sides (RunLand.HALF)
uniform int first = 0;
uniform int rows = 110;
uniform int tall = 113;
uniform float z0 = 0.0;
uniform float row = 8.0;

float ground(vec2 at) {      // on the very triangle of the land that is drawn there, as RunLand.drawn() works it out
    float ax = clamp(abs(at.x), cols[0], cols[30]);
    int q = 0;
    for (int k = 16; k > 0; k /= 2) if (q + k < 30 && cols[q + k] <= ax) q += k;
    float u = (ax - cols[q]) / (cols[q + 1] - cols[q]);
    int c0 = at.x > 0.0 ? 31 + q : 29 - q;      // the column to its left, and how far it is from there to the next one
    if (at.x <= 0.0) u = 1.0 - u;
    float f = clamp((z0 - at.y) / row, 0.0, float(rows) - 1.001);
    int r = int(f);
    float t = fract(f);
    int r0 = (r + first) % tall;
    int r1 = (r + 1 + first) % tall;
    float a = texelFetch(shape, ivec2(c0, r0), 0).y;
    float b = texelFetch(shape, ivec2(c0 + 1, r0), 0).y;
    float c = texelFetch(shape, ivec2(c0, r1), 0).y;
    float e = texelFetch(shape, ivec2(c0 + 1, r1), 0).y;
    if ((r + c0) % 2 == 0) return u + t <= 1.0 ? a + u * (b - a) + t * (c - a) : e + (1.0 - u) * (c - e) + (1.0 - t) * (b - e);
    return t >= u ? a + t * (c - a) + u * (e - c) : a + u * (b - a) + t * (e - b);
}
#endif
uniform float sway = 0.0;

#ifdef FAR
// Tall far things have a haze of their own. The land goes into the haze altogether where it ends; a tower that did the same would stand as a pale shape before the
// darker mountains painted behind it. So only its foot is in that haze, higher up the air is as clear as it is for the mountains, and at the end it dissolves.
uniform vec3 air : source_color = vec3(0.7);
uniform vec3 fog_ends = vec3(690.0, 1.5, 0.001);      // where the haze of the land is complete, its curve, and how thick plain air is
uniform vec2 gone = vec2(560.0, 685.0);               // it dissolves between these two distances
uniform float clear = 16.0;                           // metres over its foot where the haze of the land ends
varying float hazy;
varying flat float left;
#endif

varying vec3 tone;
varying flat int layer;
varying flat float fine;            // how much thin things are thickened when they get small (grass, twigs, wire; hardly at all for crowns and forest walls)

void vertex() {
    int f = int(UV2.y + 0.5);
    int kind = f % 16;
    layer = int(UV2.x + 0.5);
    vec3 foot = MODEL_MATRIX[3].xyz;
    int zc = int(INSTANCE_CUSTOM.z + 0.5);
    int wc = int(INSTANCE_CUSTOM.w + 0.5);
    if (f >= 16) {
        layer += int(INSTANCE_CUSTOM.y + 0.5);
        if (zc % 2 == 1) UV.y += 0.5;
    }
    fine = layer == 104 || layer == 112 || layer == 119 || layer == 120 || layer == 123 ? 0.3 : (layer >= 107 && layer <= 118 ? 0.16 : (layer >= 121 ? 0.0 : 0.07));
    vec3 tint = vec3(float(wc / 32), float(wc % 32), float(zc / 2)) / 31.0;
    tone = COLOR.rgb * mix(vec3(1.0), tint, COLOR.a) * 2.0;
    float up = smoothstep(ahead, ahead - rise, -foot.z);
    if (kind != 0 && kind != int(INSTANCE_CUSTOM.x + 0.5)) VERTEX = foot;
    if (skirt.x > 0.0 && VERTEX.y - foot.y < skirt.y * length(MODEL_MATRIX[1].xyz) + 0.3) VERTEX.y -= skirt.x;
    VERTEX.y = foot.y + (VERTEX.y - foot.y) * up;
#ifdef LEAF
    if (drape > 0.5) VERTEX.y += ground(VERTEX.xz);
    share = swap.z > 0.5 ? smoothstep(swap.x, swap.y, -foot.z) : 0.0;
#endif
    if (sway > 0.0) VERTEX.x += sin(TIME * 1.7 + foot.x * 1.3 + foot.z * 0.0 + VERTEX.y) * sway * max(0.0, VERTEX.y - foot.y) * 0.02;
    vec3 at = mix(VERTEX, foot, rigid);
    vec3 b = road_bend(at.z);
    VERTEX.x += b.x * (1.0 - smoothstep(220.0, 440.0, abs(at.x)));
#ifdef FAR
    float dist = length(vec3(VERTEX.x, VERTEX.y + b.y, VERTEX.z) - CAMERA_POSITION_WORLD);
    hazy = mix(pow(smoothstep(0.0, fog_ends.x, dist), fog_ends.y), 1.0 - exp(-dist * fog_ends.z), smoothstep(0.0, clear, VERTEX.y - foot.y));
    left = 1.0 - smoothstep(gone.x, gone.y, -foot.z);
#endif
    VERTEX.y += rigid > 0.5 ? road_bend(VERTEX.z).y : b.y;      // up and down it always follows the ground under it, so a long rock never leaves a dip
}

void fragment() {
#ifdef FAR
    if (left < 0.999 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) >= left) discard;
    FOG = vec4(air, hazy);
#endif
#ifdef LEAF
    vec4 t;
    if (layer >= 100) {
        t = texture(leaf, vec3(UV, float(layer - 100)));
        float far = length(fwidth(UV)) * 512.0;      // thin things stay whole when they get small
        if (t.a * (1.0 + clamp(log2(max(far, 1.0)), 0.0, 4.0) * fine) < 0.45) discard;
        if (swap.z > 0.5) {      // the two share the pixels between them
            float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
            if (swap.z < 1.5 ? grain < share : grain >= share) discard;
        }
    } else {
        t = texture(solid, vec3(UV, float(layer)));
    }
#else
    vec4 t = texture(solid, vec3(UV, float(layer)));
#endif
#ifdef LEAF
    if (!FRONT_FACING) NORMAL = -NORMAL;      // leaves are lit by the way the whole plant bulges, whichever side is seen
#endif
    ALBEDO = clamp(tone * t.rgb, 0.0, 1.0);
    ROUGHNESS = 1.0;
}
