shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 wind_color : source_color = vec4(0.93, 0.96, 1.0, 0.55);
uniform float speed = 0.35;
uniform float density = 1.0;
uniform float scale_uv = 1.0;

// White stylized air currents; the field itself is the wind.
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
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	vec2 flow = vec2(
		uv.x * 2.3 - t * 1.5,
		uv.y * 4.4 + sin(uv.x * 4.5 - t * 5.0) * 0.18);
	float n = fbm(flow * 1.9 * scale_uv + vec2(3.1, 7.4));
	float strands = 0.5 + 0.5 * sin(uv.y * 22.0 + uv.x * 2.5 - t * 15.0 + n * 3.0);
	float body = smoothstep(0.50, 0.72, n) * (0.55 + 0.45 * smoothstep(0.3, 0.85, strands));
	float edges = smoothstep(0.0, 0.16, uv.x) * (1.0 - smoothstep(0.84, 1.0, uv.x))
		* smoothstep(0.0, 0.22, uv.y) * (1.0 - smoothstep(0.76, 1.0, uv.y));
	float alpha = body * edges * density * wind_color.a;

	ALBEDO = wind_color.rgb;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
