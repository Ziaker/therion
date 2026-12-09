shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.93, 0.9, 0.85, 0.22);
uniform float speed = 0.5;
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
	vec2 flow = vec2(
		uv.x * 3.0 - TIME * speed * 2.0,
		uv.y * 6.0 + 0.2 * sin(uv.x * 4.0 - TIME * speed * 2.0));
	float n = fbm(flow * 1.5);
	float streak = smoothstep(0.42, 0.74, n)
		* (0.5 + 0.5 * sin(uv.y * 30.0 + uv.x * 8.0 - TIME * speed * 10.0 + n * 4.0));
	float border = smoothstep(0.0, 0.18, uv.x) * (1.0 - smoothstep(0.82, 1.0, uv.x))
		* smoothstep(0.0, 0.18, uv.y) * (1.0 - smoothstep(0.82, 1.0, uv.y));

	ALBEDO = color.rgb;
	ALPHA = clamp(streak * border * density * color.a, 0.0, 1.0);
}
