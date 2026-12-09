class_name FilterCatalog
extends RefCounted

## Fonte unica dos tres filtros aprovados do Therion_Filter_Atelier.html.
## IDs, uniforms, limites, passos e defaults sao os mesmos do HTML.
## Modos do fragmentSrc: 0 = print, 4 = signal, 5 = scan.

const PRINT := "print"
const SIGNAL := "signal"
const SCAN := "scan"

const ORDER := [PRINT, SIGNAL, SCAN]

const MODES := {
	PRINT: 0,
	SIGNAL: 4,
	SCAN: 5,
}

const DEFS := {
	PRINT: {
		"name": "PRINT / INK",
		"short": "Retícula de impressão",
		"description": "Retícula diagonal de pontos por luminância, tinta escura, papel quente e contraste de mangá esportivo.",
		"params": {
			"strength": {"label": "Intensidade", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.90, "precision": 2, "unit": ""},
			"detail": {"label": "Tamanho da retícula", "min": 2.0, "max": 12.0, "step": 0.2, "default": 5.2, "precision": 1, "unit": " px"},
			"grain": {"label": "Tinta / textura", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.65, "precision": 2, "unit": ""},
			"tone": {"label": "Temperatura", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.55, "precision": 2, "unit": ""},
		},
	},
	SIGNAL: {
		"name": "RGB / SIGNAL",
		"short": "Aberrações e sinal",
		"description": "Separação cromática dependente da borda, leve ghosting horizontal e ruído analógico, sem scanlines.",
		"params": {
			"strength": {"label": "Intensidade", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.85, "precision": 2, "unit": ""},
			"detail": {"label": "Separação RGB", "min": 0.0, "max": 12.0, "step": 0.25, "default": 5.0, "precision": 2, "unit": " px"},
			"grain": {"label": "Ruído / ghosting", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.50, "precision": 2, "unit": ""},
			"tone": {"label": "Desvio cromático", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.45, "precision": 2, "unit": ""},
		},
	},
	SCAN: {
		"name": "CRT / SCANLINES",
		"short": "Linhas horizontais",
		"description": "Linhas de varredura de CRT com espaçamento, profundidade e halo reguláveis. Sem flicker agressivo nem curvatura.",
		"params": {
			"strength": {"label": "Intensidade", "min": 0.0, "max": 1.0, "step": 0.01, "default": 1.0, "precision": 2, "unit": ""},
			"detail": {"label": "Espaçamento", "min": 2.0, "max": 8.0, "step": 0.25, "default": 3.0, "precision": 2, "unit": " px"},
			"grain": {"label": "Profundidade da linha", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.62, "precision": 2, "unit": ""},
			"tone": {"label": "Halo / máscara RGB", "min": 0.0, "max": 1.0, "step": 0.01, "default": 0.32, "precision": 2, "unit": ""},
		},
	},
}

static func has_filter(id: String) -> bool:
	return DEFS.has(id)

static func mode_for(id: String) -> int:
	return int(MODES.get(id, 0))

static func display_name(id: String) -> String:
	if not has_filter(id):
		return "DESATIVADO"
	return String(DEFS[id]["name"])

static func description_for(id: String) -> String:
	if not has_filter(id):
		return "Nenhum passe de pós-processamento ativo. A tela não recebe cópia nem filtro."
	return String(DEFS[id]["description"])

static func param_keys(id: String) -> Array:
	if not has_filter(id):
		return []
	var params: Dictionary = DEFS[id]["params"]
	return params.keys()

static func param_def(id: String, key: String) -> Dictionary:
	if not has_filter(id):
		return {}
	var params: Dictionary = DEFS[id]["params"]
	return params.get(key, {})

static func default_params(id: String) -> Dictionary:
	var out := {}
	if not has_filter(id):
		return out
	var params: Dictionary = DEFS[id]["params"]
	for key in params.keys():
		out[key] = float(params[key]["default"])
	return out

static func sanitize_param(id: String, key: String, value: Variant) -> float:
	var p := param_def(id, key)
	if p.is_empty():
		return 0.0
	var f := float(p["default"])
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		f = float(value)
	if not is_finite(f):
		f = float(p["default"])
	var min_v := float(p["min"])
	var max_v := float(p["max"])
	var step := float(p["step"])
	if step > 0.0:
		var steps: float = round((f - min_v) / step)
		f = min_v + steps * step
	if is_equal_approx(f, float(p["default"])):
		f = float(p["default"])
	return clampf(f, min_v, max_v)

static func sanitize_params(id: String, values: Dictionary) -> Dictionary:
	var out := default_params(id)
	if not has_filter(id):
		return out
	for key in param_keys(id):
		if values.has(key):
			out[key] = sanitize_param(id, key, values[key])
	return out

static func format_value(id: String, key: String, value: float) -> String:
	var p := param_def(id, key)
	if p.is_empty():
		return String.num(value, 2)
	var precision := int(p.get("precision", 2))
	var unit := String(p.get("unit", ""))
	return String.num(value, precision) + unit
