extends RefCounted
## Temas de arena (mapas). A colisao e a geometria jogavel sao identicas em todos:
## muda o cenario (paleta do piso, muralhas, luz e atmosfera). Assim nenhuma regra
## ou mecanica muda de um mapa para outro.

const THEMES := [
	{
		"id": "quarry", "name": "PEDREIRA", "desc": "Muralhas de pedra e laje musgosa.",
		"tiles_a": [Color("#5b978b"), Color("#4e887d"), Color("#42786e"), Color("#6aa89a")],
		"tiles_b": [Color("#8a6a56"), Color("#7a5b49"), Color("#6a4f3f"), Color("#9a7a64")],
		"moss": Color("#425039"), "cream": Color("#d9d4b8"), "border": Color("#182224"),
		"rock": [Color("#4a5450"), Color("#6b7066"), Color("#5b4b40"), Color("#3e4a4c"), Color("#7a7d70"), Color("#4f5b45")],
		"ridge": [Color("#252e30"), Color("#2d3535"), Color("#332e2a")],
		"bg": Color("#0a1014"), "ambient": Color("#becbd4"), "ambient_energy": 0.65,
		"key": Color("#fff1db"), "key_energy": 1.05, "floor": Color("#17222a"),
		"lane_a": Color("#30534f"), "lane_b": Color("#68463a"), "line": Color("#e9edd8"),
		"emblem_a": Color("#5f9c90"), "emblem_b": Color("#a87a66"),
	},
	{
		"id": "forge", "name": "FORJA", "desc": "Tijolo e brasa sob luz quente.",
		"tiles_a": [Color("#7fa6b8"), Color("#729aad"), Color("#678ea1"), Color("#8db2c3")],
		"tiles_b": [Color("#c0804f"), Color("#b3744a"), Color("#a56a43"), Color("#cc8d5d")],
		"moss": Color("#5d3d27"), "cream": Color("#f4ead2"), "border": Color("#3a2415"),
		"rock": [Color("#8a4a3a"), Color("#7a4034"), Color("#9a5a46"), Color("#6d382e"), Color("#a66a52"), Color("#84463a")],
		"ridge": [Color("#3a2a24"), Color("#2f221e"), Color("#40302a")],
		"bg": Color("#14100d"), "ambient": Color("#ffe9cf"), "ambient_energy": 0.82,
		"key": Color("#fff6e5"), "key_energy": 1.2, "floor": Color("#2a1c12"),
		"lane_a": Color("#4d6877"), "lane_b": Color("#7a4a3a"), "line": Color("#fffaf0"),
		"emblem_a": Color("#9cc3d4"), "emblem_b": Color("#d9a077"),
	},
	{
		"id": "neon", "name": "ARENA NEON", "desc": "Noite fria, piso escuro e linhas de luz.",
		"tiles_a": [Color("#0f3a4a"), Color("#0c3342"), Color("#124455"), Color("#0a2c3a")],
		"tiles_b": [Color("#4a1238"), Color("#3f0f31"), Color("#551742"), Color("#340a28")],
		"moss": Color("#1a1a2e"), "cream": Color("#bfeaff"), "border": Color("#05080f"),
		"rock": [Color("#1b2238"), Color("#232b45"), Color("#161c30"), Color("#2a3354"), Color("#10152a"), Color("#202845")],
		"ridge": [Color("#0b0f1d"), Color("#0e1326"), Color("#12172b")],
		"bg": Color("#03050b"), "ambient": Color("#7d92d6"), "ambient_energy": 0.55,
		"key": Color("#d6e4ff"), "key_energy": 0.85, "floor": Color("#090d17"),
		"lane_a": Color("#0e4a5c"), "lane_b": Color("#5c1246"), "line": Color("#8ff7ff"),
		"emblem_a": Color("#2fd0e6"), "emblem_b": Color("#e63fb0"),
	},
]

static var current_index := 0


static func theme() -> Dictionary:
	return THEMES[clampi(current_index, 0, THEMES.size() - 1)]


static func names() -> Array:
	return THEMES.map(func(t): return String(t.name))
