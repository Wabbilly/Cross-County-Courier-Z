shader_type spatial;
// The smoke a rocket leaves (scripts/run_rockets.gd): every quad is one piece of a ribbon. Its instance is no place and no turn: the four columns are the piece's two ends
// and how far it reaches to the side at each. INSTANCE_CUSTOM: how far along the ribbon its two ends are, in metres, and how thick the smoke is there.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D billow : filter_linear_mipmap, repeat_enable;
varying vec3 at;      // along, across (0 to 1), thick

void vertex() {
	float k = VERTEX.x + 0.5;
	float s = VERTEX.y * 2.0;
	at = vec3(mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, k), s * 0.5 + 0.5, mix(INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, k));
	VERTEX = mix(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz, k) + mix(MODEL_MATRIX[2].xyz, MODEL_MATRIX[3].xyz, k) * s;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float across = abs(at.y * 2.0 - 1.0);
	float n = texture(billow, vec2(at.x * 0.16, at.y * 0.22 + at.x * 0.021)).r;
	ALBEDO = vec3(0.96, 0.95, 0.93) * (0.5 + 0.62 * n);
	ALPHA = at.z * (1.0 - smoothstep(0.05, 0.98, across + (0.55 - n) * 0.55));
}
