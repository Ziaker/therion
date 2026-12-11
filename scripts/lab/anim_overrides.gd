extends RefCounted
const _UserPaths = preload("res://scripts/core/user_paths.gd")

## Overrides de animacao definidos no LAB (F7 > ACOES) e usados no jogo normal.
## Por personagem e por acao: clipe, velocidade e corte (inicio/fim). Tambem guarda as
## opcoes do echo da esquiva. Persistido em user://anim_overrides.cfg.

const PATH := "user://anim_overrides.cfg"

## Acoes editaveis (ordem da UI) e o nome mostrado.
const ACTIONS := ["idle", "walk", "run", "sprint", "throw", "throw_b", "hit", "parry", "block", "dead", "victory", "dodge", "charge", "special"]
const LABELS := {
	"idle": "Parado (idle)", "walk": "Caminhada (devagar)", "run": "Corrida (normal)", "sprint": "Sprint (correr com Shift)", "throw": "Arremesso", "throw_b": "Arremesso forte (B)",
	"hit": "Levar dano", "parry": "Parry / tapa", "block": "Segurar / bloquear bola", "dead": "KO / derrota",
	"victory": "Vitoria", "dodge": "Esquiva (pose)", "charge": "Carregando forca", "special": "Especial",
}

static var _cfg: ConfigFile = null
static var persist := true


static func _ensure() -> void:
	if _cfg != null:
		return
	_cfg = ConfigFile.new()
	if DisplayServer.get_name() == "headless":
		persist = false
		return
	_cfg.load(_UserPaths.resolve(PATH))


static func _save() -> void:
	if persist:
		_cfg.save(_UserPaths.resolve(PATH))


static func _key(char_id: String, action: String) -> String:
	return "%s.%s" % [char_id, action]


## {} quando nao ha override; senao {clip, speed, start, end} (end < 0 = ate o final).
static func get_override(char_id: String, action: String) -> Dictionary:
	_ensure()
	if not _cfg.has_section_key("anim", _key(char_id, action)):
		return {}
	var d = _cfg.get_value("anim", _key(char_id, action), {})
	return d if d is Dictionary else {}


static func set_override(char_id: String, action: String, clip: String, speed: float, start: float, end: float) -> void:
	_ensure()
	_cfg.set_value("anim", _key(char_id, action), {"clip": clip, "speed": speed, "start": start, "end": end})
	_save()


static func clear_override(char_id: String, action: String) -> void:
	_ensure()
	if _cfg.has_section_key("anim", _key(char_id, action)):
		_cfg.erase_section_key("anim", _key(char_id, action))
		_save()


static func clear_character(char_id: String) -> void:
	_ensure()
	for sec in ["anim", "fx"]:
		if not _cfg.has_section(sec):
			continue
		for k in _cfg.get_section_keys(sec):
			if String(k).begins_with(char_id + "."):
				_cfg.erase_section_key(sec, k)
	_save()


# ---- Colisao do corpo por personagem (raio/altura da capsula) -------

static func get_body(char_id: String) -> Dictionary:
	_ensure()
	var d = _cfg.get_value("body", char_id, {})
	return d if d is Dictionary else {}


static func set_body(char_id: String, radius: float, height: float) -> void:
	_ensure()
	_cfg.set_value("body", char_id, {"radius": radius, "height": height})
	_save()


static func clear_body(char_id: String) -> void:
	_ensure()
	if _cfg.has_section_key("body", char_id):
		_cfg.erase_section_key("body", char_id)
		_save()


# ---- Efeitos visuais por acao (smear + echo de partida/chegada) --------

const FX_DEFAULT := {
	"smear_on": false, "smear_str": 1.2, "smear_dur": 0.35,
	"echo_out_on": false, "echo_out_str": 1.2, "echo_out_dur": 0.40,
	"echo_in_on": false, "echo_in_str": 1.15, "echo_in_dur": 0.25,
	"dir": 0,
}


## Efeitos da acao; sempre completo (usa FX_DEFAULT para o que nao foi salvo).
static func get_fx(char_id: String, action: String) -> Dictionary:
	_ensure()
	var d: Dictionary = FX_DEFAULT.duplicate()
	var saved = _cfg.get_value("fx", _key(char_id, action), {})
	if saved is Dictionary:
		for k in saved:
			d[k] = saved[k]
	return d


static func has_fx(char_id: String, action: String) -> bool:
	_ensure()
	return _cfg.has_section_key("fx", _key(char_id, action))


static func set_fx(char_id: String, action: String, fx: Dictionary) -> void:
	_ensure()
	_cfg.set_value("fx", _key(char_id, action), fx)
	_save()


static func clear_fx(char_id: String, action: String) -> void:
	_ensure()
	if _cfg.has_section_key("fx", _key(char_id, action)):
		_cfg.erase_section_key("fx", _key(char_id, action))
		_save()


static func fx_any_on(fx: Dictionary) -> bool:
	return bool(fx.get("smear_on", false)) or bool(fx.get("echo_out_on", false)) or bool(fx.get("echo_in_on", false))


# ---- Echo da esquiva ---------------------------------------------------

static func echo_enabled() -> bool:
	_ensure()
	return bool(_cfg.get_value("echo", "enabled", true))


static func set_echo_enabled(on: bool) -> void:
	_ensure()
	_cfg.set_value("echo", "enabled", on)
	_save()


## Multiplicador da duracao do echo (1.0 = padrao do jogo).
static func echo_duration_mult() -> float:
	_ensure()
	return float(_cfg.get_value("echo", "duration_mult", 1.0))


static func set_echo_duration_mult(v: float) -> void:
	_ensure()
	_cfg.set_value("echo", "duration_mult", v)
	_save()


static func echo_duration(base: float) -> float:
	return base * echo_duration_mult()
