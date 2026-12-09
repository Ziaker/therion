shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.97, 1.0, 0.5);
uniform float speed = 1.0;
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

	// Curved leading edge of the gust wall (right side of the quad).
	float edge = 0.80
		+ 0.05 * sin(uv.y * 6.28318 + t * 0.8 + seed * 6.28318)
		+ 0.025 * sin(uv.y * 15.7 - t * 1.7 + seed * 11.0);
	float behind = 1.0 - smoothstep(edge - 0.03, edge + 0.02, uv.x);
	float rim = exp(-pow((uv.x - edge) / 0.045, 2.0));

	vec2 flow = vec2(
		uv.x * 2.6 - t * 1.8,
		uv.y * 4.2 + 0.18 * sin(uv.x * 5.0 - t * 4.0 + seed * 6.0));
	float n = fbm(flow * 1.7 + vec2(seed * 13.0, seed * 7.0));
	float fibers = 0.5 + 0.5 * sin(uv.y * 40.0 + uv.x * 10.0 - t * 14.0 + n * 5.0);
	float wisp = smoothstep(0.45, 0.75, n);
	float body = wisp * (0.45 + 0.55 * fibers);

	float trail = smoothstep(0.0, 0.28, uv.x);
	float vfade = smoothstep(0.02, 0.16, uv.y) * (1.0 - smoothstep(0.70, 0.98, uv.y));
	float a = (body * 0.5 + rim * 0.6) * behind * trail * vfade * density * color.a;

	ALBEDO = color.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
