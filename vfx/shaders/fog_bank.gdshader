shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.82, 0.88, 0.95, 0.3);
uniform float drift = 0.10;
uniform float density = 1.0;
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	vec2 flow = vec2(
		uv.x * 1.6 - TIME * drift,
		uv.y * 2.6 + 0.10 * sin(uv.x * 3.0 - TIME * 0.5 + seed * 6.0));
	float n = fbm(flow * 1.4 + vec2(seed * 9.0, seed * 4.0));
	float band = smoothstep(0.40, 0.72, n);
	float low = smoothstep(0.0, 0.30, uv.y) * (1.0 - smoothstep(0.42, 0.88, uv.y));
	float edge = smoothstep(0.0, 0.07, uv.x) * (1.0 - smoothstep(0.93, 1.0, uv.x));

	ALBEDO = color.rgb;
	ALPHA = clamp(band * low * edge * density * color.a, 0.0, 1.0);
}
