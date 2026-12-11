class_name CharacterAnimationController
extends Node

## Controlador universal de animações do Dodgeball Character Animation Engine (Fase C).
## Construído sobre AnimationPlayer + Skeleton3D nativos do Godot 4.x:
## - Resolve ações universais (AnimActions.Action) via CharacterDefinition/AnimationProfile
## - Gerencia prioridades, interrupções, cancelamentos e retorno à locomoção
## - Suporta crossfade, recorte (slice_start/slice_end), duração mecânica alvo e time warping
## - Aplica política de root motion sem mutar clipes originais do GLB
## - Oferece camada procedural complementar opcional e pose snapshots para VFX (SmearFX)

signal action_started(action_id: int, execution_id: int, clip_def: ActionClipDef, is_fallback: bool)
signal action_finished(action_id: int, execution_id: int)
signal action_cancelled(action_id: int, execution_id: int, reason: String)
signal locomotion_state_changed(new_action_id: int, old_action_id: int)
signal missing_action_reported(action_id: int)
signal pose_stepped(action_id: int, execution_id: int, slice_time: float, slice_duration: float, wrapped: bool)

const RUNTIME_LIB_NAME := &"anim_engine_runtime"

@export var character_def: CharacterDefinition
@export var reference_walk_speed: float = 2.6
@export var reference_run_speed: float = 6.4
@export var reference_sprint_speed: float = 9.0
@export var enable_procedural_layer: bool = true
@export var auto_process: bool = true

var model_root: Node3D = null
var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var target_meshes: Array[MeshInstance3D] = []

var root_motion_handler: AnimRootMotionHandler = AnimRootMotionHandler.new()
var procedural_layer: AnimProceduralLayer = AnimProceduralLayer.new()

var _bound: bool = false
var _execution_counter: int = 0

# Estado da ação ativa (one-shot ou locomoção)
var _current_action: int = AnimActions.Action.IDLE
var _current_execution_id: int = 0
var _current_clip_def: ActionClipDef = null
var _current_clip_full_length: float = 0.0
var _current_slice_start: float = 0.0
var _current_slice_end: float = 0.0
var _current_base_speed: float = 1.0
var _current_is_looping: bool = true
var _current_is_action_locked: bool = false
var _current_action_completed: bool = false
var _current_priority: int = -1
var _blend_remaining: float = 0.0
var _locked_ko: bool = false

# Estado de locomoção
var _locomotion_action: int = AnimActions.Action.IDLE
var _was_on_floor: bool = true
var _last_velocity: Vector3 = Vector3.ZERO
var _last_facing_yaw: float = 0.0
var _reported_missing: Dictionary = {}
var _runtime_clip_cache: Dictionary = {} # cache_key -> StringName


func _ready() -> void:
	set_process(auto_process)


func _process(delta: float) -> void:
	if auto_process and _bound:
		step(delta)


## Vincula o controlador a um modelo instanciado (GLB ou cena) e seu CharacterDefinition.
func bind_character(
	def: CharacterDefinition,
	p_model_root: Node3D,
	p_anim_player: AnimationPlayer = null,
	p_skeleton: Skeleton3D = null
) -> bool:
	character_def = def
	model_root = p_model_root
	target_meshes.clear()
	_reported_missing.clear()
	_runtime_clip_cache.clear()

	if model_root == null:
		_bound = false
		return false

	anim_player = p_anim_player
	if anim_player == null:
		anim_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim_player == null:
			for n in model_root.find_children("*", "AnimationPlayer", true, false):
				anim_player = n as AnimationPlayer
				break

	skeleton = p_skeleton
	if skeleton == null:
		for n in model_root.find_children("*", "Skeleton3D", true, false):
			skeleton = n as Skeleton3D
			break

	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi != null:
			target_meshes.append(mi)

	if anim_player != null:
		# Garantir que o step() controla o avanço de forma determinística
		anim_player.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	var base_offset := def.visual_offset if def != null else Vector3.ZERO
	var base_scale := Vector3.ONE * (def.model_scale if def != null else 1.0)
	var yaw_off := def.facing_yaw_offset_deg if def != null else 0.0
	var skel_prof := def.skeleton_profile if def != null else null

	root_motion_handler.bind(skeleton, skel_prof, model_root, base_offset)
	procedural_layer.bind(model_root, base_scale, yaw_off)
	procedural_layer.enabled = enable_procedural_layer

	_bound = true
	reset_controller()
	return true


