shader_type canvas_item;
// The paper over the print: its grain, and the creases from folding. Drawn as faint black or white, so the print shows through.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec2 pan;
uniform float zoom = 1.0;
uniform vec2 screen = vec2(390.0, 844.0);
uniform vec2 fold = vec2(162.5, 203.0);     // a panel of the folded map, map units
uniform vec4 sheet;                          // where the paper is: x, y, right, bottom

float crease(float d, float wobble) { return exp(-abs(d + wobble) * 0.55); }

void fragment() {
    vec2 p = UV * screen;
    vec2 at = (p - pan) / zoom;
    float z = log2(zoom);
    float low = exp2(floor(z));
    float g = mix(texture(grain, at * low / 520.0).r, texture(grain, at * low * 2.0 / 520.0).r, smoothstep(0.0, 1.0, fract(z))) - 0.5;
    vec2 q = at / fold;
    vec2 d = (q - floor(q + 0.5)) * fold * zoom;            // layout units to the nearest fold
    vec2 way = mod(floor(q + 0.5), 2.0) * 2.0 - 1.0;        // folded up or down, turn about
    float rough = g * 9.0;
    float shade = g * 1.15;
    shade += way.x * sign(d.x) * 0.085 * exp(-abs(d.x) / 16.0) + way.y * sign(d.y) * 0.075 * exp(-abs(d.y) / 16.0);
    float worn = max(crease(d.x, rough), crease(d.y, rough)) * 0.34;
    float corner = exp(-length(d) / 7.0) * 0.45;
    shade += max(worn, corner);
    float in_sheet = step(sheet.x, at.x) * step(sheet.y, at.y) * step(at.x, sheet.z) * step(at.y, sheet.w);
    COLOR = vec4(shade > 0.0 ? vec3(1.0, 0.99, 0.95) : vec3(0.20, 0.12, 0.04), clamp(abs(shade), 0.0, 0.8) * in_sheet);
}
