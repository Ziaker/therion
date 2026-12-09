shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 cloth_color : source_color = vec4(0.87, 0.88, 0.85, 1.0);
uniform float wind_strength = 1.0;
uniform float wind_speed = 2.4;

varying float shade;

float flag_wave(float u, float v) {
	float w = sin(u * 5.6 + v * 1.4 - TIME * wind_speed) * 0.30 * u * wind_strength;
	w += sin(u * 11.0 - v * 3.6 + TIME * wind_speed * 1.65) * 0.07 * u;
	return w;
}

void vertex() {
	float u = UV.x;
	float v = UV.y;

	// Anchored at the pole (u = 0); the free edge (u = 1) travels.
	float wave = flag_wave(u, v);
	// Flap along the mesh normal (local Y); local Z is vertical once stood up.
	VERTEX.y += wave;
	VERTEX.z += wave * 0.35;
	VERTEX.z += sin(u * 4.0 - TIME * 1.15) * 0.025 * u;
	// Slight taper toward the free end.
	VERTEX.y *= 1.0 - 0.06 * u;

	// Analytic slope gives the fold normal; light from the upper left.
	float slope_u = (flag_wave(u + 0.02, v) - wave) / 0.02;
	float slope_v = (flag_wave(u, v + 0.02) - wave) / 0.02;
	vec3 n = normalize(vec3(-slope_u, 1.0, -slope_v * 0.6));
	vec3 light_dir = normalize(vec3(-0.65, 0.75, 0.35));
	float diffuse = max(dot(n, light_dir), 0.0);
	float fold_a = 0.5 + 0.5 * sin(u * 8.0 + v * 2.5 - TIME * 2.6);
	shade = 0.34 + 0.62 * diffuse + 0.10 * fold_a + (1.0 - v) * 0.06;
	shade *= mix(0.72, 1.0, smoothstep(0.0, 0.12, u));
}

void fragment() {
	ALBEDO = cloth_color.rgb * shade;
	ALPHA = cloth_color.a;
}
