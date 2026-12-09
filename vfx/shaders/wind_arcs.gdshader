shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 arc_color : source_color = vec4(0.94, 0.97, 1.0, 0.5);
uniform float flow_speed = 0.16;
uniform float phase = 0.0;
uniform float density = 1.0;

// One tapered, wavy air arc travelling along +x inside the plane UV.
float band_arc(vec2 uv, float sd, float base, float amp, float freq, float len, float width, float flow) {
	float span = 1.0 + len;
	float x0 = fract(flow + sd) * span - len;
	float s = (uv.x - x0) / len;
	float alive = step(0.0, s) * step(s, 1.0);

	float curve = base
		+ amp * sin(uv.x * freq * 6.28318 + sd * 6.28318 + TIME * 1.3)
		+ amp * 0.35 * sin(uv.x * freq * 15.0 - TIME * 2.1 + sd * 9.0);
	float wobble = width * (0.6 + 0.4 * sin(uv.x * 7.0 + sd * 8.0 + TIME * 0.9));
	float d = abs(uv.y - curve + 0.004 * sin(uv.x * 55.0 + TIME * 2.0));
	float line = exp(-pow(d / wobble, 2.0));
	float taper = smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.86, 1.0, s));
	float flicker = 0.82 + 0.18 * sin(s * 18.0 + sd * 12.0 + TIME * 1.8);
	return line * taper * alive * flicker;
}

void fragment() {
	vec2 uv = UV;
	float flow = TIME * flow_speed + phase;

	float a = band_arc(uv, 0.13 + phase, 0.30, 0.05, 2.4, 0.66, 0.011, flow);
	a += band_arc(uv, 0.41 + phase, 0.43, 0.08, 1.8, 0.80, 0.015, flow + 0.17);
	a += band_arc(uv, 0.67 + phase, 0.56, 0.06, 2.8, 0.58, 0.012, flow + 0.31);
	a += band_arc(uv, 0.22 + phase, 0.68, 0.09, 2.1, 0.74, 0.018, flow + 0.46);
	a += band_arc(uv, 0.53 + phase, 0.80, 0.05, 3.2, 0.52, 0.011, flow + 0.63);

	float borders = smoothstep(0.0, 0.10, uv.x) * (1.0 - smoothstep(0.90, 1.0, uv.x))
		* smoothstep(0.0, 0.06, uv.y) * (1.0 - smoothstep(0.94, 1.0, uv.y));
	ALBEDO = arc_color.rgb;
	ALPHA = clamp(a * borders * density * arc_color.a, 0.0, 1.0);
}
