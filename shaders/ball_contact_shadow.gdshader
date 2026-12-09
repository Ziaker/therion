shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.96, 0.97, 0.98, 0.30);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 1.65);
	float wide = pow(clamp(1.0 - r, 0.0, 1.0), 0.65) * 0.18;
	ALBEDO = color.rgb;
	ALPHA = clamp((core + wide) * color.a, 0.0, 1.0);
}