func is_bound() -> bool:
	return _bound


func get_current_action() -> int:
	return _current_action


func get_current_execution_id() -> int:
	return _current_execution_id


func get_locomotion_action() -> int:
	return _locomotion_action


func is_action_locked() -> bool:
	return _current_is_action_locked


func is_ko_locked() -> bool:
	return _locked_ko


## Retorna o tempo atual (em segundos) relativo ao início do trecho (slice_start).
func get_slice_time() -> float:
	if anim_player == null or _current_clip_def == null:
		return 0.0
	return maxf(anim_player.current_animation_position - _current_slice_start, 0.0)


## Retorna a duração total (em segundos) do trecho atual (slice_end - slice_start).
func get_slice_duration() -> float:
	if _current_clip_def == null:
		return 0.0
	return maxf(_current_slice_end - _current_slice_start, 0.0)


## Retorna o progresso normalizado [0..1] dentro do trecho atual da animação.
func get_normalized_progress() -> float:
	if anim_player == null or _current_clip_def == null:
		return 0.0
	var slice_len := maxf(_current_slice_end - _current_slice_start, 0.0001)
	var pos := anim_player.current_animation_position - _current_slice_start
	return clampf(pos / slice_len, 0.0, 1.0)


## Solicita a execução de uma ação universal.
## Retorna execution_id (> 0) se aceita, ou -1 se rejeitada por prioridade / KO / clipe ausente.
func request_action(action_id: int, force: bool = false, custom_duration: float = -1.0) -> int:
	if not _bound or character_def == null or character_def.animation_profile == null:
		return -1
	if _locked_ko and not force and action_id != AnimActions.Action.KO:
		return -1

	var resolved := character_def.animation_profile.resolve_action(action_id, true)
	var clip_def: ActionClipDef = resolved["clip_def"]
	if clip_def == null or clip_def.clip_name == "":
		if not _reported_missing.has(action_id):
			_reported_missing[action_id] = true
			missing_action_reported.emit(action_id)
		return -1
	# Valida antes de sinalizar cancelamento: uma ação ausente não pode "cancelar" a atual.
	if anim_player == null or not anim_player.has_animation(clip_def.clip_name):
		if not _reported_missing.has(action_id):
			_reported_missing[action_id] = true
			missing_action_reported.emit(action_id)
		return -1

	# Prioridade da AÇÃO SOLICITADA (não do clipe de fallback): AIR_THROW deve manter 48
	# mesmo caindo no clipe de THROW. Override explícito só vale no mapeamento direto.
	var new_priority := AnimActions.get_priority(action_id)
	if not bool(resolved["is_fallback"]) and clip_def.priority_override >= 0:
		new_priority = clip_def.priority_override
	var cur_priority := _current_priority

	# Regra de prioridade: ações travadas só são interrompidas por prioridade >= ou force=true
	if _current_is_action_locked and not force:
		if new_priority < cur_priority:
			return -1
		if action_id == _current_action and action_id == AnimActions.Action.KO:
			return _current_execution_id

	# Se estava executando uma ação one-shot diferente, sinaliza cancelamento limpo
	if _current_is_action_locked and _current_execution_id > 0:
		var prev_act := _current_action
		var prev_exec := _current_execution_id
		action_cancelled.emit(prev_act, prev_exec, "interrupted_by_%s" % AnimActions.action_name(action_id))

	var is_fallback := bool(resolved["is_fallback"])
	var is_loco := _is_locomotion_action(action_id)
	return _start_clip(action_id, clip_def, is_fallback, not is_loco, custom_duration)


