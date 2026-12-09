shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// ============================================================================
// AfterImageBlink Material (Lit / PBR) - Godot 4.7
// Calibrado sobre o vídeo de referência AfterImageBlink (video_1.mp4):
// - Preserva 100% da textura/albedo/normal/roughness/metallic originais
// - Quebra a malha em lascas/lâminas alongadas com recorte seco (ALPHA_SCISSOR_THRESHOLD)
//   projetando sombra fragmentada real no chão
// - Camada secundária de micro-lascas (fleck_bias) que sobrevive no fim do dissolve
// - Estritamente horizontal por padrão (streak_up_tilt = 0.0, height_shear = 0.0)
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

group_uniforms AfterImageBlink;
uniform vec3 dissipate_dir_world = vec3(1.0, 0.0, 0.0);
uniform float blink_stretch : hint_range(0.0, 4.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float streak_up_tilt : hint_range(-1.0, 1.5) = 0.0;
uniform float streak_elongation : hint_range(0.1, 2.0) = 0.30;
uniform float shard_density : hint_range(1.0, 18.0) = 6.2;
uniform float shard_drift : hint_range(0.0, 2.5) = 0.55;
uniform float spike_sharpness : hint_range(0.5, 4.0) = 1.75;
uniform float fleck_bias : hint_range(0.0, 0.5) = 0.18;
uniform float directional_wipe : hint_range(0.0, 1.0) = 0.42;
uniform float height_shear : hint_range(0.0, 1.0) = 0.0;
uniform float edge_darken : hint_range(0.0, 0.8) = 0.24;
uniform float noise_scale : hint_range(0.2, 12.0) = 1.25;
uniform vec3 mesh_center = vec3(0.0);
uniform vec3 mesh_half_extents = vec3(0.5);
uniform bool use_noise_tex = true;
uniform sampler3D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

group_uniforms AnimeEnergyBonus;
uniform vec3 energy_rim_color : source_color = vec3(0.45, 0.92, 1.0);
uniform float energy_rim_strength : hint_range(0.0, 4.0) = 0.0;
group_uniforms;

varying vec3 v_rel_local;
varying vec3 v_dir_local;
varying float v_along_norm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3_fast(vec3 p) {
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

void build_basis(vec3 d, out vec3 u_ax, out vec3 v_ax) {
	vec3 ref_ax = abs(d.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	u_ax = normalize(cross(ref_ax, d));
	v_ax = normalize(cross(d, u_ax));
}

// Lascas primárias alongadas + micro-lascas pontiagudas que sobrevivem até o fim do dissolve
vec2 aniso_shard_sample(vec3 rel, vec3 d) {
	vec3 u_ax;
	vec3 v_ax;
	build_basis(d, u_ax, v_ax);
	float along = dot(rel, d);
	float au = dot(rel, u_ax);
	float av = dot(rel, v_ax);
	vec3 p = vec3(along * streak_elongation, au * shard_density, av * shard_density) * noise_scale;

	if (use_noise_tex) {
		float c1 = texture(noise_tex, p * 0.14).r;
		float c2 = texture(noise_tex, p * 0.31 + vec3(0.37, 0.19, 0.61)).r;
		float blades = clamp(c1 * 0.72 + c2 * 0.34, 0.0, 1.0);
		float flecks = pow(c2, 2.2) * (1.0 + fleck_bias);
		return vec2(clamp(max(blades, flecks), 0.0, 1.0), c2);
	}
	float n1 = vnoise3_fast(p);
	float n2 = vnoise3_fast(p * 2.35 + vec3(7.1, -3.4, 5.2));
	float blades = clamp(n1 * 0.68 + n2 * 0.38, 0.0, 1.0);
	float flecks = pow(n2, 2.1) * (1.0 + fleck_bias);
	return vec2(clamp(max(blades, flecks), 0.0, 1.0), n2);
}

void vertex() {
	vec3 rel = VERTEX - mesh_center;
	v_rel_local = rel;

	vec3 tilted_world = dissipate_dir_world;
	if (length(tilted_world) < 0.0001) {
		tilted_world = vec3(1.0, 0.0, 0.0);
	}
	tilted_world = normalize(normalize(tilted_world) + vec3(0.0, streak_up_tilt, 0.0));

	vec3 raw_dir = (inverse(MODEL_MATRIX) * vec4(tilted_world, 0.0)).xyz;
	vec3 dir = length(raw_dir) > 0.0001 ? normalize(raw_dir) : vec3(1.0, 0.0, 0.0);
	v_dir_local = dir;

	float ext_d = max(dot(abs(dir), mesh_half_extents), 0.08);
	v_along_norm = clamp(dot(rel, dir) / ext_d * 0.5 + 0.5, 0.0, 1.0);

	if (blink_stretch > 0.0001) {
		vec2 cell = aniso_shard_sample(rel, dir);
		float spike = pow(cell.x, spike_sharpness);
		float per_shard_speed = 0.40 + 1.15 * cell.y;

		float ext_y = max(mesh_half_extents.y, 0.1);
		float h_norm = clamp((rel.y + ext_y) / (2.0 * ext_y), 0.0, 1.0);
		float shear = h_norm * height_shear;

		float drift_push = dissolve * shard_drift * per_shard_speed;
		float disp = blink_stretch * (0.10 + 1.12 * spike + shear) + drift_push;
		VERTEX += dir * disp;

		// Afunilamento perpendicular para criar pontas de lâmina nítidas como no vídeo 1
		vec3 perp = rel - dir * dot(rel, dir);
		VERTEX -= perp * (clamp(blink_stretch, 0.0, 1.8) * spike * 0.14);
	}
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 alb = base_albedo.rgb;
	float alpha_tex = base_albedo.a;
	if (use_vertex_color) {
		alb *= COLOR.rgb;
		alpha_tex *= COLOR.a;
	}
	if (use_texture) {
		vec4 tex = texture(albedo_tex, uv);
		alb *= tex.rgb;
		alpha_tex *= tex.a;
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

	vec3 cut_glow = vec3(0.0);
	float d_amt = clamp(dissolve, 0.0, 1.0);
	if (d_amt > 0.001) {
		vec3 d = length(v_dir_local) > 0.0001 ? normalize(v_dir_local) : vec3(1.0, 0.0, 0.0);
		vec2 cell = aniso_shard_sample(v_rel_local, d);
		float wipe_bias = (v_along_norm - 0.5) * directional_wipe;
		float threshold = mix(-0.08, 1.06, d_amt) - wipe_bias;
		float diff = cell.x - threshold;
		if (diff < 0.0) {
			discard;
		}
		float cut_edge = 1.0 - smoothstep(0.0, 0.075, diff);
		alb *= mix(1.0, 1.0 - edge_darken, cut_edge);
		if (energy_rim_strength > 0.001) {
			cut_glow = energy_rim_color * cut_edge * energy_rim_strength;
		}
	}

	ALBEDO = alb;
	ALPHA = alpha_tex;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	METALLIC = met;
	ROUGHNESS = rgh;
	EMISSION = base_emission * base_emission_energy + cut_glow;
}
