shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 shadow_color : source_color = vec4(0.04, 0.06, 0.08, 0.28);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.85) * shadow_color.a;
	ALBEDO = shadow_color.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
