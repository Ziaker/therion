class_name AnimBallSync
extends Node

## Sincronizador visual e de eventos entre bola, sockets (AnimSocketRig) e ações (Fase D).
## - Mantém o visual da bola segurada (held_ball_visual) acompanhando a mão/socket configurado
##   com transição suave ao trocar de socket (sem teleporte visual).
## - Escuta AnimationEventSystem e emite sinais de alto nível para o gameplay autorizar:
##   ball_release_requested, ball_attach_requested, contact_event_triggered.
## - O gameplay continua autoridade absoluta sobre posse, lançamento físico e dano.

signal ball_attach_requested(execution_id: int, socket_role: int, world_pos: Vector3)
signal ball_release_requested(execution_id: int, action_id: int, release_world_pos: Vector3)
signal contact_event_triggered(event_type: int, execution_id: int, contact_world_pos: Vector3, tag: String)

@export var default_hold_socket: SocketDef.SocketRole = SocketDef.SocketRole.BALL_RIGHT_HAND
@export var socket_blend_speed: float = 24.0

var _controller: CharacterAnimationController = null
var _socket_rig: AnimSocketRig = null
var _event_system: AnimationEventSystem = null
var _held_visual: Node3D = null

var _active_socket: int = SocketDef.SocketRole.BALL_RIGHT_HAND
var _holding_ball: bool = false
var _last_release_world_pos: Vector3 = Vector3.ZERO
var _released_executions: Dictionary = {} # execution_id -> true (proteção extra)
var _snap_next_update: bool = true


func bind_sync(
	controller: CharacterAnimationController,
	socket_rig: AnimSocketRig,
	event_system: AnimationEventSystem,
	held_visual: Node3D = null
) -> void:
	unbind_sync()
	_controller = controller
	_socket_rig = socket_rig
	_event_system = event_system
	_held_visual = held_visual
	_active_socket = int(default_hold_socket)

	if _controller != null:
		_controller.action_started.connect(_on_action_started)
		_controller.pose_stepped.connect(_on_pose_stepped)
	if _event_system != null:
		_event_system.event_triggered.connect(_on_event_triggered)


func unbind_sync() -> void:
	if _controller != null and is_instance_valid(_controller):
		if _controller.action_started.is_connected(_on_action_started):
			_controller.action_started.disconnect(_on_action_started)
		if _controller.pose_stepped.is_connected(_on_pose_stepped):
			_controller.pose_stepped.disconnect(_on_pose_stepped)
	if _event_system != null and is_instance_valid(_event_system):
		if _event_system.event_triggered.is_connected(_on_event_triggered):
			_event_system.event_triggered.disconnect(_on_event_triggered)
	_controller = null
	_socket_rig = null
	_event_system = null
	_held_visual = null
	reset_sync()


func set_holding_ball(holding: bool, snap_immediately: bool = true) -> void:
	_holding_ball = holding
	if snap_immediately:
		_snap_next_update = true
	if _held_visual != null and is_instance_valid(_held_visual):
		_held_visual.visible = holding
	if holding:
		update_held_ball_transform(0.0)


func is_holding_ball() -> bool:
	return _holding_ball


func set_active_socket(role: int, snap_immediately: bool = false) -> void:
	_active_socket = role
	if snap_immediately:
		_snap_next_update = true


func get_active_socket() -> int:
	return _active_socket


func get_last_release_world_position() -> Vector3:
	return _last_release_world_pos


## Retorna a origem exata de lançamento físico sincronizada com o socket atual.
func get_release_world_position(fallback_pos: Vector3 = Vector3.ZERO) -> Vector3:
	if _socket_rig == null:
		return fallback_pos
	if _socket_rig.has_socket(SocketDef.SocketRole.RELEASE_POINT):
		return _socket_rig.get_socket_global_position(SocketDef.SocketRole.RELEASE_POINT, fallback_pos)
	if _socket_rig.has_socket(_active_socket):
		return _socket_rig.get_socket_global_position(_active_socket, fallback_pos)
	return _socket_rig.get_socket_global_position(int(default_hold_socket), fallback_pos)


func get_contact_world_position(event_type: int, fallback_pos: Vector3 = Vector3.ZERO) -> Vector3:
	if _socket_rig == null:
		return fallback_pos
	var role := int(default_hold_socket)
	match event_type:
		AnimEventDef.EventType.CATCH_CONTACT:
			role = SocketDef.SocketRole.CATCH_POINT
		AnimEventDef.EventType.PARRY_CONTACT:
			role = SocketDef.SocketRole.PARRY_CONTACT
		AnimEventDef.EventType.VOLLEY_CONTACT:
			role = SocketDef.SocketRole.VOLLEY_CONTACT
	if _socket_rig.has_socket(role):
		return _socket_rig.get_socket_global_position(role, fallback_pos)
	return _socket_rig.get_socket_global_position(_active_socket, fallback_pos)


