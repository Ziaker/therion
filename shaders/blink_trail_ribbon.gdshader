shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

// ============================================================================
// Blink Trail Ribbon (Estilo Anime / Dodgeball Ground Dust & Speed Wake)
// Fita vertical com picos pontiagudos recortados (alpha-clipped) que acompanha
// o trajeto entre o ponto de saída e chegada do blink.
// ============================================================================

uniform vec3 core_color : source_color = vec3(0.98, 0.99, 1.0);
uniform vec3 tip_color : source_color = vec3(0.55, 0.92, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float spike_freq : hint_range(2.0, 24.0) = 9.0;
uniform float scroll_speed : hint_range(0.0, 20.0) = 6.0;
uniform float alpha_cut : hint_range(0.1, 0.9) = 0.42;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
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
	// UV.x = ao longo do rastro (0 = início, 1 = chegada), UV.y = altura (0 = chão, 1 = topo)
	float along = UV.x;
	float h = UV.y;

	float n1 = vnoise2(vec2(along * spike_freq - TIME * scroll_speed, 1.7));
	float n2 = vnoise2(vec2(along * spike_freq * 2.3 - TIME * scroll_speed * 1.4, 5.2));
	float ridge = pow(clamp(n1 * 0.65 + n2 * 0.45, 0.0, 1.0), 1.35);

	// Envelope: cresce na frente e afina na cauda + evapora com progress
	float tail_env = smoothstep(0.0, 0.25, along) * smoothstep(1.0, 0.72, along);
	float max_h = ridge * tail_env * (1.0 - progress * 0.85);

	float shape = max_h - h;
	float cut = smoothstep(0.0, 0.05, shape - (alpha_cut * 0.25 * progress));
	if (cut < 0.5) {
		discard;
	}

	vec3 col = mix(core_color, tip_color, smoothstep(0.08, 0.65, h / max(max_h, 0.05)));
	ALBEDO = col;
	ALPHA = (1.0 - smoothstep(0.55, 1.0, progress)) * tail_env;
}
