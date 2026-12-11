// Formas do "!" do alerta (compartilhado entre o selo 3D e o indicador de canto da tela)
float sd_trapezoid(vec2 p, float r1, float r2, float he) {
	vec2 k1 = vec2(r2, he);
	vec2 k2 = vec2(r2 - r1, 2.0 * he);
	p.x = abs(p.x);
	vec2 ca = vec2(p.x - min(p.x, (p.y < 0.0) ? r1 : r2), abs(p.y) - he);
	vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / dot(k2, k2), 0.0, 1.0);
	float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;
	return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float shape(vec2 p) {
	// barra quadrada afunilada (larga em cima) + ponto quadrado; cantos so levemente aliviados
	float bar = sd_trapezoid(p - vec2(0.0, 0.17), 0.075, 0.185, 0.30) - 0.025;
	float dot_ = sd_box(p - vec2(0.0, -0.45), vec2(0.115)) - 0.025;
	return min(bar, dot_);
}

