shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.88, 0.93, 1.0, 0.22);
uniform float speed = 1.0;
uniform float seed = 0.0;
uniform float density = 1.0;

float lane(vec2 uv, float base, float thickness, float speed_mul, float idx) {
	float y = base + 0.018 * sin(uv.x * 5.0 + TIME * 0.4 + idx * 2.0 + seed * 6.0);
	float d = abs(uv.y - y);
	float core = exp(-pow(d / thickness, 2.0));
	float travel = 0.5 + 0.5 * sin(uv.x * 16.0 - TIME * speed * speed_mul + idx * 2.7 + seed * 3.0);
	return core * (0.35 + 0.65 * travel);
}

void fragment() {
	vec2 uv = UV;
	float a = lane(uv, 0.30, 0.010, 1.4, 0.0);
	a += lane(uv, 0.52, 0.014, 1.1, 1.0);
	a += lane(uv, 0.72, 0.009, 1.7, 2.0);
	float edge = smoothstep(0.0, 0.10, uv.x) * (1.0 - smoothstep(0.90, 1.0, uv.x));

	ALBEDO = color.rgb;
	ALPHA = clamp(a * edge * density * color.a, 0.0, 1.0);
}
