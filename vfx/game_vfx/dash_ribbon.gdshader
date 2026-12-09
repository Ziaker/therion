shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 0.92);
uniform vec4 edge_color : source_color = vec4(0.68, 0.72, 0.74, 0.14);
uniform float scroll_speed = 2.2;
uniform float edge_softness = 0.16;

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
	float across = abs(uv.y - 0.5) * 2.0;

	// UV2.x carries monotonic world arc length so streaks never jump as tail points expire.
	float arc = UV2.x * 0.55;
	float n = vnoise(vec2(arc * 1.4 - TIME * scroll_speed, uv.y * 3.4));
	float n2 = vnoise(vec2(arc * 3.1 - TIME * scroll_speed * 1.65, uv.y * 7.0 + 3.0));
	float rough = n * 0.62 + n2 * 0.38;

	float edge = 1.0 - smoothstep(0.56, 1.0, across + (rough - 0.5) * edge_softness * 2.0);
	float core = exp(-pow(across * 2.1, 2.0));
	float side_wake = exp(-pow((across - 0.64) * 5.0, 2.0)) * (0.45 + 0.55 * n2);
	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(core + side_wake * 0.5, 0.0, 1.0));

	float tail_fade = smoothstep(0.0, 0.20, uv.x);
	float head_fade = 1.0 - smoothstep(0.86, 1.0, uv.x);

	float a = COLOR.a * edge * (0.38 + 0.62 * core + 0.24 * side_wake) * (0.72 + 0.28 * rough);
	a *= tail_fade * head_fade;

	ALBEDO = col * 1.06;
	ALPHA = clamp(a, 0.0, 1.0);
}
