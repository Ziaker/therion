shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.95, 0.95, 0.8);

void fragment() {
	float halfw = 0.5 * (1.0 - UV.y);
	float d = abs(UV.x - 0.5) - halfw;
	float fill = 1.0 - smoothstep(0.0, 0.045, d);
	float edge = exp(-pow(d / 0.018, 2.0));
	ALBEDO = color.rgb * 1.05;
	ALPHA = clamp((fill * 0.35 + edge * 0.9) * color.a * COLOR.a, 0.0, 1.0);
}
