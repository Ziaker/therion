shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.92, 0.89, 0.82, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.64, 0.61, 0.55, 1.0);

varying float v_age;
varying float v_rnd;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec4 world_center = MODEL_MATRIX[3];
	world_center.y += 0.26 * length(MODEL_MATRIX[1].xyz);
	mat4 basis = mat4(
		normalize(INV_VIEW_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]),
		world_center
	);
	float rot = INSTANCE_CUSTOM.x;
	basis = basis * mat4(
		vec4(cos(rot), -sin(rot), 0.0, 0.0),
		vec4(sin(rot), cos(rot), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * basis;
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

	vec2 uv1 = UV * 2.6 + vec2(v_rnd * 3.7, v_rnd * 6.1 + v_age * 0.22);
	vec2 uv2 = UV * 5.4 - vec2(v_rnd * 2.1, v_rnd * 4.3 - v_age * 0.14);
	float n1 = vnoise(uv1);
	float n2 = vnoise(uv2);
	float n = n1 * 0.68 + n2 * 0.32;

	float warped_r = radial + (n - 0.5) * 0.18;
	float cloud = 1.0 - smoothstep(0.12, 0.47, warped_r);

	float erode_floor = smoothstep(0.25, 1.0, v_age) * 0.42;
	float wisp = smoothstep(erode_floor, erode_floor + 0.46, n * 0.64 + cloud * 0.56);
	float a = cloud * wisp;

	float top_light = clamp(1.0 - UV.y, 0.0, 1.0);
	float shade = clamp(top_light * 0.65 + n1 * 0.35 + (1.0 - radial * 2.0) * 0.25, 0.0, 1.0);
	vec3 col = mix(shadow_tint.rgb, tint.rgb, smoothstep(0.22, 0.85, shade));

	ALBEDO = col * COLOR.rgb;
	ALPHA = clamp(a * tint.a * COLOR.a, 0.0, 1.0);
}
