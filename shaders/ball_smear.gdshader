shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.99, 0.96, 0.55);

void fragment() {
	float along = smoothstep(0.0, 0.32, UV.y) * smoothstep(1.0, 0.58, UV.y);
	float across = pow(1.0 - abs(UV.x * 2.0 - 1.0), 2.2);
	ALBEDO = color.rgb;
	ALPHA = clamp(color.a * along * across, 0.0, 1.0);
}
