shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.9, 0.95, 1.0, 0.4);
uniform float speed = 0.6;
uniform float slope = 0.55;
uniform float seed = 0.0;
uniform float density = 1.0;

float trail(vec2 uv, float base, float len, float speed_mul, float width, float idx) {
	float span = 1.0 + len;
	float x0 = fract(seed + TIME * speed * speed_mul + idx * 0.317) * span - len;
	float s = (uv.x - x0) / len;
	float alive = step(0.0, s) * step(s, 1.0);
	float y = base + slope * (uv.x - 0.5) + 0.012 * sin(uv.x * 9.0 + TIME * 1.8 + idx * 2.7);
	float d = abs(uv.y - y);
	float line = exp(-pow(d / width, 2.0));
	float taper = smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.82, 1.0, s));
	return line * taper * alive;
}

void fragment() {
	vec2 uv = UV;
	float a = 0.0;
	a += trail(uv, 0.16, 0.62, 1.35, 0.0025, 0.0);
	a += trail(uv, 0.27, 0.48, 1.10, 0.0045, 1.0);
	a += trail(uv, 0.38, 0.72, 1.55, 0.0030, 2.0);
	a += trail(uv, 0.49, 0.55, 1.25, 0.0060, 3.0);
	a += trail(uv, 0.60, 0.66, 1.45, 0.0035, 4.0);
	a += trail(uv, 0.71, 0.42, 1.15, 0.0050, 5.0);
	a += trail(uv, 0.82, 0.58, 1.60, 0.0025, 6.0);
	a += trail(uv, 0.90, 0.50, 1.20, 0.0040, 7.0);
	float edge = smoothstep(0.0, 0.05, uv.y) * (1.0 - smoothstep(0.95, 1.0, uv.y));
	ALBEDO = color.rgb * 1.3;
	ALPHA = clamp(a * edge * density * color.a, 0.0, 1.0);
}
