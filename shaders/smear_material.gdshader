shader_type spatial;
render_mode cull_back;

// ============================================================================
// Smear Material (Lit / PBR) - Godot 4
// Família 1/3: Smear de movimento rápido, arremessos, Impact Frame e Hit Flash.
// (Separado do AfterImageBlink e do Echo para não haver conflito de uniforms.)
// ============================================================================

group_uniforms BaseMaterial;
uniform vec4 base_albedo : source_color = vec4(1.0);
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.5;
uniform vec3 base_emission : source_color = vec3(0.0);
uniform float base_emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform bool use_vertex_color = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(-4.0, 4.0) = 1.0;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_roughness_tex = false;
uniform sampler2D metallic_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_metallic_tex = false;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_ao_tex = false;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;

group_uniforms SmearDeform;
uniform vec3 smear_dir_world = vec3(1.0, 0.0, 0.0);
uniform float smear_strength : hint_range(0.0, 4.0) = 0.0;
uniform vec3 mesh_center = vec3(0.0);
uniform vec3 mesh_half_extents = vec3(0.5);
uniform float noise_scale : hint_range(0.1, 20.0) = 3.0;
uniform float spike_variation : hint_range(0.0, 1.0) = 0.65;
uniform float spike_sharpness : hint_range(0.5, 4.0) = 1.8;
uniform float lead_stretch : hint_range(0.0, 0.5) = 0.08;
uniform float trail_taper : hint_range(0.0, 0.6) = 0.18;
uniform vec3 curve_dir_world = vec3(0.0, 0.0, 0.0);
uniform float curve_strength : hint_range(-2.0, 2.0) = 0.0;
uniform bool use_noise_tex = false;
uniform sampler3D noise_tex : hint_default_black, filter_linear_mipmap, repeat_enable;

group_uniforms MangaStripes;
uniform float stripe_intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec3 stripe_dark : source_color = vec3(0.012, 0.014, 0.016);
uniform vec3 stripe_light : source_color = vec3(0.93, 0.94, 0.95);
uniform vec3 accent_color : source_color = vec3(0.35, 0.92, 1.0);
uniform float accent_strength : hint_range(0.0, 1.0) = 0.0;
uniform float stripe_density : hint_range(1.0, 20.0) = 7.5;
uniform float scratch_intensity : hint_range(0.0, 1.0) = 0.82;
uniform float front_preserve : hint_range(0.0, 1.0) = 0.25;
uniform float anim_fps : hint_range(0.0, 60.0, 1.0) = 18.0;
uniform float stripe_scroll_speed : hint_range(0.0, 30.0) = 7.0;

group_uniforms RimAndImpact;
uniform vec3 rim_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float rim_intensity : hint_range(0.0, 2.0) = 0.7;
uniform float fresnel_boost : hint_range(0.0, 1.5) = 0.4;
uniform float smear_emission : hint_range(0.0, 4.0) = 0.45;
uniform float impact_frame : hint_range(0.0, 1.0) = 0.0;
uniform bool impact_invert = false;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hit_flash_color : source_color = vec3(1.0, 1.0, 1.0);
group_uniforms;

varying float v_trail_mask;
varying vec3 v_rel_local;
varying vec3 v_dir;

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
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float sample_noise3(vec3 p) {
	if (use_noise_tex) {
		return texture(noise_tex, p * 0.22).r;
	}
	return 0.65 * vnoise3(p) + 0.35 * vnoise3(p * 2.13 + vec3(13.7, 7.1, 5.3));
}

float get_stepped_time() {
	return anim_fps > 0.5 ? floor(TIME * anim_fps) / anim_fps : 0.0;
}

