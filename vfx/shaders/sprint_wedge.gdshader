shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Triangular speed ramp/wedge: light outline, near-empty interior.
// Tip at UV.x = 1, base at UV.x = 0.
instance uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform float edge_softness = 0.05;

void fragment() {
	float halfw = 0.5 * (1.0 - UV.x);
	float d = abs(UV.y - 0.5) - halfw;

	float aa = max(fwidth(d), 0.0025);
	float edge = 1.0 - smoothstep(0.0, aa * 2.0, abs(d));
	float body = 1.0 - smoothstep(0.0, edge_softness, d);
	float grad = mix(0.6, 0.0, smoothstep(0.0, 1.0, UV.x));
	float lip = (1.0 - smoothstep(0.0, aa * 2.2, abs(UV.x))) * body;

	float a = (body * grad * 0.004 + edge * 1.0 + lip * 0.35) * tint.a;
	ALBEDO = tint.rgb * 1.7;
	ALPHA = clamp(a, 0.0, 1.0);
}
