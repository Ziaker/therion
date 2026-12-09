shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 ring_color : source_color = vec4(0.92, 0.91, 0.87, 0.6);
uniform float speed = 0.55;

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
	float angle = atan(p.y, p.x);
	float grain = vnoise(vec2(angle * 2.4 + r * 5.0, TIME * 0.45));
	float rings = 0.0;

	for (int i = 0; i < 1; i++) {
		float phase = fract(TIME * speed + float(i) * 0.5);
		float radius = 0.18 + 0.72 * phase;
		float band = exp(-pow((r - radius) / (0.012 + 0.012 * grain), 2.0));
		rings += band * (1.0 - phase) * (0.55 + 0.45 * grain);
	}

	float edge = 1.0 - smoothstep(0.9, 1.0, r);
	ALBEDO = ring_color.rgb;
	ALPHA = clamp(rings * edge * ring_color.a * 0.7, 0.0, 1.0);
}
