shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 base_color : source_color = vec4(0.95, 0.93, 0.88, 0.52);
uniform vec4 tip_color : source_color = vec4(0.76, 0.78, 0.78, 0.08);
uniform float scroll_speed = 0.55;
uniform float noise_scale = 1.1;
uniform float tip_bias = 0.22;

void fragment() {
	// UV.x = normalized tail(0)->head(1), UV.y = bottom(0)->top(1)
	// UV2.x = monotonic world arc length in meters, UV2.y = point life
	float arc = UV2.x * 0.38 * noise_scale;
	float shear = UV.y * 0.45;

	float flow = texture(noise_tex, vec2(arc - shear - TIME * scroll_speed, UV.y * 0.42)).r;
	float streaks = texture(noise_tex, vec2(arc * 2.0 - shear * 1.4 - TIME * scroll_speed * 1.35, UV.y * 0.24 + 0.17)).r;

	float tip = smoothstep(tip_bias, 1.0, UV.y);
	vec3 col = mix(base_color.rgb, tip_color.rgb, tip);
	col *= 0.90 + 0.12 * streaks;

	float tail_fade = smoothstep(0.0, 0.18, UV.x);
	float head_fade = 1.0 - smoothstep(0.88, 1.0, UV.x);

	float a = COLOR.a * mix(base_color.a, tip_color.a, tip);
	a *= 0.65 + 0.35 * flow;

	// Wispy erosion toward top edge.
	float wisp = smoothstep(0.20, 0.72, flow * 0.60 + streaks * 0.40);
	a *= mix(1.0, wisp, smoothstep(0.45, 1.0, UV.y) * 0.85);
	a *= tail_fade * head_fade;

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
