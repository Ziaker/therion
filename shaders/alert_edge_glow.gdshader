shader_type canvas_item;

// Brilho vermelho na lateral da tela, so em parte (metade de cima ou de baixo), do lado de onde vem o inimigo.
uniform float side : hint_range(-1.0, 1.0) = 1.0;      // +1 direita, -1 esquerda
uniform float vert : hint_range(-1.0, 1.0) = 1.0;      // +1 metade de baixo, -1 metade de cima
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float width : hint_range(0.02, 0.5) = 0.17;
uniform vec3 red : source_color = vec3(1.0, 0.10, 0.06);

void fragment() {
	float dx = side > 0.0 ? 1.0 - UV.x : UV.x;
	float edge = smoothstep(width, 0.0, dx);
	edge *= edge;
	float cy = vert > 0.0 ? 0.74 : 0.26;
	float v = smoothstep(0.55, 0.05, abs(UV.y - cy));
	COLOR = vec4(red, edge * v * intensity);
}
