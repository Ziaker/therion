shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.92, 0.95, 1.0, 0.12);
uniform float stretch = 5.4;
uniform float thinness = 0.085;
uniform float softness = 0.85;
uniform float wave_amp = 0.14;
uniform float wave_freq = 4.2;

varying float v_seed;

void vertex() {
	mat4 basis = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float roll = INSTANCE_CUSTOM.x;
	mat4 rot = mat4(
		vec4(cos(roll), -sin(roll), 0.0, 0.0),
		vec4(sin(roll), cos(roll), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * basis * rot;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(stretch * length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, thinness * length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_seed = fract(float(INSTANCE_ID) * 0.6180339) * 6.2831853;
}

void fragment() {
	// Ondulação senoidal sutil em "S" para a brisa não parecer uma barra dura
	float y_curved = UV.y + sin(UV.x * wave_freq - TIME * 4.5 + v_seed) * wave_amp;
	float across = clamp(1.0 - abs(y_curved * 2.0 - 1.0), 0.0, 1.0);
	float body = pow(across, mix(1.2, 5.2, softness));
	float ends = smoothstep(0.0, 0.28, UV.x) * (1.0 - smoothstep(0.72, 1.0, UV.x));
	ALBEDO = tint.rgb;
	ALPHA = clamp(body * ends * tint.a * COLOR.a, 0.0, 1.0);
}
