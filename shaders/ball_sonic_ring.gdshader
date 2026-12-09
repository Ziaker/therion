shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.88, 0.92);
uniform vec4 edge_color : source_color = vec4(1.0, 0.54, 0.22, 0.55);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float spikes : hint_range(4.0, 24.0) = 12.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	float spike_wave = 0.5 + 0.5 * sin(ang * spikes + progress * 4.0);
	float ring_r = mix(0.28, 0.88, progress);
	float thickness = mix(0.18, 0.035, progress) * (0.7 + 0.55 * spike_wave);

	float d = abs(r - ring_r);
	float ring = 1.0 - smoothstep(thickness * 0.45, thickness, d);
	float inner_glow = 1.0 - smoothstep(0.0, thickness * 0.55, d);

	float fade = (1.0 - smoothstep(0.45, 1.0, progress)) * step(r, 0.98);
	vec3 col = mix(edge_color.rgb, core_color.rgb, inner_glow);

	ALBEDO = col * 1.15;
	ALPHA = clamp(ring * fade * mix(edge_color.a, core_color.a, inner_glow), 0.0, 1.0);
}
