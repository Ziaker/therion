shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.985, 0.95, 0.85);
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

	float e = 1.0 - pow(1.0 - clamp(progress, 0.0, 1.0), 2.2);
	float radius = mix(0.06, 0.94, e);
	float width = mix(0.014, 0.060, progress);

	float ring = exp(-pow((r - radius) / width, 2.0));
	float halo = exp(-pow((r - radius * 0.93) / (width * 4.0), 2.0)) * 0.32;
	float ang = atan(p.y, p.x);
	float grain = smoothstep(0.25, 0.85, vnoise(vec2(ang * 3.0 + seed * 7.0, r * 9.0 - progress * 6.0)));
	float grain_b = 0.5 + 0.5 * vnoise(vec2(ang * 7.0 - seed * 5.0, r * 15.0));
	float mod = (0.30 + 0.70 * grain) * (0.65 + 0.35 * grain_b);
	float active = smoothstep(0.0, 0.02, progress) * (1.0 - smoothstep(0.82, 1.0, progress));
	float alpha = (ring + halo) * mod * active * color.a;

	ALBEDO = color.rgb;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