## Atualiza locomoção contínua (chamado pelo jogador ou IA a cada tick).
func update_locomotion(
	velocity: Vector3,
	is_on_floor: bool,
	is_sprinting: bool,
	has_ball: bool,
	facing_yaw: float = 0.0
) -> void:
	_last_velocity = velocity
	_last_facing_yaw = facing_yaw
	if not _bound or _locked_ko:
		return

	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var desired := _select_locomotion_action(velocity, flat_speed, is_on_floor, is_sprinting, has_ball)

	# Detecta aterrissagem para impulso sutil de squash e ação LAND opcional
	if is_on_floor and not _was_on_floor:
		procedural_layer.trigger_squash_impulse(0.08)
		if not _current_is_action_locked and character_def != null and character_def.animation_profile != null:
			var land_direct := character_def.animation_profile.find_direct_action(AnimActions.Action.LAND)
			if land_direct != null and land_direct.clip_name != "":
				request_action(AnimActions.Action.LAND, false)
	_was_on_floor = is_on_floor

	if desired != _locomotion_action:
		var old_loco := _locomotion_action
		_locomotion_action = desired
		locomotion_state_changed.emit(desired, old_loco)

	# Só troca clipe de locomoção se não houver ação one-shot travada
	if not _current_is_action_locked and _current_action != _locomotion_action:
		_play_locomotion(_locomotion_action)

	# Ajusta velocidade do clipe de corrida/caminhada proporcionalmente à velocidade física real
	if not _current_is_action_locked and anim_player != null and _current_clip_def != null:
		if _current_action in [AnimActions.Action.WALK, AnimActions.Action.RUN, AnimActions.Action.SPRINT, AnimActions.Action.STRAFE]:
			var ref_spd := reference_run_speed
			if _current_action == AnimActions.Action.WALK:
				ref_spd = reference_walk_speed
			elif _current_action == AnimActions.Action.SPRINT:
				ref_spd = reference_sprint_speed
			var ratio := clampf(flat_speed / maxf(ref_spd, 0.1), 0.65, 1.50)
			anim_player.speed_scale = _current_base_speed * ratio


## Avança a simulação do controlador de forma determinística (usado em _process e testes CLI).
func step(delta: float) -> void:
	if not _bound or delta < 0.0:
		return

	if anim_player != null and _current_clip_def != null:
		var remaining := delta
		var guard := 0
		while remaining > 0.000001 and guard < 4:
			guard += 1
			var chunk := remaining
			var suppress := false
			if _blend_remaining > 0.0:
				suppress = true
				chunk = minf(remaining, _blend_remaining)
				_blend_remaining = maxf(_blend_remaining - chunk, 0.0)
			remaining -= chunk
			_advance_pose(chunk, suppress)
			if _current_clip_def == null:
				break
		root_motion_handler.set_suppress_delta(false)
	else:
		root_motion_handler.update_after_pose()

	# Aplica camada procedural complementar (desligada durante KO)
	var allow_breath := not _locked_ko and not _current_is_action_locked
	var allow_lean := not _locked_ko
	procedural_layer.update(delta, _last_velocity, _last_facing_yaw, allow_breath, allow_lean)


## Avança um trecho do frame, resolve loop/conclusão e atualiza a compensação de root motion.
func _advance_pose(dt: float, suppress_delta: bool) -> void:
	if _current_clip_def.time_warp_curve != null:
		var prog := get_normalized_progress()
		var mult := maxf(_current_clip_def.time_warp_curve.sample_baked(prog), 0.05)
		anim_player.speed_scale = _current_base_speed * mult

	var prev_pos := anim_player.current_animation_position
	if dt > 0.0:
		anim_player.advance(dt)

	var pos := anim_player.current_animation_position
	var wrapped_now := false
	var completed_now := false
	var cur_act := _current_action
	var cur_exec := _current_execution_id
	var cur_slice_len := maxf(_current_slice_end - _current_slice_start, 0.0)
	var cur_slice_time := clampf(pos - _current_slice_start, 0.0, cur_slice_len)

	if _current_is_looping:
		wrapped_now = pos + 0.0001 < prev_pos
		if pos >= _current_slice_end and _current_slice_end > _current_slice_start:
			var span := _current_slice_end - _current_slice_start
			var wrapped := _current_slice_start + fposmod(pos - _current_slice_start, span)
			anim_player.seek(wrapped, true)
			wrapped_now = true
			cur_slice_time = clampf(wrapped - _current_slice_start, 0.0, cur_slice_len)
		if wrapped_now:
			root_motion_handler.on_loop_wrapped()
	else:
		if pos >= _current_slice_end - 0.0005 or not anim_player.is_playing():
			anim_player.seek(_current_slice_end, true)
			cur_slice_time = cur_slice_len
			completed_now = true

	root_motion_handler.set_suppress_delta(suppress_delta)
	root_motion_handler.update_after_pose()

	if cur_exec > 0:
		pose_stepped.emit(cur_act, cur_exec, cur_slice_time, cur_slice_len, wrapped_now)

	if completed_now:
		_on_active_action_completed()


