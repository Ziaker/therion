shader_type canvas_item;
#include "res://shaders/alert_shape.gdshaderinc"

// "!" do alerta desenhado na tela (indicador de canto). Mesmo desenho do selo 3D.
uniform float wiggle : hint_range(-1.0, 1.0) = 0.0;
uniform float shine : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float ring : hint_range(0.0, 1.0) = 0.0;
uniform vec4 red : source_color = vec4(1.0, 0.10, 0.06, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	// anel quadrado de pulso
	vec2 q = abs(p);
	float rr = max(q.x, q.y) + 0.12 * min(q.x, q.y);
	float edge = mix(0.45, 0.98, ring);
	float ring_a = smoothstep(0.07, 0.0, abs(rr - edge)) * (1.0 - ring);
	p *= 0.86 * 1.45;
	float a = wiggle * 0.30;
	p = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * p;
	p.x -= p.y * 0.16;
	float d = shape(p);
	float alpha = 1.0 - smoothstep(-0.008, 0.014, d - 0.075);
	vec3 col = vec3(0.09, 0.0, 0.0);
	if (d < 0.0) {
		float g = clamp(p.y * 0.8 + 0.5, 0.0, 1.0);
		col = mix(red.rgb * 0.72, red.rgb * 1.05, g);
		float rim = smoothstep(-0.09, -0.03, d) * smoothstep(-0.15, 0.25, -p.x + p.y * 0.4);
		col = mix(col, vec3(1.0, 0.55, 0.45), rim * 0.6);
		float sweep = smoothstep(0.0, 0.16, 0.16 - abs((p.x * 1.2 + p.y * 0.7) - (shine * 2.6 - 1.3)));
		col += vec3(1.0, 0.75, 0.65) * sweep * 0.40;
	}
	col = mix(col, vec3(1.0), flash * 0.7);
	vec3 outc = mix(red.rgb * 1.5, col, alpha);
	float oa = max(alpha, ring_a * 0.9);
	COLOR = vec4(outc, oa);
}
