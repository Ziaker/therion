shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 haze_color : source_color = vec4(0.93, 0.91, 0.86, 0.22);
uniform float speed = 0.05;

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
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = (1.0 - smoothstep(0.55, 1.0, r)) * exp(-r * r * 1.8);
	vec2 q = UV * 2.4 + vec2(TIME * speed, -TIME * speed * 0.5);
	float n1 = fbm(q);
	float n2 = fbm(q * 2.1 + vec2(7.3, 2.9));
	float n = n1 * 0.7 + n2 * 0.3;
	float alpha = mask * (0.45 + 0.55 * n) * haze_color.a;
	ALBEDO = haze_color.rgb;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
