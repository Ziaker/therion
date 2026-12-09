shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 top_color : source_color = vec4(0.010, 0.018, 0.028, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.045, 0.075, 0.095, 1.0);

void fragment() {
	ALBEDO = mix(bottom_color.rgb, top_color.rgb, smoothstep(0.0, 0.92, UV.y));
}
