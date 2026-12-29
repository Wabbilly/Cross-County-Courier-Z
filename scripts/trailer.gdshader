// The towed trailers and what is on them (tools/trailers; handed out by scripts/road_prop.gd). Two pictures with the same squares: "skin" is the colour, "shape" holds bumps (red, green),
// roughness (blue) and how much of the trailer's own paint a point takes (alpha). Corners: COLOR = colour times baked corner shade, its alpha = share of the paint; UV2.x = which
// square (and a quarter more if it is metal); UV2.y = how worn it is there. Wear brings rust through metal and dirt onto the rest: in those two squares alpha says where it starts.
// A load that is knocked about (burnt) wears the whole trailer.
shader_type spatial;

uniform sampler2DArray skin : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray shape : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float burnt = 0.0;

const float RUST = 2.0;
const float MUD = 19.0;
const vec3 DUST = vec3(0.63, 0.55, 0.46);

varying vec3 tone;
varying vec4 old;      // wear, how much it faces up, share of the paint, shade alone
varying flat vec2 squares;

void vertex() {
    float square = floor(UV2.x + 0.1);
    squares = vec2(square, UV2.x - square > 0.12 ? RUST : MUD);
    tone = COLOR.rgb;
    old = vec4(UV2.y + burnt * 0.5, clamp(NORMAL.y * 2.0 - 1.0, 0.0, 1.0), COLOR.a, sqrt(max(tone.r, max(tone.g, tone.b))));
}

void fragment() {
    vec4 s = texture(shape, vec3(UV, squares.x));
    vec4 r = texture(shape, vec3(UV, squares.y));
    vec3 c = texture(skin, vec3(UV, squares.x)).rgb * mix(vec3(1.0), tint * 1.25, s.a * old.z) * tone;
    float k = smoothstep(0.0, 0.16, r.a - 1.0 + old.x * 1.16);
    c = mix(c, texture(skin, vec3(UV, squares.y)).rgb * old.w, k);
    c = mix(c, DUST * old.w, old.y * (0.10 + 0.30 * (1.0 - r.a)));
    c *= 1.0 - 0.25 * burnt;
    c *= 1.5 + 0.3 * c;
    ALBEDO = c / (1.0 + 0.95 * c);      // (the road and the land beside it are painted paler than life: this lifts its darks to sit among them and keeps white paint from glaring in the sun)
    ROUGHNESS = mix(s.b, r.b, k);
    SPECULAR = 0.3;
    NORMAL_MAP = vec3(mix(s.rg, r.rg, k), 1.0);
}
