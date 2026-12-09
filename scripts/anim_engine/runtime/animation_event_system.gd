class_name AnimationEventSystem
extends Node

## Sistema de eventos sincronizados do Dodgeball Character Animation Engine (Fase D).
## Observa CharacterAnimationController e dispara eventos (BALL_RELEASE, CATCH_CONTACT,
## PARRY_CONTACT, VOLLEY_CONTACT, FOOTSTEP, SMEAR_START, AFTERIMAGE, SFX, etc.) com:
## - Identificador por execução (execution_id)
## - Proteção estrita contra disparos duplicados (fire_once_per_execution)
## - Reset seletivo de eventos repetíveis em loops (ex.: FOOTSTEP)
## - Disparo de limpeza em cancelamentos quando fire_on_cancel == true
## - Autoridade preservada no gameplay (o sistema apenas sinaliza o instante exato)

signal event_triggered(
	event_type: int,
	action_id: int,
	execution_id: int,
	tag: String,
	event_def: AnimEventDef,
	from_cancel: bool
)

var _controller: CharacterAnimationController = null
var _active_action_id: int = -1
var _active_execution_id: int = 0
var _active_events: Array[AnimEventDef] = []
var _fired_indices: Dictionary = {} # event_index -> true
var _prev_slice_time: float = -1.0


func bind_controller(controller: CharacterAnimationController) -> void:
	unbind_controller()
	_controller = controller
	if _controller == null:
		return
	_controller.action_started.connect(_on_action_started)
	_controller.pose_stepped.connect(_on_pose_stepped)
	_controller.action_finished.connect(_on_action_finished)
	_controller.action_cancelled.connect(_on_action_cancelled)


func unbind_controller() -> void:
	if _controller != null and is_instance_valid(_controller):
		if _controller.action_started.is_connected(_on_action_started):
			_controller.action_started.disconnect(_on_action_started)
		if _controller.pose_stepped.is_connected(_on_pose_stepped):
			_controller.pose_stepped.disconnect(_on_pose_stepped)
		if _controller.action_finished.is_connected(_on_action_finished):
			_controller.action_finished.disconnect(_on_action_finished)
		if _controller.action_cancelled.is_connected(_on_action_cancelled):
			_controller.action_cancelled.disconnect(_on_action_cancelled)
	_controller = null
	reset_events()


func reset_events() -> void:
	_active_action_id = -1
	_active_execution_id = 0
	_active_events.clear()
	_fired_indices.clear()
	_prev_slice_time = -1.0


func has_event_fired(event_index: int) -> bool:
	return _fired_indices.has(event_index)


func get_active_execution_id() -> int:
	return _active_execution_id


func _on_action_started(action_id: int, execution_id: int, clip_def: ActionClipDef, _is_fallback: bool) -> void:
	_active_action_id = action_id
	_active_execution_id = execution_id
	_fired_indices.clear()
	_prev_slice_time = -0.0001
	_active_events.clear()
	if clip_def != null:
		for ev in clip_def.events:
			if ev != null:
				_active_events.append(ev)


func _on_pose_stepped(action_id: int, execution_id: int, slice_time: float, slice_duration: float, wrapped: bool) -> void:
	if execution_id != _active_execution_id or _active_events.is_empty():
		return

	if wrapped:
		# Primeiro dispara qualquer evento pendente no fim do ciclo anterior
		_evaluate_window(_prev_slice_time, slice_duration + 0.0005, slice_duration, action_id, execution_id)
		# Reseta apenas eventos repetíveis (fire_once_per_execution == false) para o novo ciclo
		var to_clear: Array[int] = []
		for idx in _fired_indices.keys():
			var i := int(idx)
			if i >= 0 and i < _active_events.size() and not _active_events[i].fire_once_per_execution:
				to_clear.append(i)
		for i in to_clear:
			_fired_indices.erase(i)
		_prev_slice_time = -0.0001

	_evaluate_window(_prev_slice_time, slice_time, slice_duration, action_id, execution_id)
	_prev_slice_time = slice_time


func _on_action_finished(action_id: int, execution_id: int) -> void:
	if execution_id != _active_execution_id:
		return
	var dur := _controller.get_slice_duration() if _controller != null else 0.0
	_evaluate_window(_prev_slice_time, dur + 0.0005, dur, action_id, execution_id)


func _on_action_cancelled(action_id: int, execution_id: int, _reason: String) -> void:
	if execution_id != _active_execution_id:
		return
	# Dispara eventos de limpeza/fechamento (ex.: SMEAR_END, RECOVERY_END) marcados com fire_on_cancel
	for i in range(_active_events.size()):
		if _fired_indices.has(i):
			continue
		var ev: AnimEventDef = _active_events[i]
		if ev.fire_on_cancel:
			_fired_indices[i] = true
			event_triggered.emit(int(ev.event_type), action_id, execution_id, ev.tag, ev, true)
	reset_events()


func _evaluate_window(from_t: float, to_t: float, slice_duration: float, action_id: int, execution_id: int) -> void:
	for i in range(_active_events.size()):
		if _fired_indices.has(i):
			continue
		var ev: AnimEventDef = _active_events[i]
		var ev_t := ev.resolve_time_seconds(slice_duration)
		if ev_t > from_t and ev_t <= to_t + 0.0001:
			_fired_indices[i] = true
			event_triggered.emit(int(ev.event_type), action_id, execution_id, ev.tag, ev, false)
