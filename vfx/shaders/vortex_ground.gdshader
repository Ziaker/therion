shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.93, 0.92, 0.88, 0.4);
uniform float spin = 2.6;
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

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	float phase = ang * 2.0 + r * 8.0 - TIME * spin + seed * 6.28318;
	float arm = exp(-pow(sin(phase), 2.0) * 30.0);
	float phase_b = ang * 3.2 - r * 13.0 - TIME * spin * 1.3 + seed * 9.0;
	float arm_b = exp(-pow(sin(phase_b), 2.0) * 48.0);

	float mask = smoothstep(0.08, 0.30, r) * (1.0 - smoothstep(0.72, 1.0, r));
	float grain = 0.5 + 0.5 * vnoise(vec2(ang * 2.2 + TIME * 0.15, r * 6.0 - TIME * 0.5 + seed * 5.0));

	ALBEDO = color.rgb;
	ALPHA = clamp((arm + arm_b * 0.6) * mask * (0.35 + 0.65 * grain) * density * color.a, 0.0, 1.0);
}
