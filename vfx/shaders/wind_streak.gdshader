shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.94, 0.97, 1.0, 0.85);
uniform float stretch = 6.0;
uniform float thinness = 0.10;
uniform float softness = 0.55;

void vertex() {
	// Billboard placed at the particle position, keeping the particle scale.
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
}

void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float body = pow(across, mix(1.0, 5.0, softness));
	float ends = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.78, 1.0, UV.x));
	ALBEDO = tint.rgb * COLOR.rgb;
	ALPHA = clamp(body * ends * tint.a * COLOR.a, 0.0, 1.0);
}
