shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.94, 0.97, 1.0, 0.55);
uniform float speed = 0.35;
uniform float seed = 0.0;
uniform float density = 1.0;

float stroke(vec2 uv, float base, float len, float speed_mul, float width, float idx, float slope) {
	float span = 1.0 + len;
	float x0 = fract(seed + TIME * speed * speed_mul + idx * 0.271) * span - len;
	float s = (uv.x - x0) / len;
	float alive = step(0.0, s) * step(s, 1.0);
	float y = base + slope * (uv.x - 0.5) + 0.015 * sin(uv.x * 7.0 + TIME * 2.5 + idx * 3.1);
	float d = abs(uv.y - y);
	float w = width * (0.7 + 0.3 * sin(uv.x * 12.0 + idx));
	float line = exp(-pow(d / w, 2.0));
	float taper = smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.75, 1.0, s));
	return line * taper * alive;
}

void fragment() {
	vec2 uv = UV;
	float a = 0.0;
	a += stroke(uv, 0.18, 0.55, 1.30, 0.006, 0.0, -0.04);
	a += stroke(uv, 0.28, 0.70, 1.10, 0.010, 1.0, -0.03);
	a += stroke(uv, 0.37, 0.45, 1.50, 0.005, 2.0, -0.02);
	a += stroke(uv, 0.47, 0.62, 0.95, 0.012, 3.0, -0.04);
	a += stroke(uv, 0.56, 0.50, 1.25, 0.006, 4.0, -0.02);
	a += stroke(uv, 0.65, 0.75, 1.05, 0.014, 5.0, -0.03);
	a += stroke(uv, 0.74, 0.42, 1.60, 0.005, 6.0, -0.01);
	a += stroke(uv, 0.83, 0.58, 0.90, 0.008, 7.0, -0.02);
	a += stroke(uv, 0.44, 0.82, 0.80, 0.032, 8.0, -0.03) * 0.35;
	float edge = smoothstep(0.0, 0.06, uv.y) * (1.0 - smoothstep(0.94, 1.0, uv.y));
	ALBEDO = color.rgb;
	ALPHA = clamp(a * edge * density * color.a, 0.0, 1.0);
}
