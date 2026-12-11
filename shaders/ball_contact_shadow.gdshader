shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Sombra circular basica: disco escuro com borda suave.
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 0.5);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	ALBEDO = color.rgb;
	ALPHA = smoothstep(1.0, 0.8, r) * color.a;
}
