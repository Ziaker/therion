shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.98, 1.0, 0.55);
uniform float spin = 3.2;
uniform float rise = 0.35;
uniform float seed = 0.0;
uniform float density = 1.0;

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
	// Billboard the funnel column toward the camera, keeping node scale.
	mat4 basis = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * basis;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float shell = smoothstep(0.03, 0.16, r) * (1.0 - smoothstep(0.55, 0.98, r));

	float phase = ang * 2.4 + log(r + 0.25) * 6.0 - TIME * spin + seed * 6.28318;
	float arm = exp(-pow(sin(phase), 2.0) * 40.0);
	float phase_b = ang * 3.6 - log(r + 0.3) * 9.0 - TIME * spin * 1.35 + seed * 9.0;
	float arm_b = exp(-pow(sin(phase_b), 2.0) * 60.0);
	float ribbon = arm + arm_b * 0.65;

	float detail = 0.55 + 0.45 * vnoise(vec2(ang * 2.0 + TIME * 0.15, r * 6.0 - TIME * rise));
	float haze = shell * 0.05 * detail;

	ALBEDO = color.rgb;
	ALPHA = clamp((ribbon * shell * detail + haze) * density * color.a, 0.0, 1.0);
}