void vertex() {
	vec3 rel = VERTEX - mesh_center;
	v_rel_local = rel;

	if (smear_strength <= 0.0001) {
		v_trail_mask = 0.0;
		v_dir = vec3(1.0, 0.0, 0.0);
	} else {
		mat4 inv_model = inverse(MODEL_MATRIX);
		vec3 raw_dir = (inv_model * vec4(smear_dir_world, 0.0)).xyz;
		vec3 dir = length(raw_dir) > 0.0001 ? normalize(raw_dir) : vec3(1.0, 0.0, 0.0);

		float ext = max(dot(abs(dir), mesh_half_extents), 0.05);
		float signed_pos = clamp(dot(rel, -dir) / ext, -1.0, 1.0);
		float trail_mask = pow(smoothstep(-0.22, 0.95, signed_pos), 1.25);

		float t = get_stepped_time();
		vec3 np = rel * noise_scale;
		np -= dir * dot(np, dir) * 0.5;
		np += dir * (t * stripe_scroll_speed * 0.35);

		float n_broad = sample_noise3(np);
		float n_sharp = pow(sample_noise3(np * 2.15 + vec3(4.2, -3.1, 7.7)), spike_sharpness);
		float n_comb = clamp(n_broad * 0.55 + n_sharp * 0.75, 0.0, 1.35);

		float base_stretch = mix(1.0, 0.32 + 0.68 * n_comb, spike_variation);
		VERTEX -= dir * (trail_mask * smear_strength * base_stretch);

		float front_mask = smoothstep(0.15, 0.95, -signed_pos);
		VERTEX += dir * (front_mask * clamp(smear_strength, 0.0, 1.5) * lead_stretch * ext);

		vec3 perp = rel - dir * dot(rel, dir);
		VERTEX -= perp * (trail_mask * clamp(smear_strength, 0.0, 1.5) * trail_taper);

		if (abs(curve_strength) > 0.0001 && length(curve_dir_world) > 0.0001) {
			vec3 cdir = normalize((inv_model * vec4(curve_dir_world, 0.0)).xyz);
			VERTEX += cdir * (trail_mask * trail_mask * smear_strength * curve_strength);
		}

		NORMAL = normalize(mix(NORMAL, normalize(NORMAL - dir * 0.35), trail_mask * clamp(smear_strength * 0.45, 0.0, 0.75)));
		v_trail_mask = trail_mask;
		v_dir = dir;
	}
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 alb = base_albedo.rgb;
	if (use_vertex_color) {
		alb *= COLOR.rgb;
	}
	if (use_texture) {
		alb *= texture(albedo_tex, uv).rgb;
	}
	float met = base_metallic * (use_metallic_tex ? texture(metallic_tex, uv).r : 1.0);
	float rgh = base_roughness * (use_roughness_tex ? texture(roughness_tex, uv).r : 1.0);
	if (use_normal_map) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	if (use_ao_tex) {
		AO = texture(ao_tex, uv).r;
		AO_LIGHT_AFFECT = ao_strength;
	}

	vec3 final_col = alb;
	float mask = 0.0;
	vec3 extra_emission = vec3(0.0);

	if (smear_strength > 0.0001 && stripe_intensity > 0.0001) {
		vec3 d = length(v_dir) > 0.0001 ? normalize(v_dir) : vec3(1.0, 0.0, 0.0);
		vec3 ref_ax = abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 u_ax = normalize(cross(ref_ax, d));
		vec3 v_ax = normalize(cross(d, u_ax));

		float t = get_stepped_time();
		float along = dot(v_rel_local, d) + t * stripe_scroll_speed;
		float across_u = dot(v_rel_local, u_ax);
		float across_v = dot(v_rel_local, v_ax);

		float wob = sample_noise3(vec3(along * 0.65, across_u * 2.2, across_v * 2.2));
		float band_coord = across_v * stripe_density + across_u * (stripe_density * 0.6) + wob * 1.45 + along * 0.28;
		float fw_band = max(fwidth(band_coord) * 6.2831853, 0.06);
		float stripe = smoothstep(-fw_band, fw_band, sin(band_coord * 6.2831853));

		float sc_coord = across_v * (stripe_density * 2.4) - across_u * (stripe_density * 1.45) + wob * 2.2;
		float sc_s = abs(sin(sc_coord * 3.14159265));
		float fw_sc = max(fwidth(sc_coord) * 1.8, 0.05);
		float scratch = 1.0 - smoothstep(0.06, 0.06 + fw_sc + 0.10, sc_s);

		vec3 light_col = mix(stripe_light, accent_color, accent_strength * smoothstep(0.25, 0.95, v_trail_mask));
		vec3 striped = mix(stripe_dark, light_col, stripe);
		striped = mix(striped, stripe_light, scratch * scratch_intensity);

		float trail_blend = mix(1.0, smoothstep(0.0, 0.35, v_trail_mask), front_preserve);
		float fade = clamp(smear_strength * 1.4, 0.0, 1.0);
		mask = clamp(fade * stripe_intensity * trail_blend, 0.0, 1.0);

		float transition_rim = exp(-pow((v_trail_mask - 0.16) / 0.09, 2.0)) * clamp(smear_strength * 1.2, 0.0, 1.0);
		float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float fresnel = pow(1.0 - ndotv, 2.8) * fade * fresnel_boost;
		float rim_total = clamp(transition_rim * rim_intensity + fresnel, 0.0, 1.0) * stripe_intensity;

		vec3 active_rim = mix(rim_color, accent_color, accent_strength * 0.65);
		final_col = mix(alb, striped, mask);
		final_col = mix(final_col, active_rim, rim_total * 0.65);

		float bright_lines = clamp(stripe * 0.5 + scratch * 0.7 + rim_total, 0.0, 1.0);
		extra_emission = mix(light_col, active_rim, rim_total) * bright_lines * mask * smear_emission;
	}

	if (impact_frame > 0.001) {
		float luma = dot(final_col, vec3(0.299, 0.587, 0.114));
		float bw = smoothstep(0.32, 0.62, luma);
		float safe_imp = min(impact_frame, 0.75);
		vec3 imp_col = mix(vec3(0.08), vec3(0.92), bw);
		final_col = mix(final_col, imp_col, safe_imp);
		extra_emission = mix(extra_emission, imp_col * 0.45, safe_imp);
	}

	if (hit_flash > 0.001) {
		final_col = mix(final_col, hit_flash_color, hit_flash);
		extra_emission += hit_flash_color * hit_flash * 1.4;
	}

	ALBEDO = final_col;
	METALLIC = met * (1.0 - max(mask, impact_frame) * 0.85);
	ROUGHNESS = mix(rgh, 0.8, max(mask, impact_frame));
	EMISSION = base_emission * base_emission_energy * (1.0 - mask) + extra_emission;
}


