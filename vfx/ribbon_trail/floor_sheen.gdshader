shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 base_color : source_color = vec4(0.012, 0.013, 0.015, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.035, 0.037, 0.040, 1.0);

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
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float sheen = smoothstep(1.1, 0.1, d);
	float n = vnoise(UV * 7.0) * 0.5 + vnoise(UV * 23.0) * 0.2;
	ALBEDO = base_color.rgb + sheen_color.rgb * (sheen * 0.55 + n * 0.15);
}
