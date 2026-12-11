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


static func names() -> Array:
	return PRESETS.map(func(p): return String(p.name))
