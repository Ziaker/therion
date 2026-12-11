shader_type spatial;
render_mode unshaded, cull_back;

// ============================================================================
// Ball Stripe Estilizado v3 (Dodgeball Anime / Arcade + Smear Integrado) - Godot 4
// - Listras com anti-aliasing via fwidth() + torção espiral (spin_twist)
// - Smear de movimento nativo (mesma linguagem visual do smear_material):
//   deforma a cauda da bola em pontas agudas com rasuras anime e cor de destaque
// - Cel-shading de 2 tons + retícula mangá (halftone) + contorno Fresnel ink
// - Feedback de carga (charge_level), pulso coletável (pickable_pulse),
//   Impact Frame (Sakuga) e Hit Flash
// ============================================================================

group_uniforms Stripes;
uniform vec3 base_color : source_color = vec3(1.0, 0.541, 0.239);
uniform vec3 stripe_color : source_color = vec3(0.957, 0.945, 0.871);
uniform float stripe_count : hint_range(1.0, 16.0, 1.0) = 3.0;
uniform float stripe_half : hint_range(0.005, 0.45) = 0.058;
uniform float stripe_slant : hint_range(-2.0, 2.0) = 0.0;
uniform float spin_twist : hint_range(-3.0, 3.0) = 0.0;
uniform float stripe_scroll_speed : hint_range(-10.0, 10.0) = 0.0;
uniform float stripe_outline_width : hint_range(0.0, 0.08) = 0.012;
uniform vec3 stripe_outline_color : source_color = vec3(0.12, 0.07, 0.05);
uniform bool use_spherical_mapping = false;

group_uniforms BallSmear;
uniform vec3 smear_dir_world = vec3(1.0, 0.0, 0.0);
uniform float smear_strength : hint_range(0.0, 3.5) = 0.0;
uniform float smear_spike_sharpness : hint_range(0.5, 4.0) = 1.85;
uniform float smear_taper : hint_range(0.0, 0.6) = 0.22;
// 0 = a cauda mantem o proprio material da bola (referencia Dynamic Smears: sem faixas coloridas na cauda).
uniform float smear_stripe_intensity : hint_range(0.0, 1.0) = 0.0;
// Numero de dentes do serrilhado da cauda (inteiro, para fechar a volta sem emenda).
uniform float smear_teeth : hint_range(3.0, 14.0, 1.0) = 7.0;
uniform vec3 smear_dark : source_color = vec3(0.02, 0.018, 0.016);
uniform vec3 smear_light : source_color = vec3(1.0, 0.541, 0.239);
uniform vec3 smear_accent_color : source_color = vec3(1.0, 0.541, 0.239);
uniform float smear_accent_strength : hint_range(0.0, 1.0) = 0.55;
uniform float smear_anim_fps : hint_range(0.0, 60.0, 1.0) = 20.0;
uniform float mesh_radius : hint_range(0.05, 2.0) = 0.28;

group_uniforms StylizedShading;
uniform vec3 light_dir_world = vec3(0.45, 0.8, 0.35);
uniform float cel_shade_strength : hint_range(0.0, 1.0) = 0.34;
uniform float cel_threshold : hint_range(-0.5, 0.8) = 0.08;
uniform vec3 shadow_tint : source_color = vec3(0.52, 0.45, 0.40);
uniform float halftone_strength : hint_range(0.0, 1.0) = 0.18;
uniform float halftone_scale : hint_range(2.0, 20.0) = 7.0;
uniform float specular_strength : hint_range(0.0, 1.0) = 0.48;
uniform float specular_size : hint_range(0.005, 0.25) = 0.048;
uniform float ink_outline_strength : hint_range(0.0, 1.0) = 0.24;
uniform vec3 ink_outline_color : source_color = vec3(0.06, 0.05, 0.05);

group_uniforms RimAndCharge;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.48;
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform vec3 rim_color : source_color = vec3(1.0, 0.96, 0.86);
uniform float charge_level : hint_range(0.0, 1.0) = 0.0;
uniform vec3 charge_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 charge_core_color : source_color = vec3(1.0, 1.0, 0.96);
uniform vec3 velocity_world = vec3(0.0);
uniform float pickup_glow : hint_range(0.0, 1.0) = 0.0;
uniform float charge_pulse_speed : hint_range(0.0, 30.0) = 18.0;
uniform float pickable_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float impact_frame : hint_range(0.0, 1.0) = 0.0;
uniform bool impact_invert = false;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hit_flash_color : source_color = vec3(1.0, 1.0, 1.0);
group_uniforms;

varying vec3 v_obj_pos;
varying vec3 v_smear_dir;
varying float v_trail_mask;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float get_step_time() {
	return smear_anim_fps > 0.5 ? floor(TIME * smear_anim_fps) / smear_anim_fps : TIME;
}

