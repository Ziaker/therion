shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Anel de ponto de queda: borda fina + preenchimento leve.
uniform vec4 color : source_color = vec4(1.0, 0.78, 0.45, 0.8);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = smoothstep(0.74, 0.80, r) * smoothstep(1.0, 0.94, r);
	float fill = smoothstep(0.80, 0.0, r) * 0.12;
	ALBEDO = color.rgb;
	ALPHA = clamp(ring + fill, 0.0, 1.0) * color.a;
}
