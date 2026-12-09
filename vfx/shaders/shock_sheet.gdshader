shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.92, 0.89, 0.84, 0.3);
uniform float progress = 0.0;
uniform float seed = 0.0;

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

	float e = 1.0 - pow(1.0 - clamp(progress, 0.0, 1.0), 2.0);
	float radius = mix(0.08, 1.0, e);
	float band = exp(-pow((r - radius * 0.9) / 0.24, 2.0));

	vec2 q = vec2(atan(p.y, p.x) * 1.8, r * 4.0 - progress * 2.0 + seed * 5.0);
	float n = vnoise(q * 1.6);
	float grain = 0.35 + 0.65 * smoothstep(0.25, 0.75, n);
	float active = smoothstep(0.0, 0.04, progress) * (1.0 - progress);

	ALBEDO = color.rgb;
	ALPHA = clamp(band * grain * active * color.a, 0.0, 1.0);
}
