shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform float fade = 1.0;

void fragment() {
	float halfw = 0.5 * (1.0 - UV.x);
	float d = abs(UV.y - 0.5) - halfw;
	float fill = 1.0 - smoothstep(0.0, 0.035, d);
	float edge = exp(-pow(d / 0.018, 2.0));
	ALBEDO = color.rgb * 1.1;
	ALPHA = clamp((fill * 0.30 + edge * 0.9) * color.a * fade, 0.0, 1.0);
}
