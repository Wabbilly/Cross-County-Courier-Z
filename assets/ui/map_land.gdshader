shader_type canvas_item;
// The country as a cut-out plate: rust where the car cannot go, dull steel where fuel stops get it, polished steel on one tank.
// "zone" holds how close each spot is to a road in reach: upper half one tank, lower half with stops (1 on the road, 0 at "fade" away).
uniform sampler2D rust : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dull : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D pol : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D zone : filter_linear, repeat_disable;
uniform vec4 area;          // the part of the map "zone" covers: x, y, width, height
uniform float zoom = 1.0;   // layout units per map unit
uniform float tile = 430.0; // size of the metal's pattern on screen
uniform float reach = 9.0;  // half the width of a strip in reach, map units
uniform float fade = 20.0;
varying vec2 at;

void vertex() { at = VERTEX; }

// The pattern keeps its size on screen: two sizes of it are mixed while zooming, so it never blurs or swims.
vec3 metal(sampler2D t, float low, float mixed) {
    return mix(texture(t, at * low / tile).rgb, texture(t, at * low * 2.0 / tile).rgb, mixed);
}

// A soft look at the range picture, so its pixels do not show along the edges when zoomed in.
float near_road(vec2 uv) {
    vec2 d = 0.9 / vec2(textureSize(zone, 0));
    return (texture(zone, uv + d).r + texture(zone, uv - d).r + texture(zone, uv + vec2(d.x, -d.y)).r + texture(zone, uv + vec2(-d.x, d.y)).r) * 0.25;
}

void fragment() {
    float z = log2(zoom);
    float low = exp2(floor(z));
    float mixed = smoothstep(0.0, 1.0, fract(z));
    vec2 uv = (at - area.xy) / area.zw;
    float one = (1.0 - near_road(vec2(uv.x, uv.y * 0.5))) * fade - reach;         // map units outside the strip
    float far = (1.0 - near_road(vec2(uv.x, uv.y * 0.5 + 0.5))) * fade - reach;
    float rim = min(4.5, (fade - reach) * zoom * 0.6);                                    // never wider than what the picture knows
    one *= zoom;
    far *= zoom;                                                                          // now in layout units
    vec3 c = metal(rust, low, mixed);
    c = mix(c, vec3(0.03, 0.02, 0.015), 0.8 * smoothstep(rim, rim * 0.2, far) * step(0.0, far));      // the edge of the cut
    c = mix(c, metal(dull, low, mixed), smoothstep(0.6, -0.6, far));
    c = mix(c, vec3(0.03, 0.02, 0.015), 0.85 * smoothstep(rim, rim * 0.6, abs(one)));
    c = mix(c, metal(pol, low, mixed) * 1.12, smoothstep(0.6, -0.6, one));
    c = mix(c, vec3(0.94, 0.90, 0.80), smoothstep(1.6, 0.7, abs(one + 1.0)));
    COLOR = vec4(c, 1.0);
}