## Atualiza a posição do visual da bola presa para acompanhar a mão/socket sem teleporte.
func update_held_ball_transform(delta: float) -> void:
	if _socket_rig != null:
		_socket_rig.sync_attachments_now()
	if not _holding_ball or _held_visual == null or not is_instance_valid(_held_visual) or _socket_rig == null:
		return

	var role := _active_socket
	if not _socket_rig.has_socket(role):
		role = int(default_hold_socket)
	if not _socket_rig.has_socket(role):
		return

	var target_xform := _socket_rig.get_socket_global_transform(role)
	if _snap_next_update or delta <= 0.0:
		_held_visual.global_transform = target_xform
		_snap_next_update = false
	else:
		var k := clampf(socket_blend_speed * delta, 0.0, 1.0)
		_held_visual.global_position = _held_visual.global_position.lerp(target_xform.origin, k)
		var q_cur := _held_visual.global_transform.basis.orthonormalized().get_rotation_quaternion()
		var q_dst := target_xform.basis.orthonormalized().get_rotation_quaternion()
		_held_visual.global_transform = Transform3D(Basis(q_cur.slerp(q_dst, k)), _held_visual.global_position)


func reset_sync() -> void:
	_holding_ball = false
	_active_socket = int(default_hold_socket)
	_last_release_world_pos = Vector3.ZERO
	_released_executions.clear()
	_snap_next_update = true
	if _held_visual != null and is_instance_valid(_held_visual):
		_held_visual.visible = false


func _on_action_started(action_id: int, _execution_id: int, _clip_def: ActionClipDef, _is_fallback: bool) -> void:
	if _socket_rig != null:
		_socket_rig.apply_action_offsets(action_id)
	# Seleciona socket padrão mais adequado para a ação (se configurado no personagem)
	if action_id == AnimActions.Action.CATCH and _socket_rig != null and _socket_rig.has_socket(SocketDef.SocketRole.CATCH_POINT):
		set_active_socket(SocketDef.SocketRole.CATCH_POINT, false)
	elif action_id == AnimActions.Action.PARRY and _socket_rig != null and _socket_rig.has_socket(SocketDef.SocketRole.PARRY_CONTACT):
		set_active_socket(SocketDef.SocketRole.PARRY_CONTACT, false)
	elif action_id == AnimActions.Action.VOLLEY and _socket_rig != null and _socket_rig.has_socket(SocketDef.SocketRole.VOLLEY_CONTACT):
		set_active_socket(SocketDef.SocketRole.VOLLEY_CONTACT, false)
	else:
		set_active_socket(int(default_hold_socket), false)


func _on_pose_stepped(_action_id: int, _execution_id: int, _slice_time: float, _slice_duration: float, _wrapped: bool) -> void:
	update_held_ball_transform(0.0)


func _on_event_triggered(
	event_type: int,
	action_id: int,
	execution_id: int,
	tag: String,
	_event_def: AnimEventDef,
	from_cancel: bool
) -> void:
	if from_cancel:
		return
	match event_type:
		AnimEventDef.EventType.BALL_ATTACH:
			var role := _parse_socket_tag(tag, int(default_hold_socket))
			set_active_socket(role, false)
			if _socket_rig != null:
				_socket_rig.sync_attachments_now()
			var pos := _socket_rig.get_socket_global_position(role) if _socket_rig != null else Vector3.ZERO
			ball_attach_requested.emit(execution_id, role, pos)
		AnimEventDef.EventType.BALL_RELEASE:
			if _released_executions.has(execution_id):
				return
			_released_executions[execution_id] = true
			if _socket_rig != null:
				_socket_rig.sync_attachments_now()
			var rel_pos := get_release_world_position()
			_last_release_world_pos = rel_pos
			ball_release_requested.emit(execution_id, action_id, rel_pos)
		AnimEventDef.EventType.CATCH_CONTACT, AnimEventDef.EventType.PARRY_CONTACT, AnimEventDef.EventType.VOLLEY_CONTACT:
			if _socket_rig != null:
				_socket_rig.sync_attachments_now()
			var c_pos := get_contact_world_position(event_type)
			contact_event_triggered.emit(event_type, execution_id, c_pos, tag)


func _parse_socket_tag(tag: String, fallback_role: int) -> int:
	match tag.to_upper():
		"BALL_RIGHT_HAND": return SocketDef.SocketRole.BALL_RIGHT_HAND
		"BALL_LEFT_HAND": return SocketDef.SocketRole.BALL_LEFT_HAND
		"BALL_TWO_HANDS": return SocketDef.SocketRole.BALL_TWO_HANDS
		"CATCH_POINT": return SocketDef.SocketRole.CATCH_POINT
		"RELEASE_POINT": return SocketDef.SocketRole.RELEASE_POINT
		"PARRY_CONTACT": return SocketDef.SocketRole.PARRY_CONTACT
		"VOLLEY_CONTACT": return SocketDef.SocketRole.VOLLEY_CONTACT
		_: return fallback_role
