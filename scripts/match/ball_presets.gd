extends RefCounted
## Bolas (estilos visuais). Mudam so as cores da bola/rastro/faiscas; fisica e dano
## sao identicos. Aplicados pelo menu via OptionsMenu.apply_ball_preset().

const PRESETS := [
	{"id": "classic", "name": "CLÁSSICA", "colors": {}},
	{"id": "volley", "name": "VÔLEI", "colors": {
		"base_color": Color("#f4f1de"), "stripe_color": Color("#2f6fd0"), "stripe_outline_color": Color("#10244a"),
		"smear_light": Color("#f4f1de"), "smear_accent_color": Color("#2f6fd0"),
		"trail_core": Color("#cfe3ff"), "sparks": Color("#ffe066"), "sonic_core": Color("#cfe3ff"),
	}},
	{"id": "neon", "name": "NEON", "colors": {
		"base_color": Color("#b6ff3b"), "stripe_color": Color("#101418"), "stripe_outline_color": Color("#050708"),
		"rim_color": Color("#e8ffb0"), "smear_light": Color("#b6ff3b"), "smear_accent_color": Color("#3bffd9"),
		"trail_core": Color("#b6ff3b"), "sparks": Color("#3bffd9"), "sonic_core": Color("#b6ff3b"),
	}},
	{"id": "gold", "name": "OURO", "colors": {
		"base_color": Color("#f2c14e"), "stripe_color": Color("#7a4b12"), "stripe_outline_color": Color("#2b1a05"),
		"rim_color": Color("#fff2c2"), "smear_light": Color("#ffd470"), "smear_accent_color": Color("#fff2c2"),
		"trail_core": Color("#ffd470"), "sparks": Color("#fff2c2"), "sonic_core": Color("#ffd470"),
	}},
	{"id": "ice", "name": "GELO", "colors": {
		"base_color": Color("#8fd6ff"), "stripe_color": Color("#ffffff"), "stripe_outline_color": Color("#1b3f5a"),
		"rim_color": Color("#e4f7ff"), "smear_light": Color("#8fd6ff"), "smear_accent_color": Color("#ffffff"),
		"trail_core": Color("#b9e6ff"), "sparks": Color("#ffffff"), "sonic_core": Color("#8fd6ff"),
	}},
]


## Paleta aleatoria COERENTE: sorteia so a cor base (matiz/saturacao/brilho) e deriva todos os
## componentes dela (listras, contornos, brilho, rastro, faiscas, impacto, sonico), para que
## tudo combine com a cor sorteada em vez de cada componente ser sorteado sozinho.
static func random_palette(rng: RandomNumberGenerator) -> Dictionary:
	var h := rng.randf()
	var s := rng.randf_range(0.62, 0.95)
	var v := rng.randf_range(0.88, 1.0)
	var base := Color.from_hsv(h, s, v)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var h2 := fposmod(h + side * rng.randf_range(0.06, 0.12), 1.0)
	var accent := Color.from_hsv(h2, clampf(s * 0.8, 0.0, 1.0), 1.0)
	var light := Color.from_hsv(h, 0.14, 1.0)
	var pale := Color.from_hsv(h, 0.07, 0.98)
	var dark := Color.from_hsv(h, 0.55, 0.10)
	var ink := Color.from_hsv(h, 0.45, 0.06)
	return {
		"base_color": base,
		"stripe_color": pale,
		"stripe_outline_color": dark,
		"ink_outline_color": ink,
		"rim_color": light,
		"charge_color": pale,
		"charge_core_color": Color.from_hsv(h, 0.03, 1.0),
		"hit_flash_color": Color(1, 1, 1),
		"smear_light": base,
		"smear_dark": ink,
		"smear_accent_color": accent,
		"shadow_tint": Color.from_hsv(h, 0.25, 0.5),
		"trail_core": base,
		"trail_edge": ink,
		"sparks": accent,
		"impact_ring": light,
		"impact_dust": Color.from_hsv(h, 0.08, 0.95),
		"impact_grains": pale,
		"impact_shards": pale,
		"impact_smear": light,
		"capture_flash": light,
		"sonic_core": base,
		"sonic_edge": pale,
		"contact_shadow": Color.from_hsv(h, 0.5, 0.04),
	}


static func names() -> Array:
	return PRESETS.map(func(p): return String(p.name))
