shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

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

group_uniforms EchoPhase;
uniform vec3 dissipate_dir_world = vec3(1.0, 0.0, 0.0);
uniform float echo_progress : hint_range(0.0, 1.0) = 0.0;
uniform float layer_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float layer_seed : hint_range(0.0, 100.0) = 0.0;
uniform float spike_strength : hint_range(0.0, 3.0) = 1.22;
uniform float spike_sharpness : hint_range(1.0, 5.0) = 2.4;
uniform float band_frequency : hint_range(4.0, 48.0) = 28.0;
uniform float band_jitter : hint_range(0.0, 1.2) = 0.30;
uniform float jitter_fps : hint_range(0.0, 60.0, 1.0) = 24.0;
uniform float streak_stretch : hint_range(0.1, 2.0) = 0.32;
uniform float noise_scale : hint_range(0.2, 12.0) = 1.6;
uniform vec3 mesh_center = vec3(0.0);
uniform vec3 mesh_half_extents = vec3(0.5);

group_uniforms EchoAnimeTint;
uniform vec3 echo_tint : source_color = vec3(0.42, 0.92, 1.0);
uniform float echo_tint_strength : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

varying vec3 v_rel_local;
varying vec3 v_dir_local;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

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

void vertex() {
	vec3 rel = VERTEX - mesh_center;
	v_rel_local = rel;

	vec3 wd = length(dissipate_dir_world) > 0.0001 ? normalize(dissipate_dir_world) : vec3(1.0, 0.0, 0.0);
	vec3 raw_dir = (inverse(MODEL_MATRIX) * vec4(wd, 0.0)).xyz;
	vec3 dir = length(raw_dir) > 0.0001 ? normalize(raw_dir) : vec3(1.0, 0.0, 0.0);
	v_dir_local = dir;

	if (echo_progress > 0.0001) {
		float ext = max(dot(abs(dir), mesh_half_extents), 0.08);
		float wake = smoothstep(-0.65, 0.75, dot(rel, dir) / ext);
		float step_t = jitter_fps > 0.5 ? floor(TIME * jitter_fps) / jitter_fps : TIME;

		float slice_id = floor(rel.y * band_frequency + layer_seed);
		float slice_rnd = hash11(slice_id + floor(step_t * 17.0) * 19.31 + layer_seed) * 2.0 - 1.0;
		float jitter_env = sin(clamp(echo_progress, 0.0, 1.0) * 3.14159265);
		VERTEX += dir * (slice_rnd * band_jitter * jitter_env);

		float spike_env = smoothstep(0.0, 0.35, echo_progress);
		float n_spike = vnoise3(vec3(rel.x * 2.4, rel.y * 6.5, rel.z * 2.4) * noise_scale + vec3(layer_seed, 0.0, layer_seed * 0.5));
		float sharp = pow(n_spike, spike_sharpness);

		float dir_push = (0.08 + 1.5 * sharp) * mix(0.45, 1.25, wake) * spike_env * spike_strength * (0.35 + 0.85 * echo_progress);
		VERTEX += dir * dir_push;
		VERTEX += NORMAL * (sharp * 0.14 * spike_env * (1.0 - echo_progress * 0.45));
	}
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 alb = base_albedo.rgb;
	float alpha_out = base_albedo.a * layer_alpha;
	if (use_vertex_color) {
		alb *= COLOR.rgb;
		alpha_out *= COLOR.a;
	}
	if (use_texture) {
		vec4 tex = texture(albedo_tex, uv);
		alb *= tex.rgb;
		alpha_out *= tex.a;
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

	vec3 tint_glow = vec3(0.0);
	if (echo_progress > 0.001) {
		vec3 d = length(v_dir_local) > 0.0001 ? normalize(v_dir_local) : vec3(1.0, 0.0, 0.0);
		float along = dot(v_rel_local, d);
		float side = dot(v_rel_local, vec3(-d.z, 0.0, d.x));

		float wob = vnoise3(vec3(along * streak_stretch, v_rel_local.y * 4.2, layer_seed * 0.3) * noise_scale);
		float slice_wave = 0.5 + 0.5 * sin(v_rel_local.y * band_frequency + wob * 4.8 + layer_seed);
		float streak_n = vnoise3(vec3(along * streak_stretch * 1.4, v_rel_local.y * 8.2, side * 2.4) * noise_scale);
		float band_mask = clamp(slice_wave * 0.55 + streak_n * 0.55, 0.0, 1.0);

		float fade = 1.0 - smoothstep(0.15, 0.98, echo_progress);
		float band_alpha = smoothstep(echo_progress * 0.84 - 0.14, echo_progress * 0.84 + 0.26, band_mask);
		alpha_out *= mix(1.0, band_alpha * fade, smoothstep(0.04, 0.32, echo_progress));

		if (echo_tint_strength > 0.001) {
			float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
			float fresnel = pow(1.0 - ndotv, 2.2);
			float t_mix = clamp((fresnel * 0.7 + echo_progress * 0.55) * echo_tint_strength, 0.0, 1.0);
			alb = mix(alb, echo_tint, t_mix * 0.65);
			tint_glow = echo_tint * t_mix * 1.35;
		}
	}

	ALBEDO = alb;
	ALPHA = clamp(alpha_out, 0.0, 1.0);
	METALLIC = met;
	ROUGHNESS = rgh;
	EMISSION = base_emission * base_emission_energy + tint_glow;
}
