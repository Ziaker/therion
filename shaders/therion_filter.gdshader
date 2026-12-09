shader_type canvas_item;
render_mode unshaded;

// Porte fiel dos modos 0 (print), 4 (signal) e 5 (scan) do
// Therion_Filter_Atelier.html. As formulas, nomes de uniforms e
// constantes sao os mesmos do fragmentSrc original.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform int mode = 0;
uniform float strength = 0.9;
uniform float detail = 5.2;
uniform float grain = 0.65;
uniform float tone = 0.55;
uniform float frame = 0.0;
uniform float split = 0.5;
uniform bool compare = false;
uniform bool bypass = false;

float lum(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 sample_at(vec2 p) {
	return textureLod(screen_texture, clamp(p, vec2(0.0), vec2(1.0)), 0.0).rgb;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + frame * 19.19) * 43758.5453);
}

void fragment() {
	vec3 raw = sample_at(SCREEN_UV);
	vec3 c = raw;

	// Referencia virtual 960x540: altura fixa em 540 unidades e largura
	// proporcional ao aspect ratio, para a reticula nao esticar.
	vec2 physical = 1.0 / max(SCREEN_PIXEL_SIZE, vec2(0.0000001));
	float aspect = physical.x / max(physical.y, 0.0000001);
	vec2 res = vec2(540.0 * aspect, 540.0);
	vec2 p = SCREEN_UV * res;
	vec2 px = SCREEN_PIXEL_SIZE;

	float l = lum(raw);
	float n = hash21(floor(p)) - 0.5;

	if (bypass || (compare && SCREEN_UV.x < split)) {
		COLOR = vec4(raw, 1.0);
	} else {
		if (mode == 0) {
			vec3 ink = vec3(0.075, 0.10, 0.095);
			vec3 paper = vec3(1.0, 0.94 - tone * 0.06, 0.82 - tone * 0.09);
			vec2 r = mat2(vec2(0.707, -0.707), vec2(0.707, 0.707)) * p / max(detail, 1.0);
			float radius = 0.47 * sqrt(clamp(1.0 - l, 0.0, 1.0));
			float dot_mask = 1.0 - smoothstep(radius - 0.06, radius + 0.06, length(fract(r) - 0.5));
			vec3 graded = mix(vec3(l), raw, 1.16);
			graded = clamp((graded - 0.5) * 1.28 + 0.53, 0.0, 1.0);
			c = mix(graded * paper, ink, dot_mask * grain * 0.73);
			c += n * 0.025 * grain;
		} else if (mode == 4) {
			vec2 d = (SCREEN_UV - 0.5) * 2.0;
			float k = length(d) * 0.65 + 0.35;
			vec2 o = vec2(detail * k / res.x, detail * d.y * 0.3 / res.y);
			vec3 a = sample_at(SCREEN_UV + o);
			vec3 b = sample_at(SCREEN_UV - o);
			c = vec3(a.r, raw.g, b.b);
			c = mix(c, sample_at(SCREEN_UV - vec2(9.0 * grain / res.x, 0.0)), grain * 0.22);
			c += n * grain * 0.09;
			c = mix(c, c * vec3(1.0 + tone * 0.10, 1.0, 1.0 + tone * 0.13), tone);
		} else if (mode == 5) {
			float beam = 0.5 + 0.5 * cos(6.2831853 * (p.y + 0.5) / detail);
			float scan = 1.0 - grain * pow(1.0 - beam, 1.4) * 0.72;
			float mask = mod(floor(p.x), 3.0);
			vec3 m = vec3(
				mask < 1.0 ? 1.0 : 0.87,
				(mask >= 1.0 && mask < 2.0) ? 1.0 : 0.87,
				mask >= 2.0 ? 1.0 : 0.87
			);
			vec3 blur = (
				sample_at(SCREEN_UV + vec2(px.x, 0.0)) +
				sample_at(SCREEN_UV - vec2(px.x, 0.0)) +
				sample_at(SCREEN_UV + vec2(0.0, px.y)) +
				sample_at(SCREEN_UV - vec2(0.0, px.y))
			) * 0.25;
			c = (raw + max(blur - vec3(0.50), vec3(0.0)) * tone * 0.35) * scan * mix(vec3(1.0), m, tone);
		}
		COLOR = vec4(clamp(mix(raw, c, strength), 0.0, 1.0), 1.0);
	}
}