func cancel_action(reason: String = "cancelled") -> void:
	if not _current_is_action_locked:
		return
	var act := _current_action
	var exec_id := _current_execution_id
	_current_is_action_locked = false
	if act == AnimActions.Action.KO:
		_locked_ko = false
	action_cancelled.emit(act, exec_id, reason)
	_play_locomotion(_locomotion_action)


func reset_controller() -> void:
	_locked_ko = false
	_current_is_action_locked = false
	_current_action_completed = false
	_current_priority = -1
	_blend_remaining = 0.0
	_locomotion_action = AnimActions.Action.IDLE
	_was_on_floor = true
	_last_velocity = Vector3.ZERO
	_last_facing_yaw = 0.0
	_current_clip_def = null
	_current_execution_id = 0
	if anim_player != null:
		anim_player.stop()
	root_motion_handler.reset()
	procedural_layer.reset()
	if character_def != null and character_def.animation_profile != null:
		_play_locomotion(AnimActions.Action.IDLE)


## Consome o deslocamento de root motion permitido pela política da ação atual (se ALLOW_*).
func consume_root_motion_delta() -> Vector3:
	return root_motion_handler.consume_root_motion_delta()


## Integração direta com SmearFX para afterimages / blink / echo na pose exata do esqueleto.
func capture_pose_snapshots() -> Array[Dictionary]:
	if target_meshes.is_empty():
		return []
	return SmearFX.capture_pose_snapshots(target_meshes)


func _select_locomotion_action(vel: Vector3, flat_speed: float, is_on_floor: bool, is_sprinting: bool, has_ball: bool) -> int:
	if not is_on_floor:
		return AnimActions.Action.JUMP if vel.y > 0.5 else AnimActions.Action.FALL
	if flat_speed < 0.35:
		return AnimActions.Action.IDLE_HOLD if has_ball else AnimActions.Action.IDLE
	if is_sprinting or flat_speed >= reference_sprint_speed * 0.92:
		return AnimActions.Action.SPRINT
	if flat_speed >= reference_walk_speed * 1.15:
		return AnimActions.Action.RUN
	return AnimActions.Action.WALK


func _is_locomotion_action(action_id: int) -> bool:
	return action_id in [
		AnimActions.Action.IDLE,
		AnimActions.Action.IDLE_HOLD,
		AnimActions.Action.WALK,
		AnimActions.Action.RUN,
		AnimActions.Action.SPRINT,
		AnimActions.Action.STRAFE,
		AnimActions.Action.JUMP,
		AnimActions.Action.FALL,
	]


func _play_locomotion(action_id: int) -> void:
	if character_def == null or character_def.animation_profile == null:
		return
	var resolved := character_def.animation_profile.resolve_action(action_id, true)
	var clip_def: ActionClipDef = resolved["clip_def"]
	if clip_def == null or clip_def.clip_name == "":
		return
	_start_clip(action_id, clip_def, bool(resolved["is_fallback"]), false, -1.0)


