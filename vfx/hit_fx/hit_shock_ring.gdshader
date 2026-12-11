shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// ============================================================================
// Hit FX 3D Conical Shockwave Ring Shader (Godot 4.7)
// - Anel conico 3D volumetrico orientado perpendicular ao eixo de impacto
// - Espinhos radiais procedurais + borda Fresnel + dispersao cromatica sutil
// - Fotosseguro: sem flashes de tela cheia, com fade suave por progresso e perto da camera
// ============================================================================

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 core_color : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 edge_color : source_color = vec3(0.75, 0.88, 1.0);
uniform float spike_amp : hint_range(0.0, 1.5) = 0.42;
uniform float chroma_strength : hint_range(0.0, 1.0) = 0.25;
uniform float near_fade_dist : hint_range(0.2, 3.0) = 1.1;

varying vec2 v_uv;
varying vec3 v_view_pos;
varying vec3 v_view_normal;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float spike_profile(float u) {
	float a = u * 6.2831853;
	float s1 = pow(0.5 + 0.5 * sin(a * 9.0 + 0.7), 3.0);
	float s2 = pow(0.5 + 0.5 * sin(a * 17.0 - 1.9), 4.0);
	float s3 = pow(0.5 + 0.5 * cos(a * 5.0 + 2.4), 2.5);
	return clamp(s1 * 0.60 + s2 * 0.45 + s3 * 0.35, 0.0, 1.0);
}

void vertex() {
	v_uv = UV;
	// Expande radialmente no plano XY e puxa os espinhos para tras (-Z) criando um colar conico 3D
	float p_ease = 1.0 - pow(1.0 - clamp(progress, 0.0, 1.0), 2.4);
	float sp = spike_profile(UV.x);
	float radial_mask = UV.y; // 0 = borda interna, 1 = ponta externa dos espinhos
	vec3 pos = VERTEX;

	float rad_scale = mix(0.34, 1.62, p_ease);
	pos.xy *= rad_scale;

	vec2 rad_dir = length(pos.xy) > 0.0001 ? normalize(pos.xy) : vec2(1.0, 0.0);
	pos.xy += rad_dir * (radial_mask * sp * spike_amp * mix(0.35, 1.15, p_ease));
	pos.z -= radial_mask * (0.10 + 0.08 * sp) * mix(0.4, 1.0, p_ease);

	v_view_pos = (MODELVIEW_MATRIX * vec4(pos, 1.0)).xyz;
	v_view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX = pos;
}

void fragment() {
	float cam_fade = smoothstep(near_fade_dist * 0.45, near_fade_dist, length(v_view_pos));
	if (cam_fade <= 0.01 || progress >= 0.995) {
		discard;
	}

	float sp = spike_profile(v_uv.x);
	// Afinamento progressivo da borda interna para fora (efeito de anel quebrando em lascas)
	float inner_eat = 0.42 + smoothstep(0.08, 0.95, progress) * 0.48;
	float outer_cut = 1.0 - smoothstep(0.85, 1.0, v_uv.y - sp * 0.22);
	float inner_cut = smoothstep(inner_eat - 0.14, inner_eat + 0.08, v_uv.y + sp * 0.18);

	// Quebra angular em fragmentos nos ultimos 40% da vida
	float angular_break = 0.5 + 0.5 * sin(v_uv.x * 6.2831853 * 13.0 + progress * 4.0);
	float late_erode = smoothstep(0.55, 0.98, progress) * 0.72;
	float frag_mask = mix(1.0, smoothstep(late_erode, late_erode + 0.22, angular_break * 0.55 + sp * 0.55), smoothstep(0.30, 0.60, progress));

	float alpha = inner_cut * outer_cut * frag_mask * (1.0 - smoothstep(0.82, 1.0, progress)) * cam_fade;
	if (alpha <= 0.02) {
		discard;
	}

	vec3 V = normalize(-v_view_pos);
	float ndotv = clamp(abs(dot(normalize(v_view_normal), V)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 1.8);

	vec3 col = mix(core_color, edge_color, clamp(v_uv.y * 0.65 + fresnel * 0.60, 0.0, 1.0));
	// Micro-dispersao cromatica ciano/coral nas bordas externas em golpes pesados
	if (chroma_strength > 0.01) {
		float edge_band = clamp((1.0 - ndotv) * v_uv.y, 0.0, 1.0);
		vec3 tint = sin(v_uv.x * 6.2831853 * 3.0) >= 0.0 ? vec3(0.25, 0.95, 1.0) : vec3(1.0, 0.35, 0.58);
		col = mix(col, tint, edge_band * chroma_strength * 0.65);
	}

	ALBEDO = col;
	ALPHA = clamp(alpha * 0.42, 0.0, 1.0);
}
