extends Node

## Passe unico de pos-processamento do gameplay.
## Fica na CanvasLayer 5 (abaixo da HUD 10 e das opcoes 30), com um
## BackBufferCopy fullscreen imediatamente antes do ColorRect do filtro.
## Desativado, strength 0 ou bypass: nenhum no desenha, nenhuma copia ocorre.

const FILTER_SHADER: Shader = preload("res://shaders/therion_filter.gdshader")

const LAYER := 5
const NOISE_HZ := 24.0

var active_id := ""
var params: Dictionary = {}
var compare_enabled := false
var split := 0.5
var bypass := false
var noise_frozen := false

var _layer: CanvasLayer
var _root: Control
var _backbuffer: BackBufferCopy
var _rect: ColorRect
var _material: ShaderMaterial
var _time := 0.0
var _frame := 0
var _frozen_frame := 0
var _last_frame_sent := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_apply_enabled()


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "FilterCanvasLayer"
	_layer.layer = LAYER
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)

	_root = Control.new()
	_root.name = "FilterRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.add_child(_root)

	_backbuffer = BackBufferCopy.new()
	_backbuffer.name = "FilterBackBuffer"
	_backbuffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_root.add_child(_backbuffer)

	_rect = ColorRect.new()
	_rect.name = "FilterPass"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color.WHITE
	_material = ShaderMaterial.new()
	_material.shader = FILTER_SHADER
	_rect.material = _material
	_root.add_child(_rect)


func set_active(id: String) -> void:
	active_id = id if FilterCatalog.has_filter(id) else ""
	if active_id == "":
		params = {}
	else:
		params = FilterCatalog.sanitize_params(active_id, params if not params.is_empty() else FilterCatalog.default_params(active_id))
	_sync_material()
	_apply_enabled()


func set_params(values: Dictionary) -> void:
	if active_id == "":
		params = {}
		return
	params = FilterCatalog.sanitize_params(active_id, values)
	_sync_material()
	_apply_enabled()


func set_param(key: String, value: Variant) -> void:
	if active_id == "" or not params.has(key):
		return
	params[key] = FilterCatalog.sanitize_param(active_id, key, value)
	_sync_material()
	_apply_enabled()


func get_param(key: String) -> float:
	if not params.has(key):
		return 0.0
	return float(params[key])


func load_state(id: String, values: Dictionary) -> void:
	active_id = id if FilterCatalog.has_filter(id) else ""
	params = FilterCatalog.sanitize_params(active_id, values) if active_id != "" else {}
	_sync_material()
	_apply_enabled()


func get_state() -> Dictionary:
	return {
		"active": active_id,
		"params": params.duplicate(true),
	}


func set_compare(enabled: bool, split_value: float = -1.0) -> void:
	compare_enabled = enabled
	if split_value >= 0.0:
		split = clampf(split_value, 0.0, 1.0)
	_sync_material()
	_apply_enabled()


func set_split(value: float) -> void:
	split = clampf(value, 0.0, 1.0)
	_sync_material()


func set_bypass(enabled: bool) -> void:
	bypass = enabled
	_apply_enabled()


func set_noise_frozen(enabled: bool) -> void:
	noise_frozen = enabled
	if enabled:
		_frozen_frame = _frame
	else:
		_last_frame_sent = -1


func freeze_noise_at(value: int) -> void:
	noise_frozen = true
	_frame = value
	_frozen_frame = value
	_last_frame_sent = -1
	if _material != null:
		_material.set_shader_parameter("frame", float(value))


func is_pass_enabled() -> bool:
	return _rect != null and _rect.visible


func get_style_id() -> String:
	return active_id


func get_layer_number() -> int:
	return _layer.layer if _layer != null else -1


func get_material() -> ShaderMaterial:
	return _material


func get_noise_frame() -> int:
	return _frame


func _apply_enabled() -> void:
	var should_draw := active_id != "" and not bypass
	if should_draw:
		var strength := get_param("strength")
		should_draw = strength > 0.00001
	if _backbuffer != null:
		_backbuffer.visible = should_draw
	if _rect != null:
		_rect.visible = should_draw
	set_process(should_draw)
	if should_draw:
		_sync_material()
		_last_frame_sent = -1


func _sync_material() -> void:
	if _material == null:
		return
	if active_id == "":
		_material.set_shader_parameter("mode", 0)
		_material.set_shader_parameter("strength", 0.0)
	else:
		_material.set_shader_parameter("mode", FilterCatalog.mode_for(active_id))
		for key in FilterCatalog.param_keys(active_id):
			_material.set_shader_parameter(key, get_param(key))
	_material.set_shader_parameter("compare", compare_enabled)
	_material.set_shader_parameter("split", split)
	_material.set_shader_parameter("bypass", bypass)


func _process(delta: float) -> void:
	if active_id == "" or bypass:
		return
	if not noise_frozen:
		_time += delta
		var next_frame := int(floor(_time * NOISE_HZ))
		if next_frame != _frame:
			_frame = next_frame
	else:
		_frame = _frozen_frame
	if _frame != _last_frame_sent:
		_material.set_shader_parameter("frame", float(_frame))
		_last_frame_sent = _frame
