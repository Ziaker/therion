shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Fita helicoidal do disparo da bola.
// UV.x: 0 = ponta da fita (some) ... 1 = junto da bola. UV.y: 0..1 atravessando a largura.
// COLOR.a: opacidade por vertice (controlada em ball.gd). A ponta dissolve com ruido.

uniform vec3 tint : source_color = vec3(0.93, 1.0, 0.97);
uniform vec3 edge_color : source_color = vec3(0.30, 0.92, 0.80);
uniform float stripe_count : hint_range(0.0, 12.0) = 5.0;
uniform float scroll_speed : hint_range(0.0, 20.0) = 7.0;
uniform float tip_dissolve : hint_range(0.05, 0.9) = 0.45;
uniform float noise_scale : hint_range(2.0, 40.0) = 16.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;

	// bordas suaves na largura
	float edge_soft = 1.0 - smoothstep(0.62, 1.0, across);

	// a ponta some em opacidade, desfiando com ruido
	float n = vnoise(vec2(along * noise_scale - TIME * 9.0, UV.y * 5.0));
	float tip = smoothstep(0.0, tip_dissolve, along + (n - 0.5) * tip_dissolve * 0.9);

	// listras finas que correm pela fita (material)
	float st = abs(fract(along * stripe_count - TIME * scroll_speed * 0.08) - 0.5) * 2.0;
	float stripe = smoothstep(0.55, 0.95, st);

	vec3 col = mix(tint, edge_color, smoothstep(0.25, 1.0, across));
	col = mix(col, vec3(1.0), stripe * 0.35 * (1.0 - across));

	ALBEDO = col;
	ALPHA = clamp(COLOR.a * edge_soft * tip, 0.0, 1.0);
}
