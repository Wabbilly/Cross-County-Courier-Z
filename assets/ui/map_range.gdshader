shader_type canvas_item;
render_mode blend_mul;
// Yellow highlighter along the roads the car can reach: strong for one tank, faint where it takes fuel stops.
// "zone" holds how close each spot is to a road in reach: upper half one tank, lower half with stops (1 on the road, 0 at "fade" away).
uniform sampler2D zone : filter_linear, repeat_disable;
uniform vec4 area;          // the part of the map "zone" covers: x, y, width, height
uniform float zoom = 1.0;   // layout units per map unit
uniform float reach = 9.0;  // half the width of the marker, map units
uniform float fade = 20.0;
varying vec2 at;

void vertex() { at = VERTEX; }

// A soft look at the range picture, so its pixels do not show along the edges when zoomed in.
float near_road(vec2 uv) {
    vec2 d = 0.9 / vec2(textureSize(zone, 0));
    return (texture(zone, uv + d).r + texture(zone, uv - d).r + texture(zone, uv + vec2(d.x, -d.y)).r + texture(zone, uv + vec2(-d.x, d.y)).r) * 0.25;
}

vec3 marker(float outside, vec3 ink) {      // a felt tip leaves a slightly darker edge
    float on = smoothstep(0.8, -0.8, outside);
    float rim = smoothstep(3.0, 0.5, abs(outside + 1.4));
    return mix(vec3(1.0), ink * (1.0 - 0.10 * rim), on);
}

void fragment() {
    vec2 uv = (at - area.xy) / area.zw;
    float one = ((1.0 - near_road(vec2(uv.x, uv.y * 0.5))) * fade - reach) * zoom;
    float far = ((1.0 - near_road(vec2(uv.x, uv.y * 0.5 + 0.5))) * fade - reach) * zoom;
    vec3 c = marker(far, vec3(1.0, 0.955, 0.66));
    COLOR = vec4(mix(c, marker(one, vec3(1.0, 0.89, 0.27)), smoothstep(0.8, -0.8, one)), 1.0);
}