void vertex() {
	v_obj_pos = VERTEX;
	v_trail_mask = 0.0;
	v_smear_dir = vec3(1.0, 0.0, 0.0);

	// Smear nativo da bola (estica a traseira em pontas agudas estilo anime)
	// Obs: Squash & Stretch é aplicado exclusivamente no nó pai 'visual' em ball.gd.
	if (smear_strength > 0.0001 && length(smear_dir_world) > 0.0001) {
		vec3 raw_dir = (inverse(MODEL_MATRIX) * vec4(smear_dir_world, 0.0)).xyz;
		vec3 dir = length(raw_dir) > 0.0001 ? normalize(raw_dir) : vec3(1.0, 0.0, 0.0);
		float ext = max(mesh_radius, 0.08);
		float back_pos = clamp(dot(VERTEX, -dir) / ext, -1.0, 1.0);
		float trail_mask = pow(smoothstep(-0.18, 0.95, back_pos), 1.3);

		// Cauda serrilhada (referencia Dynamic Smears): a frente fica redonda e a traseira vira uma
		// fileira de dentes de comprimentos diferentes, que sorteiam de novo em passos de quadro.
		float t = get_step_time();
		vec3 up_ref = abs(dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 ax_u = normalize(cross(up_ref, dir));
		vec3 ax_v = cross(dir, ax_u);
		float turn = atan(dot(VERTEX, ax_v), dot(VERTEX, ax_u)) / 6.2831853 + 0.5; // 0..1
		float u_t = turn * smear_teeth;
		float cell = mod(floor(u_t), smear_teeth);
		float seed = floor(t * 12.0);
		float tri = 1.0 - abs(2.0 * fract(u_t) - 1.0);
		float tooth = pow(tri, 1.45);
		float tooth_len = 0.30 + 0.70 * hash11(cell * 7.13 + seed * 3.77);
		float n_broad = vnoise3(VERTEX * 5.0 + vec3(t * 3.0));
		float n_comb = clamp(tooth * tooth_len * 1.15 + n_broad * 0.18, 0.0, 1.3);

		VERTEX -= dir * (trail_mask * smear_strength * (0.22 + 1.1 * n_comb) * ext * 1.9);

		vec3 perp = VERTEX - dir * dot(VERTEX, dir);
		VERTEX -= perp * (trail_mask * clamp(smear_strength, 0.0, 1.6) * smear_taper);

		v_trail_mask = trail_mask;
		v_smear_dir = dir;
	}
}

void fragment() {
	vec2 base_uv = UV;
	if (use_spherical_mapping) {
		vec3 p = normalize(v_obj_pos);
		base_uv = vec2(atan(p.z, p.x) / 6.2831853 + 0.5, asin(clamp(p.y, -1.0, 1.0)) / 3.14159265 + 0.5);
	}

	float total_slant = stripe_slant + spin_twist * sin((base_uv.y - 0.5) * 3.14159265);
	float coord = (base_uv.x + base_uv.y * total_slant) * stripe_count + TIME * stripe_scroll_speed;
	float dist_center = abs(fract(coord) - 0.5);
	float aa = max(fwidth(coord) * 1.15, 0.002);

	float band = 1.0 - smoothstep(stripe_half - aa, stripe_half + aa, dist_center);

	vec3 col = base_color;
	if (stripe_outline_width > 0.0005) {
		float outer_edge = stripe_half + stripe_outline_width;
		float outline_mask = 1.0 - smoothstep(outer_edge - aa, outer_edge + aa, dist_center);
		col = mix(col, stripe_outline_color, outline_mask);
	}
	col = mix(col, stripe_color, band);

	// Iluminação estilizada em view space
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 l = normalize((VIEW_MATRIX * vec4(normalize(light_dir_world), 0.0)).xyz);

	float ndotl = dot(n, l);
	float lit = smoothstep(cel_threshold - 0.03, cel_threshold + 0.03, ndotl);

	float shadow_mask = 1.0 - lit;
	if (halftone_strength > 0.001 && shadow_mask > 0.01) {
		vec2 cell = fract(FRAGCOORD.xy / halftone_scale) - 0.5;
		float dot_pattern = step(length(cell), 0.34);
		shadow_mask = mix(shadow_mask, shadow_mask * (0.65 + 0.35 * dot_pattern), halftone_strength);
	}

	vec3 shaded_col = mix(col, col * shadow_tint, shadow_mask);
	col = mix(col, shaded_col, cel_shade_strength);

	vec3 h = normalize(l + v);
	float ndoth = max(dot(n, h), 0.0);
	float spec = smoothstep(1.0 - specular_size, 1.0 - specular_size * 0.55, ndoth);
	col = mix(col, vec3(1.0), spec * specular_strength * lit);

	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);

	if (ink_outline_strength > 0.001) {
		float ink = smoothstep(0.68, 0.82, 1.0 - ndotv);
		col = mix(col, ink_outline_color, ink * ink_outline_strength * (1.0 - charge_level * 0.85));
	}

	col = mix(col, rim_color, clamp(fresnel * rim_strength, 0.0, 1.0));

	// Rasuras de Smear na cauda esticada da bola em alta velocidade
	if (smear_strength > 0.001 && v_trail_mask > 0.02 && smear_stripe_intensity > 0.001) {
		vec3 d = length(v_smear_dir) > 0.0001 ? normalize(v_smear_dir) : vec3(1.0, 0.0, 0.0);
		vec3 ref_ax = abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 u_ax = normalize(cross(ref_ax, d));
		vec3 v_ax = normalize(cross(d, u_ax));

		float t = get_step_time();
		float along = dot(v_obj_pos, d) * 6.0 + t * 9.0;
		float au = dot(v_obj_pos, u_ax) * 14.0;
		float av = dot(v_obj_pos, v_ax) * 14.0;

		float wob = vnoise3(vec3(along * 0.5, au * 0.35, av * 0.35));
		float bcoord = av * 0.75 + au * 0.55 + wob * 1.4;
		float fw = max(fwidth(bcoord) * 6.2831853, 0.08);
		float stripe = smoothstep(-fw, fw, sin(bcoord * 6.2831853));

		vec3 light_c = mix(smear_light, smear_accent_color, smear_accent_strength * smoothstep(0.25, 0.95, v_trail_mask));
		vec3 smear_col = mix(smear_dark, light_c, stripe);
		float s_mask = clamp(v_trail_mask * clamp(smear_strength * 1.15, 0.0, 1.0) * smear_stripe_intensity, 0.0, 0.92);
		col = mix(col, smear_col, s_mask);
	}

	// Pulso sutil quando a bola está parada e pronta para coleta no chão
	if (pickable_pulse > 0.001) {
		float p_wave = 0.5 + 0.5 * sin(TIME * 4.5);
		col = mix(col, rim_color * 1.08, pickable_pulse * (fresnel * 0.55 + band * 0.16) * (0.45 + 0.55 * p_wave));
	}

	// Feedback de arremesso carregado / bola em chamas
	if (charge_level > 0.001) {
		float step_t = floor(TIME * 16.0) / 16.0;
		float pulse = 0.7 + 0.3 * sin(TIME * charge_pulse_speed);
		float streak = sin((base_uv.x * 14.0 + base_uv.y * 6.0 - step_t * 14.0) * 6.2831853);
		float spark = smoothstep(0.52, 0.85, streak) * charge_level;
		float charge_rim = clamp(fresnel * 1.55 + 0.20, 0.0, 1.0);
		vec3 energy = mix(charge_color, charge_core_color, clamp(spark + fresnel * 0.5, 0.0, 1.0));
		col = mix(col, energy * (1.15 + 0.42 * pulse), clamp(charge_level * (charge_rim + spark * 0.45), 0.0, 0.95));
	}

	// Energia branca sutil em faixas/rim dirigida por carga e velocidade
	float speed_energy = clamp(length(velocity_world) / 20.0, 0.0, 1.0);
	float lead = 0.0;
	if (dot(velocity_world, velocity_world) > 0.0001) {
		vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		lead = clamp(dot(world_n, normalize(velocity_world)), 0.0, 1.0);
	}
	float energy_mix = clamp(charge_level * 0.55 + speed_energy * 0.30, 0.0, 0.85);
	float energy_mask = fresnel * 0.55 + band * (0.10 + 0.20 * lead);
	col = mix(col, vec3(1.0, 0.985, 0.95), clamp(energy_mix * energy_mask, 0.0, 0.55));

	// Brilho pulsante de coleta (apenas feedback visual)
	if (pickup_glow > 0.001) {
		col += vec3(1.0, 0.985, 0.95) * pickup_glow * (0.10 + fresnel * 0.55);
	}

	// Impact Frame estilizado (fotossensibilidade segura: sem inversão abrupta ou strobe puro)
	if (impact_frame > 0.001) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float bw = smoothstep(0.32, 0.62, luma);
		col = mix(col, mix(vec3(0.08), vec3(0.92), bw), min(impact_frame, 0.75));
	}

	// Hit Flash instantâneo
	if (hit_flash > 0.001) {
		col = mix(col, hit_flash_color, hit_flash);
	}

	ALBEDO = col;
}


