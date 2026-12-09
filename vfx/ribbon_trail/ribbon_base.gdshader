shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(0.96, 0.94, 0.89, 0.44);

void fragment() {
	float v = UV.y;
	float arc = UV2.x * 0.45;

	float streak_a = texture(noise_tex, vec2(arc, v * 0.85)).r;
	float streak_b = texture(noise_tex, vec2(arc * 2.2 - 0.15, v * 1.4 + 0.31)).r;
	float pattern = 0.55 + 0.45 * (streak_a * 0.65 + streak_b * 0.35);

	float lateral = smoothstep(0.0, 0.28, v) * (1.0 - smoothstep(0.72, 1.0, v));
	float core_line = exp(-pow((v - 0.5) * 4.8, 2.0));
	float tail_fade = smoothstep(0.0, 0.20, UV.x);
	float head_fade = 1.0 - smoothstep(0.88, 1.0, UV.x);

	vec3 col = color.rgb * mix(0.96, 1.12, core_line);
	float a = COLOR.a * color.a * lateral * pattern * tail_fade * head_fade;

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
