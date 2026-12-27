shader_type spatial;
// One puff of a blast: it begins as fire and ends as black smoke, all in the one quad (scripts/run_blast.gd). Its light is added and its soot covers, so a
// blast keeps a dark body against a bright road. INSTANCE_CUSTOM: which piece of the smoke picture and how it lies, its age 0..1, how hot it began, how solid it is.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D billow : filter_linear_mipmap, repeat_enable;
varying flat vec4 me;
varying vec2 uv_in;
varying float high;      // of this spot over the road, against how thick the smoke is

void vertex() {
	me = INSTANCE_CUSTOM;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	high = (COLOR.r * 40.0 + (INV_VIEW_MATRIX[0].y * VERTEX.x + INV_VIEW_MATRIX[1].y * VERTEX.y) * s) / (0.3 + 0.22 * s);
	float a = me.x * 6.283 + (me.x - 0.5) * me.y * 1.6;
	uv_in = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (UV - 0.5);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float n = texture(billow, uv_in * (0.8 - 0.16 * me.y) + vec2(me.x * 7.3, me.x * 3.1)).r;
	float body = 1.0 - smoothstep(0.6, 1.02, d + (0.55 - n) * 0.6);             // a lumpy rim
	body *= 1.0 - smoothstep(0.88, 0.995, d);                                        // never as far as the edge of its square
	body *= 1.0 - smoothstep(0.0, 0.34, me.y * 1.5 - 0.5 - n * 0.55);              // it comes apart along the seams as it gets old
	body *= smoothstep(0.0, 1.0, high);                                               // it thins out at the road, or the road cuts it off in a straight line
	float heat = me.z * (1.0 - me.y * 2.15) + (n - 0.55) * 0.8 * (1.0 - me.y) - d * 0.24;         // hottest in the middle and on the lumps, gone by half its life
	vec3 fire = vec3(0.62, 0.07, 0.01) * smoothstep(0.02, 0.32, heat);
	fire = mix(fire, vec3(1.0, 0.36, 0.05), smoothstep(0.24, 0.58, heat));
	fire = mix(fire, vec3(1.0, 0.86, 0.5), smoothstep(0.6, 1.02, heat));
	float lit = clamp(0.35 + n * 0.75 - p.y * 0.42, 0.0, 1.0);                     // the sky on top of each lump
	vec3 soot = mix(vec3(0.012, 0.01, 0.01), vec3(0.17, 0.15, 0.14), lit * lit);
	float a = body * me.w;
	ALBEDO = (soot * (1.0 - smoothstep(0.1, 0.5, heat)) + fire) * a;
	ALPHA = a;
}
