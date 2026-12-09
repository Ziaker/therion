shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.541, 0.239, 0.85);
uniform vec4 edge_color : source_color = vec4(0.02, 0.018, 0.016, 0.42);
uniform float scroll_speed : hint_range(0.0, 25.0) = 9.5;
uniform float intensity : hint_range(0.0, 2.0) = 1.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// UV.x: 0 = cauda, 1 = cabeça (bola) | UV.y: 0..1 largura transversal
	float across = abs(UV.y - 0.5) * 2.0;
	float arc = UV2.x * 0.65;

	float n1 = vnoise(vec2(arc * 1.8 - TIME * scroll_speed, UV.y * 4.2));
	float n2 = vnoise(vec2(arc * 4.5 - TIME * scroll_speed * 1.5, UV.y * 9.0 + 2.1));
	float streak = n1 * 0.6 + n2 * 0.4;

	// Borda recortada estilizada com linhas de velocidade longitudinais
	float jagged = across + (streak - 0.5) * 0.36;
	float body = 1.0 - smoothstep(0.55, 0.98, jagged);
	float core = exp(-pow(across * 2.4, 2.0));
	float speed_line = smoothstep(0.58, 0.84, n2) * (1.0 - smoothstep(0.45, 0.95, across));

	float tail_fade = smoothstep(0.0, 0.32, UV.x);
	float head_fade = 1.0 - smoothstep(0.92, 1.0, UV.x);

	// Fade suave quando visto quase de perfil
	float view_fade = smoothstep(0.06, 0.32, abs(dot(normalize(NORMAL), normalize(VIEW))));

	vec3 col = mix(edge_color.rgb, core_color.rgb, clamp(core * 0.85 + speed_line * 0.55, 0.0, 1.0));
	float a = COLOR.a * body * tail_fade * head_fade * view_fade * (0.35 + 0.65 * core + 0.30 * speed_line);
	a *= mix(edge_color.a, core_color.a, core) * intensity;

	ALBEDO = col * 1.12;
	ALPHA = clamp(a, 0.0, 0.95);
}
