shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.025, 0.040, 0.055, 1.0);
uniform vec4 line_color : source_color = vec4(0.085, 0.115, 0.145, 1.0);
uniform float grid_scale = 20.0;
uniform float line_width = 0.015;

void fragment() {
	vec2 p = UV * grid_scale;
	vec2 g = abs(fract(p) - 0.5);
	float line = 1.0 - smoothstep(0.0, line_width * 2.0, min(g.x, g.y));
	float fade = smoothstep(0.98, 0.25, length(UV * 2.0 - 1.0));
	ALBEDO = mix(base_color.rgb, line_color.rgb, line * 0.5 * fade);
	ROUGHNESS = 1.0;
}
