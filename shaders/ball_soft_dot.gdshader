shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.99, 0.96, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.7);
	ALBEDO = color.rgb;
	ALPHA = clamp(color.a * COLOR.a * a, 0.0, 1.0);
}
