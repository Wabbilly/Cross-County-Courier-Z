// Models made with the roadside kit (tools/scenery_pipeline) that are not roadside: trailers, loads, pickups, roadblock wrecks
// (scripts/road_prop.gd). The same corners as scripts/scenery_prop.gdshader: COLOR = paint and baked corner shade, alpha = how much of the
// tint it takes, UV2.x = which picture of the sheet. Nothing here bends: whoever places one moves the node (RunBend.hold).
shader_type spatial;

uniform sampler2DArray solid : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float shine = 0.35;
uniform float burnt = 0.0;

varying vec3 tone;
varying flat int layer;

void vertex() {
    layer = int(UV2.x + 0.5);
    tone = COLOR.rgb * mix(vec3(1.0), tint, COLOR.a) * 2.0;
}

void fragment() {
    vec3 t = texture(solid, vec3(UV, float(layer))).rgb;
    ALBEDO = clamp(tone * t, 0.0, 1.0) * (1.0 - 0.72 * burnt);
    ROUGHNESS = 1.0 - shine * (1.0 - burnt);
    SPECULAR = 0.4;
}
