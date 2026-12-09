shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.9, 0.93, 1.0, 0.12);
uniform float speed = 0.4;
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
	vec2 uv = UV;
	vec2 flow = vec2(uv.x * 2.2 - TIME * speed * 2.0, uv.y * 5.0 + 0.1 * sin(uv.x * 3.0));
	float n = vnoise(flow * 1.6);
	float streak = smoothstep(0.45, 0.75, n);
	float sides = smoothstep(0.0, 0.18, uv.y) * (1.0 - smoothstep(0.82, 1.0, uv.y));
	float ends = smoothstep(0.0, 0.12, uv.x) * (1.0 - smoothstep(0.88, 1.0, uv.x));
	ALBEDO = color.rgb;
	ALPHA = clamp(streak * sides * ends * density * color.a, 0.0, 1.0);
}