func _start_clip(
	action_id: int,
	clip_def: ActionClipDef,
	is_fallback: bool,
	lock_action: bool,
	custom_duration: float
) -> int:
	if anim_player == null:
		return -1
	if not anim_player.has_animation(clip_def.clip_name):
		if not _reported_missing.has(action_id):
			_reported_missing[action_id] = true
			missing_action_reported.emit(action_id)
		return -1

	var orig_anim := anim_player.get_animation(clip_def.clip_name)
	if orig_anim == null:
		return -1

	var play_name: StringName = _prepare_runtime_animation(clip_def, orig_anim)
	var full_len := maxf(orig_anim.length, 0.001)
	var s_start := clampf(clip_def.slice_start, 0.0, full_len)
	var s_end := full_len if clip_def.slice_end < 0.0 else clampf(clip_def.slice_end, s_start + 0.001, full_len)

	var base_speed := clip_def.get_effective_speed(full_len)
	if custom_duration > 0.001:
		var slice_len := maxf(s_end - s_start, 0.001)
		base_speed = slice_len / custom_duration

	var blend := clip_def.blend_in
	if blend <= 0.0 and character_def != null and character_def.animation_profile != null:
		blend = character_def.animation_profile.default_crossfade

	var eff_loop := _resolve_loop_mode(clip_def.loop_policy, orig_anim.loop_mode)
	_current_is_looping = (eff_loop != Animation.LOOP_NONE) and (not lock_action)

	_execution_counter += 1
	_current_execution_id = _execution_counter
	_current_action = action_id
	_current_clip_def = clip_def
	_current_clip_full_length = full_len
	_current_slice_start = s_start
	_current_slice_end = s_end
	_current_base_speed = base_speed
	_current_is_action_locked = lock_action
	_current_action_completed = false
	_current_priority = AnimActions.get_priority(action_id)
	if not is_fallback and clip_def.priority_override >= 0:
		_current_priority = clip_def.priority_override
	_blend_remaining = maxf(blend, 0.0001)
	if action_id == AnimActions.Action.KO:
		_locked_ko = true

	anim_player.speed_scale = base_speed
	anim_player.play(play_name, blend, 1.0, false)
	anim_player.seek(s_start, true)
	# Em modo MANUAL o primeiro advance() depois de play() ainda aplica o peso 0 do blend.
	# Um passo mínimo "prepara" o crossfade para que o próximo advance já aplique o clipe novo.
	if blend > 0.0:
		anim_player.advance(0.0001)
	root_motion_handler.on_action_started(clip_def.root_motion_policy)

	action_started.emit(action_id, _current_execution_id, clip_def, is_fallback)
	return _current_execution_id


## Cria uma cópia leve em memória dentro de RUNTIME_LIB_NAME apenas quando o LoopPolicy difere
## do clipe importado — preservando os recursos originais do GLB intactos.
func _prepare_runtime_animation(clip_def: ActionClipDef, orig_anim: Animation) -> StringName:
	var target_loop := _resolve_loop_mode(clip_def.loop_policy, orig_anim.loop_mode)
	if target_loop == orig_anim.loop_mode:
		return StringName(clip_def.clip_name)

	var cache_key := "%s__loop_%d" % [clip_def.clip_name, target_loop]
	if _runtime_clip_cache.has(cache_key):
		return _runtime_clip_cache[cache_key]

	var lib: AnimationLibrary
	if anim_player.has_animation_library(RUNTIME_LIB_NAME):
		lib = anim_player.get_animation_library(RUNTIME_LIB_NAME)
	else:
		lib = AnimationLibrary.new()
		anim_player.add_animation_library(RUNTIME_LIB_NAME, lib)

	var dup := orig_anim.duplicate(false) as Animation
	dup.loop_mode = target_loop
	var local_name := StringName("c_%d" % _runtime_clip_cache.size())
	lib.add_animation(local_name, dup)
	var full_key := StringName("%s/%s" % [String(RUNTIME_LIB_NAME), String(local_name)])
	_runtime_clip_cache[cache_key] = full_key
	return full_key


func _resolve_loop_mode(policy: int, clip_default: int) -> int:
	match policy:
		ActionClipDef.LoopPolicy.FORCE_NONE:
			return Animation.LOOP_NONE
		ActionClipDef.LoopPolicy.FORCE_LINEAR:
			return Animation.LOOP_LINEAR
		ActionClipDef.LoopPolicy.FORCE_PINGPONG:
			return Animation.LOOP_PINGPONG
		_:
			return clip_default


func _on_active_action_completed() -> void:
	if not _current_is_action_locked or _current_action_completed:
		return
	_current_action_completed = true
	var finished_act := _current_action
	var finished_exec := _current_execution_id
	if finished_act == AnimActions.Action.KO:
		# KO permanece travado na pose final até reset_controller()
		anim_player.pause()
		action_finished.emit(finished_act, finished_exec)
		return

	if _current_clip_def != null and _current_clip_def.hold_last_frame:
		# Mantem a pose final e a trava; quem chamou decide quando soltar (cancel_action).
		anim_player.pause()
		action_finished.emit(finished_act, finished_exec)
		return

	_current_is_action_locked = false
	action_finished.emit(finished_act, finished_exec)
	_play_locomotion(_locomotion_action)
