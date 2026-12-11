shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// ============================================================================
// Hit FX 3D Relief Shader v3 (Godot 4.7)
// - Compativel com hit_00..07.res atuais e com malhas v3 (ARRAY_NORMAL + COLOR AO + UV2)
// - Relevo 3D com bisel suave, Fresnel geometrico em view-space (dFdx/dFdy),
//   AO de cavidade por vertice (COLOR.r), shimmer energetico na crista,
//   micro-dispersao RGB nas bordas (chroma_split) e soft-fade perto da camera.
// ============================================================================

uniform sampler2D albedo_tex : source_color, filter_linear, repeat_disable;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_cut : hint_range(0.05, 0.6) = 0.20;
uniform float alpha_softness : hint_range(0.01, 0.25) = 0.08;
uniform float relief_height : hint_range(0.05, 1.0) = 0.30;

uniform vec3 core_color : source_color = vec3(1.0, 0.995, 0.98);
uniform vec3 bevel_color : source_color = vec3(0.80, 0.87, 0.95);
uniform vec3 rim_color : source_color = vec3(1.0, 0.98, 0.92);
uniform float relief_shade_strength : hint_range(0.0, 1.0) = 0.38;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.42;
uniform float core_boost : hint_range(1.0, 1.8) = 1.12;

uniform float chroma_split : hint_range(0.0, 0.025) = 0.0022;
uniform float shimmer_strength : hint_range(0.0, 0.5) = 0.14;
uniform float punch_expand : hint_range(-0.15, 0.25) = 0.0;
uniform float near_fade_dist : hint_range(0.2, 3.0) = 1.15;

varying float v_relief;
varying float v_cavity_ao;
varying vec3 v_view_pos;

void vertex() {
	v_relief = clamp(VERTEX.z / max(relief_height, 0.01), 0.0, 1.0);
	v_cavity_ao = clamp(COLOR.r, 0.55, 1.0);
	vec3 pos = VERTEX;
	if (abs(punch_expand) > 0.0001) {
		pos.xy *= (1.0 + punch_expand * (0.35 + 0.65 * v_relief));
	}
	v_view_pos = (MODELVIEW_MATRIX * vec4(pos, 1.0)).xyz;
	VERTEX = pos;
}

void fragment() {
	float cam_fade = smoothstep(near_fade_dist * 0.40, near_fade_dist, length(v_view_pos));
	if (cam_fade <= 0.01 || fade <= 0.005) {
		discard;
	}

	vec4 c = texture(albedo_tex, UV);
	float aa = max(fwidth(c.a) * 1.15, alpha_softness);
	float mask = smoothstep(alpha_cut - aa, alpha_cut + aa, c.a);

	// Micro-dispersao RGB direcional na borda externa (estilo vfx4 / filtro THERION)
	vec2 radial_uv = UV - vec2(0.5);
	vec2 rdir = length(radial_uv) > 0.001 ? normalize(radial_uv) : vec2(1.0, 0.0);
	float a_r = c.a;
	float a_b = c.a;
	if (chroma_split > 0.0002) {
		a_r = texture(albedo_tex, clamp(UV + rdir * chroma_split, vec2(0.0), vec2(1.0))).a;
		a_b = texture(albedo_tex, clamp(UV - rdir * chroma_split, vec2(0.0), vec2(1.0))).a;
	}
	float mask_r = smoothstep(alpha_cut - aa, alpha_cut + aa, a_r);
	float mask_b = smoothstep(alpha_cut - aa, alpha_cut + aa, a_b);
	float max_mask = max(mask, max(mask_r, mask_b));
	if (max_mask <= 0.01) {
		discard;
	}

	// Gradiente suave da textura para sombreamento de bisel sem facetamento da grade
	vec2 ts = vec2(1.0) / max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	float step_px = 2.5;
	float a_l = texture(albedo_tex, UV - vec2(ts.x * step_px, 0.0)).a;
	float a_ri = texture(albedo_tex, UV + vec2(ts.x * step_px, 0.0)).a;
	float a_u = texture(albedo_tex, UV - vec2(0.0, ts.y * step_px)).a;
	float a_d = texture(albedo_tex, UV + vec2(0.0, ts.y * step_px)).a;
	vec3 bevel_n = normalize(vec3((a_l - a_ri) * 1.65, (a_d - a_u) * 1.65, 1.0));

	// Normal geometrica real do relevo 3D em view space (leitura real em 3/4 e lateral)
	vec3 dpdx = dFdx(v_view_pos);
	vec3 dpdy = dFdy(v_view_pos);
	vec3 cross_n = cross(dpdx, dpdy);
	vec3 geo_n = length(cross_n) > 0.00001 ? normalize(cross_n) : vec3(0.0, 0.0, 1.0);
	vec3 view_dir = normalize(-v_view_pos);
	float ndotv = clamp(abs(dot(geo_n, view_dir)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.1);

	vec3 light_dir = normalize(vec3(-0.35, 0.65, 0.68));
	float bevel_lit = clamp(dot(bevel_n, light_dir) * 0.5 + 0.5, 0.0, 1.0);
	float crown = smoothstep(0.12, 0.85, v_relief);

	// Shimmer radial sutil na crista para manter vida nos frames segurados em slow-mo
	float ripple = 0.5 + 0.5 * sin(length(radial_uv) * 26.0 - TIME * 18.0);
	float shade_factor = clamp(bevel_lit * 0.52 + crown * 0.52 + ripple * shimmer_strength * crown, 0.0, 1.0);
	vec3 sculpted = mix(bevel_color, core_color, smoothstep(0.22, 0.82, shade_factor));
	vec3 base_rgb = mix(c.rgb * core_color, c.rgb * sculpted, relief_shade_strength);
	base_rgb *= mix(1.0, v_cavity_ao, 0.45);

	// Realce Fresnel e crista no relevo 3D
	vec3 col = mix(base_rgb, rim_color * core_boost, clamp(fresnel * rim_strength + crown * 0.14, 0.0, 0.85));

	// Aplica franja RGB apenas onde os canais deslocados se separam nas pontas
	if (chroma_split > 0.0002) {
		vec3 rgb_split = vec3(mask_r, mask, mask_b) / max(max_mask, 0.001);
		float fringe_amt = clamp(max_mask - min(mask_r, min(mask, mask_b)), 0.0, 1.0);
		col = mix(col, rgb_split * core_boost, fringe_amt * 0.72);
	}

	float final_alpha = clamp(max(mask * c.a, max_mask * 0.68) * fade * cam_fade, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = final_alpha;
}
