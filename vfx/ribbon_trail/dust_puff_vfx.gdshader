shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 light_tint : source_color = vec4(0.93, 0.90, 0.83, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.66, 0.63, 0.57, 1.0);
uniform float noise_scale = 1.6;

varying float v_age;
varying float v_rnd;

void vertex() {
	vec4 world_center = MODEL_MATRIX[3];
	world_center.y += 0.26 * length(MODEL_MATRIX[1].xyz);
	mat4 mat_world = mat4(
		normalize(INV_VIEW_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]),
		world_center
	);
	float rot = INSTANCE_CUSTOM.x;
	mat_world = mat_world * mat4(
		vec4(cos(rot), -sin(rot), 0.0, 0.0),
		vec4(sin(rot), cos(rot), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_age = INSTANCE_CUSTOM.y;
	v_rnd = fract(float(INSTANCE_ID) * 0.6180339);
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	float radial = length(p);

	vec2 n_uv1 = UV * noise_scale + vec2(v_rnd * 3.7, v_rnd * 6.1 + v_age * 0.18);
	vec2 n_uv2 = UV * noise_scale * 2.1 - vec2(v_rnd * 2.3, v_rnd * 4.1 - v_age * 0.12);
	float n1 = texture(noise_tex, n_uv1).r;
	float n2 = texture(noise_tex, n_uv2).r;
	float n = n1 * 0.68 + n2 * 0.32;

	// Soft warped cloud silhouette without speckled dithering.
	float warped_r = radial + (n - 0.5) * 0.19;
	float cloud = 1.0 - smoothstep(0.12, 0.47, warped_r);

	// Dissolve gently into wisps as particle ages.
	float erode_floor = smoothstep(0.25, 1.0, v_age) * 0.42;
	float wisp = smoothstep(erode_floor, erode_floor + 0.46, n * 0.65 + cloud * 0.55);
	float a = cloud * wisp;

	// Subtle two-tone shading for readable puff volume in an unshaded arena.
	float top_light = clamp(1.0 - UV.y, 0.0, 1.0);
	float shade = clamp(top_light * 0.65 + n1 * 0.35 + (1.0 - radial * 2.0) * 0.25, 0.0, 1.0);
	vec3 col = mix(shadow_tint.rgb, light_tint.rgb, smoothstep(0.22, 0.85, shade));

	ALBEDO = col * COLOR.rgb;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
