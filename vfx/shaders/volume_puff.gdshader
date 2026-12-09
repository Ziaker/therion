shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.95, 0.93, 0.88, 1.0);
uniform float noise_scale = 2.0;

varying float rnd;

void vertex() {
	mat4 mat_world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mat_world = mat_world * mat4(
		vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
		vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	rnd = fract(float(INSTANCE_ID) * 0.6180339);
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float radial = length(p);
	float circle = 1.0 - smoothstep(0.05, 0.52, radial);
	float n1 = texture(noise_tex, UV * noise_scale + vec2(rnd * 3.1, rnd * 5.7)).r;
	float n2 = texture(noise_tex, UV * noise_scale * 2.6 - vec2(rnd * 1.9, rnd * 2.4)).r;
	float density = n1 * 0.65 + n2 * 0.35;
	// Noise carves the rim; the soft circle keeps a coherent core.
	float shape = density * 1.15 + circle * 0.55;
	float a = smoothstep(0.55, 0.92, shape) * circle;
	ALBEDO = tint.rgb * COLOR.rgb;
	ALPHA = clamp(a * COLOR.a * tint.a, 0.0, 1.0);
}
